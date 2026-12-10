import 'dart:convert';

import 'package:compartilhado/modelos.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:servidor/aplicacao/servico_simulacao.dart';
import 'package:servidor/dominio/fonte_previsao.dart';
import 'package:servidor/infraestrutura/cliente_open_meteo.dart';
import 'package:servidor/infraestrutura/repositorio_memoria.dart';
import 'package:servidor/infraestrutura/repositorio_sqlite.dart';
import 'package:servidor/infraestrutura/rotas_http.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

final DateTime agora = DateTime(2026, 12, 10, 15);

DateTime relogioFixo() => agora;

String _hora(int deslocamento) => agora
    .add(Duration(hours: deslocamento))
    .toIso8601String()
    .substring(0, 16);

String respostaDaApi({
  double temperatura = 31.4,
  double chuvaAgora = 0,
  List<double> chuva = const [0, 0, 0, 0, 0, 0],
  List<int> chances = const [5, 10, 10, 15, 20, 20],
}) =>
    jsonEncode({
      'current': {
        'time': _hora(0),
        'temperature_2m': temperatura,
        'precipitation': chuvaAgora,
      },
      'hourly': {
        'time': [for (var i = 0; i < chuva.length; i++) _hora(i)],
        'temperature_2m': [for (var i = 0; i < chuva.length; i++) temperatura],
        'precipitation': chuva,
        'precipitation_probability': chances,
      },
    });

