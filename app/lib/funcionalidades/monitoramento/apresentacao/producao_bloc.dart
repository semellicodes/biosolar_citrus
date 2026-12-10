library;

import 'package:compartilhado/modelos.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../nucleo/falhas.dart';
import '../dominio/contratos.dart';

sealed class EventoProducao {
  const EventoProducao();
}

/// O dado do IBGE e anual, entao uma leitura por abertura do painel basta.
class ProducaoPedida extends EventoProducao {
  const ProducaoPedida();
}

sealed class EstadoProducao {
  const EstadoProducao();
}

class ProducaoCarregando extends EstadoProducao {
  const ProducaoCarregando();
}

class ProducaoPronta extends EstadoProducao {
  const ProducaoPronta(this.producao);

  final ProducaoMunicipal producao;
}

class ProducaoIndisponivel extends EstadoProducao {
  const ProducaoIndisponivel();
}

class ProducaoBloc extends Bloc<EventoProducao, EstadoProducao> {
  ProducaoBloc(this._leitor) : super(const ProducaoCarregando()) {
    on<ProducaoPedida>((_, emit) async {
      try {
        final producao = await _leitor.obterProducao();

        emit(producao.temAlgumDado
            ? ProducaoPronta(producao)
            : const ProducaoIndisponivel());
      } on Falha {

        emit(const ProducaoIndisponivel());
      }
    });
  }

  final LeitorProducao _leitor;
}
