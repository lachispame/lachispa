import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/l10n/generated/app_localizations.dart';
import 'package:lachispa/providers/auth_provider.dart';
import 'package:lachispa/screens/19two_factor_settings_screen.dart';
import 'package:lachispa/services/auth_service.dart';
import 'package:lachispa/theme/themes.dart';
import 'package:provider/provider.dart';

class _FakeAuthService extends AuthService {
  _FakeAuthService({
    required this.onGetStatus,
    this.onLogin,
    this.onVerifyTwoFactor,
    this.onBeginSetup,
    this.onConfirm,
    this.onAcknowledge,
    this.onRegenerate,
    this.onDisable,
  });

  final TwoFactorStatusResult Function(String token) onGetStatus;
  final LoginResult Function(String password)? onLogin;
  final LoginResult Function(String challengeToken, String code)?
      onVerifyTwoFactor;
  final TwoFactorSetupResult Function(String token)? onBeginSetup;
  final TwoFactorConfirmResult Function(String token, String code)? onConfirm;
  final RecoveryAckResult Function(String token)? onAcknowledge;
  final TwoFactorRecoveryCodesResult Function(String token)? onRegenerate;
  final TwoFactorDisableResult Function(String token)? onDisable;

  SessionData? savedSession;
  String? lastAckToken;

  @override
  Future<void> saveSession({
    required String token,
    required String userId,
    required String serverUrl,
    required String username,
  }) async {
    savedSession = SessionData(
      token: token,
      userId: userId,
      serverUrl: serverUrl,
      username: username,
      loginTime: DateTime.now(),
    );
  }

  @override
  Future<SessionData?> getSession() async => savedSession;

  @override
  Future<SessionValidation> validateSession(
    String token,
    String serverUrl,
  ) async =>
      const SessionValidation.valid();

  @override
  Future<TwoFactorStatusResult> getTwoFactorStatus(
    String token,
    String serverUrl,
  ) async =>
      onGetStatus(token);

  @override
  Future<LoginResult> login({
    required String serverUrl,
    required String username,
    required String password,
  }) async =>
      onLogin!(password);

  @override
  Future<LoginResult> verifyTwoFactor({
    required String challengeToken,
    required String serverUrl,
    required String username,
    required String code,
    bool enroll = false,
  }) async =>
      onVerifyTwoFactor!(challengeToken, code);

  @override
  Future<TwoFactorSetupResult> beginAuthenticatedTwoFactorSetup(
    String token,
    String serverUrl,
  ) async =>
      onBeginSetup!(token);

  @override
  Future<TwoFactorConfirmResult> confirmAuthenticatedTwoFactor({
    required String token,
    required String serverUrl,
    required String code,
  }) async =>
      onConfirm!(token, code);

  @override
  Future<RecoveryAckResult> acknowledgeRecoveryCodes(
    String token,
    String serverUrl,
  ) async {
    lastAckToken = token;
    return onAcknowledge?.call(token) ?? RecoveryAckResult.ok;
  }

  @override
  Future<TwoFactorRecoveryCodesResult> regenerateTwoFactorRecoveryCodes(
    String token,
    String serverUrl,
  ) async =>
      onRegenerate!(token);

  @override
  Future<TwoFactorDisableResult> disableTwoFactor(
    String token,
    String serverUrl,
  ) async =>
      onDisable!(token);
}

Future<AuthProvider> _signedInProvider(_FakeAuthService service) async {
  await service.saveSession(
    token: 'initial-jwt',
    userId: 'user-1',
    serverUrl: 'https://lnbits.test',
    username: 'alice',
  );
  final provider = AuthProvider(service);
  await provider.initialize();
  return provider;
}

Widget _wrapScreen(AuthProvider provider) {
  return ChangeNotifierProvider<AuthProvider>.value(
    value: provider,
    child: MaterialApp(
      theme: chispaTheme(),
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const TwoFactorSettingsScreen(),
    ),
  );
}

