import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminAnalyticsScreen extends StatefulWidget {
  const AdminAnalyticsScreen({super.key});

  @override
  State<AdminAnalyticsScreen> createState() => _AdminAnalyticsScreenState();
}

class _AdminAnalyticsScreenState extends State<AdminAnalyticsScreen> {
  String _sortBy = 'sales'; // 'sales' or 'purchases'

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Header
        Container(
          padding: const EdgeInsets.all(16),
          color: Colors.deepPurple.shade50,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'User Analytics',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Track selling and buying activity for each user',
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Text('Sort by: '),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Top Sellers'),
                    selected: _sortBy == 'sales',
                    onSelected: (selected) {
                      if (selected) setState(() => _sortBy = 'sales');
                    },
                    selectedColor: Colors.green.shade100,
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Top Buyers'),
                    selected: _sortBy == 'purchases',
                    onSelected: (selected) {
                      if (selected) setState(() => _sortBy = 'purchases');
                    },
                    selectedColor: Colors.blue.shade100,
                  ),
                ],
              ),
            ],
          ),
        ),

        // User Statistics List
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('users').snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return const Center(child: Text('No user data available'));
              }

              return FutureBuilder<List<UserAnalytics>>(
                future: _calculateUserAnalytics(snapshot.data!.docs),
                builder: (context, analyticsSnapshot) {
                  if (analyticsSnapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (!analyticsSnapshot.hasData || analyticsSnapshot.data!.isEmpty) {
                    return const Center(child: Text('No analytics data available'));
                  }

                  var sortedUsers = List<UserAnalytics>.from(analyticsSnapshot.data!);

                  // Sort based on selected criteria
                  if (_sortBy == 'sales') {
                    sortedUsers.sort((a, b) => b.itemsSold.compareTo(a.itemsSold));
                  } else {
                    sortedUsers.sort((a, b) => b.itemsBought.compareTo(a.itemsBought));
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: sortedUsers.length,
                    itemBuilder: (context, index) {
                      var userAnalytics = sortedUsers[index];
                      bool isTopPerformer = index < 3;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        elevation: isTopPerformer ? 4 : 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: isTopPerformer
                              ? BorderSide(color: _getTopPerformerColor(index), width: 2)
                              : BorderSide.none,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  // Rank Badge
                                  if (isTopPerformer)
                                    Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: _getTopPerformerColor(index),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Center(
                                        child: Text(
                                          '${index + 1}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (isTopPerformer) const SizedBox(width: 12),

                                  // User Avatar
                                  CircleAvatar(
                                    backgroundColor: Colors.deepPurple.shade100,
                                    child: Text(
                                      (userAnalytics.userName.isNotEmpty
                                          ? userAnalytics.userName[0]
                                          : 'U')
                                          .toUpperCase(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.deepPurple,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),

                                  // User Info
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          userAnalytics.userName.isNotEmpty
                                              ? userAnalytics.userName
                                              : 'Unknown User',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                          ),
                                        ),
                                        Text(
                                          userAnalytics.userEmail,
                                          style: TextStyle(
                                            color: Colors.grey.shade600,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),

                              // Statistics
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildStatBox(
                                      'Items Sold',
                                      userAnalytics.itemsSold.toString(),
                                      Icons.storefront,
                                      Colors.green,
                                      '₹${userAnalytics.totalSales.toStringAsFixed(0)}',
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _buildStatBox(
                                      'Items Bought',
                                      userAnalytics.itemsBought.toString(),
                                      Icons.shopping_cart,
                                      Colors.blue,
                                      '₹${userAnalytics.totalPurchases.toStringAsFixed(0)}',
                                    ),
                                  ),
                                ],
                              ),

                              // Activity Indicator
                              const SizedBox(height: 12),
                              LinearProgressIndicator(
                                value: (userAnalytics.itemsSold + userAnalytics.itemsBought) / 20,
                                backgroundColor: Colors.grey.shade200,
                                color: Colors.deepPurple,
                                minHeight: 6,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Activity Level: ${_getActivityLevel(userAnalytics.itemsSold + userAnalytics.itemsBought)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStatBox(String label, String count, IconData icon, Color color, String amount) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Text(
                count,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 11),
            textAlign: TextAlign.center,
          ),
          Text(
            amount,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Future<List<UserAnalytics>> _calculateUserAnalytics(List<QueryDocumentSnapshot> userDocs) async {
    List<UserAnalytics> analytics = [];

    for (var userDoc in userDocs) {
      var userData = userDoc.data() as Map<String, dynamic>;
      String userId = userDoc.id;
      String userName = userData['name'] ?? '';
      String userEmail = userData['email'] ?? '';

      // Count items sold
      var itemsSoldSnapshot = await FirebaseFirestore.instance
          .collection('items')
          .where('sellerId', isEqualTo: userId)
          .get();
      int itemsSold = itemsSoldSnapshot.docs.length;

      // Count items bought and calculate total purchases
      var ordersBoughtSnapshot = await FirebaseFirestore.instance
          .collection('orders')
          .where('buyerId', isEqualTo: userId)
          .get();
      int itemsBought = ordersBoughtSnapshot.docs.length;

      double totalPurchases = 0;
      for (var order in ordersBoughtSnapshot.docs) {
        String priceStr = (order.data()['itemPrice'] ?? '₹0').toString();
        priceStr = priceStr.replaceAll('₹', '').trim();
        totalPurchases += double.tryParse(priceStr) ?? 0;
      }

      // Calculate total sales
      var ordersSoldSnapshot = await FirebaseFirestore.instance
          .collection('orders')
          .where('sellerEmail', isEqualTo: userEmail)
          .get();

      double totalSales = 0;
      for (var order in ordersSoldSnapshot.docs) {
        String priceStr = (order.data()['itemPrice'] ?? '₹0').toString();
        priceStr = priceStr.replaceAll('₹', '').trim();
        totalSales += double.tryParse(priceStr) ?? 0;
      }

      analytics.add(UserAnalytics(
        userId: userId,
        userName: userName,
        userEmail: userEmail,
        itemsSold: itemsSold,
        itemsBought: itemsBought,
        totalSales: totalSales,
        totalPurchases: totalPurchases,
      ));
    }

    return analytics;
  }

  Color _getTopPerformerColor(int index) {
    switch (index) {
      case 0:
        return Colors.amber; // Gold
      case 1:
        return Colors.grey.shade400; // Silver
      case 2:
        return Colors.brown.shade400; // Bronze
      default:
        return Colors.grey;
    }
  }

  String _getActivityLevel(int totalActivity) {
    if (totalActivity >= 20) return 'Very Active';
    if (totalActivity >= 10) return 'Active';
    if (totalActivity >= 5) return 'Moderate';
    if (totalActivity >= 1) return 'Low';
    return 'Inactive';
  }
}

class UserAnalytics {
  final String userId;
  final String userName;
  final String userEmail;
  final int itemsSold;
  final int itemsBought;
  final double totalSales;
  final double totalPurchases;

  UserAnalytics({
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.itemsSold,
    required this.itemsBought,
    required this.totalSales,
    required this.totalPurchases,
  });
}