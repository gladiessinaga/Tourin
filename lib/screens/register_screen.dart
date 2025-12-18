import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  String name = '';
  String email = '';
  String password = '';

  // UI state (UI only)
  bool _isSubmitting = false;
  bool _obscure = true;

  // =========================
  // UI THEME (WHITE - BLUE)
  // =========================
  static const Color _cPrimary = Color(0xFF1E6BFF);
  static const Color _cPrimaryDark = Color(0xFF0F4FD6);
  static const Color _cBg = Color(0xFFF6F9FF);
  static const Color _cText = Color(0xFF0F172A);
  static const Color _cSubtle = Color(0xFF64748B);
  static const Color _cBorder = Color(0xFFE6EEF9);

  TextStyle get _h1 => const TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w900,
        height: 1.1,
        letterSpacing: -0.2,
        color: _cText,
      );

  TextStyle get _muted => const TextStyle(
        fontSize: 13,
        height: 1.35,
        color: _cSubtle,
      );

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
    String? label,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: const Color(0xFFF1F5FF),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: _cBorder.withOpacity(0.8)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: _cBorder.withOpacity(0.8)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _cPrimary, width: 1.6),
      ),
    );
  }

  Widget _card({required Widget child, EdgeInsets padding = const EdgeInsets.all(16)}) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _cBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }

  // =========================
  // BACKEND LOGIC (TIDAK DIUBAH)
  // =========================
  void registerUser() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isSubmitting = true);

      try {
        final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );

        final uid = cred.user!.uid;

        await FirebaseFirestore.instance.collection('users').doc(uid).set({
          'name': name.trim(),
          'email': email.trim(),
          'createdAt': FieldValue.serverTimestamp(),
        });

        await cred.user!.updateDisplayName(name.trim());

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Register berhasil')),
        );

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
        );
      } on FirebaseAuthException catch (e) {
        if (!mounted) return;

        if (e.code == 'email-already-in-use') {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Email sudah terdaftar')),
          );
        } else if (e.code == 'weak-password') {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Password terlalu lemah')),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: ${e.message}')),
          );
        }
      } catch (e) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Terjadi masalah: $e')),
        );
      } finally {
        if (mounted) setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cBg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // TOP BAR
              Row(
                children: [
                  IconButton(
                    tooltip: "Kembali",
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded, color: _cText),
                  ),
                  const Spacer(),
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [_cPrimary, _cPrimaryDark],
                      ),
                    ),
                    child: const Icon(Icons.person_add_alt_1_rounded, color: Colors.white, size: 20),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // CENTERED HEADER
              Center(
                child: Column(
                  children: [
                    Text("Buat Akun Baru", style: _h1, textAlign: TextAlign.center),
                    const SizedBox(height: 6),
                    Text(
                      "Ayo bergabung dan rencanakan perjalananmu!",
                      style: _muted,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // FORM CARD (CENTERED TEXT)
              _card(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        "Register",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: _cText,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        "Masukkan data kamu di bawah ini.",
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: _cSubtle, height: 1.3),
                      ),
                      const SizedBox(height: 16),

                      TextFormField(
                        decoration: _inputDecoration(
                          hint: "Masukkan nama kamu",
                          label: "Nama Lengkap",
                          icon: Icons.person_outline_rounded,
                        ),
                        onChanged: (val) => name = val,
                        validator: (val) => val == null || val.isEmpty ? 'Isi nama kamu' : null,
                      ),
                      const SizedBox(height: 12),

                      TextFormField(
                        decoration: _inputDecoration(
                          hint: "contoh@email.com",
                          label: "Email",
                          icon: Icons.email_outlined,
                        ),
                        keyboardType: TextInputType.emailAddress,
                        onChanged: (val) => email = val,
                        validator: (val) => val == null || val.isEmpty ? 'Isi email' : null,
                      ),
                      const SizedBox(height: 12),

                      TextFormField(
                        decoration: _inputDecoration(
                          hint: "Minimal 6 karakter",
                          label: "Password",
                          icon: Icons.lock_outline_rounded,
                          suffixIcon: IconButton(
                            tooltip: _obscure ? "Tampilkan" : "Sembunyikan",
                            onPressed: () => setState(() => _obscure = !_obscure),
                            icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                          ),
                        ),
                        obscureText: _obscure,
                        onChanged: (val) => password = val,
                        validator: (val) => val == null || val.length < 6 ? 'Minimal 6 karakter' : null,
                      ),

                      const SizedBox(height: 18),

                      SizedBox(
                        height: 52,
                        child: FilledButton(
                          onPressed: _isSubmitting ? null : registerUser,
                          style: FilledButton.styleFrom(
                            backgroundColor: _isSubmitting ? const Color(0xFFCBD5E1) : _cPrimary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            elevation: 0,
                          ),
                          child: _isSubmitting
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Text(
                                  "Daftar",
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                                ),
                        ),
                      ),

                      const SizedBox(height: 12),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text("Sudah punya akun? ", style: TextStyle(fontSize: 13, color: _cSubtle)),
                          TextButton(
                            onPressed: () {
                              Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(builder: (_) => const LoginScreen()),
                              );
                            },
                            style: TextButton.styleFrom(foregroundColor: _cPrimary),
                            child: const Text(
                              "Login di sini",
                              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),

              Text(
                "Dengan mendaftar, kamu menyetujui kebijakan aplikasi.",
                textAlign: TextAlign.center,
                style: _muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
