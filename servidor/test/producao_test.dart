import 'dart:convert';

import 'package:compartilhado/modelos.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:servidor/aplicacao/servico_simulacao.dart';
import 'package:servidor/dominio/fonte_producao.dart';
import 'package:servidor/infraestrutura/cliente_sidra.dart';
import 'package:servidor/infraestrutura/repositorio_memoria.dart';
import 'package:servidor/infraestrutura/repositorio_sqlite.dart';
import 'package:servidor/infraestrutura/rotas_http.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

final DateTime agora = DateTime(2026, 12, 10, 16);

DateTime relogioFixo() => agora;

/// Cabecalho descritivo que o SIDRA sempre manda na primeira linha.
const Map<String, String> cabecalho = {
  'NC': 'Nível Territorial (Código)',
  'V': 'Valor',
  'D1N': 'Município',
  'D2C': 'Variável (Código)',
  'D3C': 'Ano (Código)',
  'D4N': 'Produto das lavouras temporárias e permanentes',
};

Map<String, String> linha(String variavel, String produto, String valor,
        {String ano = '2025'}) =>
    {
      'NC': '6',
      'V': valor,
      'D1N': 'Capitão Poço - PA',
      'D2C': variavel,
      'D3C': ano,
      'D3N': ano,
      'D4N': produto,
    };

/// Laranja com numero em tudo, limao com traco, que e como o IBGE marca
/// o produto sem lavoura no municipio.
String respostaDoSidra({String limao = '-'}) => jsonEncode([
      cabecalho,
      linha('214', 'Laranja', '212400'),
      linha('214', 'Limão', limao),
      linha('216', 'Laranja', '12000'),
      linha('216', 'Limão', limao),
      linha('112', 'Laranja', '17700'),
      linha('112', 'Limão', limao),
    ]);

CulturaProduzida cultura(ProducaoMunicipal producao, String produto) =>
    producao.culturas.firstWhere((c) => c.produto == produto);

