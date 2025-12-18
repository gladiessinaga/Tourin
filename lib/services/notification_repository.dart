import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class NotificationRepository {
  static Future<void> saveNotification({
    required String title,
    required String body,
    required DateTime scheduledAt,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    await FirebaseFirestore.instance.collection('notifications').add({
      'title': title,
      'body': body,
      'scheduledAt': Timestamp.fromDate(scheduledAt),
      'createdAt': FieldValue.serverTimestamp(),
      'isRead': false,
      'userId': uid,
    });
  }

  // ✅ 1) Stream jumlah notifikasi yang belum dibaca (untuk badge dashboard)
  static Stream<int> streamUnreadCount() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return Stream.value(0);

    return FirebaseFirestore.instance
        .collection('notifications')
        .where('userId', isEqualTo: uid)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .map((snap) => snap.size);
  }

  // ✅ 2) Tandai semua notifikasi user sebagai sudah dibaca
  static Future<void> markAllAsRead() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final q = await FirebaseFirestore.instance
        .collection('notifications')
        .where('userId', isEqualTo: uid)
        .where('isRead', isEqualTo: false)
        .get();

    if (q.docs.isEmpty) return;

    final batch = FirebaseFirestore.instance.batch();
    for (final doc in q.docs) {
      batch.update(doc.reference, {'isRead': true});
    }
    await batch.commit();
  }

  // ✅ 3) Tandai satu notifikasi sebagai sudah dibaca (kalau kamu pilih per item)
  static Future<void> markOneAsRead(String docId) async {
    await FirebaseFirestore.instance
        .collection('notifications')
        .doc(docId)
        .update({'isRead': true});
  }
}
