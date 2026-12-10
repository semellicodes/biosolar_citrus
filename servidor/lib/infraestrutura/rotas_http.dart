library;

import 'dart:convert';
import 'dart:io';

import 'package:compartilhado/modelos.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../aplicacao/servico_simulacao.dart';
import '../dominio/fonte_previsao.dart';
import '../dominio/fonte_producao.dart';
import '../dominio/repositorio_fazenda.dart';
import '../dominio/repositorio_inspecoes.dart';
import 'cliente_open_meteo.dart';
import 'cliente_sidra.dart';
import 'canal_websocket.dart';

Response _json(Object corpo, {int status = 200}) => Response(
      status,
      body: jsonEncode(corpo),
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Middleware get _cors => (interno) => (requisicao) async {
      const cabecalhos = {
        'access-control-allow-origin': '*',
        'access-control-allow-methods': 'GET, POST, PUT, OPTIONS',
        'access-control-allow-headers': 'content-type',
      };
      if (requisicao.method == 'OPTIONS') {
        return Response.ok(null, headers: cabecalhos);
      }
      return (await interno(requisicao)).change(headers: cabecalhos);
    };

Severidade? _severidade(String? texto) {
  for (final valor in Severidade.values) {
    if (valor.name == texto) return valor;
  }
  return null;
}

const String pastaFotosPadrao = 'dados/fotos';

const int tamanhoMaximoDaFoto = 8 * 1024 * 1024;

const Map<String, String> _tiposDeImagem = {
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.png': 'image/png',
  '.webp': 'image/webp',
};

({Inspecao? inspecao, String? erro}) _inspecaoDoCorpo(
  Map<String, dynamic> corpo,
  String id,
) {
  final talhaoId = corpo['talhaoId'] as String?;
  final observacao = corpo['observacao'] as String?;
  if (talhaoId == null || talhaoId.isEmpty || observacao == null) {
    return (
      inspecao: null,
      erro: 'Informe talhaoId (texto), severidade '
          '(normal, atencao ou critica) e observacao (texto).',
    );
  }

  final severidade = _severidade(corpo['severidade'] as String?);
  if (severidade == null) {
    return (
      inspecao: null,
      erro: 'severidade deve ser normal, atencao ou critica.',
    );
  }

  final dataHoraTexto = corpo['dataHora'] as String?;
  final dataHora =
      dataHoraTexto == null ? DateTime.now() : DateTime.tryParse(dataHoraTexto);
  if (dataHora == null) {
    return (inspecao: null, erro: 'dataHora deve estar no formato ISO 8601.');
  }

  return (
    inspecao: Inspecao(
      id: id,
      talhaoId: talhaoId,
      dataHora: dataHora,
      severidade: severidade,
      observacao: observacao,
      latitude: (corpo['latitude'] as num?)?.toDouble(),
      longitude: (corpo['longitude'] as num?)?.toDouble(),
      caminhoFoto: corpo['caminhoFoto'] as String?,
    ),
    erro: null,
  );
}

Handler criarRotas(
  ServicoSimulacao simulacao,
  RepositorioFazenda repositorio,
  RepositorioInspecoes inspecoes, {
  String pastaFotos = pastaFotosPadrao,
  FontePrevisao? previsao,
  FonteProducao? producao,
}) {
  final rotas = Router();

  rotas.get('/telemetria', (Request _) => _json(simulacao.telemetria.toJson()));

  rotas.post('/bombas/acionar', (Request requisicao) async {
    final corpo =
        jsonDecode(await requisicao.readAsString()) as Map<String, dynamic>;
    final bombaId = corpo['bombaId'] as String?;
    final ligar = corpo['ligar'] as bool?;
    if (bombaId == null || ligar == null) {
      return _json({
        'erro': 'requisicao_invalida',
        'mensagem': 'Informe bombaId (texto) e ligar (booleano).',
      }, status: 400);
    }

    final motivoRecusa = simulacao.acionarBomba(bombaId, ligar: ligar);
    if (motivoRecusa != null) {
      return _json({
        'erro': 'bloqueio_de_emergencia',
        'mensagem': motivoRecusa,
      }, status: 409);
    }
    return _json(simulacao.telemetria.toJson());
  });

  rotas.get('/eventos', (Request requisicao) {
    final parametros = requisicao.url.queryParameters;
    final eventos = repositorio.eventos(
      limite: int.tryParse(parametros['limite'] ?? '') ?? 50,
      deslocamento: int.tryParse(parametros['deslocamento'] ?? '') ?? 0,
    );
    return _json(eventos.map((e) => e.toJson()).toList());
  });

  rotas.post('/simulacao/velocidade', (Request requisicao) async {
    final corpo =
        jsonDecode(await requisicao.readAsString()) as Map<String, dynamic>;
    simulacao.definirVelocidade(acelerada: corpo['acelerada'] as bool? ?? false);
    return _json({
      'acelerada': simulacao.acelerada,
      'intervaloMs': simulacao.intervalo.inMilliseconds,
    });
  });

  rotas.post('/simulacao/pausar', (Request _) {
    simulacao.pausar();
    return _json({'ativa': simulacao.ativa});
  });

  rotas.post('/simulacao/chuva', (Request requisicao) async {
    final corpo =
        jsonDecode(await requisicao.readAsString()) as Map<String, dynamic>;
    final chovendo = corpo['chovendo'] as bool?;
    if (chovendo == null) {
      return _json({
        'erro': 'requisicao_invalida',
        'mensagem': 'Informe chovendo (booleano).',
      }, status: 400);
    }
    simulacao.definirChuva(chovendo: chovendo);
    return _json(simulacao.telemetria.toJson());
  });

  rotas.post('/inspecoes', (Request requisicao) async {
    final corpo =
        jsonDecode(await requisicao.readAsString()) as Map<String, dynamic>;
    final lida = _inspecaoDoCorpo(corpo, '');
    if (lida.inspecao == null) {
      return _json({
        'erro': 'requisicao_invalida',
        'mensagem': lida.erro,
      }, status: 400);
    }
    return _json(inspecoes.cadastrar(lida.inspecao!).toJson(), status: 201);
  });

  rotas.put('/inspecoes/<id>', (Request requisicao, String id) async {
    final corpo =
        jsonDecode(await requisicao.readAsString()) as Map<String, dynamic>;
    final lida = _inspecaoDoCorpo(corpo, id);
    if (lida.inspecao == null) {
      return _json({
        'erro': 'requisicao_invalida',
        'mensagem': lida.erro,
      }, status: 400);
    }

    final atualizada = inspecoes.atualizar(lida.inspecao!);
    if (atualizada == null) {
      return _json({
        'erro': 'inspecao_nao_encontrada',
        'mensagem': 'Nenhuma inspecao com id $id.',
      }, status: 404);
    }
    return _json(atualizada.toJson());
  });

  rotas.get('/inspecoes', (Request requisicao) {
    final parametros = requisicao.url.queryParameters;

    final severidadeTexto = parametros['severidade'];
    final severidade = _severidade(severidadeTexto);
    if (severidadeTexto != null && severidade == null) {
      return _json({
        'erro': 'requisicao_invalida',
        'mensagem': 'severidade deve ser normal, atencao ou critica.',
      }, status: 400);
    }

    final de = parametros['de'] == null
        ? null
        : DateTime.tryParse(parametros['de']!);
    final ate = parametros['ate'] == null
        ? null
        : DateTime.tryParse(parametros['ate']!);
    if ((parametros['de'] != null && de == null) ||
        (parametros['ate'] != null && ate == null)) {
      return _json({
        'erro': 'requisicao_invalida',
        'mensagem': 'de e ate devem estar no formato ISO 8601.',
      }, status: 400);
    }

    final encontradas = inspecoes.listar(
      talhaoId: parametros['talhaoId'],
      severidade: severidade,
      de: de,
      ate: ate,
    );
    return _json(encontradas.map((i) => i.toJson()).toList());
  });

  rotas.post('/inspecoes/<id>/foto', (Request requisicao, String id) async {
    final inspecao = inspecoes.porId(id);
    if (inspecao == null) {
      return _json({
        'erro': 'inspecao_nao_encontrada',
        'mensagem': 'Nenhuma inspecao com id $id.',
      }, status: 404);
    }

    final tipo = (requisicao.headers['content-type'] ?? '').split(';').first.trim();
    final extensao = _tiposDeImagem.entries
        .where((e) => e.value == tipo)
        .map((e) => e.key)
        .firstOrNull;
    if (extensao == null) {
      return _json({
        'erro': 'tipo_nao_suportado',
        'mensagem': 'Envie a foto como image/jpeg, image/png ou image/webp.',
      }, status: 415);
    }

    final bytes = await requisicao
        .read()
        .fold<List<int>>([], (juntos, pedaco) => juntos..addAll(pedaco));

    if (bytes.isEmpty) {
      return _json({
        'erro': 'requisicao_invalida',
        'mensagem': 'A foto chegou vazia.',
      }, status: 400);
    }
    if (bytes.length > tamanhoMaximoDaFoto) {
      return _json({
        'erro': 'foto_grande_demais',
        'mensagem': 'A foto passa de '
            '${tamanhoMaximoDaFoto ~/ (1024 * 1024)} MB.',
      }, status: 413);
    }

    final arquivo = File('$pastaFotos/$id$extensao');
    arquivo.parent.createSync(recursive: true);
    arquivo.writeAsBytesSync(bytes);

    final atualizada =
        inspecoes.atualizar(inspecao.copiarCom(caminhoFoto: arquivo.path));
    return _json(atualizada!.toJson());
  });

  rotas.get('/inspecoes/<id>/foto', (Request _, String id) {
    final inspecao = inspecoes.porId(id);
    if (inspecao == null) {
      return _json({
        'erro': 'inspecao_nao_encontrada',
        'mensagem': 'Nenhuma inspecao com id $id.',
      }, status: 404);
    }

    final caminho = inspecao.caminhoFoto;
    final arquivo = caminho == null ? null : File(caminho);
    if (arquivo == null || !arquivo.existsSync()) {
      return _json({
        'erro': 'foto_indisponivel',
        'mensagem': 'A inspecao $id nao tem foto registrada.',
      }, status: 404);
    }

    final extensao = caminho!.toLowerCase();
    final tipo = _tiposDeImagem.entries
            .firstWhere((e) => extensao.endsWith(e.key),
                orElse: () => const MapEntry('', 'application/octet-stream'))
            .value;
    return Response.ok(arquivo.readAsBytesSync(),
        headers: {'content-type': tipo});
  });

  rotas.get('/previsao', (Request _) async {
    if (previsao == null) {
      return _json({
        'erro': 'previsao_indisponivel',
        'mensagem': 'Servidor sem fonte de previsão configurada.',
      }, status: 503);
    }

    try {
      return _json((await previsao.previsao()).toJson());
    } on FalhaPrevisao catch (falha) {

      return _json({
        'erro': 'previsao_indisponivel',
        'mensagem': falha.mensagem,
      }, status: 503);
    }
  });

  rotas.get('/producao', (Request _) async {
    if (producao == null) {
      return _json({
        'erro': 'producao_indisponivel',
        'mensagem': 'Servidor sem fonte de produção configurada.',
      }, status: 503);
    }

    try {
      return _json((await producao.producao()).toJson());
    } on FalhaProducao catch (falha) {

      return _json({
        'erro': 'producao_indisponivel',
        'mensagem': falha.mensagem,
      }, status: 503);
    }
  });

  rotas.get('/stream', canalWebSocket(simulacao));

  rotas.post('/simulacao/reset', (Request _) {
    simulacao.reiniciar();
    return _json(simulacao.telemetria.toJson());
  });

  return const Pipeline()
      .addMiddleware(_cors)
      .addMiddleware(logRequests())
      .addHandler(rotas.call);
}
