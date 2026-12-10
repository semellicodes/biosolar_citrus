library;

import 'dart:io' show Platform;

import 'package:compartilhado/modelos.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:servidor/aplicacao/servico_simulacao.dart';
import 'package:servidor/infraestrutura/cliente_open_meteo.dart';
import 'package:servidor/infraestrutura/cliente_sidra.dart';
import 'package:servidor/infraestrutura/repositorio_memoria.dart';
import 'package:servidor/infraestrutura/repositorio_sqlite.dart';
import 'package:servidor/infraestrutura/rotas_http.dart';
import 'package:servidor/infraestrutura/semente_demonstracao.dart';

const _cores = {
  Faixa.verde: '\x1b[32m',
  Faixa.amarelo: '\x1b[33m',
  Faixa.vermelho: '\x1b[31m',
};

const int portaPadrao = 8080;

String _pinta(Faixa faixa, String texto) => '${_cores[faixa]}$texto\x1b[0m';

String _hora(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:'
    '${d.minute.toString().padLeft(2, '0')}:'
    '${d.second.toString().padLeft(2, '0')}';

Future<void> main(List<String> argumentos) async {
  final repositorio = RepositorioMemoria();
  final inspecoes = RepositorioSqlite(caminhoBancoPadrao);

  // Disco efemero na hospedagem gratuita: se o banco voltou vazio, entram as
  // inspecoes de demonstracao. Banco com dado nao e tocado.
  final semeadas = semearSeVazio(inspecoes);
  if (semeadas > 0) {
    print('Banco vazio, semeado com $semeadas inspecoes de demonstracao.');
  }

  final previsao = ClienteOpenMeteo(
    latitude: double.tryParse(Platform.environment['LATITUDE'] ?? '') ??
        ClienteOpenMeteo.latitudePadrao,
    longitude: double.tryParse(Platform.environment['LONGITUDE'] ?? '') ??
        ClienteOpenMeteo.longitudePadrao,
    local: Platform.environment['LOCAL'] ?? ClienteOpenMeteo.localPadrao,
  );

  final producao = ClienteSidra(
    municipio: Platform.environment['MUNICIPIO'] ?? ClienteSidra.municipioPadrao,
    nomeDoMunicipio:
        Platform.environment['LOCAL'] ?? ClienteSidra.nomePadrao,
  );
  final simulacao = ServicoSimulacao(repositorio);

  simulacao.atualizacoes.listen((estado) {
    final reservatorio = estado.reservatorio;
    final bombas =
        estado.bombas.where((b) => b.ligada).map((b) => b.id).join(' ');

    final sol = (estado.fatorSolarAtual * 10).round();
    print('${_hora(estado.hora)} | '
        '${estado.horaSimulada.floor().toString().padLeft(2, '0')}h '
        '${('*' * sol).padRight(10)} | '
        'reservatorio ${_pinta(reservatorio.faixa, '${reservatorio.nivel.toStringAsFixed(1).padLeft(5)}%')}'
        '${reservatorio.bloqueioAtivo ? ' \x1b[41m BLOQUEIO \x1b[0m' : '          '} | '
        '${estado.talhoes.map((t) => _pinta(t.faixa, '${t.nome.split(' ').last.padRight(6)}${t.umidade.toStringAsFixed(1).padLeft(5)}%')).join('  ')}'
        ' | bombas: ${bombas.isEmpty ? '-' : bombas}');
  });

  simulacao.novosEventos.listen((evento) =>
      print('           \x1b[36m> ${evento.descricao}: ${evento.motivo}\x1b[0m'));

  if (argumentos.contains('--demo')) {
    simulacao.definirVelocidade(acelerada: true);
  } else {
    simulacao.iniciar();
  }
  // A hospedagem decide a porta e informa pela variavel PORT. Sem ela, 8080,
  // que e o endereco do desenvolvimento local.
  final porta = int.tryParse(Platform.environment['PORT'] ?? '') ?? portaPadrao;

  final servidor = await io.serve(
      criarRotas(simulacao, repositorio, inspecoes,
          previsao: previsao, producao: producao),
      '0.0.0.0',
      porta);
  print('Servidor em http://${servidor.address.host}:${servidor.port}, '
      'ciclo a cada ${simulacao.intervalo.inMilliseconds} ms. '
      'Ctrl+C para encerrar.');
}
