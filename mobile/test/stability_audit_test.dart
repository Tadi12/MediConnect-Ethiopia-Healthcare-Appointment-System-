import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect_mobile/core/utils/error_message.dart';
import 'package:mediconnect_mobile/design/stitch_widgets.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/discovery/presentation/safe_tile_layer.dart';

void main() {
  group('errorMessageOf', () {
    test('strips the Exception prefix from API errors', () {
      expect(errorMessageOf(Exception('Slot just taken')), 'Slot just taken');
    });

    test('does not mangle FormatException text', () {
      final message = errorMessageOf(
        const FormatException('Unexpected end of input', null, 1),
      );
      expect(message, isNot(contains('FormatUnexpected')));
      expect(message, contains('server response'));
      expect(message, isNot(contains('character')));
    });

    test('keeps only the first line of multiline errors', () {
      expect(
        errorMessageOf(Exception('First line\nsecond line\n^')),
        'First line',
      );
    });

    test('falls back for empty messages', () {
      expect(errorMessageOf(Exception()), contains('Something went wrong'));
    });
  });

  testWidgets('ScrollCenter scrolls instead of overflowing when short', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ScrollCenter(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [for (var i = 0; i < 12; i++) Text('Row $i')],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Row 0'), findsOneWidget);
  });

  testWidgets('SafeMapTiles removes itself after repeated tile failures', (
    tester,
  ) async {
    // In tests the HTTP stack returns 400s, so every tile load fails;
    // the layer must give up gracefully instead of erroring forever.
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: SizedBox(
          width: 320,
          height: 240,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const MapTilesFallback(isAm: false),
              FlutterMap(
                options: MapOptions(
                  initialCenter: LatLng(9.02, 38.74),
                  initialZoom: 14,
                ),
                children: const [SafeMapTiles()],
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(TileLayer), findsOneWidget);

    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Tile HTTP failures are expected here: drain the image-load errors
    // the test binding collected instead of failing on them.
    for (var i = 0; i < 10; i++) {
      if (tester.takeException() == null) break;
    }

    expect(find.text('Map tiles unavailable offline'), findsOneWidget);
    expect(find.byType(TileLayer), findsNothing);
  });
}
