import 'package:flutter_test/flutter_test.dart';
import 'package:picklerant/core/constants/app_constants.dart';
import 'package:picklerant/widgets/primary_button.dart';
import 'package:flutter/material.dart';

void main() {
  testWidgets('PrimaryButton renders correctly', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PrimaryButton(
            label: 'Test Button',
            onPressed: () {},
          ),
        ),
      ),
    );

    expect(find.text('Test Button'), findsOneWidget);
  });

  test('AppConstants has pickleball keywords', () {
    expect(AppConstants.pickleballKeywords.contains('kitchen'), isTrue);
    expect(AppConstants.pickleballKeywords.contains('dink'), isTrue);
  });
}
