import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';

class ApiService {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;
  final FirebaseAuth auth = FirebaseAuth.instance;

  // REGISTER
  static Future<bool> register(String name, String email, String password) async {
    try {
      // Mendaftarkan pengguna dengan email dan password
      UserCredential userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Menyimpan data pengguna di Firestore setelah berhasil mendaftar
      await FirebaseFirestore.instance.collection('users').doc(userCredential.user!.uid).set({
        'name': name,
        'email': email,
        'created_at': FieldValue.serverTimestamp(),
      });

      return true;
    } catch (e) {
      print("Register error: $e");
      return false;
    }
  }

  // LOGIN
  static Future<Map<String, dynamic>?> login(String email, String password) async {
    try {
      // Masuk dengan email dan password
      UserCredential userCredential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Mengambil data pengguna dari Firestore menggunakan UID
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(userCredential.user!.uid).get();

      // Menyimpan data pengguna secara lokal menggunakan SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_name', userDoc['name']);
      await prefs.setString('user_email', userDoc['email']);

      // Mengembalikan data pengguna dalam bentuk Map
      return userDoc.data();
    } catch (e) {
      print("Login error: $e");
      return null;
    }
  }

  // LOGOUT
  static Future<void> logout(BuildContext context) async {
    // Menghapus data pengguna dari SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    // Logout pengguna dari Firebase
    FirebaseAuth.instance.signOut();

    // Navigasi kembali ke login screen
    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }
}
