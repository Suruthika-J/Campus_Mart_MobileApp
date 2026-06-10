import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'checkout_screen.dart';
import 'chat_room_screen.dart'; // Add this import

class ProductDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> item;
  final String documentId;

  const ProductDetailsScreen({super.key, required this.item, required this.documentId});

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  bool _isAddingToCart = false;
  final user = FirebaseAuth.instance.currentUser;

  // New: Function to start a chat with the seller
  Future<void> _startChat() async {
    if (user == null) return;
    String sellerEmail = widget.item['sellerEmail'] ?? '';

    if (sellerEmail == user!.email) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("You can't chat with yourself!")));
      return;
    }

    // Create a unique Chat ID based on the two emails sorted alphabetically
    List<String> participants = [user!.email!, sellerEmail];
    participants.sort();
    String chatId = participants.join('_');

    // Create the chat document if it doesn't exist
    await FirebaseFirestore.instance.collection('chats').doc(chatId).set({
      'participants': participants,
      'lastUpdated': FieldValue.serverTimestamp(),
      'lastMessage': 'Interested in ${widget.item['title']}',
    }, SetOptions(merge: true));

    if (mounted) {
      Navigator.push(context, MaterialPageRoute(builder: (context) =>
          ChatRoomScreen(chatId: chatId, otherUserEmail: sellerEmail)));
    }
  }

  Future<void> _toggleSaveItem(bool currentlySaved, String? savedDocId) async {
    if (user == null) return;
    try {
      if (currentlySaved && savedDocId != null) {
        await FirebaseFirestore.instance.collection('saved_items').doc(savedDocId).delete();
      } else {
        await FirebaseFirestore.instance.collection('saved_items').add({
          'userId': user!.uid,
          'originalItemId': widget.documentId,
          'title': widget.item['title'],
          'price': widget.item['price'],
          'imageUrl': widget.item['imageUrl'],
          'category': widget.item['category'],
          'savedAt': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) { print(e); }
  }

  Future<void> _addToCart() async {
    if (user == null) return;
    setState(() => _isAddingToCart = true);
    try {
      await FirebaseFirestore.instance.collection('cart').add({
        'buyerId': user!.uid,
        'itemId': widget.documentId,
        'title': widget.item['title'],
        'price': widget.item['price'],
        'imageUrl': widget.item['imageUrl'],
        'sellerEmail': widget.item['sellerEmail'],
        'addedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Added to Cart!')));
    } finally {
      if (mounted) setState(() => _isAddingToCart = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.item['title'] ?? 'Details'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        actions: [
          StreamBuilder<QuerySnapshot>(
            stream: user != null
                ? FirebaseFirestore.instance.collection('saved_items').where('userId', isEqualTo: user!.uid).where('originalItemId', isEqualTo: widget.documentId).snapshots()
                : const Stream.empty(),
            builder: (context, snapshot) {
              bool isSaved = snapshot.hasData && snapshot.data!.docs.isNotEmpty;
              String? savedDocId = isSaved ? snapshot.data!.docs.first.id : null;
              return IconButton(
                icon: Icon(isSaved ? Icons.favorite : Icons.favorite_border, color: isSaved ? Colors.red : Colors.grey),
                onPressed: () => _toggleSaveItem(isSaved, savedDocId),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Image.network(widget.item['imageUrl'], height: 250, width: double.infinity, fit: BoxFit.cover),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.item['title'], style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                  Text(widget.item['price'], style: const TextStyle(fontSize: 24, color: Colors.green, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 20),
                  // Seller Card with Chat Button
                  Card(
                    child: ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.person)),
                      title: Text(widget.item['sellerEmail']?.split('@')[0] ?? 'Seller'),
                      trailing: IconButton(
                        icon: const Icon(Icons.chat, color: Colors.blue),
                        onPressed: _startChat,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text('Description', style: TextStyle(fontWeight: FontWeight.bold)),
                  Text(widget.item['description'] ?? 'No description'),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Expanded(child: OutlinedButton(onPressed: _addToCart, child: const Text('Add to Cart'))),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.blue, foregroundColor: Colors.white),
                onPressed: () {
                  Navigator.push(context, MaterialPageRoute(builder: (context) => CheckoutScreen(item: widget.item, documentId: widget.documentId)));
                },
                child: const Text('Buy Now'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}