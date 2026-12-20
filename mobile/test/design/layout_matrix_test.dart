import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect_mobile/design/theme.dart';

import 'design_screens.dart';

const sizes = <Size>[
  Size(320, 640),
  Size(360, 800),
  Size(412, 915),
  Size(640, 360),
  Size(768, 1024),
  Size(1280, 800),
];
const scales = <double>[1.0, 1.3, 2.0];

void main() {
  designScreens.forEach((name, build) {
    for (final size in sizes) {
      for (final scale in scales) {
        for (final dark in [false, true]) {
          final label =
              '$name ${size.width.toInt()}x${size.height.toInt()} @${scale}x ${dark ? 'dark' : 'light'}';
          testWidgets(label, (tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
            tester.view.viewPadding = const FakeViewPadding(
              top: 24,
              bottom: 48,
            );
            addTearDown(tester.view.reset);

            await tester.pumpWidget(
              MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.light,
                darkTheme: AppTheme.dark,
                themeMode: dark ? ThemeMode.dark : ThemeMode.light,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: build(),
              ),
            );
            await tester.pump(const Duration(milliseconds: 500));
            final exception = tester.takeException();
            expect(
              exception,
              isNull,
              reason: exception is FlutterError
                  ? '$label\n${exception.toStringDeep()}'
                  : '$label\n$exception',
            );
          });
        }
      }
    }
  });
}
