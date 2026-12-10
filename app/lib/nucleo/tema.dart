library;

import 'package:compartilhado/modelos.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

abstract final class Espaco {
  static const double xs = 4;
  static const double p = 8;
  static const double m = 16;
  static const double g = 24;
  static const double xg = 32;
}

abstract final class Raio {
  static const double card = 10;
  static const double interno = 6;

  static const double pilula = 999;
}

abstract final class Cores {

  static const Color fundo = Color(0xFFEFF1EC);

  static const Color superficie = Color(0xFFFBFCF8);

  static const Color superficieAlta = Color(0xFFE3E8DC);

  static const Color borda = Color(0xFFC7D0C1);

  static const Color grafico = Color(0xFFAEBE9E);

  static const Color texto = Color(0xFF152017);
  static const Color textoSecundario = Color(0xFF4A594B);
  static const Color textoTerciario = Color(0xFF6D796C);

  static const Color verde = Color(0xFF17633A);

  static const Color ambar = Color(0xFFF2A900);

  static const Color vermelho = Color(0xFFC33A1F);

  static const Color azulAgua = Color(0xFF2878A8);

  static const Color laranjaMarca = Color(0xFFE27B18);

  static Color da(Faixa faixa) => switch (faixa) {
    Faixa.verde => verde,
    Faixa.amarelo => ambar,
    Faixa.vermelho => vermelho,
  };

  static Color daSeveridade(Severidade severidade) => switch (severidade) {
    Severidade.normal => verde,
    Severidade.atencao => ambar,
    Severidade.critica => vermelho,
  };

  static double brilhoDa(Faixa faixa) => switch (faixa) {
    Faixa.verde => 0,
    Faixa.amarelo => 0.04,
    Faixa.vermelho => 0.08,
  };
}

const Map<Faixa, String> rotulos = {
  Faixa.verde: 'Normal',
  Faixa.amarelo: 'Atenção',
  Faixa.vermelho: 'Crítico',
};

const Map<Severidade, String> rotulosSeveridade = {
  Severidade.normal: 'Normal',
  Severidade.atencao: 'Atenção',
  Severidade.critica: 'Crítica',
};

const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

abstract final class Fontes {

  static const String familia = 'CreatoDisplay';

  static const String marca = 'Coolvetica';

  static TextStyle valor(double tamanho, Color cor) => GoogleFonts.inter(
    fontSize: tamanho,
    height: 1,
    color: cor,
    fontWeight: FontWeight.w700,
    letterSpacing: -tamanho * 0.025,
    fontFeatures: _tabular,
  );

  static TextStyle nomeDoAplicativo(double tamanho) => TextStyle(
    fontFamily: marca,
    fontSize: tamanho,
    color: Cores.verde,
    height: 1.1,
  );

  static TextStyle secao() => const TextStyle(
    fontFamily: familia,
    fontSize: 13,
    color: Cores.textoTerciario,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.8,
  );

  static TextStyle titulo(Color cor, {double tamanho = 18}) => TextStyle(
    fontFamily: familia,
    fontSize: tamanho,
    color: cor,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.1,
  );

  static TextStyle corpo(Color cor, {double tamanho = 15}) => TextStyle(
    fontFamily: familia,
    fontSize: tamanho,
    color: cor,
    height: 1.35,
  );
}

ThemeData construirTema() {
  final base = ThemeData.light(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: Cores.fundo,
    colorScheme: base.colorScheme.copyWith(
      surface: Cores.superficie,
      primary: Cores.verde,
      secondary: Cores.laranjaMarca,
      tertiary: Cores.azulAgua,
      error: Cores.vermelho,
    ),
    textTheme: base.textTheme.apply(fontFamily: Fontes.familia),
    primaryTextTheme: base.primaryTextTheme.apply(fontFamily: Fontes.familia),
    dividerColor: Cores.borda,
    appBarTheme: const AppBarTheme(
      backgroundColor: Cores.fundo,
      foregroundColor: Cores.texto,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
  );
}

class Cartao extends StatelessWidget {
  const Cartao({required this.child, this.preenchimento, super.key});

  final Widget child;
  final EdgeInsets? preenchimento;

  @override
  Widget build(BuildContext context) => Container(
    padding: preenchimento ?? const EdgeInsets.all(Espaco.m),
    decoration: BoxDecoration(
      color: Cores.superficie,
      borderRadius: BorderRadius.circular(Raio.card),
      border: Border.all(color: Cores.borda),
    ),
    child: child,
  );
}

class PontoEstado extends StatelessWidget {
  const PontoEstado(this.faixa, {this.texto, super.key});

  final Faixa faixa;
  final String? texto;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: Cores.da(faixa),
          shape: BoxShape.circle,
        ),
      ),
      const SizedBox(width: Espaco.p),

      Text(
        texto ?? rotulos[faixa]!,
        style: Fontes.titulo(
          faixa == Faixa.vermelho ? Cores.da(faixa) : Cores.texto,
          tamanho: 17,
        ),
      ),
    ],
  );
}

class ParDado extends StatelessWidget {
  const ParDado(this.rotulo, this.valor, {this.cor, super.key});

