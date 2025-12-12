import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class EditTripPage extends StatefulWidget {
  final DocumentSnapshot tripDoc;

  const EditTripPage({super.key, required this.tripDoc});

  @override
  State<EditTripPage> createState() => _EditTripPageState();
}

class _EditTripPageState extends State<EditTripPage>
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

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _initFromDoc();
  }

  void _initFromDoc() {
    final data = widget.tripDoc.data() as Map<String, dynamic>;

    _destinationC.text = (data['destination'] ?? '') as String;

    final Timestamp? startTs = data['start_date'];
    final Timestamp? endTs = data['end_date'];
    startDate = startTs?.toDate();
    endDate = endTs?.toDate();

    if (startDate != null && endDate != null) {
      totalDays = endDate!.difference(startDate!).inDays + 1;
    }

    // activities_by_day -> List<List<Map<String,String>>>
    activitiesByDay = List.generate(totalDays, (_) => []);
    final List<dynamic> rawActivities =
        (data['activities_by_day'] ?? []) as List<dynamic>;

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

    // budgets & reservations
    budgets = List<Map<String, dynamic>>.from(
        (data['budgets'] ?? []) as List<dynamic>);
    reservations = (data['reservations'] ?? [])
        .map<Map<String, String>>((r) => {
              'title': (r['title'] ?? '').toString(),
              'location': (r['location'] ?? '').toString(),
              'date': (r['date'] ?? '').toString(),
              'time': (r['time'] ?? '').toString(),
            })
        .toList();

    setState(() {});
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
      await _updateTripPlan();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Perubahan rencana berhasil disimpan!")),
      );
      Navigator.pop(context); // kembali ke dashboard
    } on FirebaseException catch (e) {
      debugPrint("FirebaseException saat update: ${e.code} - ${e.message}");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Gagal menyimpan perubahan: ${e.code}")),
      );
    } catch (e) {
      debugPrint("Error lain saat update: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Gagal menyimpan perubahan.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        title: const Text(
          "Update Trip",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.blue,
          unselectedLabelColor: Colors.black54,
          indicatorColor: Colors.blue,
          tabs: const [
            Tab(text: "Itinerary"),
            Tab(text: "Budget"),
            Tab(text: "Reservasi"),
          ],
        ),
      ),

      // TOMBOL SIMPAN DI BAWAH
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.all(14),
            backgroundColor: canSave ? Colors.blue : Colors.grey,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
          ),
          onPressed: canSave ? _handleSavePressed : null,
          child: const Text(
            "Simpan Perubahan",
            style: TextStyle(fontSize: 16, color: Colors.white),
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
  // TAB ITINERARY
  // ================================================================
  Widget buildItineraryTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Lokasi Tujuan",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _destinationC,
            decoration: InputDecoration(
              hintText: "Masukkan lokasi perjalanan...",
              filled: true,
              fillColor: Colors.grey[100],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.blue),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.blue),
              ),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          const Text(
            "Tanggal Perjalanan",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => pickStartDate(context),
                  child: containerDate(startDate, "Tanggal mulai"),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: () => pickEndDate(context),
                  child: containerDate(endDate, "Tanggal selesai"),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (totalDays > 0) buildDaySlider(),
          if (totalDays > 0)
            SizedBox(
              height: 450,
              child: PageView.builder(
                controller: pageController,
                itemCount: totalDays,
                itemBuilder: (context, i) {
                  return buildActivityListForDay(i);
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget containerDate(DateTime? date, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        border: Border.all(color: Colors.blue),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.calendar_month, color: Colors.blue),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              date == null
                  ? label
                  : DateFormat('dd MMM yyyy').format(date),
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildDaySlider() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Days Plan",
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: List.generate(totalDays, (index) {
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text("Day ${index + 1}"),
                  selected: (pageController.hasClients
                          ? pageController.page?.round()
                          : 0) ==
                      index,
                  selectedColor: Colors.blue,
                  labelStyle: TextStyle(
                    color: (pageController.hasClients
                                ? pageController.page?.round()
                                : 0) ==
                            index
                        ? Colors.white
                        : Colors.black87,
                  ),
                  onSelected: (_) {
                    pageController.animateToPage(
                      index,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOut,
                    );
                  },
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget buildActivityListForDay(int day) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              "Day ${day + 1} Plan",
              style: const TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 18),
            ),
            ElevatedButton.icon(
              onPressed: () => addActivity(day),
              icon: const Icon(Icons.add, size: 18),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              label: const Text("Tambah Aktivitas"),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: activitiesByDay[day].length,
          itemBuilder: (context, i) {
            final item = activitiesByDay[day][i];
            return Card(
              margin: const EdgeInsets.symmetric(vertical: 4),
              child: ListTile(
                leading: Text(
                  item['time']!,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.blue),
                ),
                title: Text(item['activity']!),
                trailing: const Icon(Icons.edit),
                onTap: () => editActivity(day, i),
              ),
            );
          },
        ),
      ],
    );
  }

  // POPUP FORM TAMBAH AKTIVITAS
  void addActivity(int dayIndex) {
    final timeC = TextEditingController();
    final actC = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Tambah Aktivitas"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildTimeField(context, timeC),
              const SizedBox(height: 8),
              TextField(
                controller: actC,
                decoration: const InputDecoration(
                  labelText: "Deskripsi Aktivitas",
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Batal"),
            ),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  activitiesByDay[dayIndex].add({
                    'time': timeC.text,
                    'activity': actC.text,
                  });
                });
                Navigator.pop(context);
              },
              child: const Text("Simpan"),
            ),
          ],
        );
      },
    );
  }

  // EDIT AKTIVITAS
  void editActivity(int dayIndex, int actIndex) {
    final timeC = TextEditingController(
      text: activitiesByDay[dayIndex][actIndex]['time'],
    );
    final actC = TextEditingController(
      text: activitiesByDay[dayIndex][actIndex]['activity'],
    );

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Edit Aktivitas"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildTimeField(context, timeC),
              const SizedBox(height: 8),
              TextField(
                controller: actC,
                decoration:
                    const InputDecoration(labelText: "Deskripsi"),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Batal"),
            ),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  activitiesByDay[dayIndex][actIndex] = {
                    'time': timeC.text,
                    'activity': actC.text,
                  };
                });
                Navigator.pop(context);
              },
              child: const Text("Simpan"),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTimeField(BuildContext context, TextEditingController c) {
    return TextField(
      controller: c,
      readOnly: true,
      decoration: const InputDecoration(
        labelText: "Jam",
        suffixIcon: Icon(Icons.access_time),
      ),
      onTap: () async {
        final picked = await showTimePicker(
          context: context,
          initialTime: TimeOfDay.now(),
          builder: (context, child) {
            return Theme(
              data: Theme.of(context).copyWith(
                colorScheme: const ColorScheme.light(
                  primary: Colors.blue,
                ),
              ),
              child: child!,
            );
          },
        );
        if (picked != null) {
          c.text = picked.format(context);
        }
      },
    );
  }

  // PICK DATE
  Future<void> pickStartDate(BuildContext context) async {
    final date = await showDatePicker(
      context: context,
      initialDate: startDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Colors.blue,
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
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Colors.blue,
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
      activitiesByDay = List.generate(totalDays, (index) {
        if (index < activitiesByDay.length) {
          return activitiesByDay[index];
        }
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
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: budgets.length,
            itemBuilder: (context, i) {
              final item = budgets[i];
              return Card(
                margin: const EdgeInsets.symmetric(vertical: 4),
                child: ListTile(
                  title: Text(item['item']),
                  subtitle: Text(item['desc']),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "Rp ${item['amount']}",
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.blue),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit),
                        onPressed: () => editBudget(i),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete),
                        onPressed: () => deleteBudget(i),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: openAddBudgetForm,
            icon: const Icon(Icons.add),
            label: const Text("Tambah Budget"),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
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
        title: const Text("Tambah Budget"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameC,
              decoration: const InputDecoration(labelText: "Nama"),
            ),
            TextField(
              controller: descC,
              decoration: const InputDecoration(labelText: "Deskripsi"),
            ),
            TextField(
              controller: amountC,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: "Biaya (Rp)"),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Batal"),
          ),
          ElevatedButton(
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
            child: const Text("Simpan"),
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
        title: const Text("Edit Budget"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameC,
              decoration: const InputDecoration(labelText: "Nama"),
            ),
            TextField(
              controller: descC,
              decoration: const InputDecoration(labelText: "Deskripsi"),
            ),
            TextField(
              controller: amountC,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: "Biaya (Rp)"),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Batal"),
          ),
          ElevatedButton(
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
            child: const Text("Simpan"),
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
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: reservations.length,
            itemBuilder: (context, i) {
              final item = reservations[i];
              return Card(
                margin: const EdgeInsets.symmetric(vertical: 4),
                child: ListTile(
                  title: Text(item['title']!),
                  subtitle: Text(
                    "${item['location']} • ${item['date']} • ${item['time']}",
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit),
                        onPressed: () => editReservation(i),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete),
                        onPressed: () => deleteReservation(i),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: openAddReservationForm,
            icon: const Icon(Icons.add),
            label: const Text("Tambah Reservasi"),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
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
      builder: (context) => AlertDialog(
        title: const Text("Tambah Reservasi"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleC,
              decoration:
                  const InputDecoration(labelText: "Nama Tempat"),
            ),
            TextField(
              controller: locationC,
              decoration:
                  const InputDecoration(labelText: "Lokasi"),
            ),
            TextField(
              controller: dateC,
              readOnly: true,
              decoration:
                  const InputDecoration(labelText: "Tanggal"),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: DateTime.now(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2030),
                  builder: (context, child) {
                    return Theme(
                      data: Theme.of(context).copyWith(
                        colorScheme: const ColorScheme.light(
                          primary: Colors.blue,
                        ),
                      ),
                      child: child!,
                    );
                  },
                );
                if (picked != null) {
                  dateC.text =
                      DateFormat('dd MMM yyyy').format(picked);
                }
              },
            ),
            TextField(
              controller: timeC,
              readOnly: true,
              decoration:
                  const InputDecoration(labelText: "Jam"),
              onTap: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay.now(),
                  builder: (context, child) {
                    return Theme(
                      data: Theme.of(context).copyWith(
                        colorScheme: const ColorScheme.light(
                          primary: Colors.blue,
                        ),
                      ),
                      child: child!,
                    );
                  },
                );
                if (picked != null) {
                  timeC.text = picked.format(context);
                }
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Batal"),
          ),
          ElevatedButton(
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
            child: const Text("Simpan"),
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
      builder: (context) => AlertDialog(
        title: const Text("Edit Reservasi"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleC,
              decoration:
                  const InputDecoration(labelText: "Nama Tempat"),
            ),
            TextField(
              controller: locationC,
              decoration:
                  const InputDecoration(labelText: "Lokasi"),
            ),
            TextField(
              controller: dateC,
              readOnly: true,
              decoration:
                  const InputDecoration(labelText: "Tanggal"),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: DateTime.now(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2030),
                  builder: (context, child) {
                    return Theme(
                      data: Theme.of(context).copyWith(
                        colorScheme: const ColorScheme.light(
                          primary: Colors.blue,
                        ),
                      ),
                      child: child!,
                    );
                  },
                );
                if (picked != null) {
                  dateC.text =
                      DateFormat('dd MMM yyyy').format(picked);
                }
              },
            ),
            TextField(
              controller: timeC,
              readOnly: true,
              decoration:
                  const InputDecoration(labelText: "Jam"),
              onTap: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay.now(),
                  builder: (context, child) {
                    return Theme(
                      data: Theme.of(context).copyWith(
                        colorScheme: const ColorScheme.light(
                          primary: Colors.blue,
                        ),
                      ),
                      child: child!,
                    );
                  },
                );
                if (picked != null) {
                  timeC.text = picked.format(context);
                }
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Batal"),
          ),
          ElevatedButton(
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
            child: const Text("Simpan"),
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
  // UPDATE KE FIRESTORE
  // ================================================================
  Future<void> _updateTripPlan() async {
    // Normalisasi activitiesByDay seperti di saveTripPlan
    final List<Map<String, dynamic>> activitiesNormalized = [];

    for (int i = 0; i < activitiesByDay.length; i++) {
      activitiesNormalized.add({
        'day': i + 1,
        'activities': activitiesByDay[i],
      });
    }

    final tripData = {
      'destination': _destinationC.text,
      'start_date':
          startDate != null ? Timestamp.fromDate(startDate!) : null,
      'end_date':
          endDate != null ? Timestamp.fromDate(endDate!) : null,
      'activities_by_day': activitiesNormalized,
      'budgets': budgets,
      'reservations': reservations,
      'updated_at': FieldValue.serverTimestamp(),
    };

    await widget.tripDoc.reference.update(tripData);
  }
}
