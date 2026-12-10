library;

import 'dart:math' as math;

enum Faixa { verde, amarelo, vermelho }

enum Origem { operador, sistema }

enum Severidade { normal, atencao, critica }

enum TipoEvento {
  irrigacaoIniciada,
  irrigacaoEncerrada,
  bloqueioAtivado,
  bloqueioLiberado,
  comandoAceito,
  comandoRecusado,
  alertaDesperdicio,
  chuvaIniciada,
  chuvaEncerrada,
  simulacaoReiniciada,
  velocidadeAlterada,
  simulacaoPausada,
}

class Limiares {

  static const double umidadeCritica = 25;

  static const double umidadeSegura = 45;

  static const double umidadeAtencao = 35;

  static const double reservatorioCritico = 15;

  static const double reservatorioSeguro = 25;

  static const double reservatorioAtencao = 40;

  static const double quedaUmidadePorTick = 1.2;

  static const double ganhoUmidadePorTick = 3.0;

  static const double consumoPorBombaPorTick = 0.40;

  static const double recargaSolarPico = 1.5;

  static const double horasPorTick = 0.25;

  static const double amanhecer = 6;
  static const double anoitecer = 18;

  static const double ganhoChuvaPorTick = 1.5;

  static const double captacaoChuvaPorTick = 1.2;

  static const double tetoChuvaReservatorio = 70;
}

double fatorSolar(double hora) {
  if (hora <= Limiares.amanhecer || hora >= Limiares.anoitecer) return 0;
  return math.sin(math.pi *
      (hora - Limiares.amanhecer) /
      (Limiares.anoitecer - Limiares.amanhecer));
}

double _limitar(double v) => v < 0 ? 0 : (v > 100 ? 100 : v);

class Talhao {
  const Talhao({
    required this.id,
    required this.nome,
    required this.cultura,
    required this.umidade,
  });

  final String id;
  final String nome;
  final String cultura;

  final double umidade;

  Faixa get faixa => umidade < Limiares.umidadeCritica
      ? Faixa.vermelho
      : umidade < Limiares.umidadeAtencao
          ? Faixa.amarelo
          : Faixa.verde;

  Talhao copiarCom({double? umidade}) => Talhao(
        id: id,
        nome: nome,
        cultura: cultura,
        umidade: _limitar(umidade ?? this.umidade),
      );

  factory Talhao.fromJson(Map<String, dynamic> json) => Talhao(
        id: json['id'] as String,
        nome: json['nome'] as String,
        cultura: json['cultura'] as String,
        umidade: (json['umidade'] as num).toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'nome': nome,
        'cultura': cultura,
        'umidade': umidade,
        'faixa': faixa.name,
      };
}

class Bomba {
  const Bomba({
    required this.id,
    required this.talhaoId,
    required this.ligada,
    this.origemUltimoAcionamento,
  });

  final String id;
  final String talhaoId;
  final bool ligada;

  final Origem? origemUltimoAcionamento;

  Bomba copiarCom({bool? ligada, Origem? origemUltimoAcionamento}) => Bomba(
        id: id,
        talhaoId: talhaoId,
        ligada: ligada ?? this.ligada,
        origemUltimoAcionamento:
            origemUltimoAcionamento ?? this.origemUltimoAcionamento,
      );

  factory Bomba.fromJson(Map<String, dynamic> json) => Bomba(
        id: json['id'] as String,
        talhaoId: json['talhaoId'] as String,
        ligada: json['ligada'] as bool,
        origemUltimoAcionamento: json['origemUltimoAcionamento'] == null
            ? null
            : Origem.values.byName(json['origemUltimoAcionamento'] as String),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'talhaoId': talhaoId,
        'ligada': ligada,
        'origemUltimoAcionamento': origemUltimoAcionamento?.name,
      };
}

class Reservatorio {
  const Reservatorio({
    required this.nivel,
    required this.capacidadeLitros,
    required this.bloqueioAtivo,
  });

  final double nivel;
  final double capacidadeLitros;

  final bool bloqueioAtivo;

  Faixa get faixa => nivel < Limiares.reservatorioCritico
      ? Faixa.vermelho
      : nivel < Limiares.reservatorioAtencao
          ? Faixa.amarelo
          : Faixa.verde;

  Reservatorio copiarCom({double? nivel, bool? bloqueioAtivo}) => Reservatorio(
        nivel: _limitar(nivel ?? this.nivel),
        capacidadeLitros: capacidadeLitros,
        bloqueioAtivo: bloqueioAtivo ?? this.bloqueioAtivo,
      );

  factory Reservatorio.fromJson(Map<String, dynamic> json) => Reservatorio(
        nivel: (json['nivel'] as num).toDouble(),
        capacidadeLitros: (json['capacidadeLitros'] as num).toDouble(),
        bloqueioAtivo: json['bloqueioAtivo'] as bool,
      );

  Map<String, dynamic> toJson() => {
        'nivel': nivel,
        'capacidadeLitros': capacidadeLitros,
        'bloqueioAtivo': bloqueioAtivo,
        'faixa': faixa.name,
      };
}

