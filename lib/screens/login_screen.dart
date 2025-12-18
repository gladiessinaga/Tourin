import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'register_screen.dart';
import 'forgot_password_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  String email = '';
  String password = '';

  // PAKAI SATU INSTANCE GOOGLE SIGN IN (JANGAN GoogleSignIn() TERUS2AN)
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  // Kalau true -> setiap klik login Google, SELALU muncul pilih akun
  // Kalau false -> Google bisa auto login (langsung masuk dashboard)
  final bool forceAccountChooserEveryTime = true;

  // UI only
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

  // ============================================================
  //  EMAIL & PASSWORD LOGIN (BACKEND TIDAK DIUBAH)
  // ============================================================
  Future<void> loginUser() async {
    if (!_formKey.currentState!.validate()) return;

    try {
      setState(() => _isSubmitting = true);

      final userCredential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      if (!mounted) return;

      if (userCredential.user != null) {
        Navigator.pushReplacementNamed(context, '/dashboard');
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String errorMessage = 'Login failed: ${e.message}';
      if (e.code == 'user-not-found') {
        errorMessage = 'Email tidak ditemukan.';
      } else if (e.code == 'wrong-password') {
        errorMessage = 'Password salah.';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorMessage)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Login gagal: $e")),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  // ============================================================
  //  LOGIN WITH GOOGLE (BACKEND TIDAK DIUBAH)
  // ============================================================
  Future<void> signInWithGoogle() async {
    try {
      setState(() => _isSubmitting = true);

      // Ini yang bikin SELALU muncul pemilihan akun
      if (forceAccountChooserEveryTime) {
        await _googleSignIn.signOut();
      }

      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

      if (googleUser == null) {
        // user cancel
        return;
      }

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;

      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await FirebaseAuth.instance.signInWithCredential(credential);

      if (!mounted) return;

      if (userCredential.user != null) {
        Navigator.pushReplacementNamed(context, '/dashboard');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Gagal login dengan Google: $e")),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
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
              // TOP BAR (ringan, konsisten)
              Row(
                children: [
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
                    child: const Icon(Icons.login_rounded, color: Colors.white, size: 20),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // LOGO + TITLE (CENTER)
              Center(
                child: Column(
                  children: [
                    Image.asset("assets/images/logo.png", width: 92),
                    const SizedBox(height: 10),
                    Text(
                      "Tourin",
                      style: _h1.copyWith(color: _cPrimary),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "Masuk untuk mulai merencanakan perjalananmu",
                      style: _muted,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // FORM CARD
              _card(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        "Login",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: _cText,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        "Silakan masukkan email & password kamu.",
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: _cSubtle, height: 1.3),
                      ),
                      const SizedBox(height: 16),

                      // EMAIL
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

                      // PASSWORD
                      TextFormField(
                        obscureText: _obscure,
                        decoration: _inputDecoration(
                          hint: "Minimal 6 karakter",
                          label: "Password",
                          icon: Icons.lock_outline_rounded,
                          suffixIcon: IconButton(
                            tooltip: _obscure ? "Tampilkan" : "Sembunyikan",
                            onPressed: () => setState(() => _obscure = !_obscure),
                            icon: Icon(
                              _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            ),
                          ),
                        ),
                        onChanged: (val) => password = val,
                        validator: (val) => val == null || val.length < 6 ? 'Minimal 6 karakter' : null,
                      ),

                      const SizedBox(height: 10),

                      // LUPA PASSWORD (tetap logic lama)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const ForgotPasswordScreen()),
                            );
                          },
                          style: TextButton.styleFrom(foregroundColor: _cPrimary),
                          child: const Text(
                            "Lupa password?",
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),

                      const SizedBox(height: 6),

                      // BUTTON LOGIN
                      SizedBox(
                        height: 52,
                        child: FilledButton(
                          onPressed: _isSubmitting ? null : loginUser,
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
                                  'Login',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // GOOGLE BUTTON (UI only; logic sama)
              SizedBox(
                height: 52,
                child: OutlinedButton(
                  onPressed: _isSubmitting ? null : signInWithGoogle,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: _cBorder.withOpacity(0.9)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    backgroundColor: Colors.white,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Tetap pakai network image seperti file kamu (backend/logic tidak berubah)
                      Image.network(
                        "https://developers.google.com/identity/images/g-logo.png",
                        height: 22,
                        width: 22,
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        "Login dengan Google",
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: _cText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // REGISTER LINK (CENTER)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text("Belum punya akun? ", style: TextStyle(fontSize: 13, color: _cSubtle)),
                  TextButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const RegisterScreen()),
                      );
                    },
                    style: TextButton.styleFrom(foregroundColor: _cPrimary),
                    child: const Text(
                      "Daftar sekarang",
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),
              Text(
                "Dengan login, kamu menyetujui kebijakan aplikasi.",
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
