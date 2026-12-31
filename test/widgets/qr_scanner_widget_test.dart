import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/l10n/generated/app_localizations.dart';
import 'package:lachispa/theme/themes.dart';
import 'package:lachispa/widgets/qr_scanner_widget.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

Widget _wrapScanner(Widget child) {
  return MaterialApp(
    theme: chispaTheme(),
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );
}

void main() {
  group('QRScannerWidget platform support', () {
    test('isGallerySupportedFor returns true only for native Android/iOS', () {
      expect(
        QRScannerWidget.isGallerySupportedFor(
          isWeb: false,
          platform: TargetPlatform.android,
        ),
        isTrue,
      );
      expect(
        QRScannerWidget.isGallerySupportedFor(
          isWeb: false,
          platform: TargetPlatform.iOS,
        ),
        isTrue,
      );
      expect(
        QRScannerWidget.isGallerySupportedFor(
          isWeb: true,
          platform: TargetPlatform.android,
        ),
        isFalse,
      );
      expect(
        QRScannerWidget.isGallerySupportedFor(
          isWeb: true,
          platform: TargetPlatform.iOS,
        ),
        isFalse,
      );
      expect(
        QRScannerWidget.isGallerySupportedFor(
          isWeb: false,
          platform: TargetPlatform.linux,
        ),
        isFalse,
      );
      expect(
        QRScannerWidget.isGallerySupportedFor(
          isWeb: false,
          platform: TargetPlatform.macOS,
        ),
        isFalse,
      );
      expect(
        QRScannerWidget.isGallerySupportedFor(
          isWeb: false,
          platform: TargetPlatform.windows,
        ),
        isFalse,
      );
    });

    testWidgets(
      'hides gallery button on unsupported desktop platforms',
      variant: TargetPlatformVariant.only(TargetPlatform.linux),
      (tester) async {
        await tester.pumpWidget(
          _wrapScanner(
            QRScannerWidget(
              onScanned: (_) {},
              scannerBuilder: (_) => const SizedBox.expand(),
            ),
          ),
        );

        expect(find.byIcon(Icons.photo_library_outlined), findsNothing);
      },
    );

    testWidgets(
      'shows gallery button on Android',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
        await tester.pumpWidget(
          _wrapScanner(
            QRScannerWidget(
              onScanned: (_) {},
              scannerBuilder: (_) => const SizedBox.expand(),
            ),
          ),
        );

        expect(find.byIcon(Icons.photo_library_outlined), findsOneWidget);
      },
    );
  });

  group('QRScannerWidget gallery flow', () {
    testWidgets(
      'picks first non-empty barcode and dismisses decoding snackbar',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
        final scanned = <String>[];
        final analyzeCompleter = Completer<BarcodeCapture?>();

        await tester.pumpWidget(
          _wrapScanner(
            QRScannerWidget(
              onScanned: scanned.add,
              scannerBuilder: (_) => const SizedBox.expand(),
              pickImagePath: () async => '/tmp/qr.png',
              analyzeImage: (_) => analyzeCompleter.future,
            ),
          ),
        );

        await tester.tap(find.byIcon(Icons.photo_library_outlined));
        await tester.pump();
        await tester.pump();

        // Decoding snackbar is shown while analyzeImage is pending.
        expect(find.text('Decoding QR…'), findsOneWidget);

        analyzeCompleter.complete(
          const BarcodeCapture(
            barcodes: [
              Barcode(rawValue: null),
              Barcode(rawValue: ''),
              Barcode(rawValue: 'lnbc100n1testinvoice'),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(scanned, ['lnbc100n1testinvoice']);
        expect(find.text('Decoding QR…'), findsNothing);
      },
    );

    testWidgets(
      'shows qr_not_found_in_image and dismisses decoding snackbar when no QR found',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
        final scanned = <String>[];
        final analyzeCompleter = Completer<BarcodeCapture?>();

        await tester.pumpWidget(
          _wrapScanner(
            QRScannerWidget(
              onScanned: scanned.add,
              scannerBuilder: (_) => const SizedBox.expand(),
              pickImagePath: () async => '/tmp/no_qr.png',
              analyzeImage: (_) => analyzeCompleter.future,
            ),
          ),
        );

        await tester.tap(find.byIcon(Icons.photo_library_outlined));
        await tester.pump();
        await tester.pump();
        expect(find.text('Decoding QR…'), findsOneWidget);

        analyzeCompleter.complete(
          const BarcodeCapture(barcodes: [Barcode(rawValue: '')]),
        );
        await tester.pumpAndSettle();

        expect(scanned, isEmpty);
        expect(find.text('Decoding QR…'), findsNothing);
        expect(
          find.text('No QR code found in the selected image'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'shows localized error snackbar and dismisses decoding snackbar on error',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
        final scanned = <String>[];
        final analyzeCompleter = Completer<BarcodeCapture?>();

        await tester.pumpWidget(
          _wrapScanner(
            QRScannerWidget(
              onScanned: scanned.add,
              scannerBuilder: (_) => const SizedBox.expand(),
              pickImagePath: () async => '/tmp/bad.png',
              analyzeImage: (_) => analyzeCompleter.future,
            ),
          ),
        );

        await tester.tap(find.byIcon(Icons.photo_library_outlined));
        await tester.pump();
        await tester.pump();
        expect(find.text('Decoding QR…'), findsOneWidget);

        analyzeCompleter.completeError(Exception('secret-internal-error'));
        await tester.pumpAndSettle();

        expect(scanned, isEmpty);
        expect(find.text('Decoding QR…'), findsNothing);
        expect(find.text('Error loading image'), findsOneWidget);
        expect(find.textContaining('secret-internal-error'), findsNothing);
      },
    );

    testWidgets(
      'ignores double-tap while gallery picker is already open',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
      var pickCalls = 0;
      final pickCompleter = Completer<String?>();

      await tester.pumpWidget(
        _wrapScanner(
          QRScannerWidget(
            onScanned: (_) {},
            scannerBuilder: (_) => const SizedBox.expand(),
            pickImagePath: () {
              pickCalls++;
              return pickCompleter.future;
            },
            analyzeImage: (_) async => null,
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.photo_library_outlined));
      await tester.tap(find.byIcon(Icons.photo_library_outlined));
      await tester.pump();

      expect(pickCalls, 1);

      pickCompleter.complete(null);
      await tester.pumpAndSettle();
    });

    testWidgets(
      'ignores camera detections while gallery image is being picked/decoded',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
        final scanned = <String>[];
        void Function(BarcodeCapture)? cameraOnDetect;
        final analyzeCompleter = Completer<BarcodeCapture?>();

        await tester.pumpWidget(
          _wrapScanner(
            QRScannerWidget(
              onScanned: scanned.add,
              scannerBuilder: (onDetect) {
                cameraOnDetect = onDetect;
                return const SizedBox.expand();
              },
              pickImagePath: () async => '/tmp/gallery.png',
              analyzeImage: (_) => analyzeCompleter.future,
            ),
          ),
        );

        await tester.tap(find.byIcon(Icons.photo_library_outlined));
        await tester.pump();
        await tester.pump();

        // Simulate camera frame arriving while gallery decode is in progress.
        cameraOnDetect!(
          const BarcodeCapture(
            barcodes: [Barcode(rawValue: 'camera-hijack-code')],
          ),
        );
        await tester.pump();
        expect(scanned, isEmpty);

        analyzeCompleter.complete(
          const BarcodeCapture(
            barcodes: [Barcode(rawValue: 'gallery-qr-code')],
          ),
        );
        await tester.pumpAndSettle();

        expect(scanned, ['gallery-qr-code']);
      },
    );

    testWidgets(
      'clears queued decoding snackbar when retrying while previous error snackbar is visible',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
        final scanned = <String>[];
        var attempt = 0;

        await tester.pumpWidget(
          _wrapScanner(
            QRScannerWidget(
              onScanned: scanned.add,
              scannerBuilder: (_) => const SizedBox.expand(),
              pickImagePath: () async => '/tmp/attempt_${++attempt}.png',
              analyzeImage: (path) async {
                if (path.endsWith('1.png')) {
                  return const BarcodeCapture(barcodes: []);
                }
                return const BarcodeCapture(
                  barcodes: [Barcode(rawValue: 'lnbc200n1retry')],
                );
              },
            ),
          ),
        );

        // First attempt: no QR found; leave its snackbar visible.
        await tester.tap(find.byIcon(Icons.photo_library_outlined));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.text('No QR code found in the selected image'),
          findsOneWidget,
        );

        // Second attempt while previous snackbar is still on screen.
        await tester.tap(find.byIcon(Icons.photo_library_outlined));
        await tester.pumpAndSettle();

        expect(scanned, ['lnbc200n1retry']);
        expect(find.text('Decoding QR…'), findsNothing);
        expect(
          find.text('No QR code found in the selected image'),
          findsNothing,
        );
      },
    );

    testWidgets(
      'keeps camera overlay controls white over dark scrim in Light theme (#193)',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: lightTheme(),
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: QRScannerWidget(
              onScanned: (_) {},
              scannerBuilder: (_) => const SizedBox.expand(),
            ),
          ),
        );

        final galleryIcon = tester.widget<Icon>(
          find.byIcon(Icons.photo_library_outlined),
        );
        final flashIcon = tester.widget<Icon>(find.byIcon(Icons.flash_on));
        final flipIcon = tester.widget<Icon>(
          find.byIcon(Icons.flip_camera_ios),
        );
        final backIcon = tester.widget<Icon>(find.byIcon(Icons.arrow_back));

        expect(galleryIcon.color, Colors.white);
        expect(flashIcon.color, Colors.white);
        expect(flipIcon.color, Colors.white);
        expect(backIcon.color, Colors.white);
      },
    );
  });
}
