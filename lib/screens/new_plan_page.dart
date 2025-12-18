import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:tourin_app/services/calendar_helper.dart';

class NewPlanPage extends StatefulWidget {
  const NewPlanPage({super.key});

  @override
  State<NewPlanPage> createState() => _NewPlanPageState();
}

class _NewPlanPageState extends State<NewPlanPage> with SingleTickerProviderStateMixin {
  // =========================
  // STATE (JANGAN UBAH BACKEND)
  // =========================
  String? draftTripId;

  // ✅ COVER: base64 (SESUAI EDIT)
  XFile? tripCoverImage;
  String? coverBase64; // ini yang disimpan ke Firestore
  final ImagePicker _picker = ImagePicker();

  // Firestore doc limit 1MB, base64 nambah size, jadi batasi raw bytes
  static const int _maxRawImageBytes = 600 * 1024;

  late TabController _tabController;

  // Destination & dates
  final TextEditingController _destinationC = TextEditingController();
  DateTime? startDate;
  DateTime? endDate;
  int totalDays = 0;

  // Activities per day:
  // activitiesByDay[dayIndex] = list activity map
  // item: { time:String, activity:String }
  List<List<Map<String, dynamic>>> activitiesByDay = [];

  final PageController pageController = PageController();

  // ✅ UX Day selector state & controllers
  int _currentDayIndex = 0;
  final ScrollController _dayChipsScrollC = ScrollController();

  // Budget & reservation
  List<Map<String, dynamic>> budgets = [];
  List<Map<String, String>> reservations = [];

  // =========================
  // UI THEME (WHITE - BLUE)
  // =========================
  static const Color _cPrimary = Color(0xFF1E6BFF);
  static const Color _cPrimaryDark = Color(0xFF0F4FD6);
  static const Color _cBg = Color(0xFFF6F9FF);
  static const Color _cText = Color(0xFF0F172A);
  static const Color _cSubtle = Color(0xFF64748B);
  static const Color _cBorder = Color(0xFFE6EEF9);

  Color get primaryBlue => _cPrimary;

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

  bool get canSave =>
      startDate != null &&
      endDate != null &&
      _destinationC.text.trim().isNotEmpty &&
      budgets.isNotEmpty;