void main() {
  group('consumo da Open-Meteo', () {
    test('V01 resposta valida vira previsao com as horas seguintes', () async {
      final cliente = ClienteOpenMeteo(
        cliente: MockClient((_) async => http.Response(respostaDaApi(), 200)),
        relogio: relogioFixo,
      );

      final previsao = await cliente.previsao();

      expect(previsao.temperatura, 31.4);
      expect(previsao.horas, hasLength(6));
      expect(previsao.local, 'Capitão Poço, PA');
      expect(previsao.valeAdiarIrrigacao, isFalse);
      expect(previsao.maiorChance, 20);
    });

    test('V02 a coordenada da fazenda vai na consulta, e e configuravel',
        () async {
      late Uri consultada;
      final cliente = ClienteOpenMeteo(
        cliente: MockClient((requisicao) async {
          consultada = requisicao.url;
          return http.Response(respostaDaApi(), 200);
        }),
        latitude: -2.5,
        longitude: -48.1,
        local: 'Outro pomar',
        relogio: relogioFixo,
      );

      final previsao = await cliente.previsao();

      expect(consultada.host, 'api.open-meteo.com');
      expect(consultada.queryParameters['latitude'], '-2.5');
      expect(consultada.queryParameters['longitude'], '-48.1');
      expect(previsao.local, 'Outro pomar');
    });

    test('V03 chuva forte nas proximas horas recomenda adiar a irrigacao',
        () async {
      final cliente = ClienteOpenMeteo(
        cliente: MockClient((_) async => http.Response(
            respostaDaApi(
              chuva: const [0, 0, 4.5, 1, 0, 0],
              chances: const [10, 30, 80, 40, 20, 10],
            ),
            200)),
        relogio: relogioFixo,
      );

      final previsao = await cliente.previsao();

      expect(previsao.valeAdiarIrrigacao, isTrue);
      expect(previsao.proximaChuva!.hora, agora.add(const Duration(hours: 2)));
      expect(previsao.chuvaPrevistaMm, closeTo(5.5, 0.001));
    });

    test('V04 resposta malformada nao vira previsao quebrada', () async {
      final cliente = ClienteOpenMeteo(
        cliente: MockClient((_) async =>
            http.Response('{"current": {"sem_temperatura": 1}}', 200)),
        relogio: relogioFixo,
      );

      expect(cliente.previsao(), throwsA(isA<FalhaPrevisao>()));
    });

    test('V05 corpo que nem e JSON tambem e recusado', () async {
      final cliente = ClienteOpenMeteo(
        cliente: MockClient((_) async => http.Response('<html>erro</html>', 200)),
        relogio: relogioFixo,
      );

      expect(cliente.previsao(), throwsA(isA<FalhaPrevisao>()));
    });

    test('V06 erro de rede vira falha tratada, nao excecao solta', () async {
      final cliente = ClienteOpenMeteo(
        cliente: MockClient((_) async => throw const SocketExceptionFalsa()),
        relogio: relogioFixo,
      );

      await expectLater(
        cliente.previsao(),
        throwsA(isA<FalhaPrevisao>().having((f) => f.mensagem, 'mensagem',
            'Serviço de previsão inacessível.')),
      );
    });

    test('V07 servico fora do ar devolve falha com o codigo', () async {
      final cliente = ClienteOpenMeteo(
        cliente: MockClient((_) async => http.Response('', 503)),
        relogio: relogioFixo,
      );

      await expectLater(
        cliente.previsao(),
        throwsA(isA<FalhaPrevisao>()
            .having((f) => f.mensagem, 'mensagem', contains('503'))),
      );
    });
  });

  group('cache da previsao', () {
    test('V08 duas consultas seguidas batem uma vez so na API', () async {
      var chamadas = 0;
      final cliente = ClienteOpenMeteo(
        cliente: MockClient((_) async {
          chamadas++;
          return http.Response(respostaDaApi(), 200);
        }),
        relogio: relogioFixo,
      );

      await cliente.previsao();
      await cliente.previsao();
      await cliente.previsao();

      expect(chamadas, 1);
    });

    test('V09 passada a validade, a API e consultada de novo', () async {
      var chamadas = 0;
      var instante = agora;

      final cliente = ClienteOpenMeteo(
        cliente: MockClient((_) async {
          chamadas++;
          return http.Response(respostaDaApi(), 200);
        }),
        validade: const Duration(minutes: 10),
        relogio: () => instante,
      );

      await cliente.previsao();
      instante = agora.add(const Duration(minutes: 11));
      await cliente.previsao();

      expect(chamadas, 2);
    });

    test('V10 dentro da validade o cache vale, mesmo com a API caindo depois',
        () async {
      var responder = true;
      final cliente = ClienteOpenMeteo(
        cliente: MockClient((_) async => responder
            ? http.Response(respostaDaApi(), 200)
            : http.Response('', 500)),
        relogio: relogioFixo,
      );

      final primeira = await cliente.previsao();
      responder = false;

      expect((await cliente.previsao()).atualizadaEm, primeira.atualizadaEm);
    });
  });

  group('rota de previsao', () {
    late RepositorioSqlite inspecoes;
    late ServicoSimulacao simulacao;
    late RepositorioMemoria memoria;

    setUp(() {
      inspecoes = RepositorioSqlite.emMemoria();
      memoria = RepositorioMemoria();
      simulacao = ServicoSimulacao(memoria);
    });

    tearDown(() {
      inspecoes.fechar();
      return simulacao.parar();
    });

    Future<Response> pedirPrevisao(FontePrevisao? fonte) async =>
        criarRotas(simulacao, memoria, inspecoes, previsao: fonte)(
            Request('GET', Uri.parse('http://localhost/previsao')));

    test('V11 a rota devolve a previsao em JSON', () async {
      final resposta = await pedirPrevisao(ClienteOpenMeteo(
        cliente: MockClient((_) async => http.Response(respostaDaApi(), 200)),
        relogio: relogioFixo,
      ));

      expect(resposta.statusCode, 200);
      final corpo = jsonDecode(await resposta.readAsString())
          as Map<String, dynamic>;
      expect(corpo['temperatura'], 31.4);
      expect(corpo['valeAdiarIrrigacao'], isFalse);
      expect(Previsao.fromJson(corpo).horas, hasLength(6));
    });

    test('V12 previsao fora do ar responde 503 sem derrubar a rota', () async {
      final resposta = await pedirPrevisao(ClienteOpenMeteo(
        cliente: MockClient((_) async => throw const SocketExceptionFalsa()),
        relogio: relogioFixo,
      ));

      expect(resposta.statusCode, 503);
      final corpo = jsonDecode(await resposta.readAsString())
          as Map<String, dynamic>;
      expect(corpo['erro'], 'previsao_indisponivel');
    });

    test('V13 servidor sem fonte configurada responde 503', () async {
      expect((await pedirPrevisao(null)).statusCode, 503);
    });

    test('V14 a telemetria continua respondendo com a previsao fora do ar',
        () async {
      final rotas = criarRotas(simulacao, memoria, inspecoes,
          previsao: ClienteOpenMeteo(
            cliente: MockClient((_) async => throw const SocketExceptionFalsa()),
            relogio: relogioFixo,
          ));

      await rotas(Request('GET', Uri.parse('http://localhost/previsao')));
      final resposta = await (rotas(
          Request('GET', Uri.parse('http://localhost/telemetria'))));

      expect(resposta.statusCode, 200);
    });
  });
}

class SocketExceptionFalsa implements Exception {
  const SocketExceptionFalsa();
}
