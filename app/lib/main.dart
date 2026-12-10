import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'funcionalidades/eventos/apresentacao/eventos_bloc.dart';
import 'funcionalidades/eventos/apresentacao/tela_eventos.dart';
import 'funcionalidades/inspecoes/apresentacao/campo_bloc.dart';
import 'funcionalidades/inspecoes/apresentacao/formulario_bloc.dart';
import 'funcionalidades/inspecoes/apresentacao/inspecoes_bloc.dart';
import 'funcionalidades/inspecoes/apresentacao/tela_formulario_inspecao.dart';
import 'funcionalidades/inspecoes/apresentacao/tela_inspecoes.dart';
import 'funcionalidades/monitoramento/apresentacao/comando_bloc.dart';
import 'funcionalidades/monitoramento/apresentacao/tela_monitoramento.dart';
import 'funcionalidades/monitoramento/apresentacao/previsao_bloc.dart';
import 'funcionalidades/monitoramento/apresentacao/producao_bloc.dart';
import 'funcionalidades/monitoramento/apresentacao/telemetria_bloc.dart';
import 'nucleo/injecao.dart';
import 'nucleo/notificacoes.dart';
import 'nucleo/tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registrarDependencias();

  await servicos<Notificador>().preparar();

  runApp(
    MaterialApp(
      title: 'BioSolar Citrus',
      debugShowCheckedModeBanner: false,
      theme: construirTema(),
      initialRoute: '/',
      routes: {
        '/': (_) => MultiBlocProvider(
          providers: [
            BlocProvider(
              create: (_) =>
                  servicos<TelemetriaBloc>()
                    ..add(const MonitoramentoIniciado()),
            ),
            BlocProvider(create: (_) => servicos<ComandoBloc>()),
            BlocProvider(
              create: (_) =>
                  servicos<PrevisaoBloc>()..add(const PrevisaoAberta()),
            ),
            BlocProvider(
              create: (_) =>
                  servicos<ProducaoBloc>()..add(const ProducaoPedida()),
            ),
          ],
          child: const TelaMonitoramento(),
        ),
        TelaEventos.rota: (_) => BlocProvider(
          create: (_) => servicos<EventosBloc>()..add(const HistoricoAberto()),
          child: const TelaEventos(),
        ),
        TelaInspecoes.rota: (_) => BlocProvider(
          create: (_) =>
              servicos<InspecoesBloc>()..add(const InspecoesAbertas()),
          child: const TelaInspecoes(),
        ),
        TelaFormularioInspecao.rota: (contexto) => MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => servicos<FormularioBloc>()),
            BlocProvider(create: (_) => servicos<CampoBloc>()),
          ],
          child: TelaFormularioInspecao(
            argumentos: ModalRoute.of(contexto)!.settings.arguments
                as ArgumentosFormulario,
          ),
        ),
      },
    ),
  );
}
