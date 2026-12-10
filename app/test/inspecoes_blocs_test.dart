import 'dart:typed_data';

import 'package:app/funcionalidades/inspecoes/apresentacao/campo_bloc.dart';
import 'package:app/funcionalidades/inspecoes/apresentacao/formulario_bloc.dart';
import 'package:app/funcionalidades/inspecoes/apresentacao/inspecoes_bloc.dart';
import 'package:app/funcionalidades/inspecoes/dados/camera_do_aparelho.dart';
import 'package:app/funcionalidades/inspecoes/dados/gps_do_aparelho.dart';
import 'package:app/funcionalidades/inspecoes/dominio/contratos.dart';
import 'package:app/funcionalidades/monitoramento/dominio/contratos.dart';
import 'package:app/nucleo/falhas.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:compartilhado/modelos.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class LeitorInspecoesFalso extends Mock implements LeitorInspecoes {}

class EscritorInspecoesFalso extends Mock implements EscritorInspecoes {}

class LeitorTelemetriaFalso extends Mock implements LeitorTelemetria {}

class CameraFalsa extends Mock implements CameraDoAparelho {}

class GpsFalso extends Mock implements GpsDoAparelho {}

final fotoDeCampo =
    FotoLocal(bytes: Uint8List.fromList([1, 2, 3]), tipo: 'image/jpeg');

final telemetria = Telemetria(
  reservatorio: const Reservatorio(
      nivel: 70, capacidadeLitros: 50000, bloqueioAtivo: false),
  talhoes: const [
    Talhao(id: 't1', nome: 'Talhão Norte', cultura: 'Laranja', umidade: 60),
    Talhao(id: 't2', nome: 'Talhão Leste', cultura: 'Limão', umidade: 40),
  ],
  bombas: const [Bomba(id: 'b1', talhaoId: 't1', ligada: false)],
  hora: DateTime(2026, 12, 10, 12),
);

Inspecao inspecao({
  String id = 'i1',
  String talhaoId = 't1',
  Severidade severidade = Severidade.normal,
  String observacao = 'Folhas sadias no talhão.',
  DateTime? dataHora,
}) =>
    Inspecao(
      id: id,
      talhaoId: talhaoId,
      dataHora: dataHora ?? DateTime(2026, 12, 5, 8, 30),
      severidade: severidade,
      observacao: observacao,
    );

