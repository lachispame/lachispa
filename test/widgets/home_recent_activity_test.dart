import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/l10n/generated/app_localizations.dart';
import 'package:lachispa/models/transaction_info.dart';
import 'package:lachispa/models/wallet_info.dart';
import 'package:lachispa/providers/auth_provider.dart';
import 'package:lachispa/providers/currency_settings_provider.dart';
import 'package:lachispa/providers/language_provider.dart';
import 'package:lachispa/providers/server_provider.dart';
import 'package:lachispa/providers/theme_provider.dart';
import 'package:lachispa/providers/wallet_provider.dart';
import 'package:lachispa/screens/6home_screen.dart';
import 'package:lachispa/screens/7history_screen.dart';
import 'package:lachispa/services/auth_service.dart';
import 'package:lachispa/services/cleared_invoice_store.dart';
import 'package:lachispa/services/currency_rates_service.dart';
import 'package:lachispa/services/wallet_service.dart';
import 'package:lachispa/theme/themes.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef _TransactionsHandler = Future<List<TransactionInfo>> Function();

WalletInfo _wallet(String id) {
  return WalletInfo(
    id: id,
    name: 'Wallet $id',
    adminKey: 'admin-$id',
    inKey: 'in-$id',
    balanceMsat: 1000000,
  );
}

TransactionInfo _tx({
  required String id,
  required String memo,
  required int amountMsat,
  String walletId = 'w1',
  DateTime? timestamp,
  TransactionStatus status = TransactionStatus.completed,
  String? paymentHash,
}) {
  return TransactionInfo(
    id: id,
    walletId: walletId,
    amount: amountMsat,
    memo: memo,
    timestamp: timestamp ?? DateTime.now(),
    type: amountMsat > 0 ? TransactionType.incoming : TransactionType.outgoing,
    status: status,
    paymentHash: paymentHash ?? 'hash-$id',
  );
}

class _LoggedInAuthProvider extends AuthProvider {
  _LoggedInAuthProvider() : super(AuthService());

  @override
  bool get isLoggedIn => true;

  @override
  String? get currentServer => 'https://lnbits.test';
}

class _FakeRatesService extends CurrencyRatesService {
  @override
  Future<List<String>> getAvailableCurrencies({required String serverUrl}) async {
    return ['USD', 'CUP'];
  }

  @override
  Future<Map<String, double>> getExchangeRates({
    List<String>? currencies,
    required String serverUrl,
  }) async {
    return {'USD': 100000.0, 'CUP': 40000000.0};
  }
}

class _FakeWalletService extends WalletService {
  _FakeWalletService({required this.wallets});

  final List<WalletInfo> wallets;
  Future<List<WalletInfo>> Function()? walletsHandler;
  final Map<String, _TransactionsHandler> handlers = {};
  final List<int?> requestedLimits = [];
  int balanceMsat = 1000000;
  Future<void> Function()? balanceGate;

  @override
  Future<List<WalletInfo>> getUserWallets({
    required String serverUrl,
    required String authToken,
  }) async {
    final handler = walletsHandler;
    if (handler != null) return handler();
    return wallets;
  }

  @override
  Future<WalletBalance> getWalletBalance({
    required String serverUrl,
    required String walletId,
    required String apiKey,
  }) async {
    final gate = balanceGate;
    if (gate != null) await gate();
    return WalletBalance(
      id: walletId,
      name: 'Wallet $walletId',
      balanceMsat: balanceMsat,
    );
  }

  @override
  Future<List<TransactionInfo>> getWalletTransactions({
    required String serverUrl,
    required String walletId,
    required String apiKey,
    int? limit,
    int? offset,
  }) async {
    requestedLimits.add(limit);
    final handler = handlers[walletId];
    if (handler == null) return const [];
    return handler();
  }
}

