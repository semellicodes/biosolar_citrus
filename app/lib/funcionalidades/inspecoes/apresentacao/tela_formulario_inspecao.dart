library;

import 'package:compartilhado/modelos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../nucleo/tema.dart';
import 'formulario_bloc.dart';

class ArgumentosFormulario {
  const ArgumentosFormulario({required this.talhoes, this.inspecao});

  final List<Talhao> talhoes;

  final Inspecao? inspecao;

  bool get edicao => inspecao != null;
}

String _dataPorExtenso(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/'
    '${d.month.toString().padLeft(2, '0')}/${d.year}';

class TelaFormularioInspecao extends StatefulWidget {
  const TelaFormularioInspecao({required this.argumentos, super.key});

  static const String rota = '/inspecoes/formulario';

  final ArgumentosFormulario argumentos;

  @override
  State<TelaFormularioInspecao> createState() => _EstadoTelaFormulario();
}

class _EstadoTelaFormulario extends State<TelaFormularioInspecao> {
  late final TextEditingController _observacao;

  late String? _talhaoId;
  late Severidade _severidade;
  late DateTime _dataHora;

  @override
  void initState() {
    super.initState();
    final inspecao = widget.argumentos.inspecao;

    _observacao = TextEditingController(text: inspecao?.observacao ?? '');
    _talhaoId = inspecao?.talhaoId ??
        widget.argumentos.talhoes.map((t) => t.id).firstOrNull;
    _severidade = inspecao?.severidade ?? Severidade.normal;
    _dataHora = inspecao?.dataHora ?? DateTime.now();
  }

  @override
  void dispose() {
    _observacao.dispose();
    super.dispose();
  }

  Future<void> _escolherData() async {
    final hoje = DateTime.now();
    final escolhida = await showDatePicker(
      context: context,
      initialDate: _dataHora,
      firstDate: DateTime(hoje.year - 1),
      lastDate: hoje,
      helpText: 'Data da inspeção',
      builder: (context, filho) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context)
              .colorScheme
              .copyWith(primary: Cores.verde, onPrimary: Colors.white),
        ),
        child: filho!,
      ),
    );
    if (escolhida == null) return;

    setState(() => _dataHora = DateTime(escolhida.year, escolhida.month,
        escolhida.day, _dataHora.hour, _dataHora.minute));
  }

  void _salvar() {
    final anterior = widget.argumentos.inspecao;

    context.read<FormularioBloc>().add(SalvamentoSolicitado(Inspecao(
          id: anterior?.id ?? '',
          talhaoId: _talhaoId ?? '',
          dataHora: _dataHora,
          severidade: _severidade,
          observacao: _observacao.text.trim(),

          latitude: anterior?.latitude,
          longitude: anterior?.longitude,
          caminhoFoto: anterior?.caminhoFoto,
        )));
  }

  @override
  Widget build(BuildContext context) {
    final edicao = widget.argumentos.edicao;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          edicao ? 'Editar inspeção' : 'Nova inspeção',
          style: Fontes.titulo(Cores.texto, tamanho: 18),
        ),
        iconTheme: const IconThemeData(color: Cores.textoSecundario),
      ),
      body: BlocConsumer<FormularioBloc, EstadoFormulario>(
        listener: (context, estado) {
          final mensageiro = ScaffoldMessenger.of(context);

          switch (estado) {
            case FormularioSalvo(:final cadastrada):
              Navigator.of(context).pop(true);
              mensageiro.showSnackBar(_aviso(
                cadastrada
                    ? 'Inspeção registrada.'
                    : 'Inspeção atualizada.',
                Cores.verde,
              ));
            case FormularioInvalido(:final mensagem):
              mensageiro.showSnackBar(_aviso(mensagem, Cores.ambar));
            case FormularioFalhou(:final mensagem):
              mensageiro.showSnackBar(_aviso(mensagem, Cores.vermelho));
            case FormularioOcioso() || FormularioEnviando():
              break;
          }
        },
        builder: (context, estado) {
          final enviando = estado is FormularioEnviando;

          return ListView(
            padding: const EdgeInsets.all(Espaco.m),
            children: [
              Text('TALHÃO', style: Fontes.secao()),
              const SizedBox(height: Espaco.p),
              Wrap(
                spacing: Espaco.p,
                runSpacing: Espaco.p,
                children: [
                  for (final talhao in widget.argumentos.talhoes)
                    Pilula(
                      rotulo: talhao.nome,
                      selecionada: _talhaoId == talhao.id,
                      aoTocar: () => setState(() => _talhaoId = talhao.id),
                    ),
                ],
              ),

              const SizedBox(height: Espaco.g),
              Text('SEVERIDADE', style: Fontes.secao()),
              const SizedBox(height: Espaco.p),
              Wrap(
                spacing: Espaco.p,
                runSpacing: Espaco.p,
                children: [
                  for (final severidade in Severidade.values)
                    Pilula(
                      rotulo: rotulosSeveridade[severidade]!,
                      cor: Cores.daSeveridade(severidade),
                      selecionada: _severidade == severidade,
                      aoTocar: () => setState(() => _severidade = severidade),
                    ),
                ],
              ),

              const SizedBox(height: Espaco.g),
              Text('DATA', style: Fontes.secao()),
              const SizedBox(height: Espaco.p),
              Cartao(
                preenchimento: EdgeInsets.zero,
                child: ListTile(
                  leading: const Icon(Icons.event, color: Cores.textoSecundario),
                  title: Text(_dataPorExtenso(_dataHora),
                      style: Fontes.titulo(Cores.texto, tamanho: 16)),
                  trailing: Text('Alterar',
                      style: Fontes.corpo(Cores.verde, tamanho: 13)),
                  onTap: _escolherData,
                ),
              ),

              const SizedBox(height: Espaco.g),
              Text('OBSERVAÇÃO', style: Fontes.secao()),
              const SizedBox(height: Espaco.p),
              TextField(
                controller: _observacao,
                maxLines: 5,
                maxLength: 500,
                style: Fontes.corpo(Cores.texto),
                decoration: InputDecoration(
                  hintText: 'O que foi visto no talhão?',
                  hintStyle: Fontes.corpo(Cores.textoTerciario),
                  filled: true,
                  fillColor: Cores.superficie,
                  counterStyle:
                      Fontes.corpo(Cores.textoTerciario, tamanho: 11),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(Raio.card),
                    borderSide: const BorderSide(color: Cores.borda),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(Raio.card),
                    borderSide: const BorderSide(color: Cores.verde),
                  ),
                ),
              ),

              const SizedBox(height: Espaco.g),
              Text('REGISTRO DE CAMPO', style: Fontes.secao()),
              const SizedBox(height: Espaco.p),
              const _EspacoReservado(
                icone: Icons.photo_camera_outlined,
                titulo: 'Foto do talhão',
              ),
              const SizedBox(height: Espaco.p),
              const _EspacoReservado(
                icone: Icons.my_location,
                titulo: 'Coordenadas da visita',
              ),

              const SizedBox(height: Espaco.xg),
              SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: enviando ? null : _salvar,
                  style: FilledButton.styleFrom(
                    backgroundColor: Cores.verde,
                    disabledBackgroundColor: Cores.grafico,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(Raio.card),
                    ),
                  ),
                  child: enviando
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2),
                        )
                      : Text(
                          edicao ? 'Salvar alterações' : 'Registrar inspeção',
                          style: Fontes.titulo(Colors.white, tamanho: 16),
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

SnackBar _aviso(String mensagem, Color cor) => SnackBar(
      content: Text(mensagem, style: Fontes.corpo(Colors.white, tamanho: 14)),
      backgroundColor: cor,
      behavior: SnackBarBehavior.floating,
    );

class _EspacoReservado extends StatelessWidget {
  const _EspacoReservado({required this.icone, required this.titulo});

  final IconData icone;
  final String titulo;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: 0.6,
        child: _Moldura(
          child: Row(
            children: [
              Icon(icone, size: 20, color: Cores.textoTerciario),
              const SizedBox(width: Espaco.p + 2),
              Expanded(
                child: Text(titulo,
                    style: Fontes.titulo(Cores.textoSecundario, tamanho: 15)),
              ),
              Text('Em breve',
                  style: Fontes.corpo(Cores.textoTerciario, tamanho: 12)),
            ],
          ),
        ),
      );
}

class _Moldura extends StatelessWidget {
  const _Moldura({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(Espaco.m),
        decoration: BoxDecoration(
          color: Cores.superficieAlta.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(Raio.card),
          border: Border.all(color: Cores.borda),
        ),
        child: child,
      );
}
