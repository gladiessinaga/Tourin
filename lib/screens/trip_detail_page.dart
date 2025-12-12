import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class TripDetailPage extends StatelessWidget {
  final DocumentSnapshot tripDoc;

  const TripDetailPage({
    super.key,
    required this.tripDoc,
  });

  @override
  Widget build(BuildContext context) {
    final data = tripDoc.data() as Map<String, dynamic>;

    final dateFormat = DateFormat('dd MMM yyyy');
    final dayDateFormat = DateFormat('EEE, dd MMM');

    final Timestamp? startTs = data['start_date'];
    final Timestamp? endTs = data['end_date'];

    final DateTime? startDate = startTs?.toDate();
    final DateTime? endDate = endTs?.toDate();

    final String startText =
        startDate != null ? dateFormat.format(startDate) : '-';
    final String endText =
        endDate != null ? dateFormat.format(endDate) : '-';

    final String destination = (data['destination'] ?? '') as String;

    final List budgets = (data['budgets'] ?? []) as List;
    final List activitiesByDay = (data['activities_by_day'] ?? []) as List;
    final List reservations = (data['reservations'] ?? []) as List;

    // ====== hitung summary sederhana untuk UX ======
    int totalBudget = 0;
    for (final b in budgets) {
      final amount = (b['amount'] ?? 0);
      if (amount is int) {
        totalBudget += amount;
      } else if (amount is double) {
        totalBudget += amount.toInt();
      }
    }

    int totalDays = 0;
    if (startDate != null && endDate != null) {
      totalDays = endDate.difference(startDate).inDays + 1;
    } else if (activitiesByDay.isNotEmpty) {
      // fallback: pakai panjang data itinerary
      totalDays = activitiesByDay.length;
    }

    int totalActivities = 0;
    for (final d in activitiesByDay) {
      final List acts = d['activities'] ?? [];
      totalActivities += acts.length;
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        title: const Text(
          'Trip Detail',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ================== SUMMARY CARD ==================
            Card(
              elevation: 3,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // judul trip
                    Text(
                      destination.isEmpty
                          ? 'Perjalanan tanpa judul'
                          : destination,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.calendar_month,
                            size: 18, color: Colors.blue),
                        const SizedBox(width: 6),
                        Text(
                          '$startText - $endText',
                          style: const TextStyle(
                            color: Colors.black54,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _summaryChip(
                          icon: Icons.today,
                          label: totalDays > 0
                              ? '$totalDays hari'
                              : 'Durasi tidak diketahui',
                        ),
                        const SizedBox(width: 8),
                        _summaryChip(
                          icon: Icons.list_alt_rounded,
                          label: '$totalActivities aktivitas',
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (totalBudget > 0)
                      Row(
                        children: [
                          const Icon(Icons.account_balance_wallet_outlined,
                              size: 18, color: Colors.blue),
                          const SizedBox(width: 6),
                          Text(
                            'Total budget: Rp $totalBudget',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Colors.blue,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // ================== ITINERARY ==================
            const Text(
              'Itinerary',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.blue,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Lihat rencana aktivitas berdasarkan hari perjalananmu.',
              style: TextStyle(
                fontSize: 13,
                color: Colors.black54,
              ),
            ),
            const SizedBox(height: 8),

            if (activitiesByDay.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8.0),
                child: Text(
                  'Belum ada aktivitas yang tercatat.',
                  style: TextStyle(color: Colors.black54),
                ),
              )
            else
              Column(
                children: activitiesByDay.map<Widget>((dayData) {
                  final int day = dayData['day'] ?? 0;
                  final List activities = dayData['activities'] ?? [];

                  // hitung tanggal untuk day X
                  String dayLabelDate = '';
                  if (startDate != null && day > 0) {
                    final dateForThisDay =
                        startDate.add(Duration(days: day - 1));
                    dayLabelDate = dayDateFormat.format(dateForThisDay);
                  }

                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.blue.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.flag,
                                      size: 16,
                                      color: Colors.blue,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Day $day',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.blue,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (dayLabelDate.isNotEmpty)
                                Text(
                                  dayLabelDate,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.black54,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (activities.isEmpty)
                            const Text(
                              'Belum ada aktivitas di hari ini.',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.black54,
                              ),
                            )
                          else
                            Column(
                              children: activities.map<Widget>((act) {
                                final String timeText =
                                    (act['time'] ?? '') as String;
                                final String activityText =
                                    (act['activity'] ?? '') as String;

                                return Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      // jam
                                      Container(
                                        width: 70,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color:
                                              Colors.blue.withOpacity(0.06),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          timeText.isEmpty
                                              ? '--:--'
                                              : timeText,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.blue,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      // deskripsi aktivitas
                                      Expanded(
                                        child: Text(
                                          activityText.isEmpty
                                              ? 'Aktivitas'
                                              : activityText,
                                          style: const TextStyle(
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),

            const SizedBox(height: 24),

            // ================== BUDGET ==================
            const Text(
              'Budget',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.blue,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Rincian pengeluaran yang sudah kamu rencanakan.',
              style: TextStyle(
                fontSize: 13,
                color: Colors.black54,
              ),
            ),
            const SizedBox(height: 8),

            if (budgets.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8.0),
                child: Text(
                  'Belum ada budget yang tercatat.',
                  style: TextStyle(color: Colors.black54),
                ),
              )
            else
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Column(
                    children: budgets.map<Widget>((b) {
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          (b['item'] ?? '') as String,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          (b['desc'] ?? '') as String,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.black54,
                          ),
                        ),
                        trailing: Text(
                          'Rp ${b['amount'] ?? 0}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.blue,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),

            const SizedBox(height: 24),

            // ================== RESERVASI ==================
            const Text(
              'Reservasi',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.blue,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Hotel, transportasi, atau tiket yang sudah kamu catat.',
              style: TextStyle(
                fontSize: 13,
                color: Colors.black54,
              ),
            ),
            const SizedBox(height: 8),

            if (reservations.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8.0),
                child: Text(
                  'Belum ada reservasi yang tercatat.',
                  style: TextStyle(color: Colors.black54),
                ),
              )
            else
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Column(
                    children: reservations.map<Widget>((r) {
                      final title = (r['title'] ?? '') as String;
                      final location = (r['location'] ?? '') as String;
                      final date = (r['date'] ?? '') as String;
                      final time = (r['time'] ?? '') as String;

                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.bookmark_outline,
                          color: Colors.blue,
                        ),
                        title: Text(
                          title.isEmpty ? 'Reservasi' : title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          [
                            if (location.isNotEmpty) location,
                            if (date.isNotEmpty) date,
                            if (time.isNotEmpty) time,
                          ].join(' • '),
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.black54,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),

            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  // widget kecil untuk chip summary
  Widget _summaryChip({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.blue.withOpacity(0.06),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Colors.blue),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.blue,
            ),
          ),
        ],
      ),
    );
  }
}
