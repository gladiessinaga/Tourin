import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import 'package:tourin_app/screens/new_plan_page.dart';
import 'package:tourin_app/screens/trip_detail_page.dart';
import 'package:tourin_app/screens/edit_trip_page.dart';
import 'package:tourin_app/screens/profile_page.dart'; // <-- PROFILE PAGE BARU
import 'package:tourin_app/services/api_services.dart';

class UserDashboard extends StatefulWidget {
  const UserDashboard({super.key});

  @override
  State<UserDashboard> createState() => _UserDashboardState();
}

class _UserDashboardState extends State<UserDashboard> {
  String userName = "";
  int _selectedIndex = 0; // 0 = Home, 1 = Plan, 2 = Profile (shortcut)

  @override
  void initState() {
    super.initState();
    loadUser();
  }

  // ==== PILIH GAMBAR BERDASARKAN DESTINASI (SAMA SEPERTI SEBELUMNYA) ====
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
    } else if (d.contains('tokyo') ||
        d.contains('jepang') ||
        d.contains('japan')) {
      return 'https://images.pexels.com/photos/2087579/pexels-photo-2087579.jpeg?auto=compress&cs=tinysrgb&w=800';
    }
    // DEFAULT
    return 'https://images.pexels.com/photos/338515/pexels-photo-338515.jpeg?auto=compress&cs=tinysrgb&w=800';
  }

  // ==== LOAD NAMA USER (SAMA) ====
  Future<void> loadUser() async {
    final prefs = await SharedPreferences.getInstance();
    String? savedName = prefs.getString('user_name');

    if (savedName != null && savedName.trim().isNotEmpty) {
      setState(() {
        userName = savedName;
      });
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      String? name = user.displayName;

      if (name == null || name.trim().isEmpty) {
        if (user.email != null && user.email!.contains('@')) {
          name = user.email!.split('@')[0];
        } else {
          name = "Traveler";
        }
      }

      setState(() {
        userName = name!;
      });
    } else {
      setState(() {
        userName = "Traveler";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: Colors.black,
        title: const Text(
          "My Trips",
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => ApiService.logout(context),
          ),
        ],
      ),
      body: _buildHomeTab(), // <-- Dashboard sekarang fokus ke Home saja
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) async {
          if (index == 1) {
            // PLAN: buka halaman buat rencana
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const NewPlanPage(),
              ),
            );
            // setelah balik, tetap highlight Home
            setState(() {
              _selectedIndex = 0;
            });
          } else if (index == 2) {
            // PROFILE: buka halaman profile terpisah
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const ProfilePage(),
              ),
            );
            // setelah balik, tetap highlight Home
            setState(() {
              _selectedIndex = 0;
            });
          } else {
            setState(() {
              _selectedIndex = index;
            });
          }
        },
        selectedItemColor: Colors.blue,
        unselectedItemColor: Colors.grey,
        showUnselectedLabels: true,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_filled),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.add_circle_outline),
            label: 'Plan',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  // ======================= HOME TAB =======================
  Widget _buildHomeTab() {
    final dateFormat = DateFormat('dd MMM yyyy');

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('trip_plans')
          .where(
            'user_id',
            isEqualTo: FirebaseAuth.instance.currentUser?.uid,
          )
          .orderBy('start_date', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Text('Terjadi kesalahan: ${snapshot.error}'),
          );
        }

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Halo, $userName 👋",
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  "Belum ada rencana perjalanan. Yuk buat trip pertama kamu!",
                  style: TextStyle(color: Colors.black54),
                ),
                const SizedBox(height: 24),
                Center(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 32, vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const NewPlanPage(),
                        ),
                      );
                    },
                    child: const Text(
                      "Buat Trip Baru",
                      style: TextStyle(fontSize: 16, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // sapaan
              Text(
                "Halo, $userName 👋",
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                "Ini daftar perjalananmu:",
                style: TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 24),

              // semua trip dalam bentuk card vertikal
              ListView.builder(
                itemCount: docs.length,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemBuilder: (context, index) {
                  return _buildTripCard(docs[index], dateFormat);
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTripCard(
    QueryDocumentSnapshot doc,
    DateFormat dateFormat,
  ) {
    final data = doc.data() as Map<String, dynamic>;

    final String destination = (data['destination'] ?? '') as String;
    final String imageUrl = _getImageForDestination(destination);

    final Timestamp? startTs = data['start_date'];
    final Timestamp? endTs = data['end_date'];
    final DateTime? startDate = startTs?.toDate();
    final DateTime? endDate = endTs?.toDate();

    final String startText =
        startDate != null ? dateFormat.format(startDate) : '-';
    final String endText =
        endDate != null ? dateFormat.format(endDate) : '-';

    int? daysLeft;
    bool isPast = false;
    if (endDate != null) {
      daysLeft = endDate.difference(DateTime.now()).inDays;
      isPast = endDate.isBefore(DateTime.now());
    }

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

    return Card(
      margin: const EdgeInsets.only(bottom: 18),
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          SizedBox(
            height: 170,
            width: double.infinity,
            child: Image.network(
              imageUrl,
              fit: BoxFit.cover,
            ),
          ),
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // KIRI: info trip
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        destination.isEmpty ? 'Trip tanpa judul' : destination,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$startText - $endText',
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (daysLeft != null)
                        Row(
                          children: [
                            Icon(
                              Icons.schedule,
                              size: 16,
                              color: isPast ? Colors.grey : Colors.blue,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isPast
                                  ? "Trip selesai"
                                  : (daysLeft >= 0
                                      ? "$daysLeft hari lagi"
                                      : "Trip selesai"),
                              style: TextStyle(
                                color:
                                    isPast ? Colors.grey : Colors.blueGrey,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),

                // KANAN: harga + tombol
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF4D67),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Rp $totalBudget',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: 120,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              vertical: 8, horizontal: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => EditTripPage(tripDoc: doc),
                            ),
                          );
                        },
                        child: const Text(
                          "Add Update",
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: 120,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.blue,
                          side: const BorderSide(color: Colors.blue),
                          padding: const EdgeInsets.symmetric(
                              vertical: 8, horizontal: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  TripDetailPage(tripDoc: doc),
                            ),
                          );
                        },
                        child: const Text(
                          "Lihat Detail",
                          style: TextStyle(fontSize: 13),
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
    );
  }
}