class Evento {
  const Evento({
    required this.hora,
    required this.tipo,
    required this.origem,
    required this.descricao,
    required this.motivo,
  });

  final DateTime hora;
  final TipoEvento tipo;
  final Origem origem;
  final String descricao;
  final String motivo;

  factory Evento.fromJson(Map<String, dynamic> json) => Evento(
        hora: DateTime.parse(json['hora'] as String),
        tipo: TipoEvento.values.byName(json['tipo'] as String),
        origem: Origem.values.byName(json['origem'] as String),
        descricao: json['descricao'] as String,
        motivo: json['motivo'] as String,
      );

  Map<String, dynamic> toJson() => {
        'hora': hora.toIso8601String(),
        'tipo': tipo.name,
        'origem': origem.name,
        'descricao': descricao,
        'motivo': motivo,
      };
}

class Telemetria {
  const Telemetria({
    required this.reservatorio,
    required this.talhoes,
    required this.bombas,
    required this.hora,
    this.horaSimulada = Limiares.amanhecer,
    this.chovendo = false,
  });

  final Reservatorio reservatorio;
  final List<Talhao> talhoes;
  final List<Bomba> bombas;

  final DateTime hora;

  final double horaSimulada;

  double get fatorSolarAtual => fatorSolar(horaSimulada);

  final bool chovendo;

  Bomba bombaDo(String talhaoId) =>
      bombas.firstWhere((b) => b.talhaoId == talhaoId);

  Telemetria copiarCom({
    Reservatorio? reservatorio,
    List<Talhao>? talhoes,
    List<Bomba>? bombas,
    DateTime? hora,
    double? horaSimulada,
    bool? chovendo,
  }) =>
      Telemetria(
        reservatorio: reservatorio ?? this.reservatorio,
        talhoes: talhoes ?? this.talhoes,
        bombas: bombas ?? this.bombas,
        hora: hora ?? this.hora,
        horaSimulada: horaSimulada ?? this.horaSimulada,
        chovendo: chovendo ?? this.chovendo,
      );

  factory Telemetria.fromJson(Map<String, dynamic> json) => Telemetria(
        reservatorio:
            Reservatorio.fromJson(json['reservatorio'] as Map<String, dynamic>),
        talhoes: (json['talhoes'] as List)
            .map((e) => Talhao.fromJson(e as Map<String, dynamic>))
            .toList(),
        bombas: (json['bombas'] as List)
            .map((e) => Bomba.fromJson(e as Map<String, dynamic>))
            .toList(),
        hora: DateTime.parse(json['hora'] as String),
        horaSimulada: (json['horaSimulada'] as num?)?.toDouble() ??
            Limiares.amanhecer,
        chovendo: json['chovendo'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'reservatorio': reservatorio.toJson(),
        'talhoes': talhoes.map((e) => e.toJson()).toList(),
        'bombas': bombas.map((e) => e.toJson()).toList(),
        'hora': hora.toIso8601String(),
        'horaSimulada': horaSimulada,
        'fatorSolar': fatorSolarAtual,
        'chovendo': chovendo,
      };
}

class Inspecao {
  const Inspecao({
    required this.id,
    required this.talhaoId,
    required this.dataHora,
    required this.severidade,
    required this.observacao,
    this.latitude,
    this.longitude,
    this.caminhoFoto,
  });

  final String id;
  final String talhaoId;

  final DateTime dataHora;

  final Severidade severidade;
  final String observacao;

  final double? latitude;
  final double? longitude;

  final String? caminhoFoto;

  bool get temLocalizacao => latitude != null && longitude != null;

  Inspecao copiarCom({
    double? latitude,
    double? longitude,
    String? caminhoFoto,
  }) =>
      Inspecao(
        id: id,
        talhaoId: talhaoId,
        dataHora: dataHora,
        severidade: severidade,
        observacao: observacao,
        latitude: latitude ?? this.latitude,
        longitude: longitude ?? this.longitude,
        caminhoFoto: caminhoFoto ?? this.caminhoFoto,
      );

  factory Inspecao.fromJson(Map<String, dynamic> json) => Inspecao(
        id: json['id'] as String,
        talhaoId: json['talhaoId'] as String,
        dataHora: DateTime.parse(json['dataHora'] as String),
        severidade: Severidade.values.byName(json['severidade'] as String),
        observacao: json['observacao'] as String,
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        caminhoFoto: json['caminhoFoto'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'talhaoId': talhaoId,
        'dataHora': dataHora.toIso8601String(),
        'severidade': severidade.name,
        'observacao': observacao,
        'latitude': latitude,
        'longitude': longitude,
        'caminhoFoto': caminhoFoto,
      };
}

class HoraPrevista {
  const HoraPrevista({
    required this.hora,
    required this.precipitacao,
    required this.chanceChuva,
    required this.temperatura,
  });

  final DateTime hora;

  final double precipitacao;

  final int chanceChuva;

  final double temperatura;

