import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

class MQTTService {
  late MqttServerClient client;
  Function(String topic, String message)? onMessage;

  MQTTService(String broker, {this.onMessage}) {
    client = MqttServerClient(broker, 'flutter_client_${DateTime.now().millisecondsSinceEpoch}');
    client.port = 1883;
    client.keepAlivePeriod = 20;
    client.logging(on: false);
    client.onConnected = onConnected;
    client.onDisconnected = onDisconnected;
    client.onSubscribed = onSubscribed;
  }

  Future<void> connect() async {
    try {
      client.connectionMessage = MqttConnectMessage()
          .withClientIdentifier('flutter_client_${DateTime.now().millisecondsSinceEpoch}')
          .startClean()
          .withWillQos(MqttQos.atMostOnce);

      await client.connect();

      client.updates?.listen((List<MqttReceivedMessage<MqttMessage>> event) {
        final recMess = event[0].payload as MqttPublishMessage;
        final message = MqttPublishPayload.bytesToStringAsString(recMess.payload.message);
        if (onMessage != null) onMessage!(event[0].topic, message);
      });
    } catch (e) {
      print('❌ MQTT connect error: $e');
      disconnect();
    }
  }

  void subscribe(String topic) {
    if (client.connectionStatus?.state == MqttConnectionState.connected) {
      client.subscribe(topic, MqttQos.atMostOnce);
    } else {
      print('⚠️ Belum terkoneksi ke MQTT broker');
    }
  }

  void publish(String topic, String message) {
    if (client.connectionStatus?.state == MqttConnectionState.connected) {
      final builder = MqttClientPayloadBuilder();
      builder.addString(message);
      client.publishMessage(topic, MqttQos.exactlyOnce, builder.payload!);
    } else {
      print('⚠️ Tidak bisa publish, belum terkoneksi ke broker.');
    }
  }

  void disconnect() {
    client.disconnect();
    print('🔌 MQTT disconnected manually');
  }

  void onConnected() => print('✅ MQTT Connected');
  void onDisconnected() => print('❌ MQTT Disconnected');
  void onSubscribed(String topic) => print('📡 Subscribed to $topic');
}