void main() {
  testWidgets('shows unavailable message on LNbits 1.6.x (404)',
      (tester) async {
    final service = _FakeAuthService(
      onGetStatus: (_) => const TwoFactorStatusResult.unsupported(),
    );
    final provider = await _signedInProvider(service);

    await tester.pumpWidget(_wrapScreen(provider));
    await tester.pumpAndSettle();

    expect(find.text('Unavailable on this server'), findsOneWidget);
  });

  testWidgets(
      'enables 2FA with password reauthentication, persists rotated JWT, and acknowledges recovery codes',
      (tester) async {
    bool enrolled = false;
    bool acknowledged = false;

    final service = _FakeAuthService(
      onGetStatus: (_) => TwoFactorStatusResult.loaded(
        TwoFactorStatus(
          available: true,
          mandatory: false,
          enrolled: enrolled,
          challenge: false,
          recoveryRemaining: enrolled ? 10 : 0,
          recoverySaved: acknowledged,
          verificationRequired: !enrolled,
        ),
      ),
      onLogin: (_) => LoginResult.success(
        token: 'fresh-jwt',
        userId: 'user-1',
        serverUrl: 'https://lnbits.test',
        username: 'alice',
      ),
      onBeginSetup: (_) => const TwoFactorSetupResult.success(
        TwoFactorSetup(
          secret: 'JBSWY3DPEHPK3PXP',
          uri: 'otpauth://totp/LNbits:alice?secret=JBSWY3DPEHPK3PXP',
        ),
      ),
      onConfirm: (_, __) {
        enrolled = true;
        return const TwoFactorConfirmResult.success(
          token: 'rotated-mfa-jwt',
          recoveryCodes: ['rec-code-1', 'rec-code-2'],
        );
      },
      onAcknowledge: (_) {
        acknowledged = true;
        return RecoveryAckResult.ok;
      },
    );

    final provider = await _signedInProvider(service);
    await tester.pumpWidget(_wrapScreen(provider));
    await tester.pumpAndSettle();

    expect(find.text('Disabled'), findsOneWidget);

    await tester.tap(find.text('Enable two-factor authentication'));
    await tester.pumpAndSettle();

    expect(find.text('Confirm your identity'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'my-secret-pass');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(provider.sessionData?.token, 'fresh-jwt');
    expect(find.text('JBSWY3DPEHPK3PXP'), findsOneWidget);

    await tester.ensureVisible(find.byType(TextFormField));
    await tester.enterText(find.byType(TextFormField), '123456');
    await tester.ensureVisible(find.text('Verify'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();

    expect(provider.sessionData?.token, 'rotated-mfa-jwt');
    expect(service.savedSession?.token, 'rotated-mfa-jwt');
    expect(find.text('Recovery codes'), findsOneWidget);
    expect(find.text('rec-code-1\nrec-code-2'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(service.lastAckToken, 'rotated-mfa-jwt');
    expect(find.text('Enabled'), findsOneWidget);
    expect(find.text('10 recovery codes left'), findsOneWidget);
  });

  testWidgets('hides disable button when 2FA is mandatory', (tester) async {
    final service = _FakeAuthService(
      onGetStatus: (_) => const TwoFactorStatusResult.loaded(
        TwoFactorStatus(
          available: true,
          mandatory: true,
          enrolled: true,
          challenge: false,
          recoveryRemaining: 10,
          recoverySaved: true,
          verificationRequired: false,
        ),
      ),
    );
    final provider = await _signedInProvider(service);

    await tester.pumpWidget(_wrapScreen(provider));
    await tester.pumpAndSettle();

    expect(find.text('Enabled'), findsOneWidget);
    expect(find.text('Regenerate recovery codes'), findsOneWidget);
    expect(find.text('Disable two-factor authentication'), findsNothing);
    expect(
      find.text(
        'This server requires two-factor authentication and it cannot be disabled.',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
      'disables 2FA with password + TOTP reauthentication and persists rotated JWT',
      (tester) async {
    bool enrolled = true;

    final service = _FakeAuthService(
      onGetStatus: (_) => TwoFactorStatusResult.loaded(
        TwoFactorStatus(
          available: true,
          mandatory: false,
          enrolled: enrolled,
          challenge: false,
          recoveryRemaining: enrolled ? 10 : 0,
          recoverySaved: enrolled,
          verificationRequired: enrolled,
        ),
      ),
      onLogin: (_) => LoginResult.twoFactorRequired(
        challengeToken: 'chal-1',
        enrollmentRequired: false,
        serverUrl: 'https://lnbits.test',
        username: 'alice',
      ),
      onVerifyTwoFactor: (_, __) => LoginResult.success(
        token: 'fresh-mfa-jwt',
        userId: 'user-1',
        serverUrl: 'https://lnbits.test',
        username: 'alice',
      ),
      onDisable: (_) {
        enrolled = false;
        return const TwoFactorDisableResult.success('post-disable-jwt');
      },
    );

    final provider = await _signedInProvider(service);
    await tester.pumpWidget(_wrapScreen(provider));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Disable two-factor authentication'));
    await tester.pumpAndSettle();

    await tester.tap(
      find.widgetWithText(FilledButton, 'Disable two-factor authentication'),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(2));
    await tester.enterText(fields.at(0), 'my-secret-pass');
    await tester.enterText(fields.at(1), '654321');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(provider.sessionData?.token, 'post-disable-jwt');
    expect(service.savedSession?.token, 'post-disable-jwt');
    expect(find.text('Disabled'), findsOneWidget);
  });
}