void main() {
  late LeitorInspecoesFalso leitor;
  late EscritorInspecoesFalso escritor;
  late LeitorTelemetriaFalso fazenda;
  late CameraFalsa camera;
  late GpsFalso gps;

  setUpAll(() {
    registerFallbackValue(const FiltroInspecoes());
    registerFallbackValue(inspecao());
    registerFallbackValue(OrigemFoto.camera);
    registerFallbackValue(fotoDeCampo);
  });

  setUp(() {
    leitor = LeitorInspecoesFalso();
    escritor = EscritorInspecoesFalso();
    fazenda = LeitorTelemetriaFalso();
    camera = CameraFalsa();
    gps = GpsFalso();

    when(() => fazenda.obterTelemetria()).thenAnswer((_) async => telemetria);
  });

  group('listagem de inspecoes', () {
    blocTest<InspecoesBloc, EstadoInspecoes>(
      'L01 abertura carrega os talhoes e a lista do servidor',
      build: () {
        when(() => leitor.obterInspecoes(any()))
            .thenAnswer((_) async => [inspecao()]);
        return InspecoesBloc(leitor, fazenda);
      },
      act: (bloc) => bloc.add(const InspecoesAbertas()),
      expect: () => [
        isA<InspecoesCarregando>()
            .having((e) => e.talhoes, 'talhoes', hasLength(2)),
        isA<InspecoesCarregando>(),
        isA<InspecoesCarregadas>()
            .having((e) => e.inspecoes, 'inspecoes', hasLength(1))
            .having((e) => e.talhoes, 'talhoes', hasLength(2)),
      ],
    );

    blocTest<InspecoesBloc, EstadoInspecoes>(
      'L02 lista vazia e estado carregado, nao erro',
      build: () {
        when(() => leitor.obterInspecoes(any())).thenAnswer((_) async => []);
        return InspecoesBloc(leitor, fazenda);
      },
      act: (bloc) => bloc.add(const InspecoesAbertas()),
      expect: () => [
        isA<InspecoesCarregando>(),
        isA<InspecoesCarregando>(),
        isA<InspecoesCarregadas>().having((e) => e.vazia, 'vazia', isTrue),
      ],
    );

    blocTest<InspecoesBloc, EstadoInspecoes>(
      'L03 servidor fora do ar vira estado de erro com a mensagem original',
      build: () {
        when(() => leitor.obterInspecoes(any()))
            .thenThrow(const FalhaComunicacao('Servidor inacessível.'));
        return InspecoesBloc(leitor, fazenda);
      },
      act: (bloc) => bloc.add(const InspecoesAbertas()),
      expect: () => [
        isA<InspecoesCarregando>(),
        isA<InspecoesCarregando>(),
        isA<InspecoesFalharam>()
            .having((e) => e.mensagem, 'mensagem', 'Servidor inacessível.'),
      ],
    );
  });

  group('filtro aplicado no servidor', () {
    blocTest<InspecoesBloc, EstadoInspecoes>(
      'L04 filtro por severidade vai como parametro para o leitor',
      build: () {
        when(() => leitor.obterInspecoes(any()))
            .thenAnswer((_) async => [inspecao(severidade: Severidade.critica)]);
        return InspecoesBloc(leitor, fazenda);
      },
      act: (bloc) => bloc.add(const FiltroInspecaoAplicado(
          FiltroInspecoes(severidade: Severidade.critica))),
      verify: (_) {
        final filtro = verify(() => leitor.obterInspecoes(captureAny()))
            .captured
            .single as FiltroInspecoes;
        expect(filtro.severidade, Severidade.critica);
      },
    );

    blocTest<InspecoesBloc, EstadoInspecoes>(
      'L05 filtro por talhao e periodo chega inteiro ao leitor',
      build: () {
        when(() => leitor.obterInspecoes(any())).thenAnswer((_) async => []);
        return InspecoesBloc(leitor, fazenda);
      },
      act: (bloc) => bloc.add(FiltroInspecaoAplicado(FiltroInspecoes(
        talhaoId: 't2',
        de: DateTime(2026, 12, 1),
        ate: DateTime(2026, 12, 9),
      ))),
      verify: (_) {
        final filtro = verify(() => leitor.obterInspecoes(captureAny()))
            .captured
            .single as FiltroInspecoes;
        expect(filtro.talhaoId, 't2');
        expect(filtro.de, DateTime(2026, 12, 1));
        expect(filtro.ate, DateTime(2026, 12, 9));
      },
    );

    blocTest<InspecoesBloc, EstadoInspecoes>(
      'L06 o filtro sobrevive ao estado de carregando e ao resultado',
      build: () {
        when(() => leitor.obterInspecoes(any())).thenAnswer((_) async => []);
        return InspecoesBloc(leitor, fazenda);
      },
      act: (bloc) => bloc.add(const FiltroInspecaoAplicado(
          FiltroInspecoes(talhaoId: 't1', severidade: Severidade.atencao))),
      expect: () => [
        isA<InspecoesCarregando>()
            .having((e) => e.filtro.talhaoId, 'talhao no filtro', 't1'),
        isA<InspecoesCarregadas>()
            .having((e) => e.filtro.severidade, 'severidade no filtro',
                Severidade.atencao),
      ],
    );

    blocTest<InspecoesBloc, EstadoInspecoes>(
      'L07 limpar o filtro recarrega sem nenhum parametro',
      build: () {
        when(() => leitor.obterInspecoes(any()))
            .thenAnswer((_) async => [inspecao()]);
        return InspecoesBloc(leitor, fazenda);
      },
      seed: () => const InspecoesCarregadas([],
          filtro: FiltroInspecoes(talhaoId: 't1')),
      act: (bloc) => bloc.add(const FiltroInspecaoLimpo()),
      verify: (_) {
        final filtro = verify(() => leitor.obterInspecoes(captureAny()))
            .captured
            .single as FiltroInspecoes;
        expect(filtro.vazio, isTrue);
      },
    );

    blocTest<InspecoesBloc, EstadoInspecoes>(
      'L08 recarga manual repete o filtro que estava valendo',
      build: () {
        when(() => leitor.obterInspecoes(any())).thenAnswer((_) async => []);
        return InspecoesBloc(leitor, fazenda);
      },
      seed: () => const InspecoesCarregadas([],
          filtro: FiltroInspecoes(severidade: Severidade.critica)),
      act: (bloc) => bloc.add(const ListaRecarregada()),
      verify: (_) {
        final filtro = verify(() => leitor.obterInspecoes(captureAny()))
            .captured
            .single as FiltroInspecoes;
        expect(filtro.severidade, Severidade.critica);
      },
    );
  });

  group('cadastro e edicao', () {
    blocTest<FormularioBloc, EstadoFormulario>(
      'F01 cadastro valido envia para o servidor e volta salvo',
      build: () {
        when(() => escritor.cadastrarInspecao(any()))
            .thenAnswer((_) async => inspecao(id: 'gerado-pelo-servidor'));
        return FormularioBloc(escritor);
      },
      act: (bloc) => bloc.add(SalvamentoSolicitado(inspecao(id: ''))),
      expect: () => [
        isA<FormularioEnviando>(),
        isA<FormularioSalvo>()
            .having((e) => e.cadastrada, 'cadastrada', isTrue)
            .having((e) => e.inspecao.id, 'id do servidor',
                'gerado-pelo-servidor'),
      ],
      verify: (_) {
        verify(() => escritor.cadastrarInspecao(any())).called(1);
        verifyNever(() => escritor.atualizarInspecao(any()));
      },
    );

    blocTest<FormularioBloc, EstadoFormulario>(
      'F02 inspecao com id segue para atualizacao, nao para cadastro',
      build: () {
        when(() => escritor.atualizarInspecao(any()))
            .thenAnswer((_) async => inspecao(observacao: 'Texto novo aqui.'));
        return FormularioBloc(escritor);
      },
      act: (bloc) =>
          bloc.add(SalvamentoSolicitado(inspecao(observacao: 'Texto novo.'))),
      expect: () => [
        isA<FormularioEnviando>(),
        isA<FormularioSalvo>()
            .having((e) => e.cadastrada, 'cadastrada', isFalse),
      ],
      verify: (_) {
        verify(() => escritor.atualizarInspecao(any())).called(1);
        verifyNever(() => escritor.cadastrarInspecao(any()));
      },
    );

    blocTest<FormularioBloc, EstadoFormulario>(
      'F03 observacao curta e recusada antes de chamar o servidor',
      build: () => FormularioBloc(escritor),
      act: (bloc) => bloc.add(SalvamentoSolicitado(inspecao(observacao: 'ok'))),
      expect: () => [isA<FormularioInvalido>()],
      verify: (_) {
        verifyNever(() => escritor.cadastrarInspecao(any()));
        verifyNever(() => escritor.atualizarInspecao(any()));
      },
    );

    blocTest<FormularioBloc, EstadoFormulario>(
      'F04 inspecao sem talhao e recusada antes de chamar o servidor',
      build: () => FormularioBloc(escritor),
      act: (bloc) => bloc.add(SalvamentoSolicitado(inspecao(talhaoId: ''))),
      expect: () => [
        isA<FormularioInvalido>()
            .having((e) => e.mensagem, 'mensagem', contains('talhão')),
      ],
      verify: (_) => verifyNever(() => escritor.cadastrarInspecao(any())),
    );

    blocTest<FormularioBloc, EstadoFormulario>(
      'F05 data no futuro e recusada',
      build: () => FormularioBloc(escritor),
      act: (bloc) => bloc.add(SalvamentoSolicitado(
          inspecao(dataHora: DateTime.now().add(const Duration(days: 2))))),
      expect: () => [
        isA<FormularioInvalido>()
            .having((e) => e.mensagem, 'mensagem', contains('futuro')),
      ],
    );

    blocTest<FormularioBloc, EstadoFormulario>(
      'F06 servidor fora do ar vira falha, com a mensagem original',
      build: () {
        when(() => escritor.cadastrarInspecao(any()))
            .thenThrow(const FalhaComunicacao('Servidor inacessível.'));
        return FormularioBloc(escritor);
      },
      act: (bloc) => bloc.add(SalvamentoSolicitado(inspecao(id: ''))),
      expect: () => [
        isA<FormularioEnviando>(),
        isA<FormularioFalhou>()
            .having((e) => e.mensagem, 'mensagem', 'Servidor inacessível.'),
      ],
    );
  });

  group('recursos do aparelho no formulario', () {
    blocTest<CampoBloc, EstadoCampo>(
      'R01 coordenada capturada entra no estado do formulario',
      build: () {
        when(() => gps.atual())
            .thenAnswer((_) async => const Coordenada(-1.4558, -48.5016));
        return CampoBloc(camera, gps);
      },
      act: (bloc) => bloc.add(const CoordenadaPedida()),
      expect: () => [
        isA<EstadoCampo>()
            .having((e) => e.capturandoCoordenada, 'capturando', isTrue),
        isA<EstadoCampo>()
            .having((e) => e.capturandoCoordenada, 'capturando', isFalse)
            .having((e) => e.coordenada?.latitude, 'latitude', -1.4558)
            .having((e) => e.coordenada?.longitude, 'longitude', -48.5016),
      ],
    );

    blocTest<CampoBloc, EstadoCampo>(
      'R02 GPS negado vira aviso, e a inspecao segue sem coordenada',
      build: () {
        when(() => gps.atual())
            .thenThrow(const FalhaRecurso('Sem permissão de localização.'));
        return CampoBloc(camera, gps);
      },
      act: (bloc) => bloc.add(const CoordenadaPedida()),
      expect: () => [
        isA<EstadoCampo>(),
        isA<EstadoCampo>()
            .having((e) => e.coordenada, 'coordenada', isNull)
            .having((e) => e.capturandoCoordenada, 'capturando', isFalse)
            .having((e) => e.avisoCoordenada, 'aviso',
                'Sem permissão de localização.'),
      ],
    );

    blocTest<CampoBloc, EstadoCampo>(
      'R03 tentar de novo depois da falha limpa o aviso antigo',
      build: () {
        when(() => gps.atual())
            .thenAnswer((_) async => const Coordenada(-1.1, -48.2));
        return CampoBloc(camera, gps);
      },
      seed: () => const EstadoCampo(avisoCoordenada: 'Falhou antes.'),
      act: (bloc) => bloc.add(const CoordenadaPedida()),
      expect: () => [
        isA<EstadoCampo>().having((e) => e.avisoCoordenada, 'aviso', isNull),
        isA<EstadoCampo>()
            .having((e) => e.coordenada, 'coordenada', isNotNull)
            .having((e) => e.avisoCoordenada, 'aviso', isNull),
      ],
    );

    blocTest<CampoBloc, EstadoCampo>(
      'R04 foto escolhida entra no estado',
      build: () {
        when(() => camera.escolher(any())).thenAnswer((_) async => fotoDeCampo);
        return CampoBloc(camera, gps);
      },
      act: (bloc) => bloc.add(const FotoPedida(OrigemFoto.camera)),
      expect: () => [
        isA<EstadoCampo>().having((e) => e.foto?.bytes, 'bytes', [1, 2, 3]),
      ],
      verify: (_) =>
          verify(() => camera.escolher(OrigemFoto.camera)).called(1),
    );

    blocTest<CampoBloc, EstadoCampo>(
      'R05 camera negada vira aviso, e a inspecao segue sem foto',
      build: () {
        when(() => camera.escolher(any()))
            .thenThrow(const FalhaRecurso('Sem acesso à câmera.'));
        return CampoBloc(camera, gps);
      },
      act: (bloc) => bloc.add(const FotoPedida(OrigemFoto.camera)),
      expect: () => [
        isA<EstadoCampo>()
            .having((e) => e.foto, 'foto', isNull)
            .having((e) => e.avisoFoto, 'aviso', 'Sem acesso à câmera.'),
      ],
    );

    blocTest<CampoBloc, EstadoCampo>(
      'R06 operador que desiste da camera nao muda nada',
      build: () {
        when(() => camera.escolher(any())).thenAnswer((_) async => null);
        return CampoBloc(camera, gps);
      },
      act: (bloc) => bloc.add(const FotoPedida(OrigemFoto.galeria)),
      expect: () => <EstadoCampo>[],
    );

    blocTest<CampoBloc, EstadoCampo>(
      'R07 remover a foto limpa o estado',
      build: () => CampoBloc(camera, gps),
      seed: () => EstadoCampo(foto: fotoDeCampo),
      act: (bloc) => bloc.add(const FotoDescartada()),
      expect: () => [isA<EstadoCampo>().having((e) => e.foto, 'foto', isNull)],
    );
  });

  group('foto junto do salvamento', () {
    blocTest<FormularioBloc, EstadoFormulario>(
      'R08 a foto sobe com o id que o servidor devolveu, nao com o id vazio',
      build: () {
        when(() => escritor.cadastrarInspecao(any()))
            .thenAnswer((_) async => inspecao(id: 'id-do-servidor'));
        when(() => escritor.enviarFoto(any(), any())).thenAnswer((_) async =>
            inspecao(id: 'id-do-servidor').copiarCom(caminhoFoto: 'f.jpg'));
        return FormularioBloc(escritor);
      },
      act: (bloc) => bloc
          .add(SalvamentoSolicitado(inspecao(id: ''), foto: fotoDeCampo)),
      expect: () => [
        isA<FormularioEnviando>(),
        isA<FormularioSalvo>()
            .having((e) => e.inspecao.caminhoFoto, 'caminho da foto', 'f.jpg')
            .having((e) => e.avisoFoto, 'aviso', isNull),
      ],
      verify: (_) =>
          verify(() => escritor.enviarFoto('id-do-servidor', fotoDeCampo))
              .called(1),
    );

    blocTest<FormularioBloc, EstadoFormulario>(
      'R09 inspecao sem foto nao chama a rota de foto',
      build: () {
        when(() => escritor.cadastrarInspecao(any()))
            .thenAnswer((_) async => inspecao());
        return FormularioBloc(escritor);
      },
      act: (bloc) => bloc.add(SalvamentoSolicitado(inspecao(id: ''))),
      verify: (_) => verifyNever(() => escritor.enviarFoto(any(), any())),
    );

    blocTest<FormularioBloc, EstadoFormulario>(
      'R10 foto que nao sobe nao perde a inspecao ja salva',
      build: () {
        when(() => escritor.cadastrarInspecao(any()))
            .thenAnswer((_) async => inspecao(id: 'id-do-servidor'));
        when(() => escritor.enviarFoto(any(), any()))
            .thenThrow(const FalhaComunicacao('Servidor inacessível.'));
        return FormularioBloc(escritor);
      },
      act: (bloc) => bloc
          .add(SalvamentoSolicitado(inspecao(id: ''), foto: fotoDeCampo)),
      expect: () => [
        isA<FormularioEnviando>(),
        isA<FormularioSalvo>()
            .having((e) => e.inspecao.id, 'inspecao salva', 'id-do-servidor')
            .having((e) => e.avisoFoto, 'aviso', contains('foto não subiu')),
      ],
    );
  });
}
