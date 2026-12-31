import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/l10n/generated/app_localizations.dart';
import 'package:lachispa/models/lightning_invoice.dart';
import 'package:lachispa/models/ln_address.dart';
import 'package:lachispa/models/wallet_info.dart';
import 'package:lachispa/providers/auth_provider.dart';
import 'package:lachispa/providers/currency_settings_provider.dart';
import 'package:lachispa/providers/ln_address_provider.dart';
import 'package:lachispa/providers/wallet_provider.dart';
import 'package:lachispa/screens/9receive_screen.dart';
import 'package:lachispa/screens/payment_received_screen.dart';
import 'package:lachispa/services/auth_service.dart';
import 'package:lachispa/services/invoice_service.dart';
import 'package:lachispa/services/ln_address_service.dart';
import 'package:lachispa/services/wallet_service.dart';
import 'package:lachispa/theme/themes.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuthService extends AuthService {
  @override
  Future<LoginResult> login({
    required String serverUrl,
    required String username,
    required String password,
  }) async {
    return LoginResult.success(
      token: 'jwt-token',
      userId: 'user-id',
      serverUrl: serverUrl,
      username: username,
    );
  }

  @override
  Future<void> saveSession({
    required String token,
    required String userId,
    required String serverUrl,
    required String username,
  }) async {}
}

class _FakeWalletService extends WalletService {
  @override
  Future<List<WalletInfo>> getUserWallets({
    required String serverUrl,
    required String authToken,
  }) async {
    return [
      WalletInfo(
        id: 'wallet-id',
        name: 'Wallet',
        adminKey: 'admin-key',
        inKey: 'invoice-key',
        balanceMsat: 1000000,
      ),
    ];
  }
}

/// Has a default Lightning Address so the Receive screen shows its main
/// card, and never touches the network.
class _FakeLNAddressProvider extends LNAddressProvider {
  _FakeLNAddressProvider({this.hasAddress = true})
      : super(LNAddressService('https://lnbits.test'));

  final bool hasAddress;

  final LNAddress _address = LNAddress(
    id: 'address-id',
    username: 'maria',
    walletId: 'wallet-id',
    description: '',
    fullAddress: 'maria@lnbits.test',
    isActive: true,
    minAmount: 1,
    maxAmount: 1000000,
    commentChars: 0,
    zapsEnabled: false,
    isDefault: true,
    createdAt: DateTime(2026, 1, 1),
  );

  @override
  bool get isLoading => false;

  @override
  String? get error => null;

  @override
  LNAddress? get defaultAddress => hasAddress ? _address : null;

  @override
  List<LNAddress> get currentWalletAddresses => hasAddress ? [_address] : const [];

  @override
  void setAuthHeaders(String invoiceKey, String adminKey) {}

  @override
  Future<void> setCurrentWallet(String walletId) async {}

  @override
  Future<void> loadAllAddresses() async {}
}

class _FakeCurrencyProvider extends CurrencySettingsProvider {
  @override
  Future<void> updateServerUrl(String? serverUrl) async {}

  @override
  Future<void> loadExchangeRates({bool forceRefresh = false}) async {}
}

class _FakeInvoiceService extends InvoiceService {
  /// Answers of successive status checks; the last one repeats.
  List<FutureOr<bool>> statusAnswers = [true];
  int statusChecks = 0;
  String? createdMemo;
  String? statusKey;
  int _created = 0;

  @override
  Future<LightningInvoice> createInvoice({
    required String serverUrl,
    required String adminKey,
    required int amount,
    String? memo,
    String? comment,
    String? originalFiatCurrency,
    double? originalFiatAmount,
    double? originalFiatRate,
  }) async {
    createdMemo = memo;
    _created++;
    return LightningInvoice(
      paymentHash: 'hash-$_created',
      paymentRequest: 'lnbc1invoice$_created',
      amount: amount * 1000,
      memo: memo ?? '',
      createdAt: DateTime(2026, 12, 21, 10, 30),
      isPaid: false,
    );
  }

  @override
  Future<bool> checkInvoiceStatus({
    required String serverUrl,
    required String adminKey,
    required String paymentHash,
  }) async {
    statusKey = adminKey;
    final index = statusChecks < statusAnswers.length
        ? statusChecks
        : statusAnswers.length - 1;
    statusChecks++;
    return statusAnswers[index];
  }
}

