library;

import 'package:compartilhado/modelos.dart';

abstract interface class RepositorioInspecoes {

  Inspecao cadastrar(Inspecao inspecao);

  Inspecao? atualizar(Inspecao inspecao);

  List<Inspecao> listar({
    String? talhaoId,
    Severidade? severidade,
    DateTime? de,
    DateTime? ate,
  });

  Inspecao? porId(String id);

  void fechar();
}
