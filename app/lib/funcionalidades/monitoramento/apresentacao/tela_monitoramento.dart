library;

import 'package:compartilhado/modelos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../nucleo/tema.dart';
import '../../eventos/apresentacao/tela_eventos.dart';
import '../../inspecoes/apresentacao/tela_inspecoes.dart';
import 'comando_bloc.dart';
import 'previsao_bloc.dart';
import 'producao_bloc.dart';
import 'telemetria_bloc.dart';

const double _larguraMaxima = 1100;

const double _corteColunas = 700;

const double _corteCelular = 480;

const double _corteCabecalho = 600;

const double _opacidadeDoVeu = 0.42;

class TelaMonitoramento extends StatelessWidget {
  const TelaMonitoramento({super.key});

  @override
  Widget build(BuildContext context) {
    final telemetriaBloc = context.read<TelemetriaBloc>();

    return BlocListener<ComandoBloc, EstadoComando>(
      listener: (context, estado) => switch (estado) {
        ComandoAceito(:final telemetria) => telemetriaBloc.add(
          TelemetriaRecebida(telemetria),
        ),
        SistemaPausado() => _avisarPausa(context),
        ComandoRecusado(:final mensagem) => _avisar(context, mensagem),
        ComandoFalhou(:final mensagem) => _avisar(context, mensagem),
        _ => null,
      },
      child: BlocBuilder<TelemetriaBloc, EstadoTelemetria>(
        builder: (context, estado) => _Painel(
          telemetria: estado.ultima,
          desconectado: estado is TelemetriaDesconectada,
          emTempoReal: estado is TelemetriaCarregada && estado.emTempoReal,
        ),
      ),
    );
  }

  void _avisar(BuildContext context, String mensagem) =>
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Cores.superficieAlta,
          behavior: SnackBarBehavior.floating,
          width: 520,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Raio.card),
            side: const BorderSide(color: Cores.vermelho),
          ),
          content: Text(mensagem, style: Fontes.corpo(Cores.texto)),
          duration: const Duration(seconds: 6),
        ),
      );

  void _avisarPausa(BuildContext context) =>
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Cores.verde,
          behavior: SnackBarBehavior.floating,
          width: 520,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Raio.card),
          ),
          content: Text(
            'Sistema pausado. Escolha uma velocidade para retomar.',
            style: Fontes.corpo(Colors.white),
          ),
        ),
      );
}

class _Painel extends StatelessWidget {
  const _Painel({
    required this.telemetria,
    required this.desconectado,
    required this.emTempoReal,
  });

  final Telemetria? telemetria;
  final bool desconectado;
  final bool emTempoReal;

