import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'chat_room_screen.dart';

class ChatScreen extends StatelessWidget {
  const ChatScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return Scaffold(appBar: AppBar(title: const Text('Messages')), body: const Center(child: Text('Log in to see chats')));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Messages'), backgroundColor: Colors.white, foregroundColor: Colors.black, elevation: 1),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('chats')
            .where('participants', arrayContains: user.email)
            .orderBy('lastUpdated', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No messages yet!'));
          }

          var chatDocs = snapshot.data!.docs;

          return ListView.builder(
            itemCount: chatDocs.length,
            itemBuilder: (context, index) {
              var chatData = chatDocs[index].data() as Map<String, dynamic>;
              String chatId = chatDocs[index].id;

              List<dynamic> participants = chatData['participants'] ?? [];
              String otherUserEmail = participants.firstWhere((e) => e != user.email, orElse: () => 'Unknown');

              // Badge Logic: Check if last message was from someone else and is unread
              bool showBadge = chatData['isRead'] == false && chatData['lastSenderEmail'] != user.email;

              return ListTile(
                leading: Stack(
                  children: [
                    CircleAvatar(child: Text(otherUserEmail[0].toUpperCase())),
                    if (showBadge)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                          constraints: const BoxConstraints(minWidth: 12, minHeight: 12),
                          child: const Text(
                            '1',
                            style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
                title: Text(
                  otherUserEmail.split('@')[0],
                  style: TextStyle(fontWeight: showBadge ? FontWeight.bold : FontWeight.normal),
                ),
                subtitle: Text(
                  chatData['lastMessage'] ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: showBadge ? Colors.black87 : Colors.grey, fontWeight: showBadge ? FontWeight.w500 : FontWeight.normal),
                ),
                trailing: showBadge ? const Icon(Icons.circle, color: Colors.blue, size: 12) : null,
                onTap: () {
                  Navigator.push(context, MaterialPageRoute(builder: (context) =>
                      ChatRoomScreen(chatId: chatId, otherUserEmail: otherUserEmail)));
                },
              );
            },
          );
        },
      ),
    );
  }
}
