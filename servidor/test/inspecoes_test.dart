import 'dart:convert';
import 'dart:io';

import 'package:compartilhado/modelos.dart';
import 'package:servidor/aplicacao/servico_simulacao.dart';
import 'package:servidor/infraestrutura/repositorio_memoria.dart';
import 'package:servidor/infraestrutura/repositorio_sqlite.dart';
import 'package:servidor/infraestrutura/rotas_http.dart';
import 'package:servidor/infraestrutura/semente_demonstracao.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

Inspecao _inspecao({
  String talhaoId = 't1',
  Severidade severidade = Severidade.normal,
  String observacao = 'Folhas sadias.',
  DateTime? dataHora,
}) =>
    Inspecao(
      id: '',
      talhaoId: talhaoId,
      dataHora: dataHora ?? DateTime(2026, 12, 10, 8),
      severidade: severidade,
      observacao: observacao,
    );

void main() {
  late RepositorioSqlite repositorio;

  setUp(() => repositorio = RepositorioSqlite.emMemoria());
  tearDown(() => repositorio.fechar());

  group('persistencia das inspecoes', () {
    test('I01 cadastro gera id proprio e devolve o registro gravado', () {
      final gravada = repositorio.cadastrar(_inspecao(observacao: 'Praga.'));

      expect(gravada.id, isNotEmpty);
      expect(gravada.observacao, 'Praga.');
      expect(repositorio.porId(gravada.id)?.talhaoId, 't1');
      expect(repositorio.listar(), hasLength(1));
    });

    test('I02 cadastro aceita latitude, longitude e foto nulos', () {
      final gravada = repositorio.cadastrar(_inspecao());

      expect(gravada.latitude, isNull);
      expect(gravada.longitude, isNull);
      expect(gravada.caminhoFoto, isNull);
      expect(gravada.temLocalizacao, isFalse);
    });

    test('I03 atualizacao troca os campos e nao cria registro novo', () {
      final gravada = repositorio.cadastrar(_inspecao());

      final alterada = repositorio.atualizar(Inspecao(
        id: gravada.id,
        talhaoId: 't2',
        dataHora: gravada.dataHora,
        severidade: Severidade.critica,
        observacao: 'Gomose confirmada.',
        latitude: -1.45,
        longitude: -48.5,
      ));

      expect(alterada, isNotNull);
      expect(repositorio.listar(), hasLength(1));

      final lida = repositorio.porId(gravada.id)!;
      expect(lida.talhaoId, 't2');
      expect(lida.severidade, Severidade.critica);
      expect(lida.observacao, 'Gomose confirmada.');
      expect(lida.temLocalizacao, isTrue);
    });

    test('I04 atualizacao de id inexistente devolve nulo', () {
      expect(repositorio.atualizar(_inspecao()), isNull);
    });

    test('I05 listagem vem da inspecao mais recente para a mais antiga', () {
      repositorio.cadastrar(_inspecao(dataHora: DateTime(2026, 12, 8)));
      repositorio.cadastrar(_inspecao(dataHora: DateTime(2026, 12, 10)));
      repositorio.cadastrar(_inspecao(dataHora: DateTime(2026, 12, 9)));

      expect(
        repositorio.listar().map((i) => i.dataHora.day),
        [10, 9, 8],
      );
    });
  });

  group('listagem com filtro', () {
    setUp(() {
      repositorio.cadastrar(_inspecao(
          talhaoId: 't1',
          severidade: Severidade.normal,
          dataHora: DateTime(2026, 12, 1)));
      repositorio.cadastrar(_inspecao(
          talhaoId: 't1',
          severidade: Severidade.critica,
          dataHora: DateTime(2026, 12, 5)));
      repositorio.cadastrar(_inspecao(
          talhaoId: 't2',
          severidade: Severidade.critica,
          dataHora: DateTime(2026, 12, 9)));
      repositorio.cadastrar(_inspecao(
          talhaoId: 't3',
          severidade: Severidade.atencao,
          dataHora: DateTime(2026, 12, 15)));
    });

    test('I06 filtro por talhao devolve so as inspecoes daquele talhao', () {
      final encontradas = repositorio.listar(talhaoId: 't1');

      expect(encontradas, hasLength(2));
      expect(encontradas.every((i) => i.talhaoId == 't1'), isTrue);
    });

    test('I07 filtro por severidade devolve so a severidade pedida', () {
      final encontradas = repositorio.listar(severidade: Severidade.critica);

      expect(encontradas.map((i) => i.talhaoId), ['t2', 't1']);
    });

    test('I08 filtro por periodo inclui as pontas do intervalo', () {
      final encontradas = repositorio.listar(
        de: DateTime(2026, 12, 5),
        ate: DateTime(2026, 12, 9),
      );

      expect(encontradas.map((i) => i.dataHora.day), [9, 5]);
    });

    test('I09 filtros combinados se somam, nao se substituem', () {
      final encontradas = repositorio.listar(
        talhaoId: 't1',
        severidade: Severidade.critica,
        de: DateTime(2026, 12, 1),
        ate: DateTime(2026, 12, 31),
      );

      expect(encontradas, hasLength(1));
      expect(encontradas.single.dataHora.day, 5);
    });

    test('I10 filtro sem nenhuma correspondencia devolve lista vazia', () {
      expect(repositorio.listar(talhaoId: 't9'), isEmpty);
    });

    test('I11 listagem sem filtro nenhum devolve tudo', () {
      expect(repositorio.listar(), hasLength(4));
    });
  });

  group('rotas de inspecao', () {
    late Handler rotas;
    late ServicoSimulacao simulacao;
    late Directory pasta;

    setUp(() {
      final memoria = RepositorioMemoria();
      simulacao = ServicoSimulacao(memoria);
      pasta = Directory.systemTemp.createTempSync('biosolar_fotos');
      rotas = criarRotas(simulacao, memoria, repositorio,
          pastaFotos: '${pasta.path}/fotos');
    });

    tearDown(() => pasta.deleteSync(recursive: true));

    tearDown(() => simulacao.parar());

    Future<Response> postar(Map<String, dynamic> corpo) async =>
        rotas(Request(
          'POST',
          Uri.parse('http://localhost/inspecoes'),
          body: jsonEncode(corpo),
        ));

    test('I12 cadastro valido responde 201 com o id gerado', () async {
      final resposta = await postar({
        'talhaoId': 't1',
        'severidade': 'critica',
        'observacao': 'Gomose no tronco.',
      });

      expect(resposta.statusCode, 201);
      final corpo = jsonDecode(await resposta.readAsString())
          as Map<String, dynamic>;
      expect(corpo['id'], isNotEmpty);
      expect(corpo['severidade'], 'critica');
    });

    test('I13 cadastro sem observacao responde 400 em JSON', () async {
      final resposta = await postar({'talhaoId': 't1', 'severidade': 'normal'});

      expect(resposta.statusCode, 400);
      final corpo = jsonDecode(await resposta.readAsString())
          as Map<String, dynamic>;
      expect(corpo['erro'], 'requisicao_invalida');
    });

    test('I14 severidade fora dos tres valores responde 400', () async {
      final resposta = await postar({
        'talhaoId': 't1',
        'severidade': 'urgente',
        'observacao': 'Teste.',
      });

      expect(resposta.statusCode, 400);
    });

    test('I15 filtro invalido na listagem responde 400, nao lista tudo',
        () async {
      repositorio.cadastrar(_inspecao());

      final resposta = await (rotas(Request(
          'GET', Uri.parse('http://localhost/inspecoes?severidade=urgente'))));

      expect(resposta.statusCode, 400);
    });

    test('I16 listagem com filtro de talhao responde so aquele talhao',
        () async {
      repositorio.cadastrar(_inspecao(talhaoId: 't1'));
      repositorio.cadastrar(_inspecao(talhaoId: 't2'));

      final resposta = await (rotas(Request(
          'GET', Uri.parse('http://localhost/inspecoes?talhaoId=t2'))));

      expect(resposta.statusCode, 200);
      final corpo = jsonDecode(await resposta.readAsString()) as List;
      expect(corpo, hasLength(1));
      expect((corpo.single as Map<String, dynamic>)['talhaoId'], 't2');
    });

    test('I17 atualizacao de id inexistente responde 404', () async {
      final resposta = await (rotas(Request(
        'PUT',
        Uri.parse('http://localhost/inspecoes/nao-existe'),
        body: jsonEncode({
          'talhaoId': 't1',
          'severidade': 'normal',
          'observacao': 'Teste.',
        }),
      )));

      expect(resposta.statusCode, 404);
    });

    Future<Response> enviarFoto(String id, List<int> bytes,
            {String tipo = 'image/jpeg'}) async =>
        rotas(Request(
          'POST',
          Uri.parse('http://localhost/inspecoes/$id/foto'),
          headers: {'content-type': tipo},
          body: bytes,
        ));

    test('I19 foto enviada e gravada em disco e some no caminhoFoto', () async {
      final gravada = repositorio.cadastrar(_inspecao());

      final resposta = await enviarFoto(gravada.id, [1, 2, 3, 4, 5]);

      expect(resposta.statusCode, 200);
      final corpo = jsonDecode(await resposta.readAsString())
          as Map<String, dynamic>;
      final caminho = corpo['caminhoFoto'] as String;

      expect(caminho, endsWith('${gravada.id}.jpg'));
      expect(File(caminho).readAsBytesSync(), [1, 2, 3, 4, 5]);

      expect(repositorio.porId(gravada.id)!.caminhoFoto, caminho);
    });

    test('I20 depois do envio, a rota de leitura devolve a imagem', () async {
      final gravada = repositorio.cadastrar(_inspecao());
      await enviarFoto(gravada.id, [9, 8, 7], tipo: 'image/png');

      final resposta = await (rotas(Request('GET',
          Uri.parse('http://localhost/inspecoes/${gravada.id}/foto'))));

      expect(resposta.statusCode, 200);
      expect(resposta.headers['content-type'], 'image/png');
      expect(await resposta.read().expand((p) => p).toList(), [9, 8, 7]);
    });

    test('I21 arquivo que nao e imagem e recusado com 415', () async {
      final gravada = repositorio.cadastrar(_inspecao());

      final resposta = await enviarFoto(gravada.id, [1, 2, 3],
          tipo: 'application/pdf');

      expect(resposta.statusCode, 415);
      expect(repositorio.porId(gravada.id)!.caminhoFoto, isNull);
    });

    test('I22 foto vazia e recusada com 400', () async {
      final gravada = repositorio.cadastrar(_inspecao());

      expect((await enviarFoto(gravada.id, const [])).statusCode, 400);
    });

    test('I23 foto de inspecao inexistente responde 404', () async {
      expect((await enviarFoto('nao-existe', [1, 2, 3])).statusCode, 404);
    });

    test('I18 foto de inspecao sem foto responde 404', () async {
      final gravada = repositorio.cadastrar(_inspecao());

      final resposta = await (rotas(Request('GET',
          Uri.parse('http://localhost/inspecoes/${gravada.id}/foto'))));

      expect(resposta.statusCode, 404);
      final corpo = jsonDecode(await resposta.readAsString())
          as Map<String, dynamic>;
      expect(corpo['erro'], 'foto_indisponivel');
    });
  });

  group('semente de demonstracao', () {
    late RepositorioSqlite banco;

    setUp(() => banco = RepositorioSqlite.emMemoria());
    tearDown(() => banco.fechar());

    test('I24 banco vazio recebe as inspecoes de demonstracao', () {
      expect(semearSeVazio(banco), greaterThan(0));

      final gravadas = banco.listar();
      expect(gravadas, isNotEmpty);
      expect(gravadas.map((i) => i.observacao).join(' ').toLowerCase(),
          contains('greening'));
    });

    test('I25 banco com dado nao e semeado, para nao atropelar registro real',
        () {
      banco.cadastrar(Inspecao(
        id: '',
        talhaoId: 't1',
        dataHora: DateTime(2026, 12, 10),
        severidade: Severidade.normal,
        observacao: 'Registro de campo de verdade.',
      ));

      expect(semearSeVazio(banco), 0);
      expect(banco.listar(), hasLength(1));
    });

    test('I26 semear duas vezes nao duplica a demonstracao', () {
      final primeira = semearSeVazio(banco);

      expect(semearSeVazio(banco), 0);
      expect(banco.listar(), hasLength(primeira));
    });
  });
}
