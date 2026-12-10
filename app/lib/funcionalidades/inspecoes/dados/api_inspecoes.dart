library;

import 'dart:convert';

import 'package:compartilhado/modelos.dart';
import 'package:http/http.dart' as http;

import '../../../nucleo/falhas.dart';
import '../../monitoramento/dados/api_fazenda.dart'
    show enderecoServidor, esperaDoPrimeiroContato;
import '../dominio/contratos.dart';

class ApiInspecoes implements LeitorInspecoes, EscritorInspecoes {
  ApiInspecoes({http.Client? cliente, this.endereco = enderecoServidor})
      : _cliente = cliente ?? http.Client();

  final http.Client _cliente;
  final String endereco;

  /// Mesma espera do painel: a instancia hospedada pode estar acordando
  /// quando a tela de inspecoes e a primeira a ser aberta.
  static const Duration _espera = esperaDoPrimeiroContato;

  @override
  Future<List<Inspecao>> obterInspecoes([
    FiltroInspecoes filtro = const FiltroInspecoes(),
  ]) async {

    final parametros = <String, String>{
      if (filtro.talhaoId != null) 'talhaoId': filtro.talhaoId!,
      if (filtro.severidade != null) 'severidade': filtro.severidade!.name,
      if (filtro.de != null) 'de': filtro.de!.toIso8601String(),
      if (filtro.ate != null) 'ate': filtro.ate!.toIso8601String(),
    };

    final alvo = Uri.parse('$endereco/inspecoes')
        .replace(queryParameters: parametros.isEmpty ? null : parametros);

    final resposta = await _executar(() => _cliente.get(alvo));
    if (resposta.statusCode != 200) {
      throw FalhaComunicacao('Servidor respondeu ${resposta.statusCode}.');
    }
    return (jsonDecode(resposta.body) as List)
        .map((i) => Inspecao.fromJson(i as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<Inspecao> cadastrarInspecao(Inspecao inspecao) async {
    final resposta = await _executar(() => _cliente.post(
          Uri.parse('$endereco/inspecoes'),
          headers: const {'content-type': 'application/json'},
          body: jsonEncode(inspecao.toJson()),
        ));

    if (resposta.statusCode != 201) {
      throw FalhaComunicacao(_motivo(resposta));
    }
    return Inspecao.fromJson(jsonDecode(resposta.body) as Map<String, dynamic>);
  }

  @override
  Future<Inspecao> atualizarInspecao(Inspecao inspecao) async {
    final resposta = await _executar(() => _cliente.put(
          Uri.parse('$endereco/inspecoes/${inspecao.id}'),
          headers: const {'content-type': 'application/json'},
          body: jsonEncode(inspecao.toJson()),
        ));

    if (resposta.statusCode == 404) {
      throw const FalhaComunicacao(
          'Esta inspeção não existe mais no servidor.');
    }
    if (resposta.statusCode != 200) {
      throw FalhaComunicacao(_motivo(resposta));
    }
    return Inspecao.fromJson(jsonDecode(resposta.body) as Map<String, dynamic>);
  }

  @override
  Future<Inspecao> enviarFoto(String id, FotoLocal foto) async {
    final resposta = await _executar(() => _cliente.post(
          Uri.parse('$endereco/inspecoes/$id/foto'),
          headers: {'content-type': foto.tipo},
          body: foto.bytes,
        ));

    if (resposta.statusCode != 200) {
      throw FalhaComunicacao(_motivo(resposta));
    }
    return Inspecao.fromJson(jsonDecode(resposta.body) as Map<String, dynamic>);
  }

  String _motivo(http.Response resposta) {
    try {
      final corpo = jsonDecode(resposta.body) as Map<String, dynamic>;
      return corpo['mensagem'] as String? ??
          'Servidor respondeu ${resposta.statusCode}.';
    } catch (_) {
      return 'Servidor respondeu ${resposta.statusCode}.';
    }
  }

  Future<http.Response> _executar(Future<http.Response> Function() chamada) async {
    try {
      return await chamada().timeout(_espera);
    } catch (_) {
      throw const FalhaComunicacao('Servidor inacessível.');
    }
  }
}
