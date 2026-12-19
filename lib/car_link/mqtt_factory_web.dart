import 'package:mqtt_client/mqtt_browser_client.dart';
import 'package:mqtt_client/mqtt_client.dart';

/// Web builds: browsers can't open raw TCP, so MQTT over secure WebSocket.
MqttClient createMqttClient(String host, String clientId) =>
    MqttBrowserClient.withPort('wss://$host/mqtt', clientId, 8084)
      ..websocketProtocols = MqttClientConstants.protocolsSingleDefault;
