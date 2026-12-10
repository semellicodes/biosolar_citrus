import 'dart:async';

import 'package:app/funcionalidades/monitoramento/apresentacao/comando_bloc.dart';
import 'package:app/funcionalidades/monitoramento/dados/canal_fazenda.dart';
import 'package:app/funcionalidades/monitoramento/apresentacao/previsao_bloc.dart';
import 'package:app/funcionalidades/monitoramento/apresentacao/producao_bloc.dart';
import 'package:app/funcionalidades/monitoramento/apresentacao/telemetria_bloc.dart';
import 'package:app/funcionalidades/monitoramento/dominio/contratos.dart';
import 'package:app/nucleo/falhas.dart';
import 'package:app/nucleo/notificacoes.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:compartilhado/modelos.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class FonteFalsa implements FonteTelemetria {
  final controlador = StreamController<Telemetria>.broadcast();
  var conectou = false;

  @override
  bool get emTempoReal => true;

  @override
  Stream<Telemetria> get atualizacoes => controlador.stream;

  @override
  void conectar() => conectou = true;

  @override
  Future<void> encerrar() => controlador.close();
}

class EmissorFalso extends Mock implements EmissorComando {}

class NotificadorFalso extends Mock implements Notificador {}

class LeitorPrevisaoFalso extends Mock implements LeitorPrevisao {}

class LeitorProducaoFalso extends Mock implements LeitorProducao {}

ProducaoMunicipal producaoCom({
  double? laranja = 212400,
  double? limao,
}) =>
    ProducaoMunicipal(
      municipio: 'Capitão Poço, PA',
      ano: 2025,
      culturas: [
        CulturaProduzida(
            produto: 'Laranja',
            toneladas: laranja,
            areaColhidaHa: laranja == null ? null : 12000,
            rendimentoKgPorHa: laranja == null ? null : 17700),
        CulturaProduzida(produto: 'Limão', toneladas: limao),
      ],
      atualizadaEm: DateTime(2026, 12, 10),
    );

Previsao previsaoCom({
  double temperatura = 31,
  double chuvaAgora = 0,
  List<double> chuva = const [0, 0, 0],
  List<int> chances = const [10, 20, 15],
}) {
  final inicio = DateTime(2026, 12, 10, 15);
  return Previsao(
    temperatura: temperatura,
    precipitacaoAtual: chuvaAgora,
    horas: [
      for (var i = 0; i < chuva.length; i++)
        HoraPrevista(
          hora: inicio.add(Duration(hours: i)),
          precipitacao: chuva[i],
          chanceChuva: chances[i],
          temperatura: temperatura,
        ),
    ],
    atualizadaEm: inicio,
  );
}

Telemetria comBloqueio(Telemetria base, {required bool ativo, double nivel = 10}) =>
    base.copiarCom(
      reservatorio: base.reservatorio
          .copiarCom(nivel: nivel, bloqueioAtivo: ativo),
    );

final telemetria = Telemetria(
  reservatorio:
      const Reservatorio(nivel: 70, capacidadeLitros: 50000, bloqueioAtivo: false),
  talhoes: const [
    Talhao(id: 't1', nome: 'Norte', cultura: 'Laranja', umidade: 60)
  ],
  bombas: const [Bomba(id: 'b1', talhaoId: 't1', ligada: false)],
  hora: DateTime(2026, 9, 24, 12),
);

