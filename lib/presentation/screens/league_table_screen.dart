import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/utils/league_url.dart';
import '../../data/datasources/api_client.dart';
import '../../data/repositories/dashboard_repository.dart';

/// Tabela ligowa klubu w izolowanym WebView (T-10): bez mostka JS,
/// nawigacja tylko po allowliście, dane przeglądarki czyszczone po wyjściu.
class LeagueTableScreen extends StatefulWidget {
  final bool isCoach;
  final DashboardRepository repository;

  const LeagueTableScreen({
    super.key,
    required this.isCoach,
    required this.repository,
  });

  @override
  State<LeagueTableScreen> createState() => _LeagueTableScreenState();
}

class _LeagueTableScreenState extends State<LeagueTableScreen> {
  WebViewController? _controller;
  bool _loading = true;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    final controller = _controller;
    if (controller != null) {
      controller.clearCache();
      controller.clearLocalStorage();
      WebViewCookieManager().clearCookies();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    String? message;
    WebViewController? controller;
    try {
      final url = await widget.repository.fetchLeagueUrl();
      final uri = url == null ? null : Uri.tryParse(url);
      if (url == null) {
        message = widget.isCoach
            ? 'Ustaw link do tabeli ligowej (ikona ołówka).'
            : 'Trener nie ustawił jeszcze linku do tabeli ligowej.';
      } else if (!isAllowedLeagueUrl(uri)) {
        message = 'Link do tabeli nie jest na liście dozwolonych stron.';
      } else {
        controller = WebViewController()
          // Strona ligi jest aplikacją JS; brak addJavaScriptChannel = brak dostępu do aplikacji.
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setNavigationDelegate(
            NavigationDelegate(
              onNavigationRequest: (request) =>
                  isAllowedLeagueUrl(Uri.tryParse(request.url))
                  ? NavigationDecision.navigate
                  : NavigationDecision.prevent,
            ),
          )
          ..loadRequest(uri!);
      }
    } on ApiException catch (error) {
      message = error.message;
    }
    if (!mounted) return;
    setState(() {
      _controller = controller;
      _message = message;
      _loading = false;
    });
  }

  Future<void> _editUrl() async {
    final input = TextEditingController();
    final url = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Link do tabeli ligowej'),
        content: TextField(
          controller: input,
          keyboardType: TextInputType.url,
          decoration: InputDecoration(
            hintText: 'https://${leagueHosts.first}/...',
            helperText: 'Dozwolone: ${leagueHosts.join(', ')}',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Anuluj'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, input.text.trim()),
            child: const Text('Zapisz'),
          ),
        ],
      ),
    );
    input.dispose();
    if (url == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    if (url.isNotEmpty && !isAllowedLeagueUrl(Uri.tryParse(url))) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Podaj link HTTPS do dozwolonej strony.')),
      );
      return;
    }
    try {
      await widget.repository.updateLeagueUrl(url.isEmpty ? null : url);
      await _load();
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tabela ligowa'),
        backgroundColor: Colors.green[700],
        foregroundColor: Colors.white,
        actions: [
          if (controller != null)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Odśwież',
              onPressed: controller.reload,
            ),
          if (widget.isCoach)
            IconButton(
              icon: const Icon(Icons.edit),
              tooltip: 'Zmień link',
              onPressed: _editUrl,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : controller == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_message ?? '', textAlign: TextAlign.center),
              ),
            )
          : WebViewWidget(controller: controller),
    );
  }
}
