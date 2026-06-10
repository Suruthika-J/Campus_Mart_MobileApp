import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'product_details_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _selectedCategory = 'All';
  String _searchQuery = '';
  final _auth = FirebaseAuth.instance;

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;

    return Column(
      children: [
        // Search Bar
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: TextField(
            onChanged: (value) {
              setState(() {
                _searchQuery = value.toLowerCase();
              });
            },
            decoration: InputDecoration(
              hintText: 'Search for books, electronics...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
            ),
          ),
        ),

        // Category Filters
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _buildCategoryChip('All'),
              _buildCategoryChip('Books'),
              _buildCategoryChip('Electronics'),
              _buildCategoryChip('Furniture'),
              _buildCategoryChip('Appliances'),
              _buildCategoryChip('Hobbies'),
              _buildCategoryChip('Other'),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Real-time Database Feed
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('items').orderBy('createdAt', descending: true).snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return const Center(child: Text('No items for sale yet! Be the first to post.'));
              }

              var items = snapshot.data!.docs.where((doc) {
                var data = doc.data() as Map<String, dynamic>;
                var matchesSearch = data['title'].toString().toLowerCase().contains(_searchQuery);
                var matchesCategory = _selectedCategory == 'All' || data['category'] == _selectedCategory;
                return matchesSearch && matchesCategory;
              }).toList();

              if (items.isEmpty) {
                return const Center(child: Text('No items match your search.'));
              }

              return GridView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: 0.75,
                ),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  var itemData = items[index].data() as Map<String, dynamic>;
                  var documentId = items[index].id;

                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ProductDetailsScreen(
                            item: itemData,
                            documentId: documentId,
                          ),
                        ),
                      );
                    },
                    child: Card(
                      elevation: 3,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Stack(
                              children: [
                                Container(
                                  width: double.infinity,
                                  decoration: const BoxDecoration(
                                    borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                                    child: Image.network(
                                      itemData['imageUrl'] ?? '',
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) => const Icon(Icons.image_not_supported, size: 40),
                                    ),
                                  ),
                                ),
                                // HEART ICON (Wishlist Toggle)
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: user == null
                                      ? const SizedBox.shrink()
                                      : StreamBuilder<DocumentSnapshot>(
                                          stream: FirebaseFirestore.instance
                                              .collection('saved_items')
                                              .doc('${user.uid}_$documentId')
                                              .snapshots(),
                                          builder: (context, savedSnapshot) {
                                            bool isSaved = savedSnapshot.hasData && savedSnapshot.data!.exists;
                                            return Container(
                                              decoration: BoxDecoration(
                                                color: Colors.white.withOpacity(0.7),
                                                shape: BoxShape.circle,
                                              ),
                                              child: IconButton(
                                                icon: Icon(
                                                  isSaved ? Icons.favorite : Icons.favorite_border,
                                                  color: isSaved ? Colors.red : Colors.grey,
                                                  size: 20,
                                                ),
                                                onPressed: () async {
                                                  final docRef = FirebaseFirestore.instance
                                                      .collection('saved_items')
                                                      .doc('${user.uid}_$documentId');

                                                  if (isSaved) {
                                                    await docRef.delete();
                                                  } else {
                                                    await docRef.set({
                                                      'userId': user.uid,
                                                      'itemId': documentId,
                                                      'savedAt': FieldValue.serverTimestamp(),
                                                      ...itemData,
                                                    });
                                                  }
                                                },
                                              ),
                                            );
                                          },
                                        ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  itemData['price'] ?? '',
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.green),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  itemData['title'] ?? '',
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryChip(String label) {
    bool isSelected = _selectedCategory == label;
    return Container(
      margin: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (bool selected) {
          setState(() {
            _selectedCategory = label;
          });
        },
        selectedColor: Colors.blue.shade100,
        checkmarkColor: Colors.blue,
      ),
    );
  }
}