Future<WalletProvider> _initializedProvider(_FakeWalletService service) async {
  final provider = WalletProvider(service);
  await provider.initializeWallets(
    serverUrl: 'https://lnbits.test',
    authToken: 'jwt',
    username: 'alice',
  );
  return provider;
}

Widget _buildHomeApp(
  WalletProvider walletProvider, {
  AuthProvider? authProvider,
  CurrencySettingsProvider? currencyProvider,
}) {
  return MultiProvider(
    providers: [
      if (authProvider != null)
        ChangeNotifierProvider<AuthProvider>.value(value: authProvider)
      else
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(AuthService()),
        ),
      ChangeNotifierProvider<WalletProvider>.value(value: walletProvider),
      ChangeNotifierProvider<LanguageProvider>(
        create: (_) => LanguageProvider(),
      ),
      ChangeNotifierProvider<ServerProvider>(
        create: (_) => ServerProvider(),
      ),
      if (currencyProvider != null)
        ChangeNotifierProvider<CurrencySettingsProvider>.value(
          value: currencyProvider,
        )
      else
        ChangeNotifierProvider<CurrencySettingsProvider>(
          create: (_) => CurrencySettingsProvider(),
        ),
      ChangeNotifierProvider<ThemeProvider>(
        create: (_) => ThemeProvider(),
      ),
    ],
    child: MaterialApp(
      theme: chispaTheme(),
      locale: const Locale('en'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: const HomeScreen(),
    ),
  );
}

/// Pumps HomeScreen past the entrance stagger animation (1600 ms) and flushes
/// the recent-activity load.
///
/// The recent activity card only shows the rows that fit above the History
/// button, so the view is [height] logical pixels tall: enough for all three
/// rows unless a test asks for less.
Future<void> _pumpHome(
  WidgetTester tester,
  WalletProvider provider, {
  AuthProvider? authProvider,
  CurrencySettingsProvider? currencyProvider,
  double height = 1000,
}) async {
  tester.view.physicalSize = Size(800, height) * tester.view.devicePixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    _buildHomeApp(
      provider,
      authProvider: authProvider,
      currencyProvider: currencyProvider,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1700));
  await tester.pump();
}

