import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

/// Android/iOS/desktop: MQTT over TLS on port 8883. The broker uses a normal
/// public certificate, so the system trust store is enough.
MqttClient createMqttClient(String host, String clientId) =>
    MqttServerClient.withPort(host, clientId, 8883)..secure = true;