Future<void> _inscrever() =>
    Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  late FonteFalsa fonte;
  late EmissorFalso emissor;
  late NotificadorFalso notificador;

  setUp(() {
    fonte = FonteFalsa();
    emissor = EmissorFalso();
    notificador = NotificadorFalso();
    when(() => notificador.avisarBloqueio(any())).thenAnswer((_) async {});
  });

  blocTest<TelemetriaBloc, EstadoTelemetria>(
    'telemetria empurrada pela fonte produz o estado carregado',
    build: () => TelemetriaBloc(fonte, notificador),
    act: (bloc) async {
      bloc.add(const MonitoramentoIniciado());
      await _inscrever();
      fonte.controlador.add(telemetria);
    },
    wait: const Duration(milliseconds: 50),
    expect: () => [isA<TelemetriaCarregada>()],
    verify: (_) => expect(fonte.conectou, isTrue),
  );

  blocTest<TelemetriaBloc, EstadoTelemetria>(
    'perda de contato desconecta sem perder a ultima leitura conhecida',
    build: () => TelemetriaBloc(fonte, notificador),
    seed: () => TelemetriaCarregada(telemetria),
    act: (bloc) async {
      bloc.add(const MonitoramentoIniciado());
      await _inscrever();
      fonte.controlador
          .addError(const FalhaComunicacao('Servidor inacessível.'));
    },
    wait: const Duration(milliseconds: 50),
    expect: () => [
      isA<TelemetriaDesconectada>()
          .having((e) => e.ultima, 'ultima leitura', telemetria)
    ],
  );

  blocTest<TelemetriaBloc, EstadoTelemetria>(
    'depois da queda, a leitura seguinte reconecta a tela sozinha',
    build: () => TelemetriaBloc(fonte, notificador),
    act: (bloc) async {
      bloc.add(const MonitoramentoIniciado());
      await _inscrever();
      fonte.controlador
          .addError(const FalhaComunicacao('Servidor inacessível.'));
      await _inscrever();
      fonte.controlador.add(telemetria);
    },
    wait: const Duration(milliseconds: 50),
    expect: () => [isA<TelemetriaDesconectada>(), isA<TelemetriaCarregada>()],
  );

  blocTest<TelemetriaBloc, EstadoTelemetria>(
    'a virada para bloqueado dispara a notificacao local uma vez',
    build: () => TelemetriaBloc(fonte, notificador),
    act: (bloc) async {
      bloc.add(const MonitoramentoIniciado());
      await _inscrever();
      fonte.controlador.add(comBloqueio(telemetria, ativo: false, nivel: 20));
      await _inscrever();
      fonte.controlador.add(comBloqueio(telemetria, ativo: true, nivel: 12));
    },
    wait: const Duration(milliseconds: 50),
    verify: (_) =>
        verify(() => notificador.avisarBloqueio(12)).called(1),
  );

  blocTest<TelemetriaBloc, EstadoTelemetria>(
    'bloqueio que continua ativo nao notifica a cada ciclo',
    build: () => TelemetriaBloc(fonte, notificador),
    act: (bloc) async {
      bloc.add(const MonitoramentoIniciado());
      await _inscrever();
      fonte.controlador.add(comBloqueio(telemetria, ativo: false, nivel: 20));
      await _inscrever();
      fonte.controlador.add(comBloqueio(telemetria, ativo: true, nivel: 12));
      await _inscrever();
      fonte.controlador.add(comBloqueio(telemetria, ativo: true, nivel: 11));
      await _inscrever();
      fonte.controlador.add(comBloqueio(telemetria, ativo: true, nivel: 10));
    },
    wait: const Duration(milliseconds: 60),
    verify: (_) => verify(() => notificador.avisarBloqueio(any())).called(1),
  );

  blocTest<TelemetriaBloc, EstadoTelemetria>(
    'abrir o aplicativo ja bloqueado nao e transicao, entao nao notifica',
    build: () => TelemetriaBloc(fonte, notificador),
    act: (bloc) async {
      bloc.add(const MonitoramentoIniciado());
      await _inscrever();
      fonte.controlador.add(comBloqueio(telemetria, ativo: true, nivel: 9));
    },
    wait: const Duration(milliseconds: 50),
    verify: (_) => verifyNever(() => notificador.avisarBloqueio(any())),
  );

  blocTest<ComandoBloc, EstadoComando>(
    'recusa do servidor vira estado de bloqueio com a mensagem original',
    build: () {
      when(() => emissor.acionarBomba(any(), ligar: any(named: 'ligar')))
          .thenThrow(const FalhaBloqueio('Bloqueio de emergencia ativo.'));
      return ComandoBloc(emissor);
    },
    act: (bloc) =>
        bloc.add(const AcionamentoSolicitado('b1', ligar: true)),
    expect: () => [
      isA<ComandoEnviando>(),
      isA<ComandoRecusado>()
          .having((e) => e.mensagem, 'mensagem', 'Bloqueio de emergencia ativo.')
    ],
  );

  blocTest<ComandoBloc, EstadoComando>(
    'pausa manual pede a interrupção do ciclo ao servidor',
    build: () {
      when(() => emissor.pausarSimulacao()).thenAnswer((_) async {});
      return ComandoBloc(emissor);
    },
    act: (bloc) => bloc.add(const PausaSolicitada()),
    expect: () => [isA<ComandoEnviando>(), isA<SistemaPausado>()],
    verify: (_) => verify(() => emissor.pausarSimulacao()).called(1),
  );

  group('previsao no painel', () {
    late LeitorPrevisaoFalso previsoes;

    setUp(() => previsoes = LeitorPrevisaoFalso());

    blocTest<PrevisaoBloc, EstadoPrevisao>(
      'P01 previsao lida do servidor chega pronta para o painel',
      build: () {
        when(() => previsoes.obterPrevisao())
            .thenAnswer((_) async => previsaoCom(temperatura: 33));
        return PrevisaoBloc(previsoes);
      },
      act: (bloc) => bloc.add(const PrevisaoAberta()),
      wait: const Duration(milliseconds: 20),
      expect: () => [
        isA<PrevisaoPronta>()
            .having((e) => e.previsao.temperatura, 'temperatura', 33)
            .having((e) => e.previsao.valeAdiarIrrigacao, 'adiar', isFalse),
      ],
    );

    blocTest<PrevisaoBloc, EstadoPrevisao>(
      'P02 chuva significativa a caminho recomenda adiar a irrigacao',
      build: () {
        when(() => previsoes.obterPrevisao()).thenAnswer((_) async =>
            previsaoCom(chuva: const [0, 3.2, 0], chances: const [20, 85, 40]));
        return PrevisaoBloc(previsoes);
      },
      act: (bloc) => bloc.add(const PrevisaoAberta()),
      wait: const Duration(milliseconds: 20),
      expect: () => [
        isA<PrevisaoPronta>()
            .having((e) => e.previsao.valeAdiarIrrigacao, 'adiar', isTrue)
            .having((e) => e.previsao.proximaChuva?.chanceChuva, 'chance', 85),
      ],
    );

    blocTest<PrevisaoBloc, EstadoPrevisao>(
      'P03 previsao fora do ar vira indisponivel, sem derrubar o painel',
      build: () {
        when(() => previsoes.obterPrevisao())
            .thenThrow(const FalhaComunicacao('Servidor respondeu 503.'));
        return PrevisaoBloc(previsoes);
      },
      act: (bloc) => bloc.add(const PrevisaoAberta()),
      wait: const Duration(milliseconds: 20),
      expect: () => [
        isA<PrevisaoIndisponivel>().having((e) => e.ultima, 'ultima', isNull),
      ],
    );

    blocTest<PrevisaoBloc, EstadoPrevisao>(
      'P04 queda depois de ler mantem a ultima previsao conhecida',
      build: () {
        when(() => previsoes.obterPrevisao())
            .thenThrow(const FalhaComunicacao('Servidor inacessível.'));
        return PrevisaoBloc(previsoes);
      },
      seed: () => PrevisaoPronta(previsaoCom(temperatura: 29)),
      act: (bloc) => bloc.add(const PrevisaoRecarregada()),
      wait: const Duration(milliseconds: 20),
      expect: () => [
        isA<PrevisaoIndisponivel>()
            .having((e) => e.ultima?.temperatura, 'ultima temperatura', 29),
      ],
    );
  });

  group('producao do municipio no painel', () {
    late LeitorProducaoFalso producoes;

    setUp(() => producoes = LeitorProducaoFalso());

    blocTest<ProducaoBloc, EstadoProducao>(
      'C01 producao do IBGE chega pronta, com ano e culturas',
      build: () {
        when(() => producoes.obterProducao())
            .thenAnswer((_) async => producaoCom());
        return ProducaoBloc(producoes);
      },
      act: (bloc) => bloc.add(const ProducaoPedida()),
      wait: const Duration(milliseconds: 20),
      expect: () => [
        isA<ProducaoPronta>()
            .having((e) => e.producao.ano, 'ano', 2025)
            .having((e) => e.producao.culturas.first.toneladas, 'laranja',
                212400),
      ],
    );

    blocTest<ProducaoBloc, EstadoProducao>(
      'C02 municipio sem dado nenhum some do painel em vez de mostrar vazio',
      build: () {
        when(() => producoes.obterProducao())
            .thenAnswer((_) async => producaoCom(laranja: null));
        return ProducaoBloc(producoes);
      },
      act: (bloc) => bloc.add(const ProducaoPedida()),
      wait: const Duration(milliseconds: 20),
      expect: () => [isA<ProducaoIndisponivel>()],
    );

    blocTest<ProducaoBloc, EstadoProducao>(
      'C03 IBGE fora do ar vira indisponivel, sem derrubar o painel',
      build: () {
        when(() => producoes.obterProducao())
            .thenThrow(const FalhaComunicacao('Servidor respondeu 503.'));
        return ProducaoBloc(producoes);
      },
      act: (bloc) => bloc.add(const ProducaoPedida()),
      wait: const Duration(milliseconds: 20),
      expect: () => [isA<ProducaoIndisponivel>()],
    );
  });

  group('endereco do canal em tempo real', () {
    test('E01 servidor local em http vira ws', () {
      expect(CanalFazenda.enderecoDoCanal('http://localhost:8080').toString(),
          'ws://localhost:8080/stream');
    });

    test('E02 servidor hospedado em https vira wss', () {
      expect(
          CanalFazenda.enderecoDoCanal('https://biosolar.onrender.com')
              .toString(),
          'wss://biosolar.onrender.com/stream');
    });

    test('E03 o http do meio do endereco nao e trocado', () {
      expect(CanalFazenda.enderecoDoCanal('https://painel.com/http').toString(),
          'wss://painel.com/http/stream');
    });
  });
}
