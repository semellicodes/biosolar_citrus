library;

import 'package:compartilhado/modelos.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../nucleo/falhas.dart';
import '../dominio/contratos.dart';

sealed class EventoFormulario {
  const EventoFormulario();
}

class SalvamentoSolicitado extends EventoFormulario {
  const SalvamentoSolicitado(this.inspecao);

  final Inspecao inspecao;
}

sealed class EstadoFormulario {
  const EstadoFormulario();
}

class FormularioOcioso extends EstadoFormulario {
  const FormularioOcioso();
}

class FormularioEnviando extends EstadoFormulario {
  const FormularioEnviando();
}

class FormularioInvalido extends EstadoFormulario {
  const FormularioInvalido(this.mensagem);

  final String mensagem;
}

class FormularioSalvo extends EstadoFormulario {
  const FormularioSalvo(this.inspecao, {required this.cadastrada});

  final Inspecao inspecao;

  final bool cadastrada;
}

class FormularioFalhou extends EstadoFormulario {
  const FormularioFalhou(this.mensagem);

  final String mensagem;
}

const int observacaoMinima = 5;

class FormularioBloc extends Bloc<EventoFormulario, EstadoFormulario> {
  FormularioBloc(this._escritor) : super(const FormularioOcioso()) {
    on<SalvamentoSolicitado>((evento, emit) async {
      final inspecao = evento.inspecao;

      final recusa = _validar(inspecao);
      if (recusa != null) {
        emit(FormularioInvalido(recusa));
        return;
      }

      emit(const FormularioEnviando());

      final cadastrada = inspecao.id.isEmpty;
      try {
        final gravada = cadastrada
            ? await _escritor.cadastrarInspecao(inspecao)
            : await _escritor.atualizarInspecao(inspecao);
        emit(FormularioSalvo(gravada, cadastrada: cadastrada));
      } on Falha catch (falha) {
        emit(FormularioFalhou(falha.mensagem));
      }
    });
  }

  final EscritorInspecoes _escritor;

  String? _validar(Inspecao inspecao) {
    if (inspecao.talhaoId.isEmpty) {
      return 'Escolha o talhão inspecionado.';
    }
    if (inspecao.observacao.trim().length < observacaoMinima) {
      return 'Descreva a observação com pelo menos '
          '$observacaoMinima caracteres.';
    }
    if (inspecao.dataHora.isAfter(DateTime.now())) {
      return 'A data da inspeção não pode estar no futuro.';
    }
    return null;
  }
}