  @override
  Widget build(BuildContext context) {
    final comandos = context.read<ComandoBloc>();
    final telemetria = this.telemetria;
    final bloqueado = telemetria?.reservatorio.bloqueioAtivo ?? false;

    return Scaffold(
      body: Stack(
        children: [
          const _FundoDoPomar(),
          SafeArea(
            child: telemetria == null
                ? Center(
                    child: desconectado
                        ? Text(
                            'Sem contato com o servidor. Tentando de novo.',
                            style: Fontes.corpo(Cores.textoSecundario),
                          )
                        : const CircularProgressIndicator(
                            color: Cores.verde,
                            strokeWidth: 2,
                          ),
                  )
                : LayoutBuilder(
                    builder: (context, limites) {
                      final celular = limites.maxWidth < _corteCelular;
                      return Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: _larguraMaxima,
                          ),
                          child: ListView(
                            padding: EdgeInsets.fromLTRB(
                              celular ? Espaco.m : Espaco.g,
                              Espaco.g,
                              celular ? Espaco.m : Espaco.g,
                              Espaco.xg,
                            ),
                            children: [
                              _Topo(
                                celular: celular,
                                telemetria: telemetria,
                                desconectado: desconectado,
                                emTempoReal: emTempoReal,
                                aoAbrirHistorico: () => Navigator.of(
                                  context,
                                ).pushNamed(TelaEventos.rota),
                                aoAbrirInspecoes: () => Navigator.of(
                                  context,
                                ).pushNamed(TelaInspecoes.rota),
                                aoAcelerar: () => comandos.add(
                                  const VelocidadeSolicitada(acelerada: true),
                                ),
                                aoNormalizar: () => comandos.add(
                                  const VelocidadeSolicitada(acelerada: false),
                                ),
                                aoPausar: () =>
                                    comandos.add(const PausaSolicitada()),
                                aoReiniciar: () =>
                                    comandos.add(const ReinicioSolicitado()),
                                chovendo: telemetria.chovendo,
                                aoAlternarChuva: () => comandos.add(
                                  ChuvaSolicitada(
                                    chovendo: !telemetria.chovendo,
                                  ),
                                ),
                              ),
                              const SizedBox(height: Espaco.g),

                              if (desconectado)
                                _FaixaDefasagem(
                                  'Defasado desde ${_hora(telemetria.hora)}. '
                                  'Reconectando.',
                                )
                              else if (bloqueado)
                                _FaixaBloqueio(
                                  aoTentar: () => comandos.add(
                                    AcionamentoSolicitado(
                                      telemetria.bombas.first.id,
                                      ligar: true,
                                    ),
                                  ),
                                ),

                              _CartaoReservatorio(
                                telemetria: telemetria,
                                celular: celular,
                              ),
                              SizedBox(height: celular ? Espaco.m : Espaco.g),
                              const _CartaoPrevisao(),
                              SizedBox(height: celular ? Espaco.m : Espaco.g),
                              const _CartaoProducao(),
                              SizedBox(height: celular ? Espaco.m : Espaco.g),
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: Espaco.xs,
                                  bottom: Espaco.p,
                                ),
                                child: Text('TALHÕES', style: Fontes.secao()),
                              ),
                              _ListaTalhoes(
                                celular: celular,
                                telemetria: telemetria,

                                travado: bloqueado || desconectado,
                                aoAlternar: (bomba, ligar) => comandos.add(
                                  AcionamentoSolicitado(bomba.id, ligar: ligar),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

String _hora(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:'
    '${d.minute.toString().padLeft(2, '0')}:'
    '${d.second.toString().padLeft(2, '0')}';

class _FundoDoPomar extends StatelessWidget {
  const _FundoDoPomar();

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/imagens/fundo-irrigacao.jpg',
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
          ),
          ColoredBox(color: Cores.fundo.withValues(alpha: _opacidadeDoVeu)),
        ],
      ),
    ),
  );
}

class _Topo extends StatelessWidget {
  const _Topo({
    required this.celular,
    required this.telemetria,
    required this.desconectado,
    required this.emTempoReal,
    required this.aoAbrirHistorico,
    required this.aoAbrirInspecoes,
    required this.aoAcelerar,
    required this.aoNormalizar,
    required this.aoPausar,
    required this.aoReiniciar,
    required this.chovendo,
    required this.aoAlternarChuva,
  });

  final bool celular;
  final Telemetria telemetria;
  final bool desconectado;
  final bool emTempoReal;
  final VoidCallback aoAbrirHistorico;
  final VoidCallback aoAbrirInspecoes;
  final VoidCallback aoAcelerar;
  final VoidCallback aoNormalizar;
  final VoidCallback aoPausar;
  final VoidCallback aoReiniciar;
  final bool chovendo;
  final VoidCallback aoAlternarChuva;

  @override
  Widget build(BuildContext context) {
    final tamanhoTitulo = celular ? 26.0 : 25.0;
    final titulo = Text.rich(
      TextSpan(
        style: Fontes.nomeDoAplicativo(tamanhoTitulo),
        children: [
          const TextSpan(text: 'Bi'),
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: _LaranjaDaMarca(tamanho: tamanhoTitulo),
          ),
          const TextSpan(text: 'Solar Citrus'),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      semanticsLabel: 'BioSolar Citrus',
    );

    final acoes = <Widget>[

      _Acao(
        chovendo ? Icons.water : Icons.water_outlined,
        chovendo ? 'Encerrar chuva' : 'Simular chuva',
        aoAlternarChuva,
        destacado: chovendo,
      ),
      _Acao(Icons.history, 'Histórico', aoAbrirHistorico),
      _Acao(Icons.assignment_outlined, 'Inspeções', aoAbrirInspecoes),
      _Acao(Icons.fast_forward, 'Modo demonstração', aoAcelerar),
      _Acao(Icons.slow_motion_video, 'Velocidade normal', aoNormalizar),
      _Acao(Icons.power_settings_new, 'Desligar sistema', aoPausar),
      _Acao(Icons.restart_alt, 'Reiniciar cenário', aoReiniciar),
    ];

    final contexto = Text(
      celular
          ? 'Monitoramento de irrigação  ·  '
                '${telemetria.horaSimulada.floor().toString().padLeft(2, '0')}h '
                'na fazenda'
          : 'Monitoramento de irrigação  ·  '
                '${telemetria.horaSimulada.floor().toString().padLeft(2, '0')}h na '
                'fazenda  ·  Última leitura ${_hora(telemetria.hora)}',
      style: Fontes.corpo(Cores.textoTerciario, tamanho: 12),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    final conexao = _Conexao(
      desconectado: desconectado,
      emTempoReal: emTempoReal,
    );

    return LayoutBuilder(
      builder: (context, limites) {
        if (limites.maxWidth < _corteCabecalho) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              titulo,
              const SizedBox(height: Espaco.xs),
              contexto,
              const SizedBox(height: Espaco.p),
              Row(
                children: [
                  conexao,

                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      reverse: true,
                      child: Row(mainAxisSize: MainAxisSize.min, children: acoes),
                    ),
                  ),
                ],
              ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: titulo),
                conexao,
                const SizedBox(width: Espaco.p),
                ...acoes,
              ],
            ),
            const SizedBox(height: Espaco.xs),
            contexto,
          ],
        );
      },
    );
  }
}

class _LaranjaDaMarca extends StatelessWidget {
  const _LaranjaDaMarca({required this.tamanho});

