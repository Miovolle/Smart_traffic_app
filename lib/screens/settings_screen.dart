import 'package:flutter/material.dart';
import '../services/mqtt_service.dart'; // ✅ Tambahan baru

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notificationsEnabled = false;

  // ✅ Tambahan variabel MQTT
  MQTTService? mqtt;
  bool mqttConnected = false;

  @override
  void initState() {
    super.initState();
    _initMQTT();
  }

  // ✅ Inisialisasi MQTT
  Future<void> _initMQTT() async {
    mqtt = MQTTService(
      '192.168.1.100', // Ganti dengan IP broker MQTT kamu
      onMessage: (topic, msg) {
        debugPrint('📩 MQTT Message: $topic => $msg');
        if (msg == "motion_detected") {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('🚨 Gerakan terdeteksi!'),
              backgroundColor: Colors.redAccent,
              duration: Duration(seconds: 3),
            ),
          );
        }
      },
    );

    await mqtt!.connect();
    mqtt!.subscribe('traffic/status');

    setState(() => mqttConnected = true);
  }

  // ✅ Fungsi kirim perintah MQTT
  void _sendCommand(String command) {
    if (mqttConnected) {
      mqtt?.publish('traffic/control', command);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('📡 Perintah "$command" dikirim'),
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('❌ MQTT belum terhubung'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  void dispose() {
    mqtt?.disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Pengaturan Sistem',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SizedBox(height: 10),
          const Text(
            'Preferensi Aplikasi',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          SwitchListTile(
            title: const Text('Notifikasi Deteksi Gerak'),
            value: _notificationsEnabled,
            activeColor: Colors.deepPurple,
            onChanged: (value) {
              setState(() => _notificationsEnabled = value);
            },
          ),
          const Divider(height: 30),

          // ✅ Info koneksi MQTT
          ListTile(
            leading: Icon(
              mqttConnected ? Icons.cloud_done : Icons.cloud_off,
              color: mqttConnected ? Colors.green : Colors.red,
            ),
            title: Text(
              mqttConnected
                  ? 'Terhubung ke MQTT Broker'
                  : 'Belum Terhubung ke MQTT',
              style: TextStyle(
                color: mqttConnected ? Colors.green : Colors.red,
                fontWeight: FontWeight.w500,
              ),
            ),
            subtitle: const Text('Broker: 192.168.1.100'),
          ),

          const SizedBox(height: 20),
          const Text(
            'Kontrol Perangkat',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),

          // ✅ Tombol kontrol MQTT (tidak ganggu desain lama)
          ElevatedButton.icon(
            onPressed: () => _sendCommand('buzzer_on'),
            icon: const Icon(Icons.volume_up),
            label: const Text('Aktifkan Buzzer'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.deepPurple,
              foregroundColor: Colors.white,
              padding:
                  const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: () => _sendCommand('buzzer_off'),
            icon: const Icon(Icons.volume_off),
            label: const Text('Matikan Buzzer'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.grey.shade700,
              foregroundColor: Colors.white,
              padding:
                  const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),

          const SizedBox(height: 30),
          const Divider(),
          const Text(
            'Versi Aplikasi: 1.0.0',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }
}
