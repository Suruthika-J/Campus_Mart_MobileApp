import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'product_details_screen.dart';

class SavedItemsScreen extends StatelessWidget {
  const SavedItemsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Saved Items'), backgroundColor: Colors.white, foregroundColor: Colors.black, elevation: 1),
        body: const Center(child: Text('Please log in to view saved items.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved Items'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 1,
      ),
      // Listen to the 'saved_items' collection for THIS specific user
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('saved_items').where('userId', isEqualTo: user.uid).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.favorite_border, size: 64, color: Colors.grey.shade400),
                  const SizedBox(height: 16),
                  const Text('No saved items', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.grey)),
                  const SizedBox(height: 8),
                  const Text('Items you favorite will appear here.', style: TextStyle(color: Colors.grey)),
                ],
              ),
            );
          }

          var savedItems = snapshot.data!.docs;

          return ListView.separated(
            padding: const EdgeInsets.all(16.0),
            itemCount: savedItems.length,
            separatorBuilder: (context, index) => const Divider(),
            itemBuilder: (context, index) {
              var itemData = savedItems[index].data() as Map<String, dynamic>;
              var savedDocId = savedItems[index].id;

              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8),
                    image: itemData['imageUrl'] != null
                        ? DecorationImage(image: NetworkImage(itemData['imageUrl']), fit: BoxFit.cover)
                        : null,
                  ),
                  child: itemData['imageUrl'] == null ? const Icon(Icons.image_not_supported, color: Colors.blue) : null,
                ),
                title: Text(itemData['title'] ?? 'Unknown Item', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('${itemData['price'] ?? '₹0'} • ${itemData['category'] ?? 'General'}'),
                trailing: IconButton(
                  icon: const Icon(Icons.favorite, color: Colors.red),
                  onPressed: () async {
                    // Remove from database
                    await FirebaseFirestore.instance.collection('saved_items').doc(savedDocId).delete();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Removed from Saved Items')));
                    }
                  },
                ),
                onTap: () async {
                  // Fetch the original item from the 'items' collection to pass to the Details screen
                  var originalItemDoc = await FirebaseFirestore.instance.collection('items').doc(itemData['originalItemId']).get();

                  if (originalItemDoc.exists && context.mounted) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ProductDetailsScreen(
                          item: originalItemDoc.data() as Map<String, dynamic>,
                          documentId: originalItemDoc.id,
                        ),
                      ),
                    );
                  } else if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This item is no longer available.')));
                  }
                },
              );
            },
          );
        },
      ),
    );
  }
}