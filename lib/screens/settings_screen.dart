import 'package:flutter/material.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings'), backgroundColor: Colors.white, foregroundColor: Colors.black),
      body: ListView(
        children: [
          ListTile(leading: const Icon(Icons.notifications), title: const Text('Notifications'), trailing: Switch(value: true, onChanged: (v){})),
          const Divider(),
          ListTile(leading: const Icon(Icons.lock), title: const Text('Privacy & Security'), onTap: (){}),
          const Divider(),
          ListTile(leading: const Icon(Icons.help), title: const Text('Help Center'), onTap: (){}),
          const Divider(),
          const AboutListTile(icon: Icon(Icons.info), applicationName: 'CampusMart', applicationVersion: '1.0.0'),
        ],
      ),
    );
  }
}