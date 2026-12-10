library;

import 'package:compartilhado/modelos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../nucleo/tema.dart';
import '../../monitoramento/dados/api_fazenda.dart' show enderecoServidor;
import '../dominio/contratos.dart';
import 'campo_bloc.dart';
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

    if (inspecao == null || !inspecao.temLocalizacao) {
      context.read<CampoBloc>().add(const CoordenadaPedida());
    }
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
    final campo = context.read<CampoBloc>().state;

    context.read<FormularioBloc>().add(SalvamentoSolicitado(
          Inspecao(
            id: anterior?.id ?? '',
            talhaoId: _talhaoId ?? '',
            dataHora: _dataHora,
            severidade: _severidade,
            observacao: _observacao.text.trim(),

            latitude: campo.coordenada?.latitude ?? anterior?.latitude,
            longitude: campo.coordenada?.longitude ?? anterior?.longitude,
            caminhoFoto: anterior?.caminhoFoto,
          ),
          foto: campo.foto,
        ));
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
            case FormularioSalvo(:final cadastrada, :final avisoFoto):
              Navigator.of(context).pop(true);
              mensageiro.showSnackBar(avisoFoto != null
                  ? _aviso(avisoFoto, Cores.ambar)
                  : _aviso(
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
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(Raio.card),
                  child: ListTile(
                    leading:
                        const Icon(Icons.event, color: Cores.textoSecundario),
                    title: Text(_dataPorExtenso(_dataHora),
                        style: Fontes.titulo(Cores.texto, tamanho: 16)),
                    trailing: Text('Alterar',
                        style: Fontes.corpo(Cores.verde, tamanho: 13)),
                    onTap: _escolherData,
                  ),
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
              _Foto(inspecao: widget.argumentos.inspecao),
              const SizedBox(height: Espaco.p),
              const _Coordenada(),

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

class _Foto extends StatelessWidget {
  const _Foto({required this.inspecao});

  final Inspecao? inspecao;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<CampoBloc>();

    return BlocBuilder<CampoBloc, EstadoCampo>(
      builder: (context, campo) {
        final doServidor = campo.foto == null &&
            inspecao != null &&
            inspecao!.caminhoFoto != null;

        return _Moldura(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.photo_camera_outlined,
                      size: 20, color: Cores.textoSecundario),
                  const SizedBox(width: Espaco.p + 2),
                  Expanded(
                    child: Text('Foto do talhão',
                        style: Fontes.titulo(Cores.texto, tamanho: 15)),
                  ),
                  if (campo.foto != null || doServidor)
                    TextButton(
                      onPressed: () => bloc.add(const FotoDescartada()),
                      child: Text('Remover',
                          style: Fontes.corpo(Cores.vermelho, tamanho: 13)),
                    ),
                ],
              ),

              if (campo.foto != null || doServidor) ...[
                const SizedBox(height: Espaco.p),
                ClipRRect(
                  borderRadius: BorderRadius.circular(Raio.interno),
                  child: campo.foto != null
                      ? Image.memory(campo.foto!.bytes,
                          height: 160, width: double.infinity, fit: BoxFit.cover)
                      : Image.network(
                          '$enderecoServidor/inspecoes/${inspecao!.id}/foto',
                          height: 160,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                ),
              ],

              const SizedBox(height: Espaco.p),
              Row(
                children: [
                  Pilula(
                    rotulo: campo.foto == null ? 'Tirar foto' : 'Tirar outra',
                    icone: Icons.photo_camera,
                    selecionada: false,
                    aoTocar: () => bloc.add(const FotoPedida(OrigemFoto.camera)),
                  ),
                  const SizedBox(width: Espaco.p),
                  Pilula(
                    rotulo: 'Galeria',
                    icone: Icons.photo_library_outlined,
                    selecionada: false,
                    aoTocar: () =>
                        bloc.add(const FotoPedida(OrigemFoto.galeria)),
                  ),
                ],
              ),

              if (campo.avisoFoto != null) ...[
                const SizedBox(height: Espaco.p),
                _Recado(campo.avisoFoto!),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Coordenada extends StatelessWidget {
  const _Coordenada();

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<CampoBloc>();

    return BlocBuilder<CampoBloc, EstadoCampo>(
      builder: (context, campo) => _Moldura(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.my_location,
                    size: 20, color: Cores.textoSecundario),
                const SizedBox(width: Espaco.p + 2),
                Expanded(
                  child: Text('Coordenadas da visita',
                      style: Fontes.titulo(Cores.texto, tamanho: 15)),
                ),
                if (campo.capturandoCoordenada)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        color: Cores.verde, strokeWidth: 2),
                  )
                else
                  TextButton(
                    onPressed: () => bloc.add(const CoordenadaPedida()),
                    child: Text(
                      campo.coordenada == null ? 'Capturar' : 'Atualizar',
                      style: Fontes.corpo(Cores.verde, tamanho: 13),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: Espaco.xs),
            Text(
              campo.capturandoCoordenada
                  ? 'Procurando o sinal do GPS.'
                  : campo.coordenada?.toString() ??
                      'Sem coordenada registrada.',
              style: Fontes.corpo(
                campo.coordenada == null
                    ? Cores.textoTerciario
                    : Cores.textoSecundario,
                tamanho: 13,
              ),
            ),

            if (campo.avisoCoordenada != null) ...[
              const SizedBox(height: Espaco.p),
              _Recado(campo.avisoCoordenada!),
            ],
          ],
        ),
      ),
    );
  }
}

class _Recado extends StatelessWidget {
  const _Recado(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 15, color: Cores.ambar),
          const SizedBox(width: Espaco.p - 2),
          Expanded(
            child: Text(texto,
                style: Fontes.corpo(Cores.textoSecundario, tamanho: 12)),
          ),
        ],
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
