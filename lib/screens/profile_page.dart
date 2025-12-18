import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tourin_app/services/api_services.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String userName = "";
  String userEmail = "";
  bool _loadingName = true;

  // =========================
  // UI THEME (WHITE - BLUE) — UI ONLY
  // =========================
  static const Color _cPrimary = Color(0xFF1E6BFF);
  static const Color _cPrimaryDark = Color(0xFF0F4FD6);
  static const Color _cBg = Color(0xFFF6F9FF);
  static const Color _cText = Color(0xFF0F172A);
  static const Color _cSubtle = Color(0xFF64748B);
  static const Color _cBorder = Color(0xFFE6EEF9);

  TextStyle get _h1 => const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w900,
        height: 1.1,
        letterSpacing: -0.2,
        color: _cText,
      );

  TextStyle get _h2 => const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w900,
        height: 1.15,
        letterSpacing: -0.1,
        color: _cText,
      );

  TextStyle get _muted => const TextStyle(
        fontSize: 13,
        height: 1.35,
        color: _cSubtle,
      );

  Widget _card({required Widget child, EdgeInsets padding = const EdgeInsets.all(14)}) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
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

  @override
  void initState() {
    super.initState();
    _loadUserInfo();
  }

  Future<void> _loadUserInfo() async {
    final user = FirebaseAuth.instance.currentUser;

    String displayName = "Traveler";
    String email = user?.email ?? "";

    final prefs = await SharedPreferences.getInstance();
    String? savedName = prefs.getString('user_name');

    if (savedName != null && savedName.trim().isNotEmpty) {
      displayName = savedName;
    } else if (user != null) {
      if (user.displayName != null && user.displayName!.trim().isNotEmpty) {
        displayName = user.displayName!;
      } else if (email.contains("@")) {
        displayName = email.split("@")[0];
      }
    }

    if (!mounted) return;
    setState(() {
      userName = displayName;
      userEmail = email;
      _loadingName = false;
    });
  }

  // ============================
  // RESET PASSWORD VIA EMAIL (BACKEND SAMA)
  // ============================
  Future<void> _handleResetPassword() async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;

    String? email = user?.email;

    if (email == null || email.trim().isEmpty) {
      final controller = TextEditingController();

      final result = await showDialog<String>(
        context: context,
        builder: (ctx) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text("Masukkan Email", style: TextStyle(fontWeight: FontWeight.w900)),
            content: TextField(
              controller: controller,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                hintText: "contoh@email.com",
                filled: true,
                fillColor: const Color(0xFFF1F5FF),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _cBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _cBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _cPrimary, width: 1.6),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text("Batal"),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _cPrimary),
                onPressed: () => Navigator.pop(ctx, controller.text.trim()),
                child: const Text("Kirim", style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ],
          );
        },
      );

      if (result == null || result.trim().isEmpty) return;
      email = result.trim();
    }

    try {
      await auth.sendPasswordResetEmail(email: email);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Link reset password sudah dikirim ke: $email")),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String msg = "Gagal mengirim email reset password.";
      if (e.code == 'user-not-found') {
        msg = "Email tidak terdaftar.";
      } else if (e.code == 'invalid-email') {
        msg = "Format email tidak valid.";
      } else if (e.code == 'too-many-requests') {
        msg = "Terlalu sering mencoba. Coba lagi nanti.";
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("$msg (${e.message ?? e.code})")),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: _cBg,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(72),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(bottom: BorderSide(color: _cBorder, width: 1)),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Row(
                children: [
                  IconButton(
                    tooltip: "Kembali",
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded, color: _cText),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      "Profile",
                      style: _h2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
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
                    child: const Icon(Icons.person_rounded, color: Colors.white, size: 20),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: _loadingName
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // =========================
                  // HEADER PROFILE CARD
                  // =========================
                  _card(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                _cPrimary.withOpacity(0.18),
                                _cPrimaryDark.withOpacity(0.10),
                                Colors.white,
                              ],
                            ),
                            border: Border.all(color: _cBorder),
                          ),
                          child: const Icon(Icons.person_rounded, color: _cPrimary, size: 34),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                userName.isEmpty ? "Traveler" : userName,
                                style: _h1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                userEmail.isEmpty ? "Tidak ada email" : userEmail,
                                style: _muted,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _Pill(
                          icon: Icons.verified_user_outlined,
                          text: user == null ? "Guest" : "Active",
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // =========================
                  // TRIP SUMMARY (BACKEND SAMA)
                  // =========================
                  StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('trip_plans')
                        .where('user_id', isEqualTo: user?.uid)
                        .snapshots(),
                    builder: (context, snapshot) {
                      int totalTrip = 0;
                      int upcomingTrip = 0;

                      if (snapshot.hasData) {
                        final docs = snapshot.data!.docs;
                        totalTrip = docs.length;

                        final now = DateTime.now();
                        for (final doc in docs) {
                          final data = doc.data() as Map<String, dynamic>;
                          final Timestamp? endTs = data['end_date'];
                          final DateTime? endDate = endTs?.toDate();
                          if (endDate != null && !endDate.isBefore(now)) {
                            upcomingTrip++;
                          }
                        }
                      }

                      return _card(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: _cPrimary.withOpacity(0.10),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: const Icon(Icons.travel_explore_rounded, color: _cPrimary),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text("Trip Summary", style: _h2.copyWith(color: _cPrimary)),
                                  const SizedBox(height: 4),
                                  Text("Ringkasan perjalananmu sejauh ini.", style: _muted),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                _buildSummaryChip(label: "Total Trip", value: "$totalTrip"),
                                const SizedBox(height: 6),
                                _buildSummaryChip(label: "Upcoming", value: "$upcomingTrip"),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 16),

                  // =========================
                  // ACCOUNT
                  // =========================
                  _SectionHeader(
                    title: "Account",
                    subtitle: "Informasi akun yang tersimpan di aplikasi.",
                    icon: Icons.manage_accounts_outlined,
                  ),
                  const SizedBox(height: 10),
                  _card(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        _InfoTile(
                          icon: Icons.person_outline,
                          title: "Nama",
                          value: userName,
                        ),
                        const Divider(height: 1, thickness: 1, color: _cBorder),
                        _InfoTile(
                          icon: Icons.email_outlined,
                          title: "Email",
                          value: userEmail.isEmpty ? "Tidak ada email" : userEmail,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // =========================
                  // SECURITY
                  // =========================
                  _SectionHeader(
                    title: "Security",
                    subtitle: "Pengaturan keamanan untuk akunmu.",
                    icon: Icons.security_outlined,
                  ),
                  const SizedBox(height: 10),
                  _card(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        ListTile(
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: _cPrimary.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(Icons.lock_outline, color: _cPrimary),
                          ),
                          title: const Text("Ubah Password",
                              style: TextStyle(fontWeight: FontWeight.w900, color: _cText)),
                          subtitle: const Text(
                            "Atur ulang password akunmu dari email.",
                            style: TextStyle(fontSize: 13, color: _cSubtle, height: 1.3),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded, color: _cSubtle),
                          onTap: _handleResetPassword,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // =========================
                  // LOGOUT (BACKEND SAMA)
                  // =========================
                  SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: () => ApiService.logout(context),
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text("Logout", style: TextStyle(fontWeight: FontWeight.w900)),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFEF4444),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        elevation: 0,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildSummaryChip({
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: _cPrimary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _cPrimary.withOpacity(0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: _cPrimary,
              fontSize: 12,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: _cText,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================
// UI COMPONENTS (PURE UI)
// ============================

class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;

  static const Color _cPrimary = Color(0xFF1E6BFF);
  static const Color _cText = Color(0xFF0F172A);
  static const Color _cSubtle = Color(0xFF64748B);

  const _SectionHeader({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: _cPrimary.withOpacity(0.10),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: _cPrimary, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 2),
              const Text(
                "",
                style: TextStyle(fontSize: 0),
              ),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: _cPrimary,
                  height: 1.15,
                  letterSpacing: -0.1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 13, color: _cSubtle, height: 1.3),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  static const Color _cPrimary = Color(0xFF1E6BFF);
  static const Color _cText = Color(0xFF0F172A);
  static const Color _cSubtle = Color(0xFF64748B);

  const _InfoTile({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final v = value.trim().isEmpty ? "-" : value.trim();

    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: _cPrimary.withOpacity(0.10),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: _cPrimary),
      ),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w900, color: _cText),
      ),
      subtitle: Text(
        v,
        style: const TextStyle(fontSize: 13, color: _cSubtle, height: 1.3),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String text;

  static const Color _cPrimary = Color(0xFF1E6BFF);

  const _Pill({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: _cPrimary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _cPrimary.withOpacity(0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: _cPrimary),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              color: _cPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