  final double tamanho;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: tamanho * 1.12,
    height: tamanho * 1.46,
    child: Transform.translate(
      offset: Offset(0, -tamanho * 0.18),
      child: Image.asset(
        'assets/imagens/marca-laranja.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
      ),
    ),
  );
}

class _Acao extends StatelessWidget {
  const _Acao(this.icone, this.dica, this.aoTocar, {this.destacado = false});

  final IconData icone;
  final String dica;
  final VoidCallback aoTocar;
  final bool destacado;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: dica,
    onPressed: aoTocar,
    icon: Icon(
      icone,
      size: 18,
      color: destacado ? Cores.verde : Cores.textoSecundario,
    ),
    visualDensity: VisualDensity.compact,
    padding: const EdgeInsets.all(Espaco.p),
    constraints: const BoxConstraints(),
  );
}

class _Conexao extends StatefulWidget {
  const _Conexao({required this.desconectado, required this.emTempoReal});

  final bool desconectado;
  final bool emTempoReal;

  @override
  State<_Conexao> createState() => _ConexaoState();
}

class _ConexaoState extends State<_Conexao>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulso = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulso.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (cor, rotulo) = switch ((widget.desconectado, widget.emTempoReal)) {
      (true, _) => (Cores.vermelho, 'Sem contato'),
      (false, true) => (Cores.verde, 'Ao vivo'),
      (false, false) => (Cores.ambar, 'Reserva'),
    };

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FadeTransition(
          opacity: widget.desconectado
              ? const AlwaysStoppedAnimation(1.0)
              : Tween<double>(begin: 0.35, end: 1).animate(_pulso),
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
          ),
        ),
        const SizedBox(width: Espaco.p),
        Text(rotulo, style: Fontes.corpo(Cores.textoSecundario)),
      ],
    );
  }
}

