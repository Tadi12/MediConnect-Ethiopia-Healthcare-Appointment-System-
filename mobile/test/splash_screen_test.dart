import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/auth/presentation/splash_screen.dart';

void main() {
  testWidgets('MediConnectSplashScreen displays brand and invokes onComplete', (
    tester,
  ) async {
    var completed = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediConnectSplashScreen(
          onComplete: () => completed = true,
          fallbackTimeout: const Duration(milliseconds: 200),
        ),
      ),
    );

    expect(find.text('MediConnect Ethiopia'), findsOneWidget);
    expect(find.byType(Lottie), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 250));
    expect(completed, isTrue);
  });

  testWidgets('MediConnectSplashScreen recovers gracefully on missing asset', (
    tester,
  ) async {
    var completed = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediConnectSplashScreen(
          assetPath: 'assets/animations/does_not_exist.json',
          onComplete: () => completed = true,
          fallbackTimeout: const Duration(milliseconds: 300),
        ),
      ),
    );

    await tester.pumpAndSettle(const Duration(milliseconds: 600));
    expect(completed, isTrue);
  });
}
