import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class AddItemScreen extends StatefulWidget {
  const AddItemScreen({super.key});

  @override
  State<AddItemScreen> createState() => _AddItemScreenState();
}

class _AddItemScreenState extends State<AddItemScreen> {
  final _titleController = TextEditingController();
  final _priceController = TextEditingController();
  final _descriptionController = TextEditingController();

  String? _selectedCategory;
  final List<String> _categories = ['Books', 'Electronics', 'Furniture', 'Appliances', 'Hobbies', 'Other'];

  File? _selectedImage;
  bool _isLoading = false;

  // 1. Pick Image from Gallery
  Future<void> _pickImage() async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 50, // Compresses image to make upload faster
      );

      if (image != null) {
        setState(() {
          _selectedImage = File(image.path);
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error picking image: $e')),
      );
    }
  }

  // 2. The ImgBB Upload Function (Using your specific key)
  Future<String?> _uploadToImgBB(File file) async {
    // Your provided API Key
    const String apiKey = "fcce642c2d45189cc7695a120eb9193d";

    final url = Uri.parse('https://api.imgbb.com/1/upload?key=$apiKey');

    var request = http.MultipartRequest('POST', url);
    request.files.add(await http.MultipartFile.fromPath('image', file.path));

    try {
      var response = await request.send();
      if (response.statusCode == 200) {
        var responseData = await response.stream.bytesToString();
        var jsonData = json.decode(responseData);
        // Returns the direct link to your photo
        return jsonData['data']['url'];
      } else {
        print("ImgBB Error Status: ${response.statusCode}");
        return null;
      }
    } catch (e) {
      print("Upload Exception: $e");
      return null;
    }
  }

  // 3. Save Everything to Firebase
  Future<void> _postListing() async {
    if (_selectedImage == null || _titleController.text.isEmpty || _priceController.text.isEmpty || _selectedCategory == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please fill all fields and add a photo!'), backgroundColor: Colors.orange)
      );
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() { _isLoading = true; });

    try {
      // Step A: Upload to ImgBB first
      String? imageUrl = await _uploadToImgBB(_selectedImage!);

      if (imageUrl != null) {
        // Step B: Save the ImgBB link + item text to Firestore
        await FirebaseFirestore.instance.collection('items').add({
          'title': _titleController.text.trim(),
          'price': '₹${_priceController.text.trim()}',
          'category': _selectedCategory,
          'description': _descriptionController.text.trim(),
          'imageUrl': imageUrl, // The link from ImgBB
          'sellerId': user.uid,
          'sellerEmail': user.email,
          'createdAt': FieldValue.serverTimestamp(),
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Item listed successfully!'), backgroundColor: Colors.green)
          );

          // Reset the form for the next item
          setState(() {
            _selectedImage = null;
            _titleController.clear();
            _priceController.clear();
            _descriptionController.clear();
            _selectedCategory = null;
          });
        }
      } else {
        throw Exception("Image upload failed. Check your internet or API key.");
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red)
        );
      }
    } finally {
      if (mounted) setState(() { _isLoading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Post an Item'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 1,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            GestureDetector(
              onTap: _pickImage,
              child: Container(
                height: 200,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.shade200, width: 2),
                  image: _selectedImage != null ? DecorationImage(image: FileImage(_selectedImage!), fit: BoxFit.cover) : null,
                ),
                child: _selectedImage == null
                    ? const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_a_photo, size: 50, color: Colors.blue),
                    SizedBox(height: 8),
                    Text("Tap to add photo", style: TextStyle(color: Colors.blue)),
                  ],
                )
                    : null,
              ),
            ),
            const SizedBox(height: 20),
            TextField(
                controller: _titleController,
                decoration: const InputDecoration(labelText: 'Title', border: OutlineInputBorder())
            ),
            const SizedBox(height: 15),
            TextField(
                controller: _priceController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Price (Numbers only)', border: OutlineInputBorder())
            ),
            const SizedBox(height: 15),
            DropdownButtonFormField(
              value: _selectedCategory,
              items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
              onChanged: (val) => setState(() => _selectedCategory = val as String?),
              decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 15),
            TextField(
                controller: _descriptionController,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description', border: OutlineInputBorder())
            ),
            const SizedBox(height: 30),
            ElevatedButton(
              onPressed: _isLoading ? null : _postListing,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: _isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('Post Listing', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}