class _FaixaDefasagem extends StatelessWidget {
  const _FaixaDefasagem(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Container(
    height: 38,
    margin: const EdgeInsets.only(bottom: Espaco.m),
    padding: const EdgeInsets.symmetric(horizontal: Espaco.m),
    decoration: const BoxDecoration(
      color: Cores.superficieAlta,
      border: Border(left: BorderSide(color: Cores.textoSecundario, width: 2)),
    ),
    alignment: Alignment.centerLeft,
    child: Text(
      texto,
      style: Fontes.corpo(Cores.textoSecundario),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
  );
}

class _FaixaBloqueio extends StatelessWidget {
  const _FaixaBloqueio({required this.aoTentar});

  final VoidCallback aoTentar;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: Espaco.m),
    padding: const EdgeInsets.all(Espaco.m),
    decoration: BoxDecoration(
      color: Cores.vermelho.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(Raio.card),
      border: Border.all(color: Cores.vermelho, width: 2),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.block, size: 22, color: Cores.vermelho),
            const SizedBox(width: Espaco.p),
            Expanded(
              child: Text(
                'Bloqueio de emergência',
                style: Fontes.titulo(Cores.vermelho, tamanho: 20),
              ),
            ),
          ],
        ),
        const SizedBox(height: Espaco.p),
        Text(
          'Reservatório crítico. Nenhuma bomba pode ser acionada.',
          style: Fontes.corpo(Cores.texto, tamanho: 16),
        ),
        const SizedBox(height: Espaco.m),

        SizedBox(
          height: Interruptor.altura,
          width: double.infinity,
          child: OutlinedButton(
            onPressed: aoTentar,
            style: OutlinedButton.styleFrom(
              foregroundColor: Cores.vermelho,
              side: const BorderSide(color: Cores.vermelho, width: 2),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Raio.interno),
              ),
            ),
            child: Text(
              'Tentar ligar mesmo assim',
              style: Fontes.titulo(Cores.vermelho, tamanho: 17),
            ),
          ),
        ),
      ],
    ),
  );
}

class _CartaoReservatorio extends StatelessWidget {
  const _CartaoReservatorio({required this.telemetria, required this.celular});

  final Telemetria telemetria;
  final bool celular;

  @override
  Widget build(BuildContext context) {
    final reservatorio = telemetria.reservatorio;
    final cor = Cores.da(reservatorio.faixa);
    final fator = telemetria.fatorSolarAtual;
    final noite = fator == 0;

    final nivel = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('RESERVATÓRIO', style: Fontes.secao()),
        const SizedBox(height: Espaco.p),

        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: ValorAnimado(
            valor: reservatorio.nivel,
            cor: cor,
            tamanho: celular ? 52 : 72,
          ),
        ),
        const SizedBox(height: Espaco.p),
        PontoEstado(reservatorio.faixa),
        const SizedBox(height: Espaco.m),
        BarraNivel(fracao: reservatorio.nivel / 100, cor: cor, altura: 14),

        if (telemetria.chovendo) ...[
          const SizedBox(height: Espaco.m),
          Row(
            children: [
              const Icon(Icons.water, size: 18, color: Cores.verde),
              const SizedBox(width: Espaco.p),
              Expanded(
                child: Text(
                  'Chovendo na fazenda',
                  style: Fontes.titulo(Cores.verde, tamanho: 16),
                ),
              ),
              Text(
                '+${Limiares.ganhoChuvaPorTick.toStringAsFixed(1)} por ciclo',
                style: Fontes.corpo(Cores.verde, tamanho: 14),
              ),
            ],
          ),
        ],
      ],
    );

    Widget captacaoCom(double alturaGrafico) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(child: Text('CAPTAÇÃO SOLAR', style: Fontes.secao())),
            Text(
              noite ? 'parada, é noite' : '${(fator * 100).round()}%',
              style: Fontes.titulo(
                noite ? Cores.textoSecundario : Cores.ambar,
                tamanho: 16,
              ),
            ),
          ],
        ),
        const SizedBox(height: Espaco.m),
        _BarrasSolares(telemetria: telemetria, altura: alturaGrafico),
      ],
    );

    return Cartao(
      preenchimento: EdgeInsets.all(celular ? Espaco.m : Espaco.g),
      child: LayoutBuilder(
        builder: (context, limites) {
          if (limites.maxWidth < _corteColunas) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                nivel,
                SizedBox(height: celular ? Espaco.m : Espaco.g),
                captacaoCom(celular ? 52 : 64),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: nivel),
              const SizedBox(width: Espaco.xg),
              Expanded(child: captacaoCom(130)),
            ],
          );
        },
      ),
    );
  }
}

class _BarrasSolares extends StatelessWidget {
  const _BarrasSolares({required this.telemetria, required this.altura});

  final Telemetria telemetria;
  final double altura;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: altura,
    width: double.infinity,
    child: CustomPaint(
      painter: _PintorBarras(horaAtual: telemetria.horaSimulada.floor()),
    ),
  );
}

class _PintorBarras extends CustomPainter {
  const _PintorBarras({required this.horaAtual});

  final int horaAtual;

  static const double _alturaRotulo = 14;

