library;

import 'dart:convert';

import 'package:compartilhado/modelos.dart';
import 'package:http/http.dart' as http;

import '../../../nucleo/falhas.dart';
import '../../eventos/dominio/contratos.dart';
import '../dominio/contratos.dart';

const String enderecoServidor =
    String.fromEnvironment('SERVIDOR', defaultValue: 'http://localhost:8080');

/// Hospedagem gratuita hiberna sem trafego e leva perto de um minuto para
/// acordar. O primeiro contato espera por isso em vez de declarar o servidor
/// fora do ar cedo demais.
const Duration esperaDoPrimeiroContato = Duration(seconds: 75);

/// Com o servidor acordado, demora e problema de verdade.
const Duration esperaNormal = Duration(seconds: 10);

class ApiFazenda
    implements
        LeitorTelemetria,
        LeitorEventos,
        LeitorPrevisao,
        LeitorProducao,
        EmissorComando {
  ApiFazenda({http.Client? cliente, this.endereco = enderecoServidor})
      : _cliente = cliente ?? http.Client();

  final http.Client _cliente;
  final String endereco;

  /// Longa ate o servidor dar o primeiro sinal de vida, curta depois disso.
  Duration _espera = esperaDoPrimeiroContato;

  @override
  Future<Telemetria> obterTelemetria() async {
    final resposta = await _pegar('/telemetria');
    return Telemetria.fromJson(jsonDecode(resposta) as Map<String, dynamic>);
  }

  @override
  Future<Previsao> obterPrevisao() async {
    final resposta = await _pegar('/previsao');
    return Previsao.fromJson(jsonDecode(resposta) as Map<String, dynamic>);
  }

  @override
  Future<ProducaoMunicipal> obterProducao() async {
    final resposta = await _pegar('/producao');
    return ProducaoMunicipal.fromJson(
        jsonDecode(resposta) as Map<String, dynamic>);
  }

  @override
  Future<List<Evento>> obterEventos({int limite = 50, int deslocamento = 0}) async {
    final resposta =
        await _pegar('/eventos?limite=$limite&deslocamento=$deslocamento');
    return (jsonDecode(resposta) as List)
        .map((e) => Evento.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<Telemetria> acionarBomba(String bombaId, {required bool ligar}) async {
    final resposta = await _postar(
        '/bombas/acionar', {'bombaId': bombaId, 'ligar': ligar});

    if (resposta.statusCode == 409) {
      final corpo = jsonDecode(resposta.body) as Map<String, dynamic>;
      throw FalhaBloqueio(corpo['mensagem'] as String);
    }
    if (resposta.statusCode != 200) {
      throw FalhaComunicacao('Servidor respondeu ${resposta.statusCode}.');
    }
    return Telemetria.fromJson(
        jsonDecode(resposta.body) as Map<String, dynamic>);
  }

  @override
  Future<void> definirVelocidade({required bool acelerada}) =>
      _postar('/simulacao/velocidade', {'acelerada': acelerada});

  @override
  Future<void> pausarSimulacao() async {
    final resposta = await _postar('/simulacao/pausar', const {});
    if (resposta.statusCode != 200) {
      throw FalhaComunicacao('Servidor respondeu ${resposta.statusCode}.');
    }
  }

  @override
  Future<Telemetria> definirChuva({required bool chovendo}) async {
    final resposta = await _postar('/simulacao/chuva', {'chovendo': chovendo});
    if (resposta.statusCode != 200) {
      throw FalhaComunicacao('Servidor respondeu ${resposta.statusCode}.');
    }
    return Telemetria.fromJson(
        jsonDecode(resposta.body) as Map<String, dynamic>);
  }

  @override
  Future<Telemetria> reiniciarSimulacao() async {
    final resposta = await _postar('/simulacao/reset', const {});
    return Telemetria.fromJson(
        jsonDecode(resposta.body) as Map<String, dynamic>);
  }

  Future<String> _pegar(String caminho) async {
    try {
      final resposta = await _cliente
          .get(Uri.parse('$endereco$caminho'))
          .timeout(_espera);

      _espera = esperaNormal;

      if (resposta.statusCode != 200) {
        throw FalhaComunicacao('Servidor respondeu ${resposta.statusCode}.');
      }
      return resposta.body;
    } on FalhaComunicacao {
      rethrow;
    } catch (_) {
      throw const FalhaComunicacao('Servidor inacessível.');
    }
  }

  Future<http.Response> _postar(String caminho, Map<String, Object?> corpo) async {
    try {
      final resposta = await _cliente
          .post(Uri.parse('$endereco$caminho'),
              headers: const {'content-type': 'application/json'},
              body: jsonEncode(corpo))
          .timeout(_espera);

      _espera = esperaNormal;
      return resposta;
    } catch (_) {
      throw const FalhaComunicacao('Servidor inacessível.');
    }
  }
}
