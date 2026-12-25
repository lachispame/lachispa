import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/l10n/generated/app_localizations.dart';
import 'package:lachispa/models/decoded_invoice.dart';
import 'package:lachispa/models/wallet_info.dart';
import 'package:lachispa/providers/auth_provider.dart';
import 'package:lachispa/providers/wallet_provider.dart';
import 'package:lachispa/screens/10send_screen.dart';
import 'package:lachispa/screens/11amount_screen.dart';
import 'package:lachispa/screens/12invoice_confirm_screen.dart';
import 'package:lachispa/services/auth_service.dart';
import 'package:lachispa/services/invoice_service.dart';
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
  final WalletInfo wallet = WalletInfo(
    id: 'wallet-id',
    name: 'Wallet',
    adminKey: 'admin-key',
    inKey: 'invoice-key',
    balanceMsat: 1000000,
  );

  @override
  Future<List<WalletInfo>> getUserWallets({
    required String serverUrl,
    required String authToken,
  }) async {
    return [wallet];
  }
}

class _FakeInvoiceService extends InvoiceService {
  _FakeInvoiceService(this.decoded);

  final DecodedInvoice decoded;

  @override
  Future<DecodedInvoice> decodeBolt11({
    required String serverUrl,
    required String invoiceKey,
    required String bolt11,
  }) async {
    return decoded;
  }
}

DecodedInvoice _invoice({required int amountMsat}) {
  return DecodedInvoice(
    amount: BigInt.from(amountMsat),
    description: 'Test invoice',
    paymentHash: 'abcdef1234567890',
    createdAt: DateTime.now(),
    expiresAt: null,
    destination: '03abcdef1234567890',
    originalInvoice: 'lnbc1test',
  );
}

Future<void> _pumpSendScreen(
  WidgetTester tester, {
  required DecodedInvoice decoded,
}) async {
  SharedPreferences.setMockInitialValues({});

  final authProvider = AuthProvider(_FakeAuthService());
  final loggedIn = await authProvider.login(
    username: 'alice',
    password: 'secret',
    serverUrl: 'https://lnbits.test',
  );
  expect(loggedIn, isTrue);

  final walletProvider = WalletProvider(_FakeWalletService());
  await walletProvider.initializeWallets(
    serverUrl: 'https://lnbits.test',
    authToken: 'jwt-token',
    username: 'alice',
  );
  expect(walletProvider.primaryWallet, isNotNull);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
        ChangeNotifierProvider<WalletProvider>.value(value: walletProvider),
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
        home: SendScreen(
          initialPaymentData: 'lnbc1test',
          invoiceService: _FakeInvoiceService(decoded),
        ),
      ),
    ),
  );

  // The first pump schedules the post-frame decode; the second resolves it.
  await tester.pump();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets(
    'amountless BOLT11 shows the localized error without opening a payment flow',
    (tester) async {
      await _pumpSendScreen(tester, decoded: _invoice(amountMsat: 0));

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.amountless_invoice_error), findsOneWidget);
      expect(find.byType(AmountScreen), findsNothing);
      expect(find.byType(InvoiceConfirmScreen), findsNothing);

      // Let the snackbar's dismiss timer finish before the test ends.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('BOLT11 with an amount still opens the confirmation screen', (
    tester,
  ) async {
    await _pumpSendScreen(tester, decoded: _invoice(amountMsat: 100000));

    expect(find.byType(InvoiceConfirmScreen), findsOneWidget);
    expect(find.byType(AmountScreen), findsNothing);
    expect(
      find.text(
        lookupAppLocalizations(const Locale('en')).amountless_invoice_error,
      ),
      findsNothing,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('positive sub-satoshi BOLT11 is not treated as amountless', (
    tester,
  ) async {
    await _pumpSendScreen(tester, decoded: _invoice(amountMsat: 500));

    expect(find.byType(InvoiceConfirmScreen), findsOneWidget);
    expect(find.byType(AmountScreen), findsNothing);
    expect(
      find.text(
        lookupAppLocalizations(const Locale('en')).amountless_invoice_error,
      ),
      findsNothing,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
