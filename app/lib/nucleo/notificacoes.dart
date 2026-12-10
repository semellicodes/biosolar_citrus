library;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class Notificador {
  Notificador([FlutterLocalNotificationsPlugin? plugin])
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  static const String canalId = 'bloqueio_emergencia';
  static const String canalNome = 'Bloqueio de emergência';
  static const int avisoDeBloqueio = 1;

  bool _pronto = false;

  Future<void> preparar() async {

    if (kIsWeb) return;

    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
      );

      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();

      _pronto = true;
    } catch (_) {

      _pronto = false;
    }
  }

  Future<void> avisarBloqueio(double nivel) async {
    if (!_pronto) return;

    try {
      await _plugin.show(
        id: avisoDeBloqueio,
        title: 'Bloqueio de emergência',
        body: 'O reservatório caiu para ${nivel.toStringAsFixed(1)}% e todas '
            'as bombas foram desligadas.',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            canalId,
            canalNome,
            channelDescription:
                'Avisa quando a irrigação para por falta de água.',
            importance: Importance.max,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
      );
    } catch (_) {

    }
  }
}