Future<void> _pumpReceive(
  WidgetTester tester,
  _FakeInvoiceService invoiceService, {
  ThemeData? theme,
  bool hasAddress = true,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(420, 1100);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final authProvider = AuthProvider(_FakeAuthService());
  expect(
    await authProvider.login(
      username: 'alice',
      password: 'secret',
      serverUrl: 'https://lnbits.test',
    ),
    isTrue,
  );

  final walletProvider = WalletProvider(_FakeWalletService());
  await walletProvider.initializeWallets(
    serverUrl: 'https://lnbits.test',
    authToken: 'jwt-token',
    username: 'alice',
  );
  expect(walletProvider.primaryWallet, isNotNull);

  final navigatorKey = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
        ChangeNotifierProvider<WalletProvider>.value(value: walletProvider),
        ChangeNotifierProvider<LNAddressProvider>(
          create: (_) => _FakeLNAddressProvider(hasAddress: hasAddress),
        ),
        ChangeNotifierProvider<CurrencySettingsProvider>(
          create: (_) => _FakeCurrencyProvider(),
        ),
      ],
      child: MaterialApp(
        navigatorKey: navigatorKey,
        theme: theme ?? chispaTheme(),
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: Text('home')),
      ),
    ),
  );

  // Receive sits on top of Home, as in the app.
  navigatorKey.currentState!.push(
    MaterialPageRoute<void>(
      builder: (_) => ReceiveScreen(invoiceService: invoiceService),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _generateInvoice(
  WidgetTester tester, {
  required String amount,
  String note = '',
}) async {
  await tester.tap(find.text('Request Amount'));
  await tester.pumpAndSettle();

  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), amount);
  if (note.isNotEmpty) {
    await tester.enterText(fields.at(1), note);
  }
  await tester.tap(find.text('Confirm'));
  // Close the modal and let the "invoice generated" snackbar settle.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

String _receivedAmount(WidgetTester tester) {
  return tester
      .widget<Text>(find.byKey(const ValueKey('payment-received-amount')))
      .textSpan!
      .toPlainText();
}

void main() {
  testWidgets(
      'a paid invoice opens the confirmation with that invoice\'s data and '
      'replaces Receive', (tester) async {
    final invoiceService = _FakeInvoiceService();
    await _pumpReceive(tester, invoiceService);

    await _generateInvoice(tester, amount: '21000', note: 'Coffee and bread');
    expect(invoiceService.createdMemo, 'Coffee and bread');
    expect(find.byType(PaymentReceivedScreen), findsNothing);

    // The status poll runs every 5 seconds.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(invoiceService.statusChecks, 1);
    // The least-privileged key is enough to read an invoice.
    expect(invoiceService.statusKey, 'invoice-key');

    expect(find.byType(PaymentReceivedScreen), findsOneWidget);
    expect(find.text('Payment received!'), findsOneWidget);
    expect(_receivedAmount(tester), '+21,000 sats');
    expect(find.text('Coffee and bread'), findsOneWidget);

    // Receive is gone, not merely covered.
    expect(find.byType(ReceiveScreen, skipOffstage: false), findsNothing);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);

    // No further checks once the invoice is paid.
    await tester.pump(const Duration(seconds: 20));
    expect(invoiceService.statusChecks, 1);
  });

  testWidgets('an unpaid invoice keeps Receive on screen and keeps checking',
      (tester) async {
    final invoiceService = _FakeInvoiceService()..statusAnswers = [false];
    await _pumpReceive(tester, invoiceService);

    await _generateInvoice(tester, amount: '500');
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();

    expect(invoiceService.statusChecks, 2);
    expect(find.byType(PaymentReceivedScreen), findsNothing);
    expect(find.byType(ReceiveScreen), findsOneWidget);
  });

  testWidgets(
      'a late answer for a cleared invoice is ignored, and the next invoice '
      'is confirmed with its own data', (tester) async {
    final lateAnswer = Completer<bool>();
    final invoiceService = _FakeInvoiceService()
      ..statusAnswers = [lateAnswer.future, true];
    await _pumpReceive(tester, invoiceService);

    // Invoice A: its status request is still in flight when it is cleared.
    await _generateInvoice(tester, amount: '1000', note: 'First');
    await tester.pump(const Duration(seconds: 5));
    expect(invoiceService.statusChecks, 1);

    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Invoice B replaces it.
    await _generateInvoice(tester, amount: '2000', note: 'Second');

    // A's request now reports "paid": it must not open a confirmation.
    lateAnswer.complete(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(PaymentReceivedScreen), findsNothing);

    // B's own poll confirms B, with B's amount and note.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(find.byType(PaymentReceivedScreen), findsOneWidget);
    expect(_receivedAmount(tester), '+2,000 sats');
    expect(find.text('Second'), findsOneWidget);
    expect(find.text('First'), findsNothing);
  });

  for (final entry in {
    'Light': (lightTheme(), lightTokens),
    'Pizza Day': (pizzaDayTheme(), pizzaDayTokens),
  }.entries) {
    testWidgets(
      'no-address receive buttons use readable foreground tokens in ${entry.key} theme (#193)',
      (tester) async {
        final (theme, tokens) = entry.value;
        await _pumpReceive(
          tester,
          _FakeInvoiceService(),
          theme: theme,
          hasAddress: false,
        );

        // Outlined "Lightning Address" button must use textPrimary, not
        // accentForeground (which blends into light/cream surfaces).
        final outlinedButton = tester.widget<OutlinedButton>(
          find.byType(OutlinedButton),
        );
        final resolvedOutlinedFg =
            outlinedButton.style?.foregroundColor?.resolve(<WidgetState>{});
        expect(resolvedOutlinedFg, equals(tokens.textPrimary));

        // Primary "Request amount" button on accentSolid must use
        // accentForeground, not dark textPrimary.
        final requestLabel = tester.widget<Text>(
          find.descendant(
            of: find.byType(ElevatedButton),
            matching: find.byType(Text),
          ),
        );
        expect(requestLabel.style?.color, equals(tokens.accentForeground));
      },
    );
  }
}
