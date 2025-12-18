import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

// ✅ Notifikasi (tetap)
import 'package:tourin_app/services/notification.dart';

class EditTripPage extends StatefulWidget {
  final DocumentSnapshot tripDoc;

  const EditTripPage({super.key, required this.tripDoc});

  @override
  State<EditTripPage> createState() => _EditTripPageState();
}

class _EditTripPageState extends State<EditTripPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  bool isSaving = false;

  // tujuan perjalanan
  final TextEditingController _destinationC = TextEditingController();

  DateTime? startDate;
  DateTime? endDate;
  int totalDays = 0;

  // [ [ {time, activity}, ... ], [ ... ], ... ]
  List<List<Map<String, String>>> activitiesByDay = [];

  final PageController pageController = PageController();

  // budget & reservasi
  List<Map<String, dynamic>> budgets = [];
  List<Map<String, String>> reservations = [];

  // =========================
  // ✅ COVER IMAGE (SAMA DENGAN NewPlanPage)
  // =========================
  XFile? _newCoverImage; // preview lokal kalau user ganti
  String? _coverBase64; // yang disimpan ke firestore
  final ImagePicker _picker = ImagePicker();

  // Firestore doc limit 1MB, base64 +33% => batasi mentah < 600KB
  static const int _maxRawImageBytes = 600 * 1024;

  // =========================
  // ✅ RESERVATION VALIDATION (LOGIC BARU)
  // =========================
  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  DateTime? _parseReservationDate(String? dateStr) {
    final s = (dateStr ?? '').trim();
    if (s.isEmpty) return null;
    try {
      return DateFormat('dd MMM yyyy').parseStrict(s);
    } catch (_) {
      return null;
    }
  }

  bool _isDateWithinTrip(DateTime d) {
    if (startDate == null || endDate == null) return false;
    final day = _dateOnly(d);
    final s = _dateOnly(startDate!);
    final e = _dateOnly(endDate!);
    return !day.isBefore(s) && !day.isAfter(e);
  }

  bool get _reservationsAreValid {
    if (reservations.isEmpty) return true;
    if (startDate == null || endDate == null) return false;

    for (final r in reservations) {
      final d = _parseReservationDate(r['date']);
      if (d == null) return false;
      if (!_isDateWithinTrip(d)) return false;
    }
    return true;
  }

  void _showReservationOutOfRangeSnack() {
    if (!mounted) return;
    final s = startDate != null ? DateFormat('dd MMM yyyy').format(startDate!) : '-';
    final e = endDate != null ? DateFormat('dd MMM yyyy').format(endDate!) : '-';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("Tanggal reservasi harus di antara $s s/d $e.")),
    );
  }

  bool get canSave =>
      !isSaving &&
      startDate != null &&
      endDate != null &&
      _destinationC.text.trim().isNotEmpty &&
      budgets.isNotEmpty &&
      _reservationsAreValid;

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
        fontWeight: FontWeight.w800,
        height: 1.1,
        letterSpacing: -0.2,
        color: _cText,
      );

  TextStyle get _h2 => const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w800,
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

  InputDecoration _inputDecoration({
    required String hint,
    String? label,
    Widget? prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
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
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
    );
  }

  // =========================
  // LIFECYCLE
  // =========================
  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _initFromDoc();
  }

  void _initFromDoc() {
    final data = widget.tripDoc.data() as Map<String, dynamic>;

    // ❌ KALENDER DIHAPUS TOTAL (tidak baca calendar_added)
    _destinationC.text = (data['destination'] ?? '') as String;

    final Timestamp? startTs = data['start_date'];
    final Timestamp? endTs = data['end_date'];
    startDate = startTs?.toDate();
    endDate = endTs?.toDate();

    if (startDate != null && endDate != null) {
      totalDays = endDate!.difference(startDate!).inDays + 1;
    }

    activitiesByDay = List.generate(totalDays, (_) => []);
    final List<dynamic> rawActivities = (data['activities_by_day'] ?? []) as List<dynamic>;

    for (final dayData in rawActivities) {
      final int dayIndex = (dayData['day'] ?? 1) - 1;
      final List<dynamic> acts = dayData['activities'] ?? [];
      if (dayIndex >= 0 && dayIndex < activitiesByDay.length) {
        activitiesByDay[dayIndex] = acts.map<Map<String, String>>((a) {
          return {
            'time': (a['time'] ?? '').toString(),
            'activity': (a['activity'] ?? '').toString(),
          };
        }).toList();
      }
    }

    budgets = List<Map<String, dynamic>>.from((data['budgets'] ?? []) as List<dynamic>);

    reservations = (data['reservations'] ?? [])
        .map<Map<String, String>>((r) => {
              'title': (r['title'] ?? '').toString(),
              'location': (r['location'] ?? '').toString(),
              'date': (r['date'] ?? '').toString(),
              'time': (r['time'] ?? '').toString(),
            })
        .toList();

    // ✅ load cover dari firestore
    _coverBase64 = (data['cover_base64'] as String?)?.trim();

    setState(() {});
  }

  @override
  void dispose() {
    _tabController.dispose();
    pageController.dispose();
    _destinationC.dispose();
    super.dispose();
  }

  // =======================
  // ✅ PICK / REMOVE COVER
  // =======================
  Future<void> _pickNewCover() async {
    try {
      final file = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 75);
      if (file == null) return;

      final bytes = await File(file.path).readAsBytes();
      if (bytes.length > _maxRawImageBytes) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Ukuran gambar terlalu besar. Pilih gambar < 600KB ya."),
          ),
        );
        return;
      }

      setState(() {
        _newCoverImage = file;
        _coverBase64 = base64Encode(bytes);
      });
    } catch (e) {
      debugPrint("ERROR pick cover: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Gagal memilih gambar: $e")),
      );
    }
  }

  void _removeCover() {
    setState(() {
      _newCoverImage = null;
      _coverBase64 = null;
    });
  }

  // =======================
  // HANDLE SAVE
  // =======================
  Future<void> _handleSavePressed() async {
    if (!_reservationsAreValid) {
      _showReservationOutOfRangeSnack();
      return;
    }
    if (!canSave) return;

    setState(() => isSaving = true);

    try {
      await _updateTripPlan().timeout(const Duration(seconds: 20));

      // ✅ tetap: schedule ulang notifikasi
      await _rescheduleTripNotificationsSafely();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Perubahan berhasil disimpan ✅")),
      );
      Navigator.pop(context);
    } on TimeoutException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Timeout. Cek internet / Firestore.")),
      );
    } on FirebaseException catch (e) {
      debugPrint("FirebaseException: ${e.code} | ${e.message}");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Gagal: ${e.code} | ${e.message}")),
      );
    } catch (e) {
      debugPrint("Error: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Gagal: $e")),
      );
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  // ================================================================
  // ✅ UPDATE KE FIRESTORE (TERMASUK FOTO cover_base64)
  // ================================================================
  Future<void> _updateTripPlan() async {
    if (!_reservationsAreValid) {
      throw Exception("Reservasi di luar rentang tanggal trip.");
    }

    final List<Map<String, dynamic>> activitiesNormalized = [];
    for (int i = 0; i < activitiesByDay.length; i++) {
      activitiesNormalized.add({
        'day': i + 1,
        'activities': activitiesByDay[i],
      });
    }

    final Map<String, dynamic> tripData = {
      'destination': _destinationC.text.trim(),
      'start_date': startDate != null ? Timestamp.fromDate(startDate!) : null,
      'end_date': endDate != null ? Timestamp.fromDate(endDate!) : null,
      'activities_by_day': activitiesNormalized,
      'budgets': budgets,
      'reservations': reservations,

      'cover_base64': _coverBase64,
      'updated_at': FieldValue.serverTimestamp(),
    };

    await widget.tripDoc.reference.set(tripData, SetOptions(merge: true));
  }

  // ================================================================
  // ✅ LOGIKA NOTIFIKASI (TETAP)
  // ================================================================
  int stableIdFromString(String s) {
    const int fnvPrime = 16777619;
    int hash = 2166136261;
    for (final unit in s.codeUnits) {
      hash ^= unit;
      hash = (hash * fnvPrime) & 0xFFFFFFFF;
    }
    return hash & 0x7FFFFFFF;
  }

  TimeOfDay? _parseTimeOfDay(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return null;

    try {
      final dt = DateFormat('HH:mm').parseStrict(t);
      return TimeOfDay(hour: dt.hour, minute: dt.minute);
    } catch (_) {}

    try {
      final dt = DateFormat('H:mm').parseStrict(t);
      return TimeOfDay(hour: dt.hour, minute: dt.minute);
    } catch (_) {}

    try {
      final dt = DateFormat('h:mm a').parseStrict(t);
      return TimeOfDay(hour: dt.hour, minute: dt.minute);
    } catch (_) {}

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

  DateTime? _parseReservationDateStrict(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    try {
      return DateFormat('dd MMM yyyy').parseStrict(s);
    } catch (_) {
      return null;
    }
  }

  String _buildNotificationSignature({
    required String tripDocId,
    required DateTime startDate,
    required DateTime endDate,
    required String destination,
    required List<Map<String, dynamic>> activitiesByDayNormalized,
    required List<Map<String, String>> reservationsLocal,
  }) {
    final b = StringBuffer();
    b.write("v2|");
    b.write("trip:$tripDocId|");
    b.write("dest:${destination.trim()}|");
    b.write("start:${DateFormat('yyyy-MM-dd').format(startDate)}|");
    b.write("end:${DateFormat('yyyy-MM-dd').format(endDate)}|");

    b.write("days:${activitiesByDayNormalized.length}|");
    for (final dayObj in activitiesByDayNormalized) {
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

    b.write("res:${reservationsLocal.length}|");
    for (final r in reservationsLocal) {
      final title = (r['title'] ?? '').toString().trim();
      final loc = (r['location'] ?? '').toString().trim();
      final date = (r['date'] ?? '').toString().trim();
      final time = (r['time'] ?? '').toString().trim();
      b.write("[$date $time::$title@$loc]");
    }

    return stableIdFromString(b.toString()).toString();
  }

  Future<void> _rescheduleTripNotificationsSafely() async {
    if (startDate == null || endDate == null) return;

    final String tripDocId = widget.tripDoc.id;
    final String destination = _destinationC.text.trim();

    final List<Map<String, dynamic>> activitiesNormalized = [];
    for (int i = 0; i < activitiesByDay.length; i++) {
      activitiesNormalized.add({
        'day': i + 1,
        'activities': activitiesByDay[i],
      });
    }

    final snap = await FirebaseFirestore.instance.collection('trip_plans').doc(tripDocId).get();
    final data = snap.data() ?? {};
    final String signature = _buildNotificationSignature(
      tripDocId: tripDocId,
      startDate: startDate!,
      endDate: endDate!,
      destination: destination,
      activitiesByDayNormalized: activitiesNormalized,
      reservationsLocal: reservations,
    );

    final String? savedSig = data['notifications_signature_v2']?.toString();
    if (savedSig != null && savedSig == signature) {
      return;
    }

    // 1) schedule itinerary
    for (final dayObj in activitiesNormalized) {
      final int dayNumber = (dayObj['day'] ?? 1) is int
          ? (dayObj['day'] ?? 1) as int
          : int.tryParse((dayObj['day'] ?? '1').toString()) ?? 1;

      final List acts = (dayObj['activities'] is List) ? (dayObj['activities'] as List) : <dynamic>[];

      final DateTime dayDate = DateTime(startDate!.year, startDate!.month, startDate!.day)
          .add(Duration(days: dayNumber - 1));

      for (final aRaw in acts) {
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

    // 2) schedule reservations
    for (final r in reservations) {
      final String title = (r['title'] ?? '').toString();
      final String location = (r['location'] ?? '').toString();
      final String dateText = (r['date'] ?? '').toString();
      final String timeText = (r['time'] ?? '').toString();

      final DateTime? d = _parseReservationDateStrict(dateText);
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

    // 3) simpan signature terbaru
    await FirebaseFirestore.instance.collection('trip_plans').doc(tripDocId).set(
      {
        'notifications_signature_v2': signature,
        'notifications_scheduled_v2': true,
      },
      SetOptions(merge: true),
    );
  }

  // ================================================================
  // UI
  // ================================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cBg,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(112),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(bottom: BorderSide(color: _cBorder, width: 1)),
          ),
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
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
                          "Update Trip",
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
                        child: const Icon(Icons.edit_rounded, color: Colors.white, size: 20),
                      ),
                    ],
                  ),
                ),
                TabBar(
                  controller: _tabController,
                  labelColor: _cPrimary,
                  unselectedLabelColor: const Color(0xFF94A3B8),
                  indicatorColor: _cPrimary,
                  indicatorWeight: 3,
                  labelStyle: const TextStyle(fontWeight: FontWeight.w800),
                  tabs: const [
                    Tab(text: "Itinerary"),
                    Tab(text: "Budget"),
                    Tab(text: "Reservasi"),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),

      // ✅ BOTTOM BAR: KALENDER DIHAPUS TOTAL, TINGGAL TOMBOL SAVE
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: _cBorder, width: 1)),
        ),
        child: SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: canSave ? _cPrimary : const Color(0xFFCBD5E1),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 0,
            ),
            onPressed: canSave ? _handleSavePressed : null,
            child: isSaving
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Text(
                    "Simpan Perubahan",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
          ),
        ),
      ),

      body: TabBarView(
        controller: _tabController,
        children: [
          buildItineraryTab(),
          buildBudgetTab(),
          buildReservationTab(),
        ],
      ),
    );
  }

  // =========================
  // TAB ITINERARY
  // =========================
  Widget buildItineraryTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Lokasi Tujuan", style: _h2),
          const SizedBox(height: 10),
          _card(
            child: TextField(
              controller: _destinationC,
              decoration: _inputDecoration(
                hint: "Masukkan lokasi perjalanan...",
                prefixIcon: const Icon(Icons.location_on_outlined),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: 14),
          Text("Tanggal Perjalanan", style: _h2),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => pickStartDate(context),
                  borderRadius: BorderRadius.circular(16),
                  child: _dateTile(startDate, "Tanggal mulai"),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap: () => pickEndDate(context),
                  borderRadius: BorderRadius.circular(16),
                  child: _dateTile(endDate, "Tanggal selesai"),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          _card(child: _buildCoverEditor()),
          const SizedBox(height: 14),

          if (totalDays > 0) _card(child: buildDaySlider(), padding: const EdgeInsets.all(10)),
          if (totalDays > 0) const SizedBox(height: 14),

          if (totalDays > 0)
            _card(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
              child: SizedBox(
                height: 520,
                child: PageView.builder(
                  controller: pageController,
                  itemCount: totalDays,
                  itemBuilder: (context, i) => buildActivityListForDay(i),
                ),
              ),
            )
          else
            Text("Pilih tanggal start & end untuk membuat Days Plan.", style: _muted),
        ],
      ),
    );
  }

  Widget _dateTile(DateTime? date, String label) {
    final isSelected = date != null;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: isSelected ? _cPrimary.withOpacity(0.55) : _cBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 14,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(
            Icons.calendar_today_outlined,
            size: 18,
            color: isSelected ? _cPrimary : const Color(0xFF94A3B8),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              date == null ? label : DateFormat('dd MMM yyyy').format(date),
              style: TextStyle(
                color: _cText,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  // ✅ UI cover edit
  Widget _buildCoverEditor() {
    Widget preview;

    if (_newCoverImage != null) {
      preview = Image.file(
        File(_newCoverImage!.path),
        fit: BoxFit.cover,
        width: double.infinity,
        height: 170,
      );
    } else if (_coverBase64 != null && _coverBase64!.trim().isNotEmpty) {
      try {
        final bytes = base64Decode(_coverBase64!);
        preview = Image.memory(
          bytes,
          fit: BoxFit.cover,
          width: double.infinity,
          height: 170,
        );
      } catch (_) {
        preview = _emptyCoverPreview();
      }
    } else {
      preview = _emptyCoverPreview();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text("Cover Photo", style: _h2)),
            if (_coverBase64 != null && _coverBase64!.trim().isNotEmpty)
              TextButton.icon(
                onPressed: _removeCover,
                icon: const Icon(Icons.delete_outline),
                label: const Text("Hapus"),
                style: TextButton.styleFrom(foregroundColor: const Color(0xFFEF4444)),
              ),
          ],
        ),
        const SizedBox(height: 10),
        InkWell(
          onTap: _pickNewCover,
          borderRadius: BorderRadius.circular(18),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              height: 170,
              width: double.infinity,
              child: preview,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickNewCover,
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text("Ganti Foto", style: TextStyle(fontWeight: FontWeight.w800)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _cPrimary,
                  side: BorderSide(color: _cPrimary.withOpacity(0.55)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: (_coverBase64 == null || _coverBase64!.isEmpty) ? null : _removeCover,
                icon: const Icon(Icons.delete_outline),
                label: const Text("Hapus", style: TextStyle(fontWeight: FontWeight.w800)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFEF4444),
                  side: const BorderSide(color: Color(0xFFFECACA)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text("Tips: pilih gambar < 600KB agar penyimpanan aman.", style: _muted),
      ],
    );
  }

  Widget _emptyCoverPreview() {
    return Container(
      height: 170,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _cPrimary.withOpacity(0.12),
            _cPrimaryDark.withOpacity(0.06),
            Colors.white,
          ],
        ),
      ),
      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add_a_photo_outlined, size: 28, color: _cPrimary),
            SizedBox(height: 8),
            Text(
              "Tap untuk ganti cover",
              style: TextStyle(fontWeight: FontWeight.w800, color: _cText),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildDaySlider() {
    final current = (pageController.hasClients ? pageController.page?.round() : 0) ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Days Plan", style: _h2),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: List.generate(totalDays, (index) {
              final selected = current == index;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text("Day ${index + 1}"),
                  selected: selected,
                  selectedColor: _cPrimary,
                  backgroundColor: Colors.white,
                  side: BorderSide(color: selected ? _cPrimary : _cBorder, width: 1.2),
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : _cText,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                  onSelected: (_) {
                    pageController.animateToPage(
                      index,
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                    );
                    setState(() {});
                  },
                ),
              );
            }),
          ),
        ),
      ],
    );
  }

  Widget buildActivityListForDay(int day) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text("Day ${day + 1} Plan", style: _h1)),
            FilledButton.icon(
              onPressed: () => addActivity(day),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text("Tambah", style: TextStyle(fontWeight: FontWeight.w800)),
              style: FilledButton.styleFrom(
                backgroundColor: _cPrimary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                elevation: 0,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: activitiesByDay[day].isEmpty
              ? Center(child: Text("Belum ada aktivitas.\nTap Tambah untuk mulai.", textAlign: TextAlign.center, style: _muted))
              : ListView.separated(
                  itemCount: activitiesByDay[day].length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final item = activitiesByDay[day][i];
                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: _cBorder),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        leading: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: _cPrimary.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            item['time'] ?? '',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: _cPrimary,
                            ),
                          ),
                        ),
                        title: Text(
                          item['activity'] ?? '',
                          style: const TextStyle(fontWeight: FontWeight.w800, color: _cText),
                        ),
                        trailing: const Icon(Icons.edit_outlined, color: _cText),
                        onTap: () => editActivity(day, i),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void addActivity(int dayIndex) {
    final timeC = TextEditingController();
    final actC = TextEditingController();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogRootContext) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: Material(
            borderRadius: BorderRadius.circular(24),
            color: Colors.white,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text("Tambah Aktivitas", style: _h2)),
                      IconButton(
                        onPressed: () => Navigator.pop(dialogRootContext),
                        icon: const Icon(Icons.close, color: Colors.black54),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: timeC,
                    readOnly: true,
                    decoration: _inputDecoration(
                      hint: "Jam",
                      label: "Jam",
                      suffixIcon: const Icon(Icons.access_time),
                    ),
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: dialogRootContext,
                        initialTime: TimeOfDay.now(),
                        builder: (context, child) {
                          return Theme(
                            data: Theme.of(context).copyWith(
                              colorScheme: const ColorScheme.light(primary: _cPrimary),
                            ),
                            child: child!,
                          );
                        },
                      );
                      if (picked != null) {
                        timeC.text = picked.format(dialogRootContext);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: actC,
                    decoration: _inputDecoration(
                      hint: "Deskripsi aktivitas",
                      label: "Deskripsi aktivitas",
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _cPrimary,
                            side: BorderSide(color: _cPrimary.withOpacity(0.55)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: () => Navigator.pop(dialogRootContext),
                          child: const Text("Batal", style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: _cPrimary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            elevation: 0,
                          ),
                          onPressed: () {
                            setState(() {
                              activitiesByDay[dayIndex].add({
                                'time': timeC.text,
                                'activity': actC.text,
                              });
                            });
                            Navigator.pop(dialogRootContext);
                          },
                          child: const Text("Simpan", style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void editActivity(int dayIndex, int actIndex) {
    final timeC = TextEditingController(text: activitiesByDay[dayIndex][actIndex]['time']);
    final actC = TextEditingController(text: activitiesByDay[dayIndex][actIndex]['activity']);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogRootContext) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: Material(
            borderRadius: BorderRadius.circular(24),
            color: Colors.white,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text("Edit Aktivitas", style: _h2)),
                      IconButton(
                        onPressed: () => Navigator.pop(dialogRootContext),
                        icon: const Icon(Icons.close, color: Colors.black54),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: timeC,
                    readOnly: true,
                    decoration: _inputDecoration(
                      hint: "Jam",
                      label: "Jam",
                      suffixIcon: const Icon(Icons.access_time),
                    ),
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: dialogRootContext,
                        initialTime: TimeOfDay.now(),
                        builder: (context, child) {
                          return Theme(
                            data: Theme.of(context).copyWith(
                              colorScheme: const ColorScheme.light(primary: _cPrimary),
                            ),
                            child: child!,
                          );
                        },
                      );
                      if (picked != null) {
                        timeC.text = picked.format(dialogRootContext);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: actC,
                    decoration: _inputDecoration(
                      hint: "Deskripsi aktivitas",
                      label: "Deskripsi aktivitas",
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _cPrimary,
                            side: BorderSide(color: _cPrimary.withOpacity(0.55)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: () => Navigator.pop(dialogRootContext),
                          child: const Text("Batal", style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: _cPrimary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            elevation: 0,
                          ),
                          onPressed: () {
                            setState(() {
                              activitiesByDay[dayIndex][actIndex] = {
                                'time': timeC.text,
                                'activity': actC.text,
                              };
                            });
                            Navigator.pop(dialogRootContext);
                          },
                          child: const Text("Simpan", style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> pickStartDate(BuildContext context) async {
    final date = await showDatePicker(
      context: context,
      initialDate: startDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(primary: _cPrimary),
          ),
          child: child!,
        );
      },
    );
    if (date != null) {
      setState(() {
        startDate = date;
        updateDayCount();
      });
    }
  }

  Future<void> pickEndDate(BuildContext context) async {
    final date = await showDatePicker(
      context: context,
      initialDate: endDate ?? (startDate ?? DateTime.now()),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(primary: _cPrimary),
          ),
          child: child!,
        );
      },
    );
    if (date != null) {
      setState(() {
        endDate = date;
        updateDayCount();
      });
    }
  }

  void updateDayCount() {
    if (startDate != null && endDate != null) {
      totalDays = endDate!.difference(startDate!).inDays + 1;
      activitiesByDay = List.generate(totalDays, (index) {
        if (index < activitiesByDay.length) return activitiesByDay[index];
        return <Map<String, String>>[];
      });
      setState(() {});
    }
  }

  // ================================================================
  // TAB BUDGET
  // ================================================================
  Widget buildBudgetTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      child: Column(
        children: [
          if (budgets.isEmpty)
            _card(
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: _cPrimary.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.account_balance_wallet_rounded, color: _cPrimary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text("Belum ada budget. Tambahkan minimal 1 budget untuk bisa save.", style: _muted)),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: budgets.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final item = budgets[i];
                return _card(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: ListTile(
                    title: Text(item['item']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w800, color: _cText)),
                    subtitle: Text(item['desc']?.toString() ?? '', style: _muted),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          "Rp ${item['amount'] ?? 0}",
                          style: const TextStyle(fontWeight: FontWeight.w900, color: _cPrimary),
                        ),
                        IconButton(icon: const Icon(Icons.edit_rounded), onPressed: () => editBudget(i)),
                        IconButton(icon: const Icon(Icons.delete_outline_rounded), onPressed: () => deleteBudget(i)),
                      ],
                    ),
                  ),
                );
              },
            ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton.icon(
              onPressed: openAddBudgetForm,
              icon: const Icon(Icons.add_rounded),
              label: const Text("Tambah Budget", style: TextStyle(fontWeight: FontWeight.w900)),
              style: FilledButton.styleFrom(
                backgroundColor: _cPrimary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void openAddBudgetForm() {
    final nameC = TextEditingController();
    final descC = TextEditingController();
    final amountC = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogRootContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Tambah Budget", style: TextStyle(fontWeight: FontWeight.w900)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameC, decoration: _inputDecoration(hint: "Nama", label: "Nama")),
            const SizedBox(height: 10),
            TextField(controller: descC, decoration: _inputDecoration(hint: "Deskripsi", label: "Deskripsi")),
            const SizedBox(height: 10),
            TextField(
              controller: amountC,
              keyboardType: TextInputType.number,
              decoration: _inputDecoration(hint: "Biaya (Rp)", label: "Biaya (Rp)"),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogRootContext), child: const Text("Batal")),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _cPrimary, foregroundColor: Colors.white),
            onPressed: () {
              setState(() {
                budgets.add({
                  'item': nameC.text,
                  'desc': descC.text,
                  'amount': int.tryParse(amountC.text) ?? 0,
                });
              });
              Navigator.pop(dialogRootContext);
            },
            child: const Text("Simpan", style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }

  void editBudget(int index) {
    final budget = budgets[index];

    final nameC = TextEditingController(text: budget['item']?.toString() ?? '');
    final descC = TextEditingController(text: budget['desc']?.toString() ?? '');
    final amountC = TextEditingController(text: (budget['amount'] ?? 0).toString());

    showDialog(
      context: context,
      builder: (dialogRootContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Edit Budget", style: TextStyle(fontWeight: FontWeight.w900)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameC, decoration: _inputDecoration(hint: "Nama", label: "Nama")),
            const SizedBox(height: 10),
            TextField(controller: descC, decoration: _inputDecoration(hint: "Deskripsi", label: "Deskripsi")),
            const SizedBox(height: 10),
            TextField(
              controller: amountC,
              keyboardType: TextInputType.number,
              decoration: _inputDecoration(hint: "Biaya (Rp)", label: "Biaya (Rp)"),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogRootContext), child: const Text("Batal")),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _cPrimary, foregroundColor: Colors.white),
            onPressed: () {
              setState(() {
                budgets[index] = {
                  'item': nameC.text,
                  'desc': descC.text,
                  'amount': int.tryParse(amountC.text) ?? 0,
                };
              });
              Navigator.pop(dialogRootContext);
            },
            child: const Text("Simpan", style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }

  void deleteBudget(int index) {
    setState(() {
      budgets.removeAt(index);
    });
  }

  // ================================================================
  // TAB RESERVASI
  // ================================================================
  Widget buildReservationTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      child: Column(
        children: [
          if (reservations.isEmpty)
            _card(
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: _cPrimary.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.event_available_rounded, color: _cPrimary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      "Tambahkan reservasi (opsional). Tanggal wajib di dalam rentang trip.",
                      style: _muted,
                    ),
                  ),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: reservations.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final item = reservations[i];
                return _card(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: ListTile(
                    title: Text(item['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.w900, color: _cText)),
                    subtitle: Text(
                      "${item['location'] ?? ''} • ${item['date'] ?? ''} • ${item['time'] ?? ''}",
                      style: _muted,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(icon: const Icon(Icons.edit_rounded), onPressed: () => editReservation(i)),
                        IconButton(icon: const Icon(Icons.delete_outline_rounded), onPressed: () => deleteReservation(i)),
                      ],
                    ),
                  ),
                );
              },
            ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton.icon(
              onPressed: openAddReservationForm,
              icon: const Icon(Icons.add_rounded),
              label: const Text("Tambah Reservasi", style: TextStyle(fontWeight: FontWeight.w900)),
              style: FilledButton.styleFrom(
                backgroundColor: _cPrimary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void openAddReservationForm() {
    final titleC = TextEditingController();
    final locationC = TextEditingController();
    final dateC = TextEditingController();
    final timeC = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogRootContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Tambah Reservasi", style: TextStyle(fontWeight: FontWeight.w900)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleC, decoration: _inputDecoration(hint: "Nama Tempat", label: "Nama Tempat")),
            const SizedBox(height: 10),
            TextField(controller: locationC, decoration: _inputDecoration(hint: "Lokasi", label: "Lokasi")),
            const SizedBox(height: 10),
            TextField(
              controller: dateC,
              readOnly: true,
              decoration: _inputDecoration(hint: "Tanggal", label: "Tanggal", suffixIcon: const Icon(Icons.calendar_today_outlined)),
              onTap: () async {
                if (startDate == null || endDate == null) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Isi dulu start date dan end date trip ya.")),
                  );
                  return;
                }

                final picked = await showDatePicker(
                  context: dialogRootContext,
                  initialDate: startDate!,
                  firstDate: _dateOnly(startDate!),
                  lastDate: _dateOnly(endDate!),
                  builder: (context, child) {
                    return Theme(
                      data: Theme.of(context).copyWith(
                        colorScheme: const ColorScheme.light(primary: _cPrimary),
                      ),
                      child: child!,
                    );
                  },
                );

                if (picked != null) {
                  if (!_isDateWithinTrip(picked)) {
                    _showReservationOutOfRangeSnack();
                    return;
                  }
                  dateC.text = DateFormat('dd MMM yyyy').format(picked);
                }
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: timeC,
              readOnly: true,
              decoration: _inputDecoration(hint: "Jam", label: "Jam", suffixIcon: const Icon(Icons.access_time)),
              onTap: () async {
                final picked = await showTimePicker(
                  context: dialogRootContext,
                  initialTime: TimeOfDay.now(),
                  builder: (context, child) {
                    return Theme(
                      data: Theme.of(context).copyWith(
                        colorScheme: const ColorScheme.light(primary: _cPrimary),
                      ),
                      child: child!,
                    );
                  },
                );
                if (picked != null) timeC.text = picked.format(dialogRootContext);
              },
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogRootContext), child: const Text("Batal")),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _cPrimary, foregroundColor: Colors.white),
            onPressed: () {
              final d = _parseReservationDate(dateC.text);
              if (d == null || !_isDateWithinTrip(d)) {
                _showReservationOutOfRangeSnack();
                return;
              }

              setState(() {
                reservations.add({
                  'title': titleC.text,
                  'location': locationC.text,
                  'date': dateC.text,
                  'time': timeC.text,
                });
              });
              Navigator.pop(dialogRootContext);
            },
            child: const Text("Simpan", style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }

  void editReservation(int index) {
    final item = reservations[index];

    final titleC = TextEditingController(text: item['title']);
    final locationC = TextEditingController(text: item['location']);
    final dateC = TextEditingController(text: item['date']);
    final timeC = TextEditingController(text: item['time']);

    showDialog(
      context: context,
      builder: (dialogRootContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Edit Reservasi", style: TextStyle(fontWeight: FontWeight.w900)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleC, decoration: _inputDecoration(hint: "Nama Tempat", label: "Nama Tempat")),
            const SizedBox(height: 10),
            TextField(controller: locationC, decoration: _inputDecoration(hint: "Lokasi", label: "Lokasi")),
            const SizedBox(height: 10),
            TextField(
              controller: dateC,
              readOnly: true,
              decoration: _inputDecoration(hint: "Tanggal", label: "Tanggal", suffixIcon: const Icon(Icons.calendar_today_outlined)),
              onTap: () async {
                if (startDate == null || endDate == null) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Isi dulu start date dan end date trip ya.")),
                  );
                  return;
                }

                final initial = _parseReservationDate(dateC.text) ?? startDate!;
                final picked = await showDatePicker(
                  context: dialogRootContext,
                  initialDate: _isDateWithinTrip(initial) ? initial : startDate!,
                  firstDate: _dateOnly(startDate!),
                  lastDate: _dateOnly(endDate!),
                  builder: (context, child) {
                    return Theme(
                      data: Theme.of(context).copyWith(
                        colorScheme: const ColorScheme.light(primary: _cPrimary),
                      ),
                      child: child!,
                    );
                  },
                );

                if (picked != null) {
                  if (!_isDateWithinTrip(picked)) {
                    _showReservationOutOfRangeSnack();
                    return;
                  }
                  dateC.text = DateFormat('dd MMM yyyy').format(picked);
                }
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: timeC,
              readOnly: true,
              decoration: _inputDecoration(hint: "Jam", label: "Jam", suffixIcon: const Icon(Icons.access_time)),
              onTap: () async {
                final picked = await showTimePicker(
                  context: dialogRootContext,
                  initialTime: TimeOfDay.now(),
                  builder: (context, child) {
                    return Theme(
                      data: Theme.of(context).copyWith(
                        colorScheme: const ColorScheme.light(primary: _cPrimary),
                      ),
                      child: child!,
                    );
                  },
                );
                if (picked != null) timeC.text = picked.format(dialogRootContext);
              },
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogRootContext), child: const Text("Batal")),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _cPrimary, foregroundColor: Colors.white),
            onPressed: () {
              final d = _parseReservationDate(dateC.text);
              if (d == null || !_isDateWithinTrip(d)) {
                _showReservationOutOfRangeSnack();
                return;
              }

              setState(() {
                reservations[index] = {
                  'title': titleC.text,
                  'location': locationC.text,
                  'date': dateC.text,
                  'time': timeC.text,
                };
              });
              Navigator.pop(dialogRootContext);
            },
            child: const Text("Simpan", style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }

  void deleteReservation(int index) {
    setState(() {
      reservations.removeAt(index);
    });
  }
}
