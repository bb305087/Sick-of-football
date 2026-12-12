import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../../data/datasources/api_client.dart';
import '../../../data/repositories/auth_repository.dart';
import '../dashboard_screen.dart';
import 'registration_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final AuthRepository _authRepository = AuthRepository();

  // Klucz formularza do walidacji pól
  final _formKey = GlobalKey<FormState>();

  // Kontrolery do pobierania wpisanego tekstu
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _showRegistrationSuggestion = false;

  // Zmień zawartość metody _handleLogin w pliku login_screen.dart

  // Zaktualizowana metoda _handleLogin w login_screen.dart

  Future<void> _handleLogin() async {
    if (_formKey.currentState!.validate()) {
      final email = _emailController.text.trim().toLowerCase();
      final password = _passwordController.text;

      setState(() {
        _isLoading = true;
      });

      try {
        final user = await _authRepository.login(
          email: email,
          password: password,
        );
        setState(() {
          _isLoading = false;
        });

        if (!mounted) return;
        _passwordController.clear();
        // Replace, so "back" from the dashboard does not return to a filled login form.
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => DashboardScreen(
              userRole: user.role == 'coach' ? 'Trener' : 'Zawodnik',
            ),
          ),
        );
      } on ApiException catch (error) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _showRegistrationSuggestion = error.statusCode == 401;
        });
        _showErrorSnackBar(error.message);
      } on http.ClientException {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _showRegistrationSuggestion = false;
        });
        _showErrorSnackBar(
          'Nie można połączyć się z serwerem. Sprawdź, czy backend działa.',
        );
      } on FormatException {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _showRegistrationSuggestion = false;
        });
        _showErrorSnackBar(
          'Nie można połączyć się z serwerem. Sprawdź, czy backend działa.',
        );
      }
    }
  }

  // Pomocnicza metoda do wyświetlania komunikatów o błędzie
  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red[700],
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Card(
            elevation: 8,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Ikona / Logo aplikacji
                    const Icon(
                      Icons.sports_soccer,
                      size: 64,
                      color: Colors.lightGreen,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Sick of football',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Zarządzaj drużyną i frekwencją',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const SizedBox(height: 24),

                    // Pole E-mail
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: 'Adres E-mail',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        prefixIcon: const Icon(Icons.email),
                      ),
                      validator: (value) {
                        // Pobieramy aktualnie wpisany e-mail z kontrolera
                        const String coachEmail = 'admin';

                        // Jeśli to konto trenera, pomijamy sprawdzanie poprawności maila
                        if (value == coachEmail) {
                          return null;
                        }
                        if (value == null ||
                            value.isEmpty ||
                            !value.contains('@')) {
                          return 'Wprowadź poprawny adres e-mail';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Pole Hasło
                    TextFormField(
                      controller: _passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Hasło',
                        prefixIcon: Icon(Icons.lock),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Wprowadź hasło';
                        }

                        // Pobieramy aktualnie wpisany e-mail z kontrolera
                        final email = _emailController.text
                            .trim()
                            .toLowerCase();
                        const String coachEmail = 'admin';

                        // Jeśli to konto trenera, pomijamy sprawdzanie długości (pozwalamy na krótkie hasło do testów)
                        if (email == coachEmail) {
                          return null;
                        }

                        // Standardowa walidacja długości dla pozostałych użytkowników
                        if (value.length < 12) {
                          return 'Hasło musi mieć co najmniej 12 znaków';
                        }

                        return null;
                      },
                    ),
                    const SizedBox(height: 24),

                    // Przycisk logowania
                    SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.lightGreen[700],
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _isLoading ? null : _handleLogin,
                        child: _isLoading
                            ? const CircularProgressIndicator(
                                color: Colors.white,
                              )
                            : const Text(
                                'Zaloguj się',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_showRegistrationSuggestion)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.lightGreen[50],
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Nie masz jeszcze konta? Zarejestruj się.',
                              ),
                            ),
                            TextButton(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const RegistrationScreen(),
                                ),
                              ),
                              child: const Text('Rejestracja'),
                            ),
                          ],
                        ),
                      ),
                    if (_showRegistrationSuggestion) const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const RegistrationScreen(),
                        ),
                      ),
                      child: const Text('Nie masz konta? Zarejestruj się'),
                    ),

                    // Rejestracja przyjmuje wklejony link bklasa://invite/... lub sam token
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const RegistrationScreen(),
                        ),
                      ),
                      child: const Text(
                        'Masz link z zaproszeniem do szatni? Kliknij tutaj',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