  bool get chuvaSignificativa =>
      precipitacao >= Previsao.chuvaSignificativaMm ||
      chanceChuva >= Previsao.chanceAlta;

  factory HoraPrevista.fromJson(Map<String, dynamic> json) => HoraPrevista(
        hora: DateTime.parse(json['hora'] as String),
        precipitacao: (json['precipitacao'] as num).toDouble(),
        chanceChuva: (json['chanceChuva'] as num).toInt(),
        temperatura: (json['temperatura'] as num).toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'hora': hora.toIso8601String(),
        'precipitacao': precipitacao,
        'chanceChuva': chanceChuva,
        'temperatura': temperatura,
      };
}

class Previsao {
  const Previsao({
    required this.temperatura,
    required this.precipitacaoAtual,
    required this.horas,
    required this.atualizadaEm,
    this.local = 'Capitão Poço, PA',
  });

  static const double chuvaSignificativaMm = 2;

  static const int chanceAlta = 60;

  static const int horasDeAviso = 6;

  final double temperatura;

  final double precipitacaoAtual;

  final List<HoraPrevista> horas;

  final DateTime atualizadaEm;

  final String local;

  bool get chovendoAgora => precipitacaoAtual > 0;

  List<HoraPrevista> get proximasHoras => horas.take(horasDeAviso).toList();

  HoraPrevista? get proximaChuva {
    for (final hora in proximasHoras) {
      if (hora.chuvaSignificativa) return hora;
    }
    return null;
  }

  int get maiorChance => proximasHoras.isEmpty
      ? 0
      : proximasHoras
          .map((h) => h.chanceChuva)
          .reduce((a, b) => a > b ? a : b);

  double get chuvaPrevistaMm => proximasHoras.fold(
        0,
        (total, hora) => total + hora.precipitacao,
      );

  bool get valeAdiarIrrigacao => proximaChuva != null;

  factory Previsao.fromJson(Map<String, dynamic> json) => Previsao(
        temperatura: (json['temperatura'] as num).toDouble(),
        precipitacaoAtual: (json['precipitacaoAtual'] as num).toDouble(),
        horas: (json['horas'] as List)
            .map((h) => HoraPrevista.fromJson(h as Map<String, dynamic>))
            .toList(),
        atualizadaEm: DateTime.parse(json['atualizadaEm'] as String),
        local: json['local'] as String? ?? 'Capitão Poço, PA',
      );

  Map<String, dynamic> toJson() => {
        'temperatura': temperatura,
        'precipitacaoAtual': precipitacaoAtual,
        'horas': horas.map((h) => h.toJson()).toList(),
        'atualizadaEm': atualizadaEm.toIso8601String(),
        'local': local,
        'valeAdiarIrrigacao': valeAdiarIrrigacao,
      };
}

class CulturaProduzida {
  const CulturaProduzida({
    required this.produto,
    this.toneladas,
    this.areaColhidaHa,
    this.rendimentoKgPorHa,
  });

  final String produto;

  final double? toneladas;
  final double? areaColhidaHa;
  final double? rendimentoKgPorHa;

  bool get temDado =>
      toneladas != null || areaColhidaHa != null || rendimentoKgPorHa != null;

  factory CulturaProduzida.fromJson(Map<String, dynamic> json) =>
      CulturaProduzida(
        produto: json['produto'] as String,
        toneladas: (json['toneladas'] as num?)?.toDouble(),
        areaColhidaHa: (json['areaColhidaHa'] as num?)?.toDouble(),
        rendimentoKgPorHa: (json['rendimentoKgPorHa'] as num?)?.toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'produto': produto,
        'toneladas': toneladas,
        'areaColhidaHa': areaColhidaHa,
        'rendimentoKgPorHa': rendimentoKgPorHa,
      };
}

class ProducaoMunicipal {
  const ProducaoMunicipal({
    required this.municipio,
    required this.ano,
    required this.culturas,
    required this.atualizadaEm,
  });

  static const String fonte = 'IBGE, Produção Agrícola Municipal';

  static const String detalheDaFonte = 'SIDRA, tabela 5457';

  final String municipio;
  final int ano;
  final List<CulturaProduzida> culturas;
  final DateTime atualizadaEm;

  bool get temAlgumDado => culturas.any((cultura) => cultura.temDado);

  factory ProducaoMunicipal.fromJson(Map<String, dynamic> json) =>
      ProducaoMunicipal(
        municipio: json['municipio'] as String,
        ano: json['ano'] as int,
        culturas: (json['culturas'] as List)
            .map((c) => CulturaProduzida.fromJson(c as Map<String, dynamic>))
            .toList(),
        atualizadaEm: DateTime.parse(json['atualizadaEm'] as String),
      );

  Map<String, dynamic> toJson() => {
        'municipio': municipio,
        'ano': ano,
        'culturas': [for (final cultura in culturas) cultura.toJson()],
        'atualizadaEm': atualizadaEm.toIso8601String(),
        'fonte': fonte,
        'detalheDaFonte': detalheDaFonte,
      };
}
