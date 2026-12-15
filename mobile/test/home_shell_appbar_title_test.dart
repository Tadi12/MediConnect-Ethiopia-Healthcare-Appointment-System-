import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediconnect_mobile/design/mediconnect_logo.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/auth/presentation/home_shell_screen.dart';

Future<void> _pumpTitleAtWidth(WidgetTester tester, double width) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: width),
            child: const HomeShellAppBarTitle(),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('AppBar title fits the reported 28px slot', (tester) async {
    await _pumpTitleAtWidth(tester, 28);

    expect(find.byType(MediConnectLogo), findsOneWidget);
    expect(find.text('MediConnect'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AppBar title shrinks the logo below 24px', (tester) async {
    await _pumpTitleAtWidth(tester, 20);

    final logo = tester.widget<MediConnectLogo>(find.byType(MediConnectLogo));
    expect(logo.size, 20);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AppBar title shows text when the slot is wide enough', (
    tester,
  ) async {
    await _pumpTitleAtWidth(tester, 200);

    expect(find.byType(MediConnectLogo), findsOneWidget);
    expect(find.text('MediConnect'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
