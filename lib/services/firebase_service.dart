import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_storage/firebase_storage.dart';

class FirebaseService with ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  final DatabaseReference _dbViolations =
      FirebaseDatabase.instance.ref().child('violations');
  final DatabaseReference _motionRef =
      FirebaseDatabase.instance.ref().child('system_control/motion_enabled');

  bool _motionEnabled = false;
  bool get motionEnabled => _motionEnabled;

  FirebaseService() {
    _motionRef.onValue.listen((event) {
      try {
        final val = event.snapshot.value;
        if (val != null) {
          _motionEnabled = val as bool;
          notifyListeners();
        }
      } catch (e) {
        debugPrint('Listener error: $e');
      }
    });
  }

  // 🔐 Auth
  Future<User?> signUp(String email, String password) async {
    try {
      final result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      return result.user;
    } on FirebaseAuthException catch (e) {
      throw Exception(e.message);
    }
  }

  Future<User?> signIn(String email, String password) async {
    try {
      final result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return result.user;
    } on FirebaseAuthException catch (e) {
      throw Exception(e.message);
    }
  }

  Future<void> signOut() async => _auth.signOut();

  // 📷 Upload gambar
  Future<String> uploadViolationImage(
      Uint8List imageData, String plateNumber) async {
    try {
      final fileName =
          'violations/${plateNumber}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final storageRef = _storage.ref().child(fileName);

      final metadata = SettableMetadata(contentType: 'image/jpeg');
      final snapshot = await storageRef.putData(imageData, metadata);
      return await snapshot.ref.getDownloadURL();
    } catch (e) {
      debugPrint('Upload error: $e');
      rethrow;
    }
  }

  // 📝 Simpan data pelanggaran
  Future<void> logViolation(
      String imageUrl, String plateNumber, String description) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) throw Exception("Pengguna belum login.");

      final newRef = _dbViolations.push();
      await newRef.set({
        'imageUrl': imageUrl,
        'plateNumber': plateNumber,
        'description': description,
        'reportedBy': userId,
        'timestamp': ServerValue.timestamp,
      });
    } catch (e) {
      debugPrint('Database write error: $e');
      rethrow;
    }
  }

  // 📡 Stream data pelanggaran
  Stream<DatabaseEvent> getViolationsStream() => _dbViolations.onValue;

  // ⚙️ Baca status sensor
  Future<void> fetchMotionStatus() async {
    try {
      final snapshot = await _motionRef.get();
      if (snapshot.exists) {
        _motionEnabled = snapshot.value as bool;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Fetch motion status error: $e');
    }
  }

  // 🔄 Ubah status sensor
  Future<void> toggleMotion(bool value) async {
    try {
      await _motionRef.set(value);
      _motionEnabled = value;
      notifyListeners();
    } catch (e) {
      debugPrint('Toggle motion error: $e');
    }
  }
}
