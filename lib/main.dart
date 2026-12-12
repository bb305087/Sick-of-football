import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';

import 'core/constants/api_constants.dart';
import 'data/datasources/api_client.dart';
import 'core/utils/invite_link.dart';
import 'presentation/screens/auth/login_screen.dart';
import 'presentation/screens/auth/registration_screen.dart';

final navigatorKey = GlobalKey<NavigatorState>();

void main() {
  ApiConstants.validateBuildConfiguration();
  ApiClient.onSessionExpired = () => navigatorKey.currentState?.pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const LoginScreen()),
    (_) => false,
  );
  runApp(const MyApp());
  // Po pierwszej klatce navigator istnieje; strumień oddaje też link, którym uruchomiono aplikację.
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => AppLinks().uriLinkStream.listen(_openInvite),
  );
}

void _openInvite(Uri uri) {
  final token = inviteTokenFromUri(uri);
  if (token == null) return;
  // Link tylko wypełnia formularz; dołączenie wymaga zatwierdzenia przez użytkownika i backend.
  navigatorKey.currentState?.push(
    MaterialPageRoute(builder: (_) => RegistrationScreen(inviteToken: token)),
  );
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
