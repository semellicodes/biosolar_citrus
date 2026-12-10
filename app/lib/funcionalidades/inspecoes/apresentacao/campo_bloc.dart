library;

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../nucleo/falhas.dart';
import '../dados/camera_do_aparelho.dart';
import '../dados/gps_do_aparelho.dart';
import '../dominio/contratos.dart';

sealed class EventoCampo {
  const EventoCampo();
}

class CoordenadaPedida extends EventoCampo {
  const CoordenadaPedida();
}

class FotoPedida extends EventoCampo {
  const FotoPedida(this.origem);

  final OrigemFoto origem;
}

class FotoDescartada extends EventoCampo {
  const FotoDescartada();
}

class EstadoCampo {
  const EstadoCampo({
    this.foto,
    this.coordenada,
    this.capturandoCoordenada = false,
    this.avisoFoto,
    this.avisoCoordenada,
  });

  final FotoLocal? foto;
  final Coordenada? coordenada;

  final bool capturandoCoordenada;

  final String? avisoFoto;
  final String? avisoCoordenada;

  EstadoCampo copiarCom({
    FotoLocal? foto,
    Coordenada? coordenada,
    bool? capturandoCoordenada,
    String? avisoFoto,
    String? avisoCoordenada,
    bool limparFoto = false,
    bool limparAvisoFoto = false,
    bool limparAvisoCoordenada = false,
  }) =>
      EstadoCampo(
        foto: limparFoto ? null : (foto ?? this.foto),
        coordenada: coordenada ?? this.coordenada,
        capturandoCoordenada:
            capturandoCoordenada ?? this.capturandoCoordenada,
        avisoFoto: limparAvisoFoto ? null : (avisoFoto ?? this.avisoFoto),
        avisoCoordenada: limparAvisoCoordenada
            ? null
            : (avisoCoordenada ?? this.avisoCoordenada),
      );
}

class CampoBloc extends Bloc<EventoCampo, EstadoCampo> {
  CampoBloc(this._camera, this._gps) : super(const EstadoCampo()) {
    on<CoordenadaPedida>((_, emit) async {
      emit(state.copiarCom(
          capturandoCoordenada: true, limparAvisoCoordenada: true));

      try {
        emit(state.copiarCom(
            coordenada: await _gps.atual(), capturandoCoordenada: false));
      } on Falha catch (falha) {

        emit(state.copiarCom(
            capturandoCoordenada: false, avisoCoordenada: falha.mensagem));
      }
    });

    on<FotoPedida>((evento, emit) async {
      try {
        final foto = await _camera.escolher(evento.origem);

        if (foto == null) return;
        emit(state.copiarCom(foto: foto, limparAvisoFoto: true));
      } on Falha catch (falha) {

        emit(state.copiarCom(avisoFoto: falha.mensagem));
      }
    });

    on<FotoDescartada>(
        (_, emit) => emit(state.copiarCom(limparFoto: true, limparAvisoFoto: true)));
  }

  final CameraDoAparelho _camera;
  final GpsDoAparelho _gps;
}
