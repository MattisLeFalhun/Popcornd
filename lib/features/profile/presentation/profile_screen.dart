import 'package:flutter/material.dart';

/// Placeholder for the Profile tab.
///
/// TODO: this is where account/settings would live if the app ever grows an
/// account or sync story (currently the app is 100% local, single-device).
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: const Center(
        child: Text('Profile tab — coming soon.'),
      ),
    );
  }
}
