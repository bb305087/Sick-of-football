import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sick_of_football/presentation/widgets/nationality_badge.dart';

void main() {
  testWidgets('shows the country flag over the supplied avatar', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: NationalityBadge(
          nationality: 'PL',
          child: CircleAvatar(child: Text('A')),
        ),
      ),
    );

    expect(find.text('A'), findsOneWidget);
    expect(find.text('🇵🇱'), findsOneWidget);
  });
}
