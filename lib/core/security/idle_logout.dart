import 'dart:async';

import 'package:flutter/widgets.dart';

/// Wywołuje [onTimeout] po [timeout] bez dotknięcia ekranu (także gdy aplikacja była w tle).
class IdleLogout extends StatefulWidget {
  const IdleLogout({
    super.key,
    required this.onTimeout,
    required this.child,
    this.timeout = const Duration(minutes: 15),
  });

  final VoidCallback onTimeout;
  final Duration timeout;
  final Widget child;

  @override
  State<IdleLogout> createState() => _IdleLogoutState();
}

class _IdleLogoutState extends State<IdleLogout> {
  Timer? _timer;
  DateTime _lastActivity = DateTime.now();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _checkAfterBackground);
    _restart();
  }

  void _restart() {
    _lastActivity = DateTime.now();
    _timer?.cancel();
    _timer = Timer(widget.timeout, widget.onTimeout);
  }

  // Timer nie odlicza, gdy system zawiesi proces w tle, więc po powrocie liczymy zegarem ściennym.
  void _checkAfterBackground() {
    if (DateTime.now().difference(_lastActivity) < widget.timeout) return;
    _timer?.cancel();
    widget.onTimeout();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => _restart(),
    child: widget.child,
  );
}
