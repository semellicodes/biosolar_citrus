library;

import 'dart:convert';

import 'package:compartilhado/modelos.dart';
import 'package:http/http.dart' as http;

import '../dominio/fonte_previsao.dart';

class FalhaPrevisao implements Exception {
  const FalhaPrevisao(this.mensagem);

  final String mensagem;

  @override
  String toString() => mensagem;
}

class ClienteOpenMeteo implements FontePrevisao {
  ClienteOpenMeteo({
    http.Client? cliente,
    this.latitude = latitudePadrao,
    this.longitude = longitudePadrao,
    this.local = localPadrao,
    this.validade = validadePadrao,
    DateTime Function()? relogio,
  })  : _cliente = cliente ?? http.Client(),
        _agora = relogio ?? DateTime.now;

  static const double latitudePadrao = -1.7464;
  static const double longitudePadrao = -47.0608;
  static const String localPadrao = 'Capitão Poço, PA';

  static const Duration validadePadrao = Duration(minutes: 10);

  static const Duration esperaMaxima = Duration(seconds: 6);

  static const int horasPedidas = 12;

  final http.Client _cliente;
  final DateTime Function() _agora;

  final double latitude;
  final double longitude;
  final String local;

  final Duration validade;

  Previsao? _guardada;

  Uri get endereco => Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': latitude.toString(),
        'longitude': longitude.toString(),
        'current': 'temperature_2m,precipitation',
        'hourly': 'temperature_2m,precipitation,precipitation_probability',
        'forecast_hours': '$horasPedidas',
        'timezone': 'America/Belem',
      });

  bool get temCacheValido {
    final guardada = _guardada;
    return guardada != null &&
        _agora().difference(guardada.atualizadaEm) < validade;
  }

  @override
  Future<Previsao> previsao() async {

    if (temCacheValido) return _guardada!;

    final http.Response resposta;
    try {
      resposta = await _cliente.get(endereco).timeout(esperaMaxima);
    } catch (_) {
      throw const FalhaPrevisao('Serviço de previsão inacessível.');
    }

    if (resposta.statusCode != 200) {
      throw FalhaPrevisao(
          'Serviço de previsão respondeu ${resposta.statusCode}.');
    }

    final nova = _daResposta(resposta.body);
    _guardada = nova;
    return nova;
  }

  Previsao _daResposta(String corpo) {
    try {
      final json = jsonDecode(corpo) as Map<String, dynamic>;

      final atual = json['current'] as Map<String, dynamic>;
      final porHora = json['hourly'] as Map<String, dynamic>;

      final instantes = (porHora['time'] as List).cast<String>();
      final temperaturas = (porHora['temperature_2m'] as List).cast<num?>();
      final chuvas = (porHora['precipitation'] as List).cast<num?>();
      final chances =
          (porHora['precipitation_probability'] as List).cast<num?>();

      final agora = _agora();
      final horas = <HoraPrevista>[];

      for (var i = 0; i < instantes.length; i++) {
        final hora = DateTime.parse(instantes[i]);

        if (hora.isBefore(agora.subtract(const Duration(hours: 1)))) continue;

        horas.add(HoraPrevista(
          hora: hora,
          precipitacao: (chuvas.elementAtOrNull(i) ?? 0).toDouble(),
          chanceChuva: (chances.elementAtOrNull(i) ?? 0).toInt(),
          temperatura: (temperaturas.elementAtOrNull(i) ?? 0).toDouble(),
        ));
      }

      return Previsao(
        temperatura: (atual['temperature_2m'] as num).toDouble(),
        precipitacaoAtual: (atual['precipitation'] as num?)?.toDouble() ?? 0,
        horas: horas,
        atualizadaEm: agora,
        local: local,
      );
    } on FalhaPrevisao {
      rethrow;
    } catch (_) {

      throw const FalhaPrevisao(
          'Resposta do serviço de previsão veio fora do formato esperado.');
    }
  }
}