  final String rotulo;
  final String valor;
  final Color? cor;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(rotulo, style: Fontes.corpo(Cores.textoTerciario, tamanho: 12)),
      const SizedBox(width: Espaco.m),
      Text(
        valor,
        style: Fontes.corpo(
          cor ?? Cores.texto,
          tamanho: 12,
        ).copyWith(fontWeight: FontWeight.w500),
      ),
    ],
  );
}

class BarraNivel extends StatelessWidget {
  const BarraNivel({
    required this.fracao,
    required this.cor,
    this.altura = 10,
    super.key,
  });

  final double fracao;
  final Color cor;
  final double altura;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(altura / 2),
    child: Stack(
      children: [
        Container(height: altura, color: Cores.borda),
        LayoutBuilder(
          builder: (_, limites) => AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
            height: altura,
            width: limites.maxWidth * fracao.clamp(0, 1),
            color: cor,
          ),
        ),
      ],
    ),
  );
}

class Interruptor extends StatelessWidget {
  const Interruptor({
    required this.ligado,
    required this.travado,
    required this.aoAlternar,
    super.key,
  });

  final bool ligado;
  final bool travado;
  final ValueChanged<bool> aoAlternar;

  static const double altura = 44;

  @override
  Widget build(BuildContext context) {
    if (travado) {
      return Container(
        height: altura,
        padding: const EdgeInsets.symmetric(horizontal: Espaco.m),
        decoration: BoxDecoration(
          color: Cores.superficieAlta,
          borderRadius: BorderRadius.circular(Raio.pilula),
          border: Border.all(color: Cores.borda),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.lock_outline,
              size: 16,
              color: Cores.textoSecundario,
            ),
            const SizedBox(width: Espaco.p - 2),
            Text(
              'Travado pelo bloqueio',
              style: Fontes.titulo(Cores.textoSecundario, tamanho: 14),
            ),
          ],
        ),
      );
    }

    final cor = ligado ? Cores.texto : Colors.white;

    return GestureDetector(
      onTap: () => aoAlternar(!ligado),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: altura,
        padding: const EdgeInsets.symmetric(horizontal: Espaco.m),
        decoration: BoxDecoration(
          color: ligado ? Colors.transparent : Cores.verde,
          borderRadius: BorderRadius.circular(Raio.pilula),
          border: Border.all(
            color: ligado ? Cores.borda : Cores.verde,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              ligado ? Icons.stop_circle_outlined : Icons.water_drop,
              size: 16,
              color: cor,
            ),
            const SizedBox(width: Espaco.p - 2),
            Text(
              ligado ? 'Desligar irrigação' : 'Acionar irrigação',
              style: Fontes.titulo(cor, tamanho: 14),
            ),
          ],
        ),
      ),
    );
  }
}

class Segmentado extends StatelessWidget {
  const Segmentado({
    required this.opcoes,
    required this.selecionado,
    required this.aoSelecionar,
    super.key,
  });

  final List<String> opcoes;
  final int selecionado;
  final ValueChanged<int> aoSelecionar;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(2),
    decoration: BoxDecoration(
      color: Cores.superficie,
      borderRadius: BorderRadius.circular(Raio.interno),
      border: Border.all(color: Cores.borda),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (indice, rotulo) in opcoes.indexed)
          GestureDetector(
            onTap: () => aoSelecionar(indice),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(
                horizontal: Espaco.m,
                vertical: Espaco.p - 2,
              ),
              decoration: BoxDecoration(
                color: indice == selecionado
                    ? Cores.superficieAlta
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(Raio.interno - 2),
              ),
              child: Text(
                rotulo,
                style: Fontes.corpo(
                  indice == selecionado ? Cores.texto : Cores.textoTerciario,
                  tamanho: 12,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class ValorAnimado extends StatelessWidget {
  const ValorAnimado({
    required this.valor,
    required this.cor,
    this.tamanho = 48,
    super.key,
  });

  final double valor;
  final Color cor;
  final double tamanho;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: valor, end: valor),
    duration: const Duration(milliseconds: 400),
    curve: Curves.easeOut,
    builder: (_, atual, _) =>
        Text('${atual.toStringAsFixed(1)}%', style: Fontes.valor(tamanho, cor)),
  );
}

class Pilula extends StatelessWidget {
  const Pilula({
    required this.rotulo,
    required this.selecionada,
    required this.aoTocar,
    this.cor,
    this.icone,
    super.key,
  });

  final String rotulo;
  final bool selecionada;
  final VoidCallback aoTocar;

  final Color? cor;
  final IconData? icone;

  @override
  Widget build(BuildContext context) {
    final destaque = cor ?? Cores.verde;
    final conteudo = selecionada ? Colors.white : Cores.textoSecundario;

    return GestureDetector(
      onTap: aoTocar,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(
          horizontal: Espaco.m - 2,
          vertical: Espaco.p - 1,
        ),
        decoration: BoxDecoration(
          color: selecionada ? destaque : Cores.superficie,
          borderRadius: BorderRadius.circular(Raio.pilula),
          border: Border.all(color: selecionada ? destaque : Cores.borda),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icone != null) ...[
              Icon(icone, size: 14, color: conteudo),
              const SizedBox(width: Espaco.xs + 1),
            ],
            Text(
              rotulo,
              style: Fontes.corpo(conteudo, tamanho: 13).copyWith(
                fontWeight: selecionada ? FontWeight.w500 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