void main() {
  group('consumo do SIDRA', () {
    test('S01 resposta valida traz producao, area, rendimento e o ano',
        () async {
      final cliente = ClienteSidra(
        cliente: MockClient((_) async => http.Response(respostaDoSidra(), 200)),
        relogio: relogioFixo,
      );

      final producao = await cliente.producao();
      final laranja = cultura(producao, 'Laranja');

      expect(producao.ano, 2025);
      expect(producao.municipio, 'Capitão Poço, PA');
      expect(laranja.toneladas, 212400);
      expect(laranja.areaColhidaHa, 12000);
      expect(laranja.rendimentoKgPorHa, 17700);
      expect(producao.temAlgumDado, isTrue);
    });

    test('S02 a consulta vai com tabela, municipio, variaveis e last',
        () async {
      late Uri consultada;
      final cliente = ClienteSidra(
        cliente: MockClient((requisicao) async {
          consultada = requisicao.url;
          return http.Response(respostaDoSidra(), 200);
        }),
        relogio: relogioFixo,
      );

      await cliente.producao();

      expect(consultada.host, 'apisidra.ibge.gov.br');
      expect(consultada.path, contains('/t/5457'));
      expect(consultada.path, contains('/n6/1502301'));
      expect(consultada.path, contains('/v/214,216,112'));
      expect(consultada.path, contains('/p/last'));
      expect(consultada.path, contains('/c782/40151,40152'));
    });

    test('S03 produto sem dado no municipio nao quebra a conversao',
        () async {
      final cliente = ClienteSidra(
        cliente: MockClient((_) async => http.Response(respostaDoSidra(), 200)),
        relogio: relogioFixo,
      );

      final producao = await cliente.producao();
      final limao = cultura(producao, 'Limão');

      expect(limao.toneladas, isNull);
      expect(limao.areaColhidaHa, isNull);
      expect(limao.temDado, isFalse);
      expect(cultura(producao, 'Laranja').temDado, isTrue);
    });

    test('S04 os outros marcadores de ausencia do IBGE tambem viram nulo',
        () async {
      for (final marcador in ['..', '...', 'X', '-']) {
        final cliente = ClienteSidra(
          cliente: MockClient(
              (_) async => http.Response(respostaDoSidra(limao: marcador), 200)),
          relogio: relogioFixo,
        );

        expect(cultura(await cliente.producao(), 'Limão').temDado, isFalse,
            reason: 'marcador $marcador deveria virar ausencia de dado');
      }
    });

    test('S05 resposta so com o cabecalho e tratada como sem dado', () async {
      final cliente = ClienteSidra(
        cliente: MockClient(
            (_) async => http.Response(jsonEncode([cabecalho]), 200)),
        relogio: relogioFixo,
      );

      expect(cliente.producao(), throwsA(isA<FalhaProducao>()));
    });

    test('S06 resposta malformada nao vira producao quebrada', () async {
      final cliente = ClienteSidra(
        cliente: MockClient(
            (_) async => http.Response('{"mensagem":"parametro invalido"}', 200)),
        relogio: relogioFixo,
      );

      expect(cliente.producao(), throwsA(isA<FalhaProducao>()));
    });

    test('S07 corpo que nem e JSON tambem e recusado', () async {
      final cliente = ClienteSidra(
        cliente: MockClient((_) async => http.Response('<html>erro</html>', 200)),
        relogio: relogioFixo,
      );

      expect(cliente.producao(), throwsA(isA<FalhaProducao>()));
    });

    test('S08 erro de rede vira falha tratada', () async {
      final cliente = ClienteSidra(
        cliente: MockClient((_) async => throw const RedeForaFalsa()),
        relogio: relogioFixo,
      );

      await expectLater(
        cliente.producao(),
        throwsA(isA<FalhaProducao>().having((f) => f.mensagem, 'mensagem',
            'Serviço do IBGE inacessível.')),
      );
    });

    test('S09 servico fora do ar devolve falha com o codigo', () async {
      final cliente = ClienteSidra(
        cliente: MockClient((_) async => http.Response('', 500)),
        relogio: relogioFixo,
      );

      await expectLater(
        cliente.producao(),
        throwsA(isA<FalhaProducao>()
            .having((f) => f.mensagem, 'mensagem', contains('500'))),
      );
    });
  });

  group('cache da producao', () {
    test('S10 o dado anual e buscado uma vez so', () async {
      var chamadas = 0;
      final cliente = ClienteSidra(
        cliente: MockClient((_) async {
          chamadas++;
          return http.Response(respostaDoSidra(), 200);
        }),
        relogio: relogioFixo,
      );

      await cliente.producao();
      await cliente.producao();
      await cliente.producao();

      expect(chamadas, 1);
    });

    test('S11 passadas as horas de validade, o IBGE e consultado de novo',
        () async {
      var chamadas = 0;
      var instante = agora;

      final cliente = ClienteSidra(
        cliente: MockClient((_) async {
          chamadas++;
          return http.Response(respostaDoSidra(), 200);
        }),
        validade: const Duration(hours: 12),
        relogio: () => instante,
      );

      await cliente.producao();
      instante = agora.add(const Duration(hours: 13));
      await cliente.producao();

      expect(chamadas, 2);
    });
  });

  group('rota de producao', () {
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

    Future<Response> pedirProducao(FonteProducao? fonte) async =>
        criarRotas(simulacao, memoria, inspecoes, producao: fonte)(
            Request('GET', Uri.parse('http://localhost/producao')));

    test('S12 a rota devolve a producao em JSON, com a fonte junto', () async {
      final resposta = await pedirProducao(ClienteSidra(
        cliente: MockClient((_) async => http.Response(respostaDoSidra(), 200)),
        relogio: relogioFixo,
      ));

      expect(resposta.statusCode, 200);
      final corpo =
          jsonDecode(await resposta.readAsString()) as Map<String, dynamic>;

      expect(corpo['ano'], 2025);
      expect(corpo['fonte'], 'IBGE, Produção Agrícola Municipal');
      expect(corpo['detalheDaFonte'], 'SIDRA, tabela 5457');
      expect(ProducaoMunicipal.fromJson(corpo).culturas, hasLength(2));
    });

    test('S13 IBGE fora do ar responde 503 sem derrubar a rota', () async {
      final resposta = await pedirProducao(ClienteSidra(
        cliente: MockClient((_) async => throw const RedeForaFalsa()),
        relogio: relogioFixo,
      ));

      expect(resposta.statusCode, 503);
      final corpo =
          jsonDecode(await resposta.readAsString()) as Map<String, dynamic>;
      expect(corpo['erro'], 'producao_indisponivel');
    });

    test('S14 servidor sem fonte configurada responde 503', () async {
      expect((await pedirProducao(null)).statusCode, 503);
    });

    test('S15 a telemetria continua respondendo com o IBGE fora do ar',
        () async {
      final rotas = criarRotas(simulacao, memoria, inspecoes,
          producao: ClienteSidra(
            cliente: MockClient((_) async => throw const RedeForaFalsa()),
            relogio: relogioFixo,
          ));

      await rotas(Request('GET', Uri.parse('http://localhost/producao')));
      final resposta =
          await (rotas(Request('GET', Uri.parse('http://localhost/telemetria'))));

      expect(resposta.statusCode, 200);
    });
  });
}

class RedeForaFalsa implements Exception {
  const RedeForaFalsa();
}
