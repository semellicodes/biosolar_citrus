library;

import 'package:geolocator/geolocator.dart';

import '../../../nucleo/falhas.dart';
import '../dominio/contratos.dart';

class GpsDoAparelho {
  const GpsDoAparelho();

  static const LocationSettings _precisao = LocationSettings(
    accuracy: LocationAccuracy.medium,
    timeLimit: Duration(seconds: 15),
  );

  Future<Coordenada> atual() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const FalhaRecurso('A localização do aparelho está desligada. '
            'Ligue para marcar o ponto da inspeção.');
      }

      var permissao = await Geolocator.checkPermission();
      if (permissao == LocationPermission.denied) {
        permissao = await Geolocator.requestPermission();
      }
      if (permissao == LocationPermission.denied ||
          permissao == LocationPermission.deniedForever) {
        throw const FalhaRecurso('Sem permissão de localização. '
            'A inspeção pode ser salva sem a coordenada.');
      }

      final posicao =
          await Geolocator.getCurrentPosition(locationSettings: _precisao);
      return Coordenada(posicao.latitude, posicao.longitude);
    } on FalhaRecurso {
      rethrow;
    } catch (_) {
      throw const FalhaRecurso('Não foi possível pegar a coordenada agora. '
          'Tente de novo a céu aberto.');
    }
  }
}
