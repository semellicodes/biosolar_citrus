library;

import 'package:compartilhado/modelos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../nucleo/tema.dart';
import '../../monitoramento/dados/api_fazenda.dart' show enderecoServidor;
import 'inspecoes_bloc.dart';
import 'tela_formulario_inspecao.dart';

String _dia(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

String _dataHora(DateTime d) =>
    '${_dia(d)}  ${d.hour.toString().padLeft(2, '0')}:'
    '${d.minute.toString().padLeft(2, '0')}';

class TelaInspecoes extends StatelessWidget {
  const TelaInspecoes({super.key});

  static const String rota = '/inspecoes';

  Future<void> _abrirFormulario(
    BuildContext context, {
    Inspecao? inspecao,
  }) async {
    final bloc = context.read<InspecoesBloc>();

    final salvou = await Navigator.of(context).pushNamed(
      TelaFormularioInspecao.rota,
      arguments: ArgumentosFormulario(
        inspecao: inspecao,
        talhoes: bloc.state.talhoes,
      ),
    );

    if (salvou == true) bloc.add(const ListaRecarregada());
  }

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<InspecoesBloc>();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Inspeções de campo',
          style: Fontes.titulo(Cores.texto, tamanho: 18),
        ),
        iconTheme: const IconThemeData(color: Cores.textoSecundario),
        actions: [
          IconButton(
            onPressed: () => bloc.add(const ListaRecarregada()),
            icon: const Icon(Icons.refresh, color: Cores.textoSecundario),
            tooltip: 'Recarregar',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirFormulario(context),
        backgroundColor: Cores.verde,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: Text('Nova inspeção', style: Fontes.titulo(Colors.white, tamanho: 15)),
      ),
      body: BlocBuilder<InspecoesBloc, EstadoInspecoes>(
        builder: (context, estado) => Column(
          children: [
            _BarraDeFiltros(estado: estado),
            const Divider(height: 1),
            Expanded(child: _Corpo(estado: estado, aoTocar: (inspecao) =>
                _abrirFormulario(context, inspecao: inspecao))),
          ],
        ),
      ),
    );
  }
}

class _BarraDeFiltros extends StatelessWidget {
  const _BarraDeFiltros({required this.estado});

  final EstadoInspecoes estado;

  Future<void> _escolherPeriodo(BuildContext context) async {
    final bloc = context.read<InspecoesBloc>();
    final hoje = DateTime.now();

    final intervalo = await showDateRangePicker(
      context: context,
      firstDate: DateTime(hoje.year - 1),
      lastDate: DateTime(hoje.year + 1),
      helpText: 'Período das inspeções',
      saveText: 'Aplicar',
      builder: (context, filho) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context)
              .colorScheme
              .copyWith(primary: Cores.verde, onPrimary: Colors.white),
        ),
        child: filho!,
      ),
    );
    if (intervalo == null) return;

    bloc.add(FiltroInspecaoAplicado(estado.filtro.copiarCom(
      de: DateTime(
          intervalo.start.year, intervalo.start.month, intervalo.start.day),

      ate: DateTime(intervalo.end.year, intervalo.end.month, intervalo.end.day,
          23, 59, 59),
    )));
  }

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<InspecoesBloc>();
    final filtro = estado.filtro;

    final periodo = filtro.de == null
        ? 'Período'
        : '${_dia(filtro.de!)} – ${_dia(filtro.ate!)}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(Espaco.m, Espaco.p, Espaco.m, Espaco.p),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('SEVERIDADE', style: Fontes.secao()),
          const SizedBox(height: Espaco.p),
          Wrap(
            spacing: Espaco.p,
            runSpacing: Espaco.p,
            children: [
              Pilula(
                rotulo: 'Todas',
                selecionada: filtro.severidade == null,
                aoTocar: () => bloc.add(FiltroInspecaoAplicado(
                    filtro.copiarCom(limparSeveridade: true))),
              ),
              for (final severidade in Severidade.values)
                Pilula(
                  rotulo: rotulosSeveridade[severidade]!,
                  cor: Cores.daSeveridade(severidade),
                  selecionada: filtro.severidade == severidade,
                  aoTocar: () => bloc.add(FiltroInspecaoAplicado(
                      filtro.copiarCom(severidade: severidade))),
                ),
            ],
          ),

          if (estado.talhoes.isNotEmpty) ...[
            const SizedBox(height: Espaco.m),
            Text('TALHÃO', style: Fontes.secao()),
            const SizedBox(height: Espaco.p),
            Wrap(
              spacing: Espaco.p,
              runSpacing: Espaco.p,
              children: [
                Pilula(
                  rotulo: 'Todos',
                  selecionada: filtro.talhaoId == null,
                  aoTocar: () => bloc.add(FiltroInspecaoAplicado(
                      filtro.copiarCom(limparTalhao: true))),
                ),
                for (final talhao in estado.talhoes)
                  Pilula(
                    rotulo: talhao.nome,
                    selecionada: filtro.talhaoId == talhao.id,
                    aoTocar: () => bloc.add(FiltroInspecaoAplicado(
                        filtro.copiarCom(talhaoId: talhao.id))),
                  ),
              ],
            ),
          ],

          const SizedBox(height: Espaco.m),
          Row(
            children: [
              Pilula(
                rotulo: periodo,
                icone: Icons.date_range,
                selecionada: filtro.de != null,
                cor: Cores.azulAgua,
                aoTocar: () => _escolherPeriodo(context),
              ),
              if (!filtro.vazio) ...[
                const SizedBox(width: Espaco.p),
                TextButton.icon(
                  onPressed: () => bloc.add(const FiltroInspecaoLimpo()),
                  icon: const Icon(Icons.close,
                      size: 16, color: Cores.textoTerciario),
                  label: Text('Limpar filtros',
                      style: Fontes.corpo(Cores.textoTerciario, tamanho: 13)),
                ),
              ],
              const Spacer(),
              if (estado is InspecoesCarregadas)
                Text(
                  '${(estado as InspecoesCarregadas).inspecoes.length} '
                  'inspeções',
                  style: Fontes.corpo(Cores.textoTerciario, tamanho: 12),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Corpo extends StatelessWidget {
  const _Corpo({required this.estado, required this.aoTocar});

  final EstadoInspecoes estado;
  final void Function(Inspecao) aoTocar;

  @override
  Widget build(BuildContext context) => switch (estado) {
        InspecoesCarregando() => const Center(
            child: CircularProgressIndicator(
                color: Cores.verde, strokeWidth: 2),
          ),
        InspecoesFalharam(:final mensagem) => _Aviso(
            icone: Icons.cloud_off,
            titulo: mensagem,
            detalhe: 'Verifique se o servidor está no ar e tente de novo.',
            acao: () =>
                context.read<InspecoesBloc>().add(const ListaRecarregada()),
          ),
        InspecoesCarregadas(:final vazia) when vazia => _Aviso(
            icone: Icons.spa_outlined,
            titulo: estado.filtro.vazio
                ? 'Nenhuma inspeção registrada ainda.'
                : 'Nenhuma inspeção com esse filtro.',
            detalhe: estado.filtro.vazio
                ? 'A primeira visita de campo aparece aqui.'
                : 'Afrouxe o filtro para ver mais registros.',
          ),
        InspecoesCarregadas(:final inspecoes) => ListView.separated(
            padding: const EdgeInsets.only(bottom: 88),
            itemCount: inspecoes.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, indice) =>
                _Linha(inspecoes[indice], estado.talhoes, aoTocar),
          ),
      };
}

class _Aviso extends StatelessWidget {
  const _Aviso({
    required this.icone,
    required this.titulo,
    required this.detalhe,
    this.acao,
  });

  final IconData icone;
  final String titulo;
  final String detalhe;
  final VoidCallback? acao;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(Espaco.xg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icone, size: 40, color: Cores.grafico),
              const SizedBox(height: Espaco.m),
              Text(titulo,
                  textAlign: TextAlign.center,
                  style: Fontes.titulo(Cores.textoSecundario, tamanho: 16)),
              const SizedBox(height: Espaco.p),
              Text(detalhe,
                  textAlign: TextAlign.center,
                  style: Fontes.corpo(Cores.textoTerciario, tamanho: 13)),
              if (acao != null) ...[
                const SizedBox(height: Espaco.m),
                TextButton(
                  onPressed: acao,
                  child: Text('Tentar de novo',
                      style: Fontes.titulo(Cores.verde, tamanho: 15)),
                ),
              ],
            ],
          ),
        ),
      );
}