Future<void> _disposeHome(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('shows up to three recent transactions under the title',
      (tester) async {
    final service = _FakeWalletService(wallets: [_wallet('w1')]);
    final transactions = List.generate(
      7,
      (i) => _tx(
        id: 'tx$i',
        memo: 'Payment $i',
        amountMsat: 1000000 + i,
      ),
    );
    service.handlers['w1'] = () async => transactions;
    final provider = await _initializedProvider(service);

    await _pumpHome(tester, provider);

    expect(find.text('Recent Activity'), findsOneWidget);
    // History is reached from the fixed bottom button, not from the card.
    expect(find.text('See all'), findsNothing);
    expect(find.byIcon(Icons.history), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      expect(find.text('Payment $i'), findsOneWidget);
    }
    for (var i = 3; i < 7; i++) {
      expect(find.text('Payment $i'), findsNothing);
    }
    expect(service.requestedLimits, contains(3));

    await _disposeHome(tester);
  });

  testWidgets(
      'skips pending invoices hidden locally and still fills the preview (#107)',
      (tester) async {
    await ClearedInvoiceStore.instance.clear();
    await ClearedInvoiceStore.instance.add('hash-hidden');
    addTearDown(ClearedInvoiceStore.instance.clear);

    final service = _FakeWalletService(wallets: [_wallet('w1')]);
    service.handlers['w1'] = () async => [
          _tx(
            id: 'hidden',
            memo: 'Hidden invoice',
            amountMsat: 5000,
            status: TransactionStatus.pending,
          ),
          for (var i = 0; i < 4; i++)
            _tx(id: 'tx$i', memo: 'Payment $i', amountMsat: 1000000 + i),
        ];
    final provider = await _initializedProvider(service);

    await _pumpHome(tester, provider);

    expect(find.text('Hidden invoice'), findsNothing);
    for (var i = 0; i < 3; i++) {
      expect(find.text('Payment $i'), findsOneWidget);
    }
    expect(find.text('Payment 3'), findsNothing);
    // One extra row is read to make up for the hidden one.
    expect(service.requestedLimits, contains(4));

    await _disposeHome(tester);
  });

  testWidgets('shows empty state while keeping the balance visible',
      (tester) async {
    final service = _FakeWalletService(wallets: [_wallet('w1')]);
    service.handlers['w1'] = () async => const [];
    final provider = await _initializedProvider(service);

    await _pumpHome(tester, provider);

    expect(find.text('No recent transactions yet'), findsOneWidget);
    expect(find.text('1,000 sats'), findsOneWidget);

    await _disposeHome(tester);
  });

  testWidgets(
      'shows the empty state when initial wallet loading finishes with no '
      'wallets', (tester) async {
    final service = _FakeWalletService(wallets: const []);
    final walletsCompleter = Completer<List<WalletInfo>>();
    service.walletsHandler = () => walletsCompleter.future;
    final provider = WalletProvider(service);
    final initFuture = provider.initializeWallets(
      serverUrl: 'https://lnbits.test',
      authToken: 'jwt',
      username: 'alice',
    );

    await _pumpHome(tester, provider);
    expect(find.text('Recent Activity'), findsOneWidget);
    // Balance spinner + recent activity spinner while wallets load.
    expect(find.byType(CircularProgressIndicator), findsNWidgets(2));
    expect(find.text('No recent transactions yet'), findsNothing);

    walletsCompleter.complete(const []);
    await initFuture;
    await tester.pump();
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('No recent transactions yet'), findsOneWidget);

    await _disposeHome(tester);
  });

  testWidgets('shows error state and retries loading recent activity',
      (tester) async {
    final service = _FakeWalletService(wallets: [_wallet('w1')]);
    var calls = 0;
    service.handlers['w1'] = () async {
      calls++;
      if (calls == 1) {
        throw WalletException('Network error');
      }
      return [_tx(id: 'recovered', memo: 'Recovered payment', amountMsat: 2000000)];
    };
    final provider = await _initializedProvider(service);

    await _pumpHome(tester, provider);

    expect(find.text('Could not load recent activity'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.ensureVisible(find.text('Retry'));
    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Could not load recent activity'), findsNothing);
    expect(find.text('Recovered payment'), findsOneWidget);

    await _disposeHome(tester);
  });

  testWidgets('tapping a recent transaction opens the shared detail sheet',
      (tester) async {
    final service = _FakeWalletService(wallets: [_wallet('w1')]);
    service.handlers['w1'] = () async => [
          _tx(
            id: 'coffee',
            memo: 'Coffee',
            amountMsat: 25000,
            paymentHash: 'hash-coffee',
          ),
        ];
    final provider = await _initializedProvider(service);

    await _pumpHome(tester, provider);

    await tester.ensureVisible(find.text('Coffee'));
    await tester.tap(find.text('Coffee'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Description'), findsOneWidget);
    expect(find.text('Payment Hash'), findsOneWidget);
    expect(find.text('Valid'), findsOneWidget);

    await _disposeHome(tester);
  });

  testWidgets(
      'the detail sheet keeps its content clear of the system navigation bar',
      (tester) async {
    // A 48 dp three-button navigation bar drawn over the sheet.
    final navigationBar = FakeViewPadding(
      bottom: 48 * tester.view.devicePixelRatio,
    );
    tester.view.padding = navigationBar;
    tester.view.viewPadding = navigationBar;
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);

    final service = _FakeWalletService(wallets: [_wallet('w1')]);
    service.handlers['w1'] = () async => [
          _tx(id: 'coffee', memo: 'Coffee', amountMsat: 25000),
        ];
    final provider = await _initializedProvider(service);

    await _pumpHome(tester, provider);

    await tester.ensureVisible(find.text('Coffee'));
    await tester.tap(find.text('Coffee'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final scrollView = tester.widget<SingleChildScrollView>(
      find.descendant(
        of: find.byType(DraggableScrollableSheet),
        matching: find.byType(SingleChildScrollView),
      ),
    );
    final contentPadding = scrollView.child! as Padding;

    expect(contentPadding.padding.resolve(TextDirection.ltr).bottom, 24 + 48);

    await _disposeHome(tester);
  });

  testWidgets(
      'row and detail sheet keep the exact time for transactions older than '
      'yesterday', (tester) async {
    final service = _FakeWalletService(wallets: [_wallet('w1')]);
    final now = DateTime.now();
    final threeDaysAgo = DateTime(now.year, now.month, now.day - 3, 12, 34);
    service.handlers['w1'] = () async => [
          _tx(
            id: 'old',
            memo: 'Old payment',
            amountMsat: 25000,
            timestamp: threeDaysAgo,
          ),
        ];
    final provider = await _initializedProvider(service);

    await _pumpHome(tester, provider);
    expect(find.textContaining('12:34'), findsOneWidget);

    await tester.ensureVisible(find.text('Old payment'));
    await tester.tap(find.text('Old payment'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Home row + the Date row of the detail sheet.
    expect(find.textContaining('12:34'), findsNWidgets(2));

    await _disposeHome(tester);
  });

  testWidgets(
      'the detail sheet shows Then and Now in the currency of the payment (#117)',
      (tester) async {
    final service = _FakeWalletService(wallets: [_wallet('w1')]);
    service.handlers['w1'] = () async => [
          TransactionInfo(
            id: 'groceries',
            walletId: 'w1',
            amount: -50000000, // 50,000 sats
            memo: 'Groceries',
            timestamp: DateTime.now(),
            type: TransactionType.outgoing,
            status: TransactionStatus.completed,
            paymentHash: 'hash-groceries',
            originalFiatCurrency: 'CUP',
            originalFiatAmount: 25,
            originalFiatRate: 2000,
          ),
        ];
    final provider = await _initializedProvider(service);
    final currencyProvider =
        CurrencySettingsProvider(ratesService: _FakeRatesService());
    await currencyProvider.updateServerUrl('https://lnbits.test');

    await _pumpHome(tester, provider, currencyProvider: currencyProvider);

    await tester.ensureVisible(find.text('Groceries'));
    await tester.tap(find.text('Groceries'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // 50,000 sats at 40,000,000 CUP/BTC.
    expect(find.text('Then: 25.00 CUP'), findsOneWidget);
    expect(find.text('Now: 20000.00 CUP'), findsOneWidget);
    expect(find.text('Original Amount'), findsNothing);

    await _disposeHome(tester);
  });

  testWidgets('tapping the hash in the detail sheet copies it to the clipboard',
      (tester) async {
    final platformCalls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      platformCalls.add(call);
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    final service = _FakeWalletService(wallets: [_wallet('w1')]);
    service.handlers['w1'] = () async => [
          _tx(
            id: 'coffee',
            memo: 'Coffee',
            amountMsat: 25000,
            paymentHash: 'hash-coffee',
          ),
        ];
    final provider = await _initializedProvider(service);

    await _pumpHome(tester, provider);

    await tester.ensureVisible(find.text('Coffee'));
    await tester.tap(find.text('Coffee'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.ensureVisible(find.text('hash-coffee'));
    await tester.pump();
    await tester.tap(find.text('hash-coffee'));
    await tester.pump();

    final copyCalls = platformCalls
        .where((call) => call.method == 'Clipboard.setData')
        .toList();
    expect(copyCalls, hasLength(1));
    expect((copyCalls.single.arguments as Map)['text'], 'hash-coffee');
    expect(find.text('Address copied to clipboard'), findsOneWidget);

    await _disposeHome(tester);
  });

  testWidgets(
      'the system navigation bar inset is not reserved twice above the History button',
      (tester) async {
    // A 48 dp three-button navigation bar under the app.
    tester.view.padding = FakeViewPadding(
      bottom: 48 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetPadding);

    final service = _FakeWalletService(wallets: [_wallet('w1')]);
    service.handlers['w1'] = () async => [
          _tx(id: 'tx1', memo: 'Payment 1', amountMsat: 1000000),
        ];
    final provider = await _initializedProvider(service);

    await _pumpHome(tester, provider);

    final scrollArea = tester.getRect(find.byType(RefreshIndicator));
    final historyButton = tester.getRect(
      find
          .ancestor(
            of: find.byIcon(Icons.history),
            matching: find.byType(InkWell),
          )
          .first,
    );

    // The tappable area sits inside the button's 1 dp border.
    const margin = 24.0;
    const border = 1.0;
    // Only the button's own margin separates it from the scroll area.
    expect(historyButton.top - scrollArea.bottom, margin + border);
    // The button itself still clears the navigation bar.
    final screenHeight =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(screenHeight - historyButton.bottom, margin + border + 48);

    await _disposeHome(tester);
  });

  group('recent activity fits the space above the History button', () {
    Future<WalletProvider> providerWithThreeRows() async {
      final service = _FakeWalletService(wallets: [_wallet('w1')]);
      service.handlers['w1'] = () async => List.generate(
            3,
            (i) => _tx(id: 'tx$i', memo: 'Payment $i', amountMsat: 1000 + i),
          );
      return _initializedProvider(service);
    }

    int visibleRows() => [0, 1, 2]
        .where((i) => find.text('Payment $i').evaluate().isNotEmpty)
        .length;

    double maxScrollExtent(WidgetTester tester) => tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(RefreshIndicator),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position
        .maxScrollExtent;

    // Heights are for the test font and an 800 px wide view; each sits in the
    // middle of the band that fits that many rows.
    for (final (height, rows) in [(800.0, 3), (720.0, 2), (660.0, 1)]) {
      testWidgets('a $height px tall view shows $rows whole row(s)',
          (tester) async {
        final provider = await providerWithThreeRows();

        await _pumpHome(tester, provider, height: height);

        expect(visibleRows(), rows);
        // The newest rows are the ones kept.
        for (var i = 0; i < rows; i++) {
          expect(find.text('Payment $i'), findsOneWidget);
        }
        // The card is not cut by the History button and Home does not scroll.
        final card = tester.getRect(
          find
              .ancestor(
                of: find.text('Recent Activity'),
                matching: find.byType(Material),
              )
              .first,
        );
        final scrollArea = tester.getRect(find.byType(RefreshIndicator));
        expect(card.bottom, lessThanOrEqualTo(scrollArea.bottom));
        expect(maxScrollExtent(tester), 0);

        await _disposeHome(tester);
      });
    }

    testWidgets('the card is left out when not even one row fits',
        (tester) async {
      final provider = await providerWithThreeRows();

      await _pumpHome(tester, provider, height: 580);

      expect(find.text('Recent Activity'), findsNothing);
      expect(visibleRows(), 0);
      // History is still one tap away.
      expect(find.byIcon(Icons.history), findsOneWidget);
      expect(maxScrollExtent(tester), 0);

      await _disposeHome(tester);
    });

    testWidgets('a view too short for the balance and actions still scrolls',
        (tester) async {
      final provider = await providerWithThreeRows();

      await _pumpHome(tester, provider, height: 420);

      expect(find.text('Recent Activity'), findsNothing);
      expect(maxScrollExtent(tester), greaterThan(0));
      expect(tester.takeException(), isNull);

      await _disposeHome(tester);
    });

    testWidgets('larger system text gives up rows instead of cutting them',
        (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final provider = await providerWithThreeRows();

      await _pumpHome(tester, provider, height: 800);

      expect(visibleRows(), lessThan(3));
      expect(maxScrollExtent(tester), 0);
      expect(tester.takeException(), isNull);

      await _disposeHome(tester);
    });
  });

  testWidgets('the History button opens the full history screen', (tester) async {
    final service = _FakeWalletService(wallets: [_wallet('w1')]);
    service.handlers['w1'] = () async => [
          _tx(id: 'tx1', memo: 'Payment 1', amountMsat: 1000000),
        ];
    final provider = await _initializedProvider(service);

    await _pumpHome(tester, provider);

    await tester.tap(find.byIcon(Icons.history));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(HistoryScreen), findsOneWidget);

    await _disposeHome(tester);
  });

  testWidgets(
      'discards a stale response from a superseded request after switching '
      'wallets and back', (tester) async {
    final service = _FakeWalletService(wallets: [_wallet('w1'), _wallet('w2')]);
    final w1Requests = <Completer<List<TransactionInfo>>>[];
    service.handlers['w1'] = () {
      final completer = Completer<List<TransactionInfo>>();
      w1Requests.add(completer);
      return completer.future;
    };
    service.handlers['w2'] = () async => [
          _tx(
            id: 'b',
            walletId: 'w2',
            memo: 'Wallet B payment',
            amountMsat: 2000000,
          ),
        ];
    final provider = await _initializedProvider(service);

    await _pumpHome(tester, provider);
    expect(w1Requests, hasLength(1));

    final w2 = provider.wallets.firstWhere((w) => w.id == 'w2');
    await provider.setPrimaryWallet(w2);
    await tester.pump();
    await tester.pump();
    expect(find.text('Wallet B payment'), findsOneWidget);

    final w1 = provider.wallets.firstWhere((w) => w.id == 'w1');
    await provider.setPrimaryWallet(w1);
    await tester.pump();
    await tester.pump();
    expect(find.text('Wallet B payment'), findsNothing);
    expect(w1Requests, hasLength(2));

    // First request is now stale (same wallet id, older request sequence).
    w1Requests[0].complete([
      _tx(id: 'old', memo: 'Old A payment', amountMsat: 1000000),
    ]);
    await tester.pump();
    await tester.pump();
    expect(find.text('Old A payment'), findsNothing);

    w1Requests[1].complete([
      _tx(id: 'fresh', memo: 'Fresh A payment', amountMsat: 3000000),
    ]);
    await tester.pump();
    await tester.pump();
    expect(find.text('Fresh A payment'), findsOneWidget);
    expect(find.text('Old A payment'), findsNothing);

    await _disposeHome(tester);
  });

  testWidgets('discards a stale error after the active wallet changes',
      (tester) async {
    final service = _FakeWalletService(wallets: [_wallet('w1'), _wallet('w2')]);
    final w1Request = Completer<List<TransactionInfo>>();
    service.handlers['w1'] = () => w1Request.future;
    service.handlers['w2'] = () async => [
          _tx(
            id: 'b',
            walletId: 'w2',
            memo: 'Wallet B payment',
            amountMsat: 2000000,
          ),
        ];
    final provider = await _initializedProvider(service);

    await _pumpHome(tester, provider);

    final w2 = provider.wallets.firstWhere((w) => w.id == 'w2');
    await provider.setPrimaryWallet(w2);
    await tester.pump();
    await tester.pump();
    expect(find.text('Wallet B payment'), findsOneWidget);

    w1Request.completeError(WalletException('Stale network failure'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Could not load recent activity'), findsNothing);
    expect(find.text('Wallet B payment'), findsOneWidget);

    await _disposeHome(tester);
  });

  testWidgets(
      'pull-to-refresh reloads recent activity once even when a deposit changes '
      'the balance', (tester) async {
    final service = _FakeWalletService(wallets: [_wallet('w1')]);
    final secondRequest = Completer<List<TransactionInfo>>();
    var calls = 0;
    service.handlers['w1'] = () {
      calls++;
      if (calls == 1) {
        return Future.value([
          _tx(id: 'first', memo: 'First payment', amountMsat: 1000000),
        ]);
      }
      if (calls == 2) {
        return secondRequest.future;
      }
      return Future.value([
        _tx(id: 'duplicate', memo: 'Duplicate request', amountMsat: 9000000),
      ]);
    };
    final provider = await _initializedProvider(service);
    final authProvider = _LoggedInAuthProvider();

    await _pumpHome(tester, provider, authProvider: authProvider);
    expect(find.text('First payment'), findsOneWidget);
    expect(find.text('1,000 sats'), findsOneWidget);
    expect(find.byType(RefreshIndicator), findsOneWidget);

    // A new deposit arrives on the server while the user pulls to refresh.
    service.balanceMsat = 3000000;

    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, 300),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // Deposit-triggered reload must not add a second transactions request.
    expect(calls, 2);
    // Last known rows stay visible while the new request is in flight, and
    // the refreshed balance is shown without hiding it.
    expect(find.text('First payment'), findsOneWidget);
    expect(find.text('3,000 sats'), findsOneWidget);
    expect(find.text('Duplicate request'), findsNothing);

    secondRequest.complete([
      _tx(id: 'second', memo: 'Refreshed payment', amountMsat: 4000000),
    ]);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Refreshed payment'), findsOneWidget);
    expect(find.text('First payment'), findsNothing);
    expect(calls, 2);

    await _disposeHome(tester);
  });

  testWidgets(
      'pull-to-refresh reads recent activity after the balance so a deposit '
      'arriving during the gesture is included', (tester) async {
    final service = _FakeWalletService(wallets: [_wallet('w1')]);
    var deposited = false;
    var calls = 0;
    service.handlers['w1'] = () async {
      calls++;
      return [
        if (deposited)
          _tx(id: 'deposit', memo: 'New deposit', amountMsat: 2000000),
        _tx(id: 'first', memo: 'First payment', amountMsat: 1000000),
      ];
    };
    final provider = await _initializedProvider(service);
    final authProvider = _LoggedInAuthProvider();

    await _pumpHome(tester, provider, authProvider: authProvider);
    expect(calls, 1);
    expect(find.text('New deposit'), findsNothing);

    // The balance response is held; the deposit lands while it is in flight.
    final balanceResponse = Completer<void>();
    service.balanceGate = () => balanceResponse.future;

    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, 300),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // No activity request starts before the balance read answers.
    expect(calls, 1);

    deposited = true;
    service.balanceMsat = 3000000;
    service.balanceGate = null;
    balanceResponse.complete();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(calls, 2);
    expect(find.text('3,000 sats'), findsOneWidget);
    expect(find.text('New deposit'), findsOneWidget);

    await _disposeHome(tester);
  });

  testWidgets('failed pull-to-refresh keeps rows and shows an error snackbar',
      (tester) async {
    final service = _FakeWalletService(wallets: [_wallet('w1')]);
    var calls = 0;
    service.handlers['w1'] = () async {
      calls++;
      if (calls == 1) {
        return [_tx(id: 'first', memo: 'First payment', amountMsat: 1000000)];
      }
      throw WalletException('Network error');
    };
    final provider = await _initializedProvider(service);

    await _pumpHome(tester, provider);
    expect(find.text('First payment'), findsOneWidget);

    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, 300),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 500));

    expect(calls, greaterThanOrEqualTo(2));
    expect(find.text('First payment'), findsOneWidget);
    // The error banner (with Retry) stays next to the cached rows, and the
    // SnackBar also informs about the failed manual refresh.
    expect(find.text('Could not load recent activity'), findsNWidgets(2));
    expect(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.text('Could not load recent activity'),
      ),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);

    await _disposeHome(tester);
  });
}
