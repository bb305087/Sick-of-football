import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sick_of_football/core/security/idle_logout.dart';

void main() {
  testWidgets('fires after inactivity and touch resets the timer', (tester) async {
    var fired = 0;
    await tester.pumpWidget(
      IdleLogout(
        timeout: const Duration(minutes: 15),
        onTimeout: () => fired++,
        child: const SizedBox.expand(),
      ),
    );

    await tester.pump(const Duration(minutes: 14));
    await tester.tapAt(const Offset(10, 10));
    await tester.pump(const Duration(minutes: 14));
    expect(fired, 0);

    await tester.pump(const Duration(minutes: 1));
    expect(fired, 1);
  });
}