  @override
  void paint(Canvas canvas, Size size) {
    final primeira = Limiares.amanhecer.toInt();
    final ultima = Limiares.anoitecer.toInt();
    final quantas = ultima - primeira;
    final passo = size.width / quantas;
    const vao = 3.0;
    final alturaUtil = size.height - _alturaRotulo;

    for (var indice = 0; indice < quantas; indice++) {
      final hora = primeira + indice;
      final atual = hora == horaAtual;
      final altura = 3 + (alturaUtil - 3) * fatorSolar(hora + 0.5);
      final esquerda = passo * indice + vao / 2;

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(esquerda, alturaUtil - altura, passo - vao, altura),
          const Radius.circular(1),
        ),
        Paint()..color = atual ? Cores.ambar : Cores.grafico,
      );

      final rotulo = TextPainter(
        text: TextSpan(
          text: '$hora',
          style: Fontes.corpo(
            atual ? Cores.ambar : Cores.textoTerciario,
            tamanho: 9,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      rotulo.paint(
        canvas,
        Offset(esquerda + (passo - vao - rotulo.width) / 2, alturaUtil + 3),
      );
    }
  }

  @override
  bool shouldRepaint(_PintorBarras anterior) => anterior.horaAtual != horaAtual;
}

class _ListaTalhoes extends StatelessWidget {
  const _ListaTalhoes({
    required this.celular,
    required this.telemetria,
    required this.travado,
    required this.aoAlternar,
  });

  final bool celular;
  final Telemetria telemetria;
  final bool travado;
  final void Function(Bomba, bool) aoAlternar;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, limites) {

      final colunas = limites.maxWidth >= _corteColunas ? 2 : 1;
      final largura = (limites.maxWidth - Espaco.m * (colunas - 1)) / colunas;

      return Wrap(
        spacing: Espaco.m,
        runSpacing: Espaco.m,
        children: [
          for (final talhao in telemetria.talhoes)
            SizedBox(
              width: largura,
              child: _LinhaTalhao(
                celular: celular,
                talhao: talhao,
                bomba: telemetria.bombaDo(talhao.id),
                travado: travado,
                aoAlternar: aoAlternar,
              ),
            ),
        ],
      );
    },
  );
}

class _LinhaTalhao extends StatelessWidget {
  const _LinhaTalhao({
    required this.celular,
    required this.talhao,
    required this.bomba,
    required this.travado,
    required this.aoAlternar,
  });

  final bool celular;
  final Talhao talhao;
  final Bomba bomba;
  final bool travado;
  final void Function(Bomba, bool) aoAlternar;

  String get _situacao =>
      switch ((bomba.ligada, bomba.origemUltimoAcionamento)) {
        (false, _) => 'Aguardando',
        (true, Origem.operador) => 'Você ligou esta bomba',
        (true, _) => 'O sistema ligou sozinho',
      };

  @override
  Widget build(BuildContext context) {
    final cor = Cores.da(talhao.faixa);

    return Container(
      padding: EdgeInsets.all(celular ? Espaco.m : Espaco.g),
      decoration: BoxDecoration(
        color: Cores.superficie,
        borderRadius: BorderRadius.circular(Raio.card),
        border: Border.all(color: Cores.borda),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            talhao.nome,
            style: Fontes.titulo(Cores.texto, tamanho: celular ? 19 : 22),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            talhao.cultura,
            style: Fontes.corpo(Cores.textoTerciario, tamanho: 14),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: Espaco.m),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: ValorAnimado(
                    valor: talhao.umidade,
                    cor: cor,
                    tamanho: celular ? 32 : 52,
                  ),
                ),
              ),
              const SizedBox(width: Espaco.m),
              PontoEstado(talhao.faixa),
            ],
          ),
          SizedBox(height: celular ? Espaco.p : Espaco.m),
          BarraNivel(fracao: talhao.umidade / 100, cor: cor, altura: 12),
          SizedBox(height: celular ? Espaco.p : Espaco.m),
          Text(
            _situacao,
            style: Fontes.corpo(
              bomba.ligada ? Cores.verde : Cores.textoTerciario,
              tamanho: 15,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          SizedBox(height: celular ? Espaco.p : Espaco.m),

          Align(
            alignment: Alignment.centerRight,
            child: Interruptor(
              ligado: bomba.ligada,
              travado: travado,
              aoAlternar: (ligar) => aoAlternar(bomba, ligar),
            ),
          ),
        ],
      ),
    );
  }
}

