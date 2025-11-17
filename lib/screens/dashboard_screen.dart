import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:firebase_database/firebase_database.dart';
import '../services/firebase_service.dart';
import '../services/mqtt_service.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String searchQuery = "";
  MQTTService? mqtt;

  @override
  void initState() {
    super.initState();

    // 🔌 Inisialisasi MQTT
    mqtt = MQTTService('test.mosquitto.org', onMessage: (topic, message) async {
      print('📩 MQTT Pesan dari $topic: $message');

      // Jika pesan berasal dari ESP32 (deteksi pelanggaran)
      if (topic == 'traffic/violation') {
        final service = Provider.of<FirebaseService>(context, listen: false);

        // Format pesan bisa disesuaikan, misal ESP32 kirim URL gambar
        await service.logViolation(
          message, // pesan dianggap URL gambar
          "UNKNOWN", // plat nomor belum diketahui
          "Deteksi otomatis dari sensor",
        );

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('🚗 Pelanggaran otomatis terdeteksi dari MQTT')),
          );
        }
      }
    });

    // 🔗 Koneksi ke broker MQTT
    mqtt!.connect().then((_) {
      mqtt!.subscribe('traffic/violation'); // ESP32 publish ke topic ini
      print('✅ MQTT siap menerima pesan dari ESP32');
    });
  }

  @override
  void dispose() {
    mqtt?.disconnect();
    super.dispose();
  }

  // 📷 Fungsi ambil & upload gambar manual
  Future<void> _pickAndUpload(BuildContext context) async {
    final picker = ImagePicker();
    final service = Provider.of<FirebaseService>(context, listen: false);
    final XFile? img = await picker.pickImage(source: ImageSource.camera);

    if (img == null) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      Uint8List bytes = await img.readAsBytes();
      const plateNumber = "B 1234 XYZ";
      const description = "Melanggar lampu merah";

      final url = await service.uploadViolationImage(bytes, plateNumber);
      await service.logViolation(url, plateNumber, description);

      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('✅ Pelanggaran berhasil diupload'),
        ));
      }
    } catch (e) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('❌ Gagal mengupload: $e')));
    }
  }

  // 📡 Kirim perintah ke alat IoT
  void sendCommand(String command) {
    mqtt?.publish('traffic/command', command);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('📤 Command terkirim: $command')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = Provider.of<FirebaseService>(context);

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text(
          'Dashboard Pelanggaran',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.deepPurple,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              onChanged: (val) => setState(() {
                searchQuery = val.trim().toLowerCase();
              }),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Cari berdasarkan nomor plat...',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          // 🔥 Stream data dari Firebase Realtime Database
          Expanded(
            child: StreamBuilder<DatabaseEvent>(
              stream: service.getViolationsStream(),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (!snap.hasData || snap.data?.snapshot.value == null) {
                  return const Center(
                      child: Text('📭 Belum ada data pelanggaran.'));
                }

                final data =
                    snap.data!.snapshot.value as Map<dynamic, dynamic>;
                final items = data.entries
                    .map((e) =>
                        {'id': e.key, ...Map<String, dynamic>.from(e.value)})
                    .toList()
                  ..sort((a, b) => b['timestamp'].compareTo(a['timestamp']));

                final filtered = items.where((v) {
                  final plate =
                      v['plateNumber'].toString().toLowerCase();
                  return plate.contains(searchQuery);
                }).toList();

                if (filtered.isEmpty) {
                  return const Center(
                      child: Text('🚗 Tidak ditemukan hasil pencarian.'));
                }

                return GridView.builder(
                  padding: const EdgeInsets.all(8),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 0.75,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final v = filtered[i];
                    final time = DateTime.fromMillisecondsSinceEpoch(
                        v['timestamp']);

                    return GestureDetector(
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (_) => Dialog(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ClipRRect(
                                  borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(12)),
                                  child: Image.network(
                                    v['imageUrl'],
                                    fit: BoxFit.cover,
                                    width: double.infinity,
                                    height: 250,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        v['plateNumber'],
                                        style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(v['description']),
                                      const SizedBox(height: 6),
                                      Text(
                                        time.toString(),
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                      child: Card(
                        elevation: 3,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: Image.network(
                                v['imageUrl'],
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Center(
                                  child:
                                      Icon(Icons.broken_image, size: 40),
                                ),
                              ),
                            ),
                            Positioned(
                              bottom: 0,
                              left: 0,
                              right: 0,
                              child: Container(
                                color: Colors.black54,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 6),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      v['plateNumber'],
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold),
                                    ),
                                    Text(
                                      v['description'],
                                      style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),

      // 🧭 Tombol aksi
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.extended(
            onPressed: () => _pickAndUpload(context),
            label: const Text("Ambil Foto"),
            icon: const Icon(Icons.add_a_photo),
            backgroundColor: Colors.deepPurple,
          ),
          const SizedBox(height: 10),
          FloatingActionButton.extended(
            onPressed: () => sendCommand('BUZZER_ON'),
            label: const Text("Bunyikan Buzzer"),
            icon: const Icon(Icons.volume_up),
            backgroundColor: Colors.redAccent,
          ),
        ],
      ),
    );
  }
}
