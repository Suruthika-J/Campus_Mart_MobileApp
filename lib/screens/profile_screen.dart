import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'login_screen.dart';
import 'my_listings_screen.dart';
import 'saved_items_screen.dart';
import 'settings_screen.dart';
import 'my_orders_screen.dart';
import 'manage_orders_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 1,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 20),

            // Profile Picture
            const CircleAvatar(
              radius: 50,
              backgroundColor: Colors.blue,
              child: Icon(Icons.person, size: 50, color: Colors.white),
            ),
            const SizedBox(height: 10),

            // User Info
            Text(
              user?.displayName ?? 'Campus Student',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            Text(
              user?.email ?? '',
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 20),
            const Divider(),

            // Seller Dashboard with Badge
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('orders')
                  .where('sellerEmail', isEqualTo: user?.email)
                  .where('status', isEqualTo: 'Pending')
                  .snapshots(),
              builder: (context, snapshot) {
                int pendingOrders = snapshot.hasData ? snapshot.data!.docs.length : 0;

                return ListTile(
                  leading: Stack(
                    children: [
                      const Icon(Icons.store, color: Colors.indigo),
                      if (pendingOrders > 0)
                        Positioned(
                          right: 0,
                          top: 0,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: Colors.red,
                              shape: BoxShape.circle,
                            ),
                            constraints: const BoxConstraints(
                              minWidth: 16,
                              minHeight: 16,
                            ),
                            child: Text(
                              pendingOrders > 9 ? '9+' : '$pendingOrders',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                    ],
                  ),
                  title: const Text('Manage My Sales'),
                  subtitle: pendingOrders > 0
                      ? Text(
                    '$pendingOrders new ${pendingOrders == 1 ? 'order' : 'orders'}!',
                    style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                  )
                      : const Text('Track and update orders received'),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const ManageOrdersScreen()),
                  ),
                );
              },
            ),

            const Divider(),

            // My Listings
            ListTile(
              leading: const Icon(Icons.list, color: Colors.blue),
              title: const Text('My Listings'),
              subtitle: const Text('Items I\'m selling'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const MyListingsScreen()),
              ),
            ),

            // My Orders
            ListTile(
              leading: const Icon(Icons.shopping_bag, color: Colors.green),
              title: const Text('My Orders'),
              subtitle: const Text('Items I\'ve purchased'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const MyOrdersScreen()),
              ),
            ),

            // Saved Items
            ListTile(
              leading: const Icon(Icons.favorite, color: Colors.red),
              title: const Text('Saved Items'),
              subtitle: const Text('My wishlist'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const SavedItemsScreen()),
              ),
            ),

            // Settings
            ListTile(
              leading: const Icon(Icons.settings, color: Colors.grey),
              title: const Text('Settings'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const SettingsScreen()),
              ),
            ),

            const Divider(),

            // Logout Button
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade50,
                  foregroundColor: Colors.red,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.logout),
                label: const Text('Logout', style: TextStyle(fontSize: 16)),
                onPressed: () async {
                  await FirebaseAuth.instance.signOut();
                  if (context.mounted) {
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (context) => const LoginScreen()),
                          (r) => false,
                    );
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}