  // =========================
  // LIFECYCLE
  // =========================
  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);

    // ✅ update day aktif ketika PageView geser
    pageController.addListener(() {
      final p = pageController.page;
      if (p == null) return;
      final idx = p.round().clamp(0, (totalDays - 1).clamp(0, 999999));
      if (idx != _currentDayIndex) {
        setState(() => _currentDayIndex = idx);
        _ensureDayChipVisible(idx);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    pageController.dispose();
    _dayChipsScrollC.dispose();
    _destinationC.dispose();
    super.dispose();
  }

  // =========================
  // ✅ IMAGE PICK (BASE64) - SESUAI EDIT
  // =========================
  Future<void> pickTripImage() async {
    try {
      final file = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 75);
      if (file == null) return;

      final bytes = await File(file.path).readAsBytes();
      if (bytes.length > _maxRawImageBytes) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Ukuran gambar terlalu besar. Pilih gambar < 600KB ya.")),
        );
        return;
      }

      setState(() {
        tripCoverImage = file;
        coverBase64 = base64Encode(bytes); // ✅ ini yang disimpan
      });
    } catch (e) {
      debugPrint("pickTripImage error: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Gagal memilih gambar: $e")),
      );
    }
  }

  void removeTripImage() {
    setState(() {
      tripCoverImage = null;
      coverBase64 = null;
    });
  }

  // =========================
  // ID DRAFT
  // =========================
  Future<String> ensureDraftTripId() async {
    if (draftTripId != null) return draftTripId!;
    final doc = FirebaseFirestore.instance.collection('trip_plans').doc();
    draftTripId = doc.id;
    return draftTripId!;
  }

  // =========================
  // ADD TO CALENDAR (tetap)
  // =========================
  void _addTripToCalendar() {
    debugPrint("ADD TO CALENDAR DIPANGGIL");
    if (startDate == null || endDate == null) return;

    final destination = _destinationC.text.trim();
    if (destination.isEmpty) return;

    final end = DateTime(endDate!.year, endDate!.month, endDate!.day, 23, 59);

    CalendarHelper.addTripToCalendar(
      title: "Trip ke $destination",
      description: "Rencana perjalanan dari Tourin App",
      location: destination,
      start: startDate!,
      end: end,
    );
  }

  // =========================
  // SAVE BUTTON HANDLER
  // =========================
  Future<void> _handleSavePressed() async {
    if (!canSave) return;

    try {
      await saveTripPlan();
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Rencana berhasil disimpan!")),
      );

      if (!mounted) return;
      Navigator.pop(context);
    } on FirebaseException catch (e) {
      debugPrint("FirebaseException saat menyimpan: ${e.code} - ${e.message}");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Gagal menyimpan rencana: ${e.code}")),
      );
    } catch (e) {
      debugPrint("Error lain saat menyimpan: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  // =========================
  // SMALL UI HELPERS
  // =========================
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
    bool readOnlyLike = false,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: readOnlyLike ? _cBg : const Color(0xFFF1F5FF),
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
  // BUILD
  // =========================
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
                          "New Trip Plan",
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
                        child: const Icon(Icons.map_rounded, color: Colors.white, size: 20),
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
                    Tab(text: "Days Plan"),
                    Tab(text: "Budget"),
                    Tab(text: "Reservation"),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: _cBorder, width: 1)),
        ),
        child: SizedBox(
          height: 52,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: canSave ? _cPrimary : const Color(0xFFCBD5E1),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 0,
            ),
            onPressed: canSave ? _handleSavePressed : null,
            child: const Text(
              "Selesai",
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
  // TAB 1: ITINERARY
  // =========================
  Widget buildItineraryTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Destination", style: _h2),
          const SizedBox(height: 10),
          _card(
            child: TextField(
              controller: _destinationC,
              decoration: _inputDecoration(
                hint: "Where are you going?",
                prefixIcon: const Icon(Icons.location_on_outlined),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: 14),

          Text("Trip Date", style: _h2),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => pickStartDate(context),
                  borderRadius: BorderRadius.circular(16),
                  child: _dateTile(startDate, "Start date"),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap: () => pickEndDate(context),
                  borderRadius: BorderRadius.circular(16),
                  child: _dateTile(endDate, "End date"),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (totalDays > 0) ...[
            _card(child: buildDaySlider(), padding: const EdgeInsets.all(10)),
            const SizedBox(height: 14),

            // ✅ COVER UPLOAD (base64) - tetap sama backend
            _card(child: buildTripImageSection()),
            const SizedBox(height: 14),

            _card(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
              child: SizedBox(
                height: 520,
                child: PageView.builder(
                  controller: pageController,
                  itemCount: totalDays,
                  itemBuilder: (context, i) {
                    return buildActivityListForDay(i);
                  },
                ),
              ),
            ),
          ] else ...[
            const SizedBox(height: 10),
            Text(
              "Pilih start & end date untuk membuat Days Plan.",
              style: _muted,
            ),
          ],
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

  // =========================
  // ✅ COVER UI (BASE64) - tampil + pick + delete
  // =========================
  Widget buildTripImageSection() {
    Widget preview;

    if (coverBase64 != null && coverBase64!.trim().isNotEmpty) {
      try {
        final bytes = base64Decode(coverBase64!);
        preview = ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Image.memory(
            bytes,
            fit: BoxFit.cover,
            width: double.infinity,
            height: 170,
          ),
        );
      } catch (_) {
        preview = _emptyCover();
      }
    } else {
      preview = _emptyCover();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text("Trip Cover Photo", style: _h2)),
            if (coverBase64 != null && coverBase64!.trim().isNotEmpty)
              TextButton.icon(
                onPressed: removeTripImage,
                icon: const Icon(Icons.delete_outline),
                label: const Text("Hapus"),
                style: TextButton.styleFrom(foregroundColor: const Color(0xFFEF4444)),
              ),
          ],
        ),
        const SizedBox(height: 10),
        InkWell(
          onTap: pickTripImage,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _cBorder),
            ),
            child: preview,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          "Tips: pilih gambar < 600KB agar penyimpanan aman.",
          style: _muted,
        ),
      ],
    );
  }

  Widget _emptyCover() {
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
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.add_a_photo_outlined, color: _cPrimary),
            SizedBox(height: 8),
            Text(
              "Tap untuk upload cover",
              style: TextStyle(fontWeight: FontWeight.w700, color: _cText),
            ),
          ],
        ),
      ),
    );
  }

  // =========================
  // ✅ DAY SLIDER (UX)
  // =========================
  Widget buildDaySlider() {
    final canGoPrev = _currentDayIndex > 0;
    final canGoNext = _currentDayIndex < totalDays - 1;

    return Row(
      children: [
        IconButton(
          tooltip: "Day sebelumnya",
          onPressed: canGoPrev ? () => _goToDay(_currentDayIndex - 1) : null,
          icon: const Icon(Icons.chevron_left),
          color: _cText,
        ),
        Expanded(
          child: SizedBox(
            height: 40,
            child: ListView.separated(
              controller: _dayChipsScrollC,
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemBuilder: (context, index) {
                final selected = index == _currentDayIndex;

                return ChoiceChip(
                  label: Text("Day ${index + 1}"),
                  selected: selected,
                  selectedColor: _cPrimary,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : _cText,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                  backgroundColor: Colors.white,
                  side: BorderSide(
                    color: selected ? _cPrimary : _cBorder,
                    width: 1.2,
                  ),
                  onSelected: (_) => _goToDay(index),
                );
              },
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemCount: totalDays,
            ),
          ),
        ),
        IconButton(
          tooltip: "Day berikutnya",
          onPressed: canGoNext ? () => _goToDay(_currentDayIndex + 1) : null,
          icon: const Icon(Icons.chevron_right),
          color: _cText,
        ),
      ],
    );
  }

  void _goToDay(int index) {
    if (index < 0 || index >= totalDays) return;

    setState(() => _currentDayIndex = index);

    pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );

    _ensureDayChipVisible(index);
  }

  void _ensureDayChipVisible(int index) {
    if (!_dayChipsScrollC.hasClients) return;

    const double approxItemExtent = 104; // chip + spacing
    final target = (index * approxItemExtent) - (approxItemExtent * 1.5);
    final clamped = target.clamp(0.0, _dayChipsScrollC.position.maxScrollExtent);

    _dayChipsScrollC.animateTo(
      clamped,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  Widget buildActivityListForDay(int day) {
    final items = activitiesByDay[day];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text("Day ${day + 1} Plan", style: _h1)),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _cPrimary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                elevation: 0,
              ),
              onPressed: () => addActivity(day),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text("Add"),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Text(
                    "No activities yet.\nTap \"Add\" to start.",
                    textAlign: TextAlign.center,
                    style: _muted,
                  ),
                )
              : ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final item = items[i];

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
                            (item['time'] ?? '') as String,
                            style: const TextStyle(
                              color: _cPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        title: Text(
                          (item['activity'] ?? '') as String,
                          style: const TextStyle(fontWeight: FontWeight.w700, color: _cText),
                        ),
                        trailing: IconButton(
                          tooltip: "Edit",
                          icon: const Icon(Icons.edit_outlined, color: _cText),
                          onPressed: () => editActivity(day, i),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // =========================
  // ADD ACTIVITY (logic sama)
  // =========================
  void addActivity(int dayIndex) {
    final actC = TextEditingController();
    final timeC = TextEditingController(text: "09:00");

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
                      Expanded(child: Text("Add Activity", style: _h2)),
                      IconButton(
                        onPressed: () => Navigator.pop(dialogRootContext),
                        icon: const Icon(Icons.close, color: Colors.black54),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text("Time", style: _h2.copyWith(fontSize: 14)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: timeC,
                    decoration: _inputDecoration(
                      hint: "HH:mm",
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.access_time),
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: dialogRootContext,
                            initialTime: TimeOfDay.now(),
                            builder: (context, child) {
                              return MediaQuery(
                                data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
                                child: child!,
                              );
                            },
                          );
                          if (picked != null) {
                            timeC.text =
                                "${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}";
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text("Activity", style: _h2.copyWith(fontSize: 14)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: actC,
                    decoration: _inputDecoration(hint: "Describe your activity"),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _cPrimary,
                            side: BorderSide(color: _cPrimary.withOpacity(0.5)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: () => Navigator.pop(dialogRootContext),
                          child: const Text("Cancel", style: TextStyle(fontWeight: FontWeight.w700)),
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
                            final regex = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$');
                            if (!regex.hasMatch(timeC.text)) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text("Format waktu salah. Contoh: 09:00")),
                              );
                              return;
                            }

                            setState(() {
                              activitiesByDay[dayIndex].add({
                                'time': timeC.text,
                                'activity': actC.text,
                              });
                            });

                            Navigator.pop(dialogRootContext);
                          },
                          child: const Text("Save", style: TextStyle(fontWeight: FontWeight.w800)),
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

  // =========================
  // EDIT ACTIVITY (logic sama)
  // =========================
  void editActivity(int dayIndex, int actIndex) {
    final existing = activitiesByDay[dayIndex][actIndex];
    final actC = TextEditingController(text: (existing['activity'] ?? '') as String);

    final timeParts = ((existing['time'] ?? "09:00") as String).split(":");
    int selectedHour = int.tryParse(timeParts[0]) ?? 9;
    int selectedMinute = int.tryParse(timeParts[1]) ?? 0;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text("Edit Activity", style: TextStyle(fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text("Time", style: TextStyle(fontWeight: FontWeight.w700, color: _cText)),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _buildTimeDropdown(
                        label: "Hour",
                        value: selectedHour,
                        max: 23,
                        onChanged: (v) => setState(() => selectedHour = v ?? 0),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildTimeDropdown(
                        label: "Min",
                        value: selectedMinute,
                        max: 59,
                        onChanged: (v) => setState(() => selectedMinute = v ?? 0),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text("Activity", style: TextStyle(fontWeight: FontWeight.w700, color: _cText)),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: actC,
                  decoration: _inputDecoration(hint: "Activity"),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: primaryBlue),
              onPressed: () {
                final formattedTime =
                    "${selectedHour.toString().padLeft(2, '0')}:${selectedMinute.toString().padLeft(2, '0')}";

                setState(() {
                  activitiesByDay[dayIndex][actIndex] = {
                    'time': formattedTime,
                    'activity': actC.text,
                  };
                });

                Navigator.pop(context);
              },
              child: const Text("Save"),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTimeDropdown({
    required String label,
    required int value,
    required int max,
    required ValueChanged<int?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[700])),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5FF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _cBorder),
          ),
          child: DropdownButton<int>(
            isExpanded: true,
            value: value,
            underline: const SizedBox(),
            items: List.generate(
              max + 1,
              (index) => DropdownMenuItem(
                value: index,
                child: Text(index.toString().padLeft(2, '0')),
              ),
            ),
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  // =========================
  // PICK DATE (logic sama)
  // =========================
  Future<void> pickStartDate(BuildContext context) async {
    final date = await showDatePicker(
      context: context,
      initialDate: startDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _cPrimary,
              onPrimary: Colors.white,
              onSurface: _cText,
            ),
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
      lastDate: DateTime(2035),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _cPrimary,
              onPrimary: Colors.white,
              onSurface: _cText,
            ),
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
      final newTotalDays = endDate!.difference(startDate!).inDays + 1;
      totalDays = newTotalDays;
      activitiesByDay = List.generate(totalDays, (_) => []);

      _currentDayIndex = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (pageController.hasClients) {
          pageController.jumpToPage(0);
        }
        _ensureDayChipVisible(0);
      });

      setState(() {});
    }
  }

  // =========================
  // TAB 2: BUDGET (logic sama)
  // =========================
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
                  Expanded(
                    child: Text(
                      "Tambahkan minimal 1 budget agar bisa menyimpan trip.",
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
              itemCount: budgets.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final item = budgets[i];
                return _card(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: ListTile(
                    title: Text(
                      (item['item'] ?? '') as String,
                      style: const TextStyle(fontWeight: FontWeight.w800, color: _cText),
                    ),
                    subtitle: Text(
                      (item['desc'] ?? '') as String,
                      style: _muted,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          "Rp ${(item['amount'] ?? 0)}",
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: _cPrimary,
                          ),
                        ),
                        IconButton(
                          tooltip: "Edit",
                          icon: const Icon(Icons.edit_rounded),
                          onPressed: () => editBudget(i),
                        ),
                        IconButton(
                          tooltip: "Hapus",
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () => deleteBudget(i),
                        ),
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
              label: const Text("Tambah Budget", style: TextStyle(fontWeight: FontWeight.w800)),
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
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Tambah Budget", style: TextStyle(fontWeight: FontWeight.w800)),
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
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Batal")),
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
              Navigator.pop(context);
            },
            child: const Text("Simpan", style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  void editBudget(int index) {
    final item = budgets[index];
    final nameC = TextEditingController(text: (item['item'] ?? '').toString());
    final descC = TextEditingController(text: (item['desc'] ?? '').toString());
    final amountC = TextEditingController(text: (item['amount'] ?? 0).toString());

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Edit Budget", style: TextStyle(fontWeight: FontWeight.w800)),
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
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Batal")),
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
              Navigator.pop(context);
            },
            child: const Text("Simpan", style: TextStyle(fontWeight: FontWeight.w800)),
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
  // TAB RESERVATION (logic sama)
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
                      "Tambahkan reservasi (opsional). Tanggal reservasi wajib di dalam rentang trip.",
                      style: _muted,
                    ),
                  ),
                ],
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: reservations.length,
              itemBuilder: (context, i) {
                final item = reservations[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _card(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: ListTile(
                      title: Text(item['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.w800, color: _cText)),
                      subtitle: Text(
                        "${item['location'] ?? ''} • ${item['date'] ?? ''} • ${item['time'] ?? ''}",
                        style: _muted,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: "Edit",
                            icon: const Icon(Icons.edit_rounded),
                            onPressed: () => editReservation(i),
                          ),
                          IconButton(
                            tooltip: "Hapus",
                            icon: const Icon(Icons.delete_outline_rounded),
                            onPressed: () => deleteReservation(i),
                          ),
                        ],
                      ),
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
              onPressed: (startDate != null && endDate != null) ? openAddReservationForm : null,
              icon: const Icon(Icons.add_rounded),
              label: const Text("Tambah Reservasi", style: TextStyle(fontWeight: FontWeight.w800)),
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

  // =========================
  // Reservation date range helpers (ANTI BOOKING DI LUAR TRIP)
  // =========================
  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  bool _isWithinTripRange(DateTime d) {
    if (startDate == null || endDate == null) return false;
    final x = _dateOnly(d);
    final s = _dateOnly(startDate!);
    final e = _dateOnly(endDate!);
    return !x.isBefore(s) && !x.isAfter(e);
  }

  DateTime? _parseReservationDate(String text) {
    if (text.trim().isEmpty) return null;
    try {
      return DateFormat('dd MMM yyyy').parseStrict(text.trim());
    } catch (_) {
      return null;
    }
  }

  void _showReservationOutOfRangeSnack() {
    final s = startDate == null ? "-" : DateFormat('dd MMM yyyy').format(startDate!);
    final e = endDate == null ? "-" : DateFormat('dd MMM yyyy').format(endDate!);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("Tanggal reservasi harus di dalam rentang trip ($s - $e).")),
    );
  }

  InputDecoration _blueInputDecoration(String label) {
    return _inputDecoration(hint: label, label: label);
  }

  void openAddReservationForm() {
    if (startDate == null || endDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Isi tanggal trip dulu (Start & End date).")),
      );
      return;
    }

    final titleC = TextEditingController();
    final locationC = TextEditingController();
    final dateC = TextEditingController();
    final timeC = TextEditingController();

    Future<void> pickDate() async {
      final s = _dateOnly(startDate!);
      final e = _dateOnly(endDate!);

      final picked = await showDatePicker(
        context: context,
        initialDate: s,
        firstDate: s,
        lastDate: e,
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: const ColorScheme.light(
                primary: _cPrimary,
                onPrimary: Colors.white,
                onSurface: _cText,
              ),
            ),
            child: child!,
          );
        },
      );

      if (picked != null) {
        dateC.text = DateFormat('dd MMM yyyy').format(picked);
      }
    }

    Future<void> pickTime() async {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.now(),
      );
      if (time != null) {
        timeC.text = time.format(context);
      }
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Add Reservation", style: TextStyle(fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleC, decoration: _blueInputDecoration("Place name")),
              const SizedBox(height: 10),
              TextField(controller: locationC, decoration: _blueInputDecoration("Location")),
              const SizedBox(height: 10),
              TextField(
                controller: dateC,
                readOnly: true,
                onTap: pickDate,
                decoration: _blueInputDecoration("Date").copyWith(
                  suffixIcon: const Icon(Icons.calendar_today_outlined),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: timeC,
                readOnly: true,
                onTap: pickTime,
                decoration: _blueInputDecoration("Time").copyWith(
                  suffixIcon: const Icon(Icons.access_time),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _cPrimary, foregroundColor: Colors.white),
            onPressed: () {
              final d = _parseReservationDate(dateC.text);
              if (d == null || !_isWithinTripRange(d)) {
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
              Navigator.pop(context);
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  void editReservation(int index) {
    if (startDate == null || endDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Isi tanggal trip dulu (Start & End date).")),
      );
      return;
    }

    final item = reservations[index];

    final titleC = TextEditingController(text: item['title']);
    final locationC = TextEditingController(text: item['location']);
    final dateC = TextEditingController(text: item['date']);
    final timeC = TextEditingController(text: item['time']);

    Future<void> pickDate() async {
      final s = _dateOnly(startDate!);
      final e = _dateOnly(endDate!);

      final existing = _parseReservationDate(dateC.text);
      final initial = (existing != null && _isWithinTripRange(existing)) ? _dateOnly(existing) : s;

      final date = await showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: s,
        lastDate: e,
      );

      if (date != null) dateC.text = DateFormat('dd MMM yyyy').format(date);
    }

    Future<void> pickTime() async {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.now(),
      );
      if (time != null) timeC.text = time.format(context);
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Edit Reservation", style: TextStyle(fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleC, decoration: _blueInputDecoration("Place name")),
              const SizedBox(height: 10),
              TextField(controller: locationC, decoration: _blueInputDecoration("Location")),
              const SizedBox(height: 10),
              TextField(
                controller: dateC,
                readOnly: true,
                onTap: pickDate,
                decoration: _blueInputDecoration("Date").copyWith(
                  suffixIcon: const Icon(Icons.calendar_today_outlined),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: timeC,
                readOnly: true,
                onTap: pickTime,
                decoration: _blueInputDecoration("Time").copyWith(
                  suffixIcon: const Icon(Icons.access_time),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _cPrimary, foregroundColor: Colors.white),
            onPressed: () {
              final d = _parseReservationDate(dateC.text);
              if (d == null || !_isWithinTripRange(d)) {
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
              Navigator.pop(context);
            },
            child: const Text("Save"),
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

  // =========================
  // FIRESTORE SAVE (JANGAN UBAH BACKEND)
  // =========================
  Future<void> saveTripPlan() async {
    final user = FirebaseAuth.instance.currentUser;
    debugPrint("currentUser: $user");

    if (user == null) {
      throw Exception("User belum login");
    }

    if (startDate == null || endDate == null) {
      throw Exception("Tanggal trip belum lengkap.");
    }

    for (final r in reservations) {
      final d = _parseReservationDate(r['date'] ?? '');
      if (d == null || !_isWithinTripRange(d)) {
        final badTitle = (r['title'] ?? '').trim();
        throw Exception(
          badTitle.isEmpty
              ? "Ada reservasi di luar rentang trip. Perbaiki tanggal reservasi."
              : "Reservasi \"$badTitle\" di luar rentang trip. Perbaiki tanggalnya.",
        );
      }
    }

    final String tripId = await ensureDraftTripId();

    final List<Map<String, dynamic>> activitiesNormalized = [];
    for (int i = 0; i < activitiesByDay.length; i++) {
      activitiesNormalized.add({
        'day': i + 1,
        'activities': activitiesByDay[i],
      });
    }

    final tripsRef = FirebaseFirestore.instance.collection('trip_plans');

    final tripData = {
      'user_id': user.uid,
      'destination': _destinationC.text.trim(),
      'start_date': Timestamp.fromDate(startDate!),
      'end_date': Timestamp.fromDate(endDate!),

      // ✅ base64 cover agar tampil di dashboard
      'cover_base64': coverBase64,

      'activities_by_day': activitiesNormalized,
      'budgets': budgets,
      'reservations': reservations,
      'created_at': FieldValue.serverTimestamp(),
    };

    await tripsRef.doc(tripId).set(tripData);

    // reset state setelah save sukses
    draftTripId = null;
    tripCoverImage = null;
    coverBase64 = null;

    debugPrint("Trip plan saved successfully!");
  }
}
