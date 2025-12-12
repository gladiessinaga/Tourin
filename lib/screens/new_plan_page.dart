import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class NewPlanPage extends StatefulWidget {
  const NewPlanPage({super.key});

  @override
  State<NewPlanPage> createState() => _NewPlanPageState();
}

class _NewPlanPageState extends State<NewPlanPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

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

  bool get canSave =>
      startDate != null &&
      endDate != null &&
      _destinationC.text.trim().isNotEmpty &&
      budgets.isNotEmpty;

  Color get primaryBlue => Colors.blue;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    pageController.dispose();
    _destinationC.dispose();
    super.dispose();
  }

  Future<void> _handleSavePressed() async {
    if (!canSave) return;

    try {
      await saveTripPlan();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Rencana berhasil disimpan!")),
      );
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
        const SnackBar(content: Text("Gagal menyimpan rencana.")),
      );
    }
  }

  // ================================================================
  // BUILD
  // ================================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: primaryBlue,
        elevation: 0,
        title: const Text(
          "New Trip Plan",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          tabs: const [
            Tab(text: "Days Plan"),
            Tab(text: "Budget"),
            Tab(text: "Reservation"),
          ],
        ),
      ),

      // TOMBOL SELESAI DI BAWAH
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              blurRadius: 6,
              color: Colors.black12,
              offset: Offset(0, -2),
            ),
          ],
        ),
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.all(14),
            backgroundColor: canSave ? primaryBlue : Colors.grey,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
          ),
          onPressed: canSave ? _handleSavePressed : null,
          child: const Text(
            "Selesai",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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

  // ================================================================
  // TAB ITINERARY (Days Plan)
  // ================================================================
  Widget buildItineraryTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Destination",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _destinationC,
            decoration: InputDecoration(
              hintText: "Where are you going?",
              filled: true,
              fillColor: Colors.grey[100],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              prefixIcon: const Icon(Icons.location_on_outlined),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 20),
          const Text(
            "Trip Date",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => pickStartDate(context),
                  child: containerDate(startDate, "Start date"),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap: () => pickEndDate(context),
                  child: containerDate(endDate, "End date"),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (totalDays > 0) ...[
            buildDaySlider(),
            const SizedBox(height: 16),
            SizedBox(
              height: 480,
              child: PageView.builder(
                controller: pageController,
                itemCount: totalDays,
                itemBuilder: (context, i) {
                  return buildActivityListForDay(i);
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget containerDate(DateTime? date, String label) {
    final isSelected = date != null;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isSelected ? primaryBlue : Colors.grey[300]!,
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.calendar_today_outlined,
            size: 18,
            color: isSelected ? primaryBlue : Colors.grey[500],
          ),
          const SizedBox(width: 10),
          Text(
            date == null
                ? label
                : DateFormat('dd MMM yyyy').format(date),
            style: TextStyle(
              color: isSelected ? Colors.black : Colors.grey[600],
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  Widget buildDaySlider() {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemBuilder: (context, index) {
          return ChoiceChip(
            label: Text("Day ${index + 1}"),
            selected: pageController.hasClients &&
                (pageController.page?.round() ?? 0) == index,
            selectedColor: primaryBlue,
            labelStyle: TextStyle(
              color: (pageController.hasClients &&
                      (pageController.page?.round() ?? 0) == index)
                  ? Colors.white
                  : Colors.black87,
            ),
            backgroundColor: Colors.grey[200],
            onSelected: (_) {
              pageController.animateToPage(
                index,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
              );
            },
          );
        },
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemCount: totalDays,
      ),
    );
  }

  Widget buildActivityListForDay(int day) {
    final items = activitiesByDay[day];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Judul + tombol tambah dekat "Day X Plan"
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              "Day ${day + 1} Plan",
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: primaryBlue,
              ),
              onPressed: () => addActivity(day),
              icon: const Icon(Icons.add_circle_outline),
              label: const Text("Add activity"),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Text(
                    "No activities yet.\nTap \"Add activity\" to start.",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey[500]),
                  ),
                )
              : ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final item = items[i];
                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: const [
                          BoxShadow(
                            blurRadius: 6,
                            color: Colors.black12,
                            offset: Offset(0, 2),
                          )
                        ],
                      ),
                      child: ListTile(
                        leading: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: primaryBlue.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            item['time'] ?? '',
                            style: TextStyle(
                              color: primaryBlue,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          item['activity'] ?? '',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.edit_outlined),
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

  // POPUP FORM TAMBAH AKTIVITAS
  void addActivity(int dayIndex) {
    final actC = TextEditingController();

    int selectedHour = 9;
    int selectedMinute = 0;
    int selectedSecond = 0;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            "Add Activity",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    "Time",
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[800],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _buildTimeDropdown(
                        label: "Hour",
                        value: selectedHour,
                        max: 23,
                        onChanged: (v) {
                          setState(() => selectedHour = v ?? 0);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildTimeDropdown(
                        label: "Min",
                        value: selectedMinute,
                        max: 59,
                        onChanged: (v) {
                          setState(() => selectedMinute = v ?? 0);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildTimeDropdown(
                        label: "Sec",
                        value: selectedSecond,
                        max: 59,
                        onChanged: (v) {
                          setState(() => selectedSecond = v ?? 0);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    "Activity",
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[800],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: actC,
                  decoration: InputDecoration(
                    hintText: "Describe your activity",
                    filled: true,
                    fillColor: Colors.grey[100],
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryBlue,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onPressed: () {
                final timeText =
                    "${selectedHour.toString().padLeft(2, '0')}:"
                    "${selectedMinute.toString().padLeft(2, '0')}:"
                    "${selectedSecond.toString().padLeft(2, '0')}";

                setState(() {
                  activitiesByDay[dayIndex].add({
                    'time': timeText,
                    'activity': actC.text,
                  });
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

  // EDIT AKTIVITAS
  void editActivity(int dayIndex, int actIndex) {
    final existing = activitiesByDay[dayIndex][actIndex];

    final actC = TextEditingController(text: existing['activity'] ?? '');

    final timeParts = (existing['time'] ?? "09:00:00").split(":");
    int selectedHour = int.tryParse(timeParts[0]) ?? 9;
    int selectedMinute = int.tryParse(timeParts[1]) ?? 0;
    int selectedSecond = timeParts.length > 2
        ? int.tryParse(timeParts[2]) ?? 0
        : 0;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            "Edit Activity",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    "Time",
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[800],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _buildTimeDropdown(
                        label: "Hour",
                        value: selectedHour,
                        max: 23,
                        onChanged: (v) {
                          setState(() => selectedHour = v ?? 0);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildTimeDropdown(
                        label: "Min",
                        value: selectedMinute,
                        max: 59,
                        onChanged: (v) {
                          setState(() => selectedMinute = v ?? 0);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildTimeDropdown(
                        label: "Sec",
                        value: selectedSecond,
                        max: 59,
                        onChanged: (v) {
                          setState(() => selectedSecond = v ?? 0);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    "Activity",
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[800],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: actC,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.grey[100],
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryBlue,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onPressed: () {
                final timeText =
                    "${selectedHour.toString().padLeft(2, '0')}:"
                    "${selectedMinute.toString().padLeft(2, '0')}:"
                    "${selectedSecond.toString().padLeft(2, '0')}";

                setState(() {
                  activitiesByDay[dayIndex][actIndex] = {
                    'time': timeText,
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
        Text(label,
            style:
                TextStyle(fontSize: 12, color: Colors.grey[700])),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.grey[100],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey[300]!),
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

  // PICK DATE
  Future<void> pickStartDate(BuildContext context) async {
    final date = await showDatePicker(
      context: context,
      initialDate: startDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: primaryBlue,
              onPrimary: Colors.white,
              onSurface: Colors.black87,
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
            colorScheme: ColorScheme.light(
              primary: primaryBlue,
              onPrimary: Colors.white,
              onSurface: Colors.black87,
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
      totalDays = endDate!.difference(startDate!).inDays + 1;
      activitiesByDay = List.generate(totalDays, (index) => []);
      setState(() {});
    }
  }

  // ================================================================
  // TAB BUDGET (UI putih biru)
  // ================================================================
  Widget buildBudgetTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: budgets.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final item = budgets[i];
              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: const [
                    BoxShadow(
                      blurRadius: 6,
                      color: Colors.black12,
                      offset: Offset(0, 2),
                    )
                  ],
                ),
                child: ListTile(
                  title: Text(
                    item['item'],
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(item['desc']),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        "Rp ${item['amount']}",
                        style: TextStyle(
                          color: primaryBlue,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => editBudget(i),
                            visualDensity: VisualDensity.compact,
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => deleteBudget(i),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: primaryBlue),
                foregroundColor: primaryBlue,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              onPressed: openAddBudgetForm,
              icon: const Icon(Icons.add),
              label: const Text(
                "Add Budget",
                style: TextStyle(fontWeight: FontWeight.bold),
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
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          "Add Budget",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameC,
                decoration: _blueInputDecoration("Name"),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descC,
                decoration: _blueInputDecoration("Description"),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amountC,
                keyboardType: TextInputType.number,
                decoration: _blueInputDecoration("Cost (Rp)"),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryBlue,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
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
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  void editBudget(int index) {
    final budget = budgets[index];

    final nameC = TextEditingController(text: budget['item']);
    final descC = TextEditingController(text: budget['desc']);
    final amountC =
        TextEditingController(text: budget['amount'].toString());

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          "Edit Budget",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameC,
                decoration: _blueInputDecoration("Name"),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descC,
                decoration: _blueInputDecoration("Description"),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amountC,
                keyboardType: TextInputType.number,
                decoration: _blueInputDecoration("Cost (Rp)"),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryBlue,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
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
            child: const Text("Save"),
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
  // TAB RESERVATION (UI putih biru + date & time picker)
  // ================================================================
  Widget buildReservationTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: reservations.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final item = reservations[i];
              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: const [
                    BoxShadow(
                      blurRadius: 6,
                      color: Colors.black12,
                      offset: Offset(0, 2),
                    )
                  ],
                ),
                child: ListTile(
                  title: Text(
                    item['title']!,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    "${item['location']} • ${item['date']} • ${item['time']}",
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => editReservation(i),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => deleteReservation(i),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: primaryBlue),
                foregroundColor: primaryBlue,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              onPressed: openAddReservationForm,
              icon: const Icon(Icons.add),
              label: const Text(
                "Add Reservation",
                style: TextStyle(fontWeight: FontWeight.bold),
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

    DateTime? selectedDate;
    TimeOfDay? selectedTime;

    Future<void> pickDate() async {
      final date = await showDatePicker(
        context: context,
        initialDate: DateTime.now(),
        firstDate: DateTime(2020),
        lastDate: DateTime(2035),
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: ColorScheme.light(
                primary: primaryBlue,
                onPrimary: Colors.white,
                onSurface: Colors.black87,
              ),
            ),
            child: child!,
          );
        },
      );
      if (date != null) {
        selectedDate = date;
        dateC.text = DateFormat('dd MMM yyyy').format(date);
      }
    }

    Future<void> pickTime() async {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.now(),
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: ColorScheme.light(
                primary: primaryBlue,
                onPrimary: Colors.white,
                onSurface: Colors.black87,
              ),
            ),
            child: child!,
          );
        },
      );
      if (time != null) {
        selectedTime = time;
        final t = TimeOfDay(
          hour: time.hour,
          minute: time.minute,
        );
        timeC.text =
            t.format(context); // misal "09:30 AM" / menyesuaikan locale
      }
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          "Add Reservation",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleC,
                decoration: _blueInputDecoration("Place name"),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: locationC,
                decoration: _blueInputDecoration("Location"),
              ),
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
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryBlue,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            onPressed: () {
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
    final item = reservations[index];

    final titleC = TextEditingController(text: item['title']);
    final locationC = TextEditingController(text: item['location']);
    final dateC = TextEditingController(text: item['date']);
    final timeC = TextEditingController(text: item['time']);

    Future<void> pickDate() async {
      final date = await showDatePicker(
        context: context,
        initialDate: DateTime.now(),
        firstDate: DateTime(2020),
        lastDate: DateTime(2035),
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: ColorScheme.light(
                primary: primaryBlue,
                onPrimary: Colors.white,
                onSurface: Colors.black87,
              ),
            ),
            child: child!,
          );
        },
      );
      if (date != null) {
        dateC.text = DateFormat('dd MMM yyyy').format(date);
      }
    }

    Future<void> pickTime() async {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.now(),
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: ColorScheme.light(
                primary: primaryBlue,
                onPrimary: Colors.white,
                onSurface: Colors.black87,
              ),
            ),
            child: child!,
          );
        },
      );
      if (time != null) {
        timeC.text = time.format(context);
      }
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          "Edit Reservation",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleC,
                decoration: _blueInputDecoration("Place name"),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: locationC,
                decoration: _blueInputDecoration("Location"),
              ),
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
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryBlue,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            onPressed: () {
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

  // ================================================================
  // FIRESTORE (BACKEND – LOGIKA TIDAK DIUBAH)
  // ================================================================
  Future<void> saveTripPlan() async {
    final user = FirebaseAuth.instance.currentUser;

    debugPrint("currentUser: $user");

    if (user == null) {
      throw Exception("User belum login");
    }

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
      'destination': _destinationC.text,
      'start_date':
          startDate != null ? Timestamp.fromDate(startDate!) : null,
      'end_date': endDate != null ? Timestamp.fromDate(endDate!) : null,
      'activities_by_day': activitiesNormalized,
      'budgets': budgets,
      'reservations': reservations,
      'created_at': FieldValue.serverTimestamp(),
    };

    debugPrint("tripData yang dikirim: $tripData");

    await tripsRef.add(tripData);
    debugPrint("Trip plan saved successfully!");
  }

  // ================================================================
  // HELPER
  // ================================================================
  InputDecoration _blueInputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.grey[100],
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    );
  }
}
