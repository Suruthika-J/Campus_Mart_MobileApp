import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class NotificationService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // Listen for new orders for seller's items
  static Stream<QuerySnapshot> listenForNewOrders() {
    final user = _auth.currentUser;
    if (user == null) return const Stream.empty();

    return _firestore
        .collection('orders')
        .where('sellerEmail', isEqualTo: user.email)
        .where('notificationSent', isEqualTo: false)
        .snapshots();
  }

  // Mark notification as sent
  static Future<void> markNotificationSent(String orderId) async {
    try {
      await _firestore.collection('orders').doc(orderId).update({
        'notificationSent': true,
      });
    } catch (e) {
      print('Error marking notification: $e');
    }
  }

  // Get unread order count for seller
  static Stream<int> getUnreadOrderCount() {
    final user = _auth.currentUser;
    if (user == null) return Stream.value(0);

    return _firestore
        .collection('orders')
        .where('sellerEmail', isEqualTo: user.email)
        .where('status', isEqualTo: 'Pending')
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }
}