class _Linha extends StatelessWidget {
  const _Linha(this.inspecao, this.talhoes, this.aoTocar);

  final Inspecao inspecao;
  final List<Talhao> talhoes;
  final void Function(Inspecao) aoTocar;

  String get _nomeDoTalhao => talhoes
      .where((t) => t.id == inspecao.talhaoId)
      .map((t) => t.nome)
      .firstOrNull ??
      inspecao.talhaoId;

  @override
  Widget build(BuildContext context) {
    final cor = Cores.daSeveridade(inspecao.severidade);

    return InkWell(
      onTap: () => aoTocar(inspecao),
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: Espaco.m, vertical: Espaco.p + 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 4,
              height: 42,
              decoration: BoxDecoration(
                color: cor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: Espaco.m - 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(_nomeDoTalhao,
                            style: Fontes.titulo(Cores.texto, tamanho: 16),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ),
                      Text(_dataHora(inspecao.dataHora),
                          style:
                              Fontes.corpo(Cores.textoTerciario, tamanho: 12)),
                    ],
                  ),
                  const SizedBox(height: Espaco.xs),
                  Text(
                    inspecao.observacao,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Fontes.corpo(Cores.textoSecundario, tamanho: 13),
                  ),
                  const SizedBox(height: Espaco.p),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: Espaco.p, vertical: 2),
                    decoration: BoxDecoration(
                      color: cor,
                      borderRadius: BorderRadius.circular(Raio.pilula),
                    ),
                    child: Text(
                      rotulosSeveridade[inspecao.severidade]!,
                      style: Fontes.corpo(Colors.white, tamanho: 11),
                    ),
                  ),
                ],
              ),
            ),
            if (inspecao.caminhoFoto != null) ...[
              const SizedBox(width: Espaco.p),
              ClipRRect(
                borderRadius: BorderRadius.circular(Raio.interno),
                child: Image.network(
                  '$enderecoServidor/inspecoes/${inspecao.id}/foto',
                  width: 44,
                  height: 44,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const _SemMiniatura(),
                  loadingBuilder: (_, filho, progresso) =>
                      progresso == null ? filho : const _SemMiniatura(),
                ),
              ),
            ],
            const SizedBox(width: Espaco.p),
            const Icon(Icons.chevron_right, color: Cores.borda),
          ],
        ),
      ),
    );
  }
}

class _SemMiniatura extends StatelessWidget {
  const _SemMiniatura();

  @override
  Widget build(BuildContext context) => Container(
        width: 44,
        height: 44,
        color: Cores.superficieAlta,
        child: const Icon(Icons.image_outlined, size: 18, color: Cores.grafico),
      );
}
