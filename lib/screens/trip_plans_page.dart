import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'trip_detail_page.dart';


class TripPlansPage extends StatelessWidget {
  const TripPlansPage({super.key});

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd MMM yyyy');

    return Scaffold(
      appBar: AppBar(title: const Text('Rencana Saya')),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('trip_plans')
            .where(
              'user_id',
              isEqualTo: FirebaseAuth.instance.currentUser?.uid,
            )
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
            return const Center(
              child: Text('Belum ada rencana perjalanan.'),
            );
          }

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;

              final Timestamp? startTs = data['start_date'];
              final Timestamp? endTs = data['end_date'];

              final DateTime? startDate = startTs?.toDate();
              final DateTime? endDate = endTs?.toDate();

              final String startText = startDate != null
                  ? dateFormat.format(startDate)
                  : '-';
              final String endText = endDate != null
                  ? dateFormat.format(endDate)
                  : '-';

              final String destination =
                  (data['destination'] ?? '') as String;

              return Card(
                margin:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: ListTile(
                  title: Text('Trip dari $startText sampai $endText'),
                  subtitle: Text(
                    destination.isEmpty
                        ? 'Lokasi: (belum diisi)'
                        : 'Lokasi: $destination',
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.arrow_forward),
                    onPressed: () {
                      Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TripDetailPage(tripDoc: docs[index]),
                      ),
                    );
                    },
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}