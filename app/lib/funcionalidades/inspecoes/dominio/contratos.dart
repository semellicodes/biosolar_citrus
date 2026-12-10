library;

import 'dart:typed_data';

import 'package:compartilhado/modelos.dart';

class FiltroInspecoes {
  const FiltroInspecoes({this.talhaoId, this.severidade, this.de, this.ate});

  final String? talhaoId;
  final Severidade? severidade;

  final DateTime? de;
  final DateTime? ate;

  bool get vazio =>
      talhaoId == null && severidade == null && de == null && ate == null;

  int get quantidade => [talhaoId, severidade, de ?? ate]
      .where((criterio) => criterio != null)
      .length;

  FiltroInspecoes copiarCom({
    String? talhaoId,
    Severidade? severidade,
    DateTime? de,
    DateTime? ate,
    bool limparTalhao = false,
    bool limparSeveridade = false,
    bool limparPeriodo = false,
  }) =>
      FiltroInspecoes(
        talhaoId: limparTalhao ? null : (talhaoId ?? this.talhaoId),
        severidade: limparSeveridade ? null : (severidade ?? this.severidade),
        de: limparPeriodo ? null : (de ?? this.de),
        ate: limparPeriodo ? null : (ate ?? this.ate),
      );
}

enum OrigemFoto { camera, galeria }

class FotoLocal {
  const FotoLocal({required this.bytes, required this.tipo});

  final Uint8List bytes;

  final String tipo;
}

class Coordenada {
  const Coordenada(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  @override
  String toString() =>
      '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';
}

abstract interface class LeitorInspecoes {

  Future<List<Inspecao>> obterInspecoes([FiltroInspecoes filtro]);
}

abstract interface class EscritorInspecoes {

  Future<Inspecao> cadastrarInspecao(Inspecao inspecao);

  Future<Inspecao> atualizarInspecao(Inspecao inspecao);

  Future<Inspecao> enviarFoto(String id, FotoLocal foto);
}
