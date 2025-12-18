import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import 'package:tourin_app/screens/new_plan_page.dart';
import 'package:tourin_app/screens/trip_detail_page.dart';
import 'package:tourin_app/screens/edit_trip_page.dart';
import 'package:tourin_app/screens/profile_page.dart';
import 'package:tourin_app/services/api_services.dart';
import 'package:tourin_app/screens/notification_page.dart';
import 'package:tourin_app/services/notification.dart';
import 'package:tourin_app/services/notification_repository.dart';

class UserDashboard extends StatefulWidget {
  const UserDashboard({super.key});

  @override
  State<UserDashboard> createState() => _UserDashboardState();
}

class _UserDashboardState extends State<UserDashboard> {
  String userName = "";
  int _selectedIndex = 0; // 0 = Home, 1 = Notif, 2 = Plan, 3 = Profile

  // ✅ guard lokal supaya tidak dobel saat rebuild
  final Set<String> _scheduledTripIds = {};
  final Set<String> _schedulingTripIds = {};

  final GoogleSignIn _googleSignIn = GoogleSignIn();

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
        fontSize: 24,
        fontWeight: FontWeight.w800,
        height: 1.1,
        letterSpacing: -0.2,
        color: _cText,
      );

  TextStyle get _h2 => const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        height: 1.15,
        letterSpacing: -0.1,
        color: _cText,
      );

  TextStyle get _body => const TextStyle(
        fontSize: 14,
        height: 1.35,
        color: _cText,
      );

  TextStyle get _muted => const TextStyle(
        fontSize: 13,
        height: 1.35,
        color: _cSubtle,
      );

  @override
  void initState() {
    super.initState();
    loadUser();
  }

  // ===========================================================
  // ✅ ID STABIL (PENTING)
  // ===========================================================
  int stableIdFromString(String s) {
    // FNV-1a 32-bit: stabil di semua sesi aplikasi
    const int fnvPrime = 16777619;
    int hash = 2166136261;

    for (final unit in s.codeUnits) {
      hash ^= unit;
      hash = (hash * fnvPrime) & 0xFFFFFFFF;
    }

    // pastikan positif
    return hash & 0x7FFFFFFF;
  }

  // ==== PILIH GAMBAR DEFAULT BERDASARKAN DESTINASI (SAMA) ====
  String _getImageForDestination(String destination) {
    final d = destination.toLowerCase();

    if (d.contains('jogja') || d.contains('yogyakarta')) {
      return 'https://images.pexels.com/photos/4603765/pexels-photo-4603765.jpeg?auto=compress&cs=tinysrgb&w=800';
    } else if (d.contains('bali')) {
      return 'https://images.pexels.com/photos/2916820/pexels-photo-2916820.jpeg?auto=compress&cs=tinysrgb&w=800';
    } else if (d.contains('jakarta')) {
      return 'https://images.pexels.com/photos/2419861/pexels-photo-2419861.jpeg?auto=compress&cs=tinysrgb&w=800';
    } else if (d.contains('bandung')) {
      return 'https://images.pexels.com/photos/754582/pexels-photo-754582.jpeg?auto=compress&cs=tinysrgb&w=800';
    } else if (d.contains('tokyo') || d.contains('jepang') || d.contains('japan')) {
      return 'https://images.pexels.com/photos/2087579/pexels-photo-2087579.jpeg?auto=compress&cs=tinysrgb&w=800';
    }

    return 'https://images.pexels.com/photos/338515/pexels-photo-338515.jpeg?auto=compress&cs=tinysrgb&w=800';
  }

  // ==== LOAD NAMA USER (PAKAI NAMA INPUT DARI FIRESTORE) ====
  Future<void> loadUser() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      if (!mounted) return;
      setState(() => userName = "");
      return;
    }

    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final fsName = doc.data()?['name']?.toString().trim();

      if (fsName != null && fsName.isNotEmpty) {
        if (!mounted) return;
        setState(() => userName = fsName);
        return;
      }
    } catch (e) {
      debugPrint("loadUser firestore error: $e");
    }

    if (!mounted) return;
    setState(() => userName = "");
  }

  // ==== LOGOUT (SAMA) ====
  Future<void> logout(BuildContext context) async {
    await FirebaseAuth.instance.signOut();
    await _googleSignIn.signOut();

    if (!context.mounted) return;
    Navigator.pushReplacementNamed(context, '/login');
  }

  // ===========================================================
  // ✅ PARSER WAKTU (SUPPORT "16:01" & "4:01 PM")
  // ===========================================================
  TimeOfDay? _parseTimeOfDay(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return null;

    // 1) Coba "HH:mm"
    try {
      final dt = DateFormat('HH:mm').parseStrict(t);
      return TimeOfDay(hour: dt.hour, minute: dt.minute);
    } catch (_) {}

    // 2) Coba "H:mm" (kadang tanpa leading zero)
    try {
      final dt = DateFormat('H:mm').parseStrict(t);
      return TimeOfDay(hour: dt.hour, minute: dt.minute);
    } catch (_) {}

    // 3) Coba "h:mm a" (TimePicker sering output begini)
    try {
      final dt = DateFormat('h:mm a').parseStrict(t);
      return TimeOfDay(hour: dt.hour, minute: dt.minute);
    } catch (_) {}

    // 4) Coba "hh:mm a"
    try {
      final dt = DateFormat('hh:mm a').parseStrict(t);
      return TimeOfDay(hour: dt.hour, minute: dt.minute);
    } catch (_) {}

    return null;
  }

  DateTime? _combineDateWithTime(DateTime date, String timeText) {
    final tod = _parseTimeOfDay(timeText);
    if (tod == null) return null;
    return DateTime(date.year, date.month, date.day, tod.hour, tod.minute);
  }

  DateTime? _parseReservationDate(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    try {
      return DateFormat('dd MMM yyyy').parseStrict(s);
    } catch (_) {
      return null;
    }
  }

  // ===========================================================
  // ✅ SIGNATURE (Biar itinerary ga ke-skip gara-gara flag true)
  // ===========================================================
  String _buildNotificationSignature({
    required String tripDocId,
    required DateTime startDate,
    required DateTime endDate,
    required String destination,
    required List<dynamic> days,
    required List<dynamic> reservations,
  }) {
    final b = StringBuffer();
    b.write("v2|");
    b.write("trip:$tripDocId|");
    b.write("dest:${destination.trim()}|");
    b.write("start:${DateFormat('yyyy-MM-dd').format(startDate)}|");
    b.write("end:${DateFormat('yyyy-MM-dd').format(endDate)}|");

    // days
    b.write("days:${days.length}|");
    for (final dayObj in days) {
      if (dayObj is! Map) continue;
      final dayNumber = (dayObj['day'] ?? 1).toString();
      b.write("d:$dayNumber{");
      final acts = (dayObj['activities'] ?? []);
      if (acts is List) {
        for (final a in acts) {
          if (a is! Map) continue;
          final t = (a['time'] ?? '').toString().trim();
          final act = (a['activity'] ?? '').toString().trim();
          b.write("[$t::$act]");
        }
      }
      b.write("}");
    }

    // reservations
    b.write("res:${reservations.length}|");
    for (final r in reservations) {
      if (r is! Map) continue;
      final title = (r['title'] ?? '').toString().trim();
      final loc = (r['location'] ?? '').toString().trim();
      final date = (r['date'] ?? '').toString().trim();
      final time = (r['time'] ?? '').toString().trim();
      b.write("[$date $time::$title@$loc]");
    }

    return stableIdFromString(b.toString()).toString();
  }

  // ===========================================================
  // ✅ NOTIFIKASI (SAMA - JANGAN DIUBAH)
  // ===========================================================
  Future<void> _scheduleTripNotifications(QueryDocumentSnapshot doc) async {
    final data = doc.data() as Map<String, dynamic>;

    final Timestamp? startTs = data['start_date'];
    final Timestamp? endTs = data['end_date'];
    if (startTs == null || endTs == null) return;

    final String tripDocId = doc.id;

    if (_scheduledTripIds.contains(tripDocId)) return;
    if (_schedulingTripIds.contains(tripDocId)) return;

    _schedulingTripIds.add(tripDocId);

    try {
      final snap = await FirebaseFirestore.instance.collection('trip_plans').doc(tripDocId).get();
      final firestoreData = snap.data() ?? {};

      final DateTime startDate = startTs.toDate();
      final DateTime endDate = endTs.toDate();
      final String destination = (data['destination'] ?? '').toString();

      // A) Ambil ITINERARY (fallback kalau field pernah beda)
      List<dynamic> days = [];
      final rawDays = data['activities_by_day'];
      if (rawDays is List) {
        days = rawDays;
      } else {
        final alt1 = data['activitiesByDay'];
        final alt2 = data['itinerary'];
        final alt3 = data['days_plan'];
        if (alt1 is List) days = alt1;
        if (days.isEmpty && alt2 is List) days = alt2;
        if (days.isEmpty && alt3 is List) days = alt3;
      }

      // B) Ambil RESERVATIONS
      final List<dynamic> reservations =
          (data['reservations'] is List) ? (data['reservations'] as List<dynamic>) : <dynamic>[];

      // C) Signature check
      final String signature = _buildNotificationSignature(
        tripDocId: tripDocId,
        startDate: startDate,
        endDate: endDate,
        destination: destination,
        days: days,
        reservations: reservations,
      );

      final String? savedSig = firestoreData['notifications_signature_v2']?.toString();
      if (savedSig != null && savedSig == signature) {
        _scheduledTripIds.add(tripDocId);
        return;
      }

      debugPrint("SCHED NOTIF trip=$tripDocId dest=$destination days=${days.length} res=${reservations.length}");

      // D) SCHEDULE ITINERARY
      for (final dayObj in days) {
        if (dayObj is! Map<String, dynamic>) continue;

        final int dayNumber = (dayObj['day'] ?? 1) is int
            ? (dayObj['day'] ?? 1) as int
            : int.tryParse((dayObj['day'] ?? '1').toString()) ?? 1;

        final dynamic actsRaw = dayObj['activities'] ?? [];
        final List<dynamic> acts = actsRaw is List ? actsRaw : <dynamic>[];

        final DateTime dayDate = DateTime(
          startDate.year,
          startDate.month,
          startDate.day,
        ).add(Duration(days: dayNumber - 1));

        for (int i = 0; i < acts.length; i++) {
          final dynamic aRaw = acts[i];
          if (aRaw is! Map) continue;

          final a = Map<String, dynamic>.from(aRaw as Map);
          final String timeText = (a['time'] ?? '').toString();
          final String activityText = (a['activity'] ?? '').toString();

          final DateTime? at = _combineDateWithTime(dayDate, timeText);
          if (at == null) continue;
          if (!at.isAfter(DateTime.now())) continue;

          final String key = "trip:$tripDocId|day:$dayNumber|it|$timeText|$activityText";
          final int id = stableIdFromString(key);

          await NotificationService.scheduleNotification(
            id: id,
            title: "Itinerary: $destination",
            body: activityText.isNotEmpty ? activityText : "Ada aktivitas sekarang.",
            dateTime: at,
          );
        }
      }

      // E) SCHEDULE RESERVATIONS
      for (int i = 0; i < reservations.length; i++) {
        final rRaw = reservations[i];
        if (rRaw is! Map) continue;

        final r = Map<String, dynamic>.from(rRaw as Map);
        final String title = (r['title'] ?? '').toString();
        final String location = (r['location'] ?? '').toString();
        final String dateText = (r['date'] ?? '').toString(); // dd MMM yyyy
        final String timeText = (r['time'] ?? '').toString();

        final DateTime? d = _parseReservationDate(dateText);
        if (d == null) continue;

        final DateTime? rt = _combineDateWithTime(d, timeText);
        if (rt == null) continue;
        if (!rt.isAfter(DateTime.now())) continue;

        final String key = "trip:$tripDocId|res|$dateText|$timeText|$title|$location";
        final int id = stableIdFromString(key);

        final String body = [
          if (title.trim().isNotEmpty) title.trim(),
          if (location.trim().isNotEmpty) "di ${location.trim()}",
          "(${dateText.trim()} ${timeText.trim()})",
        ].join(" ");

        await NotificationService.scheduleNotification(
          id: id,
          title: "Reminder Reservasi",
          body: body.trim().isNotEmpty ? body : "Ada reservasi sekarang.",
          dateTime: rt,
        );
      }

      await FirebaseFirestore.instance.collection('trip_plans').doc(tripDocId).set(
        {
          'notifications_signature_v2': signature,
          'notifications_scheduled_v2': true,
        },
        SetOptions(merge: true),
      );

      _scheduledTripIds.add(tripDocId);
    } catch (e) {
      debugPrint("ERROR scheduling itinerary/reservation for $tripDocId: $e");
    } finally {
      _schedulingTripIds.remove(tripDocId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cBg,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(64),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(
              bottom: BorderSide(color: _cBorder, width: 1),
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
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
                      boxShadow: [
                        BoxShadow(
                          color: _cPrimary.withOpacity(0.18),
                          blurRadius: 18,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.flight_takeoff_rounded, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      "My Trips",
                      style: _h2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  StreamBuilder<int>(
                    stream: NotificationRepository.streamUnreadCount(),
                    builder: (context, snapshot) {
                      final unreadCount = snapshot.data ?? 0;
                      return Stack(
                        children: [
                          IconButton(
                            tooltip: "Notifikasi",
                            icon: const Icon(Icons.notifications_rounded, color: _cText),
                            onPressed: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const NotificationPage()),
                              );
                            },
                          ),
                          if (unreadCount > 0)
                            Positioned(
                              right: 6,
                              top: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEF4444),
                                  borderRadius: BorderRadius.circular(99),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.12),
                                      blurRadius: 10,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                                child: Text(
                                  unreadCount > 99 ? "99+" : unreadCount.toString(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    height: 1.1,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  IconButton(
                    tooltip: "Logout",
                    icon: const Icon(Icons.logout_rounded, color: _cText),
                    onPressed: () => ApiService.logout(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: _buildHomeTab(),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: _cBorder, width: 1)),
        ),
        child: BottomNavigationBar(
          currentIndex: _selectedIndex,
          onTap: (index) async {
            if (index == 1) {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const NotificationPage()),
              );
              setState(() => _selectedIndex = 0);
            } else if (index == 2) {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const NewPlanPage()),
              );
              setState(() => _selectedIndex = 0);
            } else if (index == 3) {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ProfilePage()),
              );
              setState(() => _selectedIndex = 0);
            } else {
              setState(() => _selectedIndex = index);
            }
          },
          backgroundColor: Colors.white,
          type: BottomNavigationBarType.fixed,
          elevation: 0,
          selectedItemColor: _cPrimary,
          unselectedItemColor: const Color(0xFF94A3B8),
          selectedFontSize: 12,
          unselectedFontSize: 12,
          showUnselectedLabels: true,
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.home_filled), label: 'Home'),
            BottomNavigationBarItem(icon: Icon(Icons.notifications_rounded), label: 'Notif'),
            BottomNavigationBarItem(icon: Icon(Icons.add_circle_outline_rounded), label: 'Plan'),
            BottomNavigationBarItem(icon: Icon(Icons.person_outline_rounded), label: 'Profile'),
          ],
        ),
      ),
    );
  }

  // ======================= HOME TAB =======================
  Widget _buildHomeTab() {
    final dateFormat = DateFormat('dd MMM yyyy');

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('trip_plans')
          .where('user_id', isEqualTo: FirebaseAuth.instance.currentUser?.uid)
          .orderBy('start_date', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(child: Text('Terjadi kesalahan: ${snapshot.error}'));
        }

        final docs = snapshot.data?.docs ?? [];

        // ======= JADWALKAN NOTIFIKASI =======
        for (var doc in docs) {
          _scheduleTripNotifications(doc);
        }

        final greetName = userName.trim().isEmpty ? "Traveler" : userName.trim();

        // EMPTY STATE
        if (docs.isEmpty) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _headerCard(
                  title: "Halo, $greetName 👋",
                  subtitle: "Belum ada rencana perjalanan. Yuk buat trip pertama kamu!",
                  primaryActionText: "Buat Trip Baru",
                  onPrimaryAction: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const NewPlanPage()),
                    );
                  },
                ),
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _cBorder),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: _cPrimary.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.tips_and_updates_rounded, color: _cPrimary),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          "Tip: Tambahkan itinerary dan reservasi biar notifikasi pengingat jalan otomatis.",
                          style: _muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        // LIST STATE
        return RefreshIndicator(
          color: _cPrimary,
          onRefresh: () async {
            // StreamBuilder sudah auto-update; ini untuk UX (pull-to-refresh)
            await Future<void>.delayed(const Duration(milliseconds: 300));
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _headerCard(
                  title: "Halo, $greetName 👋",
                  subtitle: "Ini daftar perjalananmu. Tap kartu untuk lihat detail cepat.",
                  primaryActionText: "Tambah Trip",
                  onPrimaryAction: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const NewPlanPage()),
                    );
                  },
                ),
                const SizedBox(height: 18),
                ListView.builder(
                  itemCount: docs.length,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemBuilder: (context, index) {
                    return _buildTripCard(docs[index], dateFormat);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _headerCard({
    required String title,
    required String subtitle,
    required String primaryActionText,
    required VoidCallback onPrimaryAction,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _cPrimary.withOpacity(0.12),
            _cPrimaryDark.withOpacity(0.06),
            Colors.white,
          ],
        ),
        border: Border.all(color: _cBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, 10),
          )
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: _h1),
                const SizedBox(height: 6),
                Text(subtitle, style: _muted),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _cPrimary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              elevation: 0,
            ),
            onPressed: onPrimaryAction,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(
              primaryActionText,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  // ======================= TRIP CARD =======================
  Widget _buildTripCard(QueryDocumentSnapshot doc, DateFormat dateFormat) {
    final data = doc.data() as Map<String, dynamic>;

    final String destination = (data['destination'] ?? '') as String;

    // ✅ Sesuai NewPlanPage: cover_base64
    final String? coverBase64 = data['cover_base64'] as String?;

    final Timestamp? startTs = data['start_date'];
    final Timestamp? endTs = data['end_date'];
    final DateTime? startDate = startTs?.toDate();
    final DateTime? endDate = endTs?.toDate();

    final String startText = startDate != null ? dateFormat.format(startDate) : '-';
    final String endText = endDate != null ? dateFormat.format(endDate) : '-';

    int? daysLeft;
    bool isPast = false;
    if (endDate != null) {
      daysLeft = endDate.difference(DateTime.now()).inDays;
      isPast = endDate.isBefore(DateTime.now());
    }

    // Hitung total budget
    final List budgets = (data['budgets'] ?? []) as List<dynamic>;
    int totalBudget = 0;
    for (final b in budgets) {
      final amount = (b['amount'] ?? 0);
      if (amount is int) {
        totalBudget += amount;
      } else if (amount is double) {
        totalBudget += amount.toInt();
      }
    }

    Widget coverWidget() {
      if (coverBase64 != null && coverBase64.trim().isNotEmpty) {
        try {
          final bytes = base64Decode(coverBase64);
          return Image.memory(
            bytes,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          );
        } catch (_) {}
      }

      final url = _getImageForDestination(destination);
      return Image.network(
        url,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            color: Colors.grey[200],
            alignment: Alignment.center,
            child: const Icon(Icons.broken_image_outlined),
          );
        },
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Container(
            color: Colors.grey[200],
            alignment: Alignment.center,
            child: const CircularProgressIndicator(),
          );
        },
      );
    }

    final titleText = destination.isEmpty ? 'Trip tanpa judul' : destination;

    final String statusText = (daysLeft == null)
        ? "-"
        : (isPast
            ? "Trip selesai"
            : (daysLeft >= 0 ? "$daysLeft hari lagi" : "Trip selesai"));

    final Color statusColor = isPast ? const Color(0xFF94A3B8) : _cPrimary;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _cBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 18,
            offset: const Offset(0, 12),
          )
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => TripDetailPage(tripDoc: doc)),
          );
        },
        child: Column(
          children: [
            SizedBox(
              height: 180,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  coverWidget(),
                  // overlay gradient biar teks kebaca
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withOpacity(0.08),
                          Colors.black.withOpacity(0.45),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 12,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                titleText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  height: 1.1,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const Icon(Icons.date_range_rounded, size: 16, color: Colors.white70),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      '$startText - $endText',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.16),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: Colors.white.withOpacity(0.22)),
                          ),
                          child: Text(
                            'Rp $totalBudget',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                              height: 1.1,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.schedule_rounded, size: 16, color: statusColor),
                            const SizedBox(width: 6),
                            Text(
                              statusText,
                              style: TextStyle(
                                color: isPast ? const Color(0xFF94A3B8) : const Color(0xFF334155),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          "Tap kartu untuk lihat detail. Gunakan tombol Update untuk edit trip.",
                          style: _muted,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    children: [
                      SizedBox(
                        width: 130,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: _cPrimary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            elevation: 0,
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => EditTripPage(tripDoc: doc)),
                            );
                          },
                          icon: const Icon(Icons.edit_rounded, size: 18),
                          label: const Text(
                            "Update",
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: 130,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _cPrimary,
                            side: BorderSide(color: _cPrimary.withOpacity(0.55)),
                            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => TripDetailPage(tripDoc: doc)),
                            );
                          },
                          icon: const Icon(Icons.visibility_rounded, size: 18),
                          label: const Text(
                            "Detail",
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
