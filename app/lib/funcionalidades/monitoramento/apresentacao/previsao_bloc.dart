library;

import 'dart:async';

import 'package:compartilhado/modelos.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../nucleo/falhas.dart';
import '../dominio/contratos.dart';

sealed class EventoPrevisao {
  const EventoPrevisao();
}

class PrevisaoAberta extends EventoPrevisao {
  const PrevisaoAberta();
}

class PrevisaoRecarregada extends EventoPrevisao {
  const PrevisaoRecarregada();
}

sealed class EstadoPrevisao {
  const EstadoPrevisao();

  Previsao? get ultima => null;
}

class PrevisaoCarregando extends EstadoPrevisao {
  const PrevisaoCarregando();
}

class PrevisaoPronta extends EstadoPrevisao {
  const PrevisaoPronta(this.previsao);

  final Previsao previsao;

  @override
  Previsao get ultima => previsao;
}

class PrevisaoIndisponivel extends EstadoPrevisao {
  const PrevisaoIndisponivel(this.ultima);

  @override
  final Previsao? ultima;
}

class PrevisaoBloc extends Bloc<EventoPrevisao, EstadoPrevisao> {
  PrevisaoBloc(this._leitor) : super(const PrevisaoCarregando()) {
    on<PrevisaoAberta>((_, _) {
      add(const PrevisaoRecarregada());

      _relogio?.cancel();
      _relogio = Timer.periodic(
          intervalo, (_) => add(const PrevisaoRecarregada()));
    });

    on<PrevisaoRecarregada>((_, emit) async {
      try {
        emit(PrevisaoPronta(await _leitor.obterPrevisao()));
      } on Falha {

        emit(PrevisaoIndisponivel(state.ultima));
      }
    });
  }

  static const Duration intervalo = Duration(minutes: 5);

  final LeitorPrevisao _leitor;
  Timer? _relogio;

  @override
  Future<void> close() {
    _relogio?.cancel();
    return super.close();
  }
}
