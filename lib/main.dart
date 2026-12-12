import 'package:flutter/material.dart';

import 'core/constants/api_constants.dart';
import 'data/datasources/api_client.dart';
import 'presentation/screens/auth/login_screen.dart';

final navigatorKey = GlobalKey<NavigatorState>();

void main() {
  ApiConstants.validateBuildConfiguration();
  ApiClient.onSessionExpired = () => navigatorKey.currentState?.pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const LoginScreen()),
    (_) => false,
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Sick_of_football',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.green, useMaterial3: true),
      home: const LoginScreen(),
    );
  }
}