String _horaCurta(DateTime d) => '${d.hour.toString().padLeft(2, '0')}h';

class _CartaoPrevisao extends StatelessWidget {
  const _CartaoPrevisao();

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<PrevisaoBloc, EstadoPrevisao>(
        builder: (context, estado) {
          final previsao = estado.ultima;

          if (previsao == null) {
            return Cartao(
              child: Row(
                children: [
                  Icon(
                    estado is PrevisaoIndisponivel
                        ? Icons.cloud_off
                        : Icons.cloud_queue,
                    size: 18,
                    color: Cores.textoTerciario,
                  ),
                  const SizedBox(width: Espaco.p),
                  Text(
                    estado is PrevisaoIndisponivel
                        ? 'Previsão do tempo indisponível agora.'
                        : 'Buscando a previsão do tempo.',
                    style: Fontes.corpo(Cores.textoTerciario, tamanho: 13),
                  ),
                ],
              ),
            );
          }

          final defasada = estado is PrevisaoIndisponivel;

          return Cartao(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('PREVISÃO', style: Fontes.secao()),
                    const SizedBox(width: Espaco.p),
                    Expanded(
                      child: Text(
                        previsao.local,
                        style:
                            Fontes.corpo(Cores.textoTerciario, tamanho: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (defasada)
                      const Icon(Icons.cloud_off,
                          size: 15, color: Cores.textoTerciario),
                  ],
                ),

                const SizedBox(height: Espaco.m),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(
                      previsao.chovendoAgora
                          ? Icons.water
                          : previsao.valeAdiarIrrigacao
                              ? Icons.cloud
                              : Icons.wb_sunny_outlined,
                      size: 28,
                      color: previsao.chovendoAgora || previsao.valeAdiarIrrigacao
                          ? Cores.azulAgua
                          : Cores.ambar,
                    ),
                    const SizedBox(width: Espaco.m),
                    Text(
                      '${previsao.temperatura.toStringAsFixed(0)}°',
                      style: Fontes.valor(32, Cores.texto),
                    ),
                    const SizedBox(width: Espaco.m),
                    Expanded(
                      child: Text(
                        previsao.chovendoAgora
                            ? 'Chovendo no pomar agora.'
                            : previsao.proximaChuva != null
                                ? 'Chuva prevista para as '
                                    '${_horaCurta(previsao.proximaChuva!.hora)}.'
                                : 'Sem chuva à vista nas próximas '
                                    '${Previsao.horasDeAviso} horas.',
                        style: Fontes.corpo(Cores.textoSecundario, tamanho: 13),
                      ),
                    ),
                  ],
                ),

                if (previsao.proximasHoras.isNotEmpty) ...[
                  const SizedBox(height: Espaco.m),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final hora in previsao.proximasHoras)
                        Expanded(child: _ColunaDaHora(hora)),
                    ],
                  ),
                ],

                if (previsao.valeAdiarIrrigacao) ...[
                  const SizedBox(height: Espaco.m),
                  _RecomendacaoDeChuva(previsao),
                ],
              ],
            ),
          );
        },
      );
}

class _ColunaDaHora extends StatelessWidget {
  const _ColunaDaHora(this.hora);

  final HoraPrevista hora;

  static const double _altura = 34;

  @override
  Widget build(BuildContext context) {
    final cor = hora.chuvaSignificativa ? Cores.azulAgua : Cores.grafico;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('${hora.chanceChuva}%',
            style: Fontes.corpo(Cores.textoTerciario, tamanho: 11)),
        const SizedBox(height: Espaco.xs),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: SizedBox(
            height: _altura,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                height: (_altura * hora.chanceChuva / 100).clamp(3, _altura),
                decoration: BoxDecoration(
                  color: cor,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: Espaco.xs),
        Text(_horaCurta(hora.hora),
            style: Fontes.corpo(Cores.textoTerciario, tamanho: 11)),
      ],
    );
  }
}

class _RecomendacaoDeChuva extends StatelessWidget {
  const _RecomendacaoDeChuva(this.previsao);

