import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/l10n/generated/app_localizations.dart';
import 'package:lachispa/models/wallet_info.dart';
import 'package:lachispa/providers/wallet_provider.dart';
import 'package:lachispa/screens/19invoice_key_screen.dart';
import 'package:lachispa/services/wallet_service.dart';
import 'package:lachispa/theme/themes.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

class _StubWalletProvider extends WalletProvider {
  _StubWalletProvider(this._wallet) : super(WalletService());

  final WalletInfo? _wallet;

  @override
  WalletInfo? get primaryWallet => _wallet;
}

Widget _buildTestApp(WalletInfo? wallet) {
  return ChangeNotifierProvider<WalletProvider>.value(
    value: _StubWalletProvider(wallet),
    child: MaterialApp(
      theme: ThemeData.dark().copyWith(extensions: const [chispaTokens]),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: const InvoiceKeyScreen(),
    ),
  );
}

void main() {
  testWidgets('displays masked inKey by default and reveals it on toggle', (tester) async {
    final wallet = WalletInfo(
      id: 'w1',
      name: 'Main',
      adminKey: 'ADMIN_SECRET_NEVER_SHOWN',
      inKey: 'inv_1234567890abcdef',
      balanceMsat: 0,
    );

    await tester.pumpWidget(_buildTestApp(wallet));
    await tester.pumpAndSettle();

    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('inv_••••••••••••cdef'), findsOneWidget);
    expect(find.text('inv_1234567890abcdef'), findsNothing);
    expect(find.textContaining('ADMIN_SECRET'), findsNothing);

    await tester.tap(find.byIcon(Icons.visibility));
    await tester.pumpAndSettle();

    expect(find.text('inv_1234567890abcdef'), findsOneWidget);
  });

  testWidgets('shows unavailable state when wallet or inKey is missing', (tester) async {
    await tester.pumpWidget(_buildTestApp(null));
    await tester.pumpAndSettle();

    expect(find.byType(QrImageView), findsNothing);
    expect(find.text('No wallet found'), findsOneWidget);
  });
}
