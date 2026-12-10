library;

import 'package:compartilhado/modelos.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../nucleo/falhas.dart';
import '../../monitoramento/dominio/contratos.dart';
import '../dominio/contratos.dart';

sealed class EventoInspecoes {
  const EventoInspecoes();
}

class InspecoesAbertas extends EventoInspecoes {
  const InspecoesAbertas();
}

class ListaRecarregada extends EventoInspecoes {
  const ListaRecarregada();
}

class FiltroInspecaoAplicado extends EventoInspecoes {
  const FiltroInspecaoAplicado(this.filtro);

  final FiltroInspecoes filtro;
}

class FiltroInspecaoLimpo extends EventoInspecoes {
  const FiltroInspecaoLimpo();
}

sealed class EstadoInspecoes {
  const EstadoInspecoes({
    this.filtro = const FiltroInspecoes(),
    this.talhoes = const [],
  });

  final FiltroInspecoes filtro;

  final List<Talhao> talhoes;
}

class InspecoesCarregando extends EstadoInspecoes {
  const InspecoesCarregando({super.filtro, super.talhoes});
}

class InspecoesCarregadas extends EstadoInspecoes {
  const InspecoesCarregadas(this.inspecoes, {super.filtro, super.talhoes});

  final List<Inspecao> inspecoes;

  bool get vazia => inspecoes.isEmpty;
}

class InspecoesFalharam extends EstadoInspecoes {
  const InspecoesFalharam(this.mensagem, {super.filtro, super.talhoes});

  final String mensagem;
}

class InspecoesBloc extends Bloc<EventoInspecoes, EstadoInspecoes> {
  InspecoesBloc(this._inspecoes, this._fazenda)
      : super(const InspecoesCarregando()) {
    on<InspecoesAbertas>((_, emit) async {
      await _carregarTalhoes(emit);
      await _listar(state.filtro, emit);
    });

    on<ListaRecarregada>((_, emit) => _listar(state.filtro, emit));

    on<FiltroInspecaoAplicado>((evento, emit) => _listar(evento.filtro, emit));

    on<FiltroInspecaoLimpo>(
        (_, emit) => _listar(const FiltroInspecoes(), emit));
  }

  final LeitorInspecoes _inspecoes;

  final LeitorTelemetria _fazenda;

  Future<void> _carregarTalhoes(Emitter<EstadoInspecoes> emit) async {
    if (state.talhoes.isNotEmpty) return;
    try {
      final telemetria = await _fazenda.obterTelemetria();
      emit(InspecoesCarregando(
          filtro: state.filtro, talhoes: telemetria.talhoes));
    } on Falha catch (_) {}
  }

  Future<void> _listar(
    FiltroInspecoes filtro,
    Emitter<EstadoInspecoes> emit,
  ) async {
    final talhoes = state.talhoes;
    emit(InspecoesCarregando(filtro: filtro, talhoes: talhoes));

    try {

      final encontradas = await _inspecoes.obterInspecoes(filtro);
      emit(InspecoesCarregadas(encontradas, filtro: filtro, talhoes: talhoes));
    } on Falha catch (falha) {
      emit(InspecoesFalharam(falha.mensagem, filtro: filtro, talhoes: talhoes));
    }
  }
}
