library;

import 'package:get_it/get_it.dart';
import 'package:http/http.dart' as http;

import '../funcionalidades/monitoramento/apresentacao/comando_bloc.dart';
import '../funcionalidades/monitoramento/apresentacao/previsao_bloc.dart';
import '../funcionalidades/monitoramento/apresentacao/producao_bloc.dart';
import '../funcionalidades/monitoramento/apresentacao/telemetria_bloc.dart';
import '../funcionalidades/monitoramento/dados/api_fazenda.dart';
import '../funcionalidades/monitoramento/dados/canal_fazenda.dart';
import '../funcionalidades/eventos/apresentacao/eventos_bloc.dart';
import '../funcionalidades/eventos/dominio/contratos.dart';
import '../funcionalidades/inspecoes/apresentacao/campo_bloc.dart';
import '../funcionalidades/inspecoes/apresentacao/formulario_bloc.dart';
import '../funcionalidades/inspecoes/apresentacao/inspecoes_bloc.dart';
import '../funcionalidades/inspecoes/dados/api_inspecoes.dart';
import '../funcionalidades/inspecoes/dados/camera_do_aparelho.dart';
import '../funcionalidades/inspecoes/dados/gps_do_aparelho.dart';
import '../funcionalidades/inspecoes/dominio/contratos.dart';
import '../funcionalidades/monitoramento/dominio/contratos.dart';
import 'notificacoes.dart';

final GetIt servicos = GetIt.instance;

void registrarDependencias() {

  servicos.registerLazySingleton<http.Client>(http.Client.new);
  servicos.registerLazySingleton<ApiFazenda>(
      () => ApiFazenda(cliente: servicos()));

  servicos.registerLazySingleton<ApiInspecoes>(
      () => ApiInspecoes(cliente: servicos()));

  servicos.registerLazySingleton<LeitorTelemetria>(() => servicos<ApiFazenda>());
  servicos.registerLazySingleton<EmissorComando>(() => servicos<ApiFazenda>());
  servicos.registerLazySingleton<LeitorEventos>(() => servicos<ApiFazenda>());
  servicos.registerLazySingleton<LeitorPrevisao>(() => servicos<ApiFazenda>());
  servicos.registerLazySingleton<LeitorProducao>(() => servicos<ApiFazenda>());
  servicos
      .registerLazySingleton<LeitorInspecoes>(() => servicos<ApiInspecoes>());
  servicos
      .registerLazySingleton<EscritorInspecoes>(() => servicos<ApiInspecoes>());
  servicos.registerFactory<FonteTelemetria>(() => CanalFazenda(servicos()));

  servicos.registerLazySingleton<CameraDoAparelho>(CameraDoAparelho.new);
  servicos.registerLazySingleton<GpsDoAparelho>(GpsDoAparelho.new);
  servicos.registerLazySingleton<Notificador>(Notificador.new);

  servicos.registerFactory(() => TelemetriaBloc(servicos(), servicos()));
  servicos.registerFactory(() => ComandoBloc(servicos()));
  servicos.registerFactory(() => EventosBloc(servicos()));
  servicos.registerFactory(() => PrevisaoBloc(servicos()));
  servicos.registerFactory(() => ProducaoBloc(servicos()));
  servicos.registerFactory(() => InspecoesBloc(servicos(), servicos()));
  servicos.registerFactory(() => FormularioBloc(servicos()));
  servicos.registerFactory(() => CampoBloc(servicos(), servicos()));
}
