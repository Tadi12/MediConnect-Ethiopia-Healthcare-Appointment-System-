import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect_mobile/main.dart';

void main() {
  testWidgets('MediConnectApp renders title text', (WidgetTester tester) async {
    await tester.pumpWidget(const MediConnectApp());
    expect(find.text('MediConnect Ethiopia'), findsOneWidget);
  });
}