  final Previsao previsao;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(Espaco.p + 2),
        decoration: BoxDecoration(
          color: Cores.azulAgua.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(Raio.interno),
          border: Border.all(color: Cores.azulAgua.withValues(alpha: 0.35)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.umbrella, size: 16, color: Cores.azulAgua),
            const SizedBox(width: Espaco.p),
            Expanded(
              child: Text(
                '${previsao.chuvaPrevistaMm.toStringAsFixed(1)} mm previstos '
                'até as ${_horaCurta(previsao.proximasHoras.last.hora)}. '
                'Vale adiar a irrigação e economizar o reservatório.',
                style: Fontes.corpo(Cores.textoSecundario, tamanho: 12),
              ),
            ),
          ],
        ),
      );
}

/// Separador de milhar na mao, que o projeto nao carrega intl so por isto.
String _milhar(double valor) {
  final inteiro = valor.round().toString();
  final partes = <String>[];

  for (var fim = inteiro.length; fim > 0; fim -= 3) {
    partes.insert(0, inteiro.substring(fim - 3 < 0 ? 0 : fim - 3, fim));
  }

  return partes.join('.');
}

class _CartaoProducao extends StatelessWidget {
  const _CartaoProducao();

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<ProducaoBloc, EstadoProducao>(
        builder: (context, estado) {
          if (estado is! ProducaoPronta) {
            if (estado is ProducaoIndisponivel) {

              return Cartao(
                child: Row(
                  children: [
                    const Icon(Icons.agriculture_outlined,
                        size: 18, color: Cores.textoTerciario),
                    const SizedBox(width: Espaco.p),
                    Expanded(
                      child: Text(
                        'Produção agrícola do município indisponível agora.',
                        style: Fontes.corpo(Cores.textoTerciario, tamanho: 13),
                      ),
                    ),
                  ],
                ),
              );
            }

            return const SizedBox.shrink();
          }

          final producao = estado.producao;

          return Cartao(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('PRODUÇÃO ${producao.ano}', style: Fontes.secao()),
                    const SizedBox(width: Espaco.p),
                    Expanded(
                      child: Text(
                        producao.municipio,
                        style: Fontes.corpo(Cores.textoTerciario, tamanho: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),

                for (final cultura in producao.culturas) ...[
                  const SizedBox(height: Espaco.m),
                  _LinhaDaCultura(cultura),
                ],

                const SizedBox(height: Espaco.m),
                Text(
                  'Fonte: ${ProducaoMunicipal.fonte} '
                  '(${ProducaoMunicipal.detalheDaFonte}), '
                  'safra de ${producao.ano}.',
                  style: Fontes.corpo(Cores.textoTerciario, tamanho: 11),
                ),
              ],
            ),
          );
        },
      );
}

class _LinhaDaCultura extends StatelessWidget {
  const _LinhaDaCultura(this.cultura);

  final CulturaProduzida cultura;

  @override
  Widget build(BuildContext context) {
    if (!cultura.temDado) {
      return Row(
        children: [
          SizedBox(
            width: 76,
            child: Text(cultura.produto,
                style: Fontes.titulo(Cores.textoSecundario, tamanho: 14)),
          ),
          Expanded(
            child: Text('sem lavoura registrada no município neste ano',
                style: Fontes.corpo(Cores.textoTerciario, tamanho: 12)),
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 76,
          child: Text(cultura.produto,
              style: Fontes.titulo(Cores.texto, tamanho: 14)),
        ),
        Expanded(
          child: Wrap(
            spacing: Espaco.m,
            runSpacing: Espaco.xs,
            children: [
              if (cultura.toneladas != null)
                _Medida('${_milhar(cultura.toneladas!)} t', 'produzidas'),
              if (cultura.areaColhidaHa != null)
                _Medida('${_milhar(cultura.areaColhidaHa!)} ha', 'colhidos'),
              if (cultura.rendimentoKgPorHa != null)
                _Medida('${_milhar(cultura.rendimentoKgPorHa!)} kg/ha',
                    'rendimento'),
            ],
          ),
        ),
      ],
    );
  }
}

class _Medida extends StatelessWidget {
  const _Medida(this.valor, this.rotulo);

  final String valor;
  final String rotulo;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(valor, style: Fontes.valor(16, Cores.texto)),
          Text(rotulo,
              style: Fontes.corpo(Cores.textoTerciario, tamanho: 11)),
        ],
      );
}
