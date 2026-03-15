import 'package:flutter/material.dart';
import '../constants/colors.dart';
import '../services/auth_service.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        backgroundColor: vibrantOrange,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await AuthService().logout();
              if (context.mounted) {
                Navigator.pushReplacementNamed(context, '/login'); // Adjust route
              }
            },
          ),
        ],
      ),
      body: Center(
        child: Text(
          'Welcome to Mutengesi!',
          style: TextStyle(color: deepPurple, fontSize: 24),
        ),
      ),
    );
  }
}