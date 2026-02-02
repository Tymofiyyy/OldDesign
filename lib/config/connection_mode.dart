// lib/config/connection_mode.dart
import 'package:flutter_dotenv/flutter_dotenv.dart';

class ConnectionMode {
  // Завжди remote
  static bool get isRemoteMode => true;

  // URLs з .env
  static String get apiUrl => dotenv.env['API_URL'] ?? '';
  static String get mqttHost => dotenv.env['MQTT_HOST'] ?? '';
  static int get mqttPort =>
      int.tryParse(dotenv.env['MQTT_PORT'] ?? '443') ?? 443;
  static String get mqttWsUrl => 'wss://${mqttHost}';

  // Для сумісності з main.dart
  static Future<void> load() async {}
}
