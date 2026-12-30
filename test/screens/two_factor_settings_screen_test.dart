import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/l10n/generated/app_localizations.dart';
import 'package:lachispa/providers/auth_provider.dart';
import 'package:lachispa/screens/19two_factor_settings_screen.dart';
import 'package:lachispa/services/auth_service.dart';
import 'package:lachispa/theme/themes.dart';
import 'package:lachispa/widgets/app_buttons.dart';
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
  bool failNextSaveSession = false;
  Future<LoginResult> Function(String password)? onLoginAsync;

  @override
  Future<void> saveSession({
    required String token,
    required String userId,
    required String serverUrl,
    required String username,
  }) async {
    if (failNextSaveSession) {
      failNextSaveSession = false;
      throw StateError('secure storage write failed');
    }
    savedSession = SessionData(
      token: token,
      userId: userId,
      serverUrl: serverUrl,
      username: username,
      loginTime: DateTime.now(),
    );
  }

  @override
  Future<void> logout() async {
    savedSession = null;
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
      onLoginAsync != null ? await onLoginAsync!(password) : onLogin!(password);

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

Widget _wrapScreen(
  AuthProvider provider, {
  Locale locale = const Locale('en'),
}) {
  return ChangeNotifierProvider<AuthProvider>.value(
    value: provider,
    child: MaterialApp(
      theme: chispaTheme(),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const TwoFactorSettingsScreen(),
    ),
  );
}

void main() {
  group('confirmation dialog buttons', () {
    Future<void> openDisableDialog(
      WidgetTester tester, {
      required double width,
    }) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.reset);
      final service = _FakeAuthService(
        onGetStatus: (_) => const TwoFactorStatusResult.loaded(
          TwoFactorStatus(
            available: true,
            mandatory: false,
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
      await tester.tap(find.byIcon(Icons.remove_moderator_outlined));
      await tester.pumpAndSettle();
    }

    Rect cancelRect(WidgetTester tester) => tester
        .getRect(find.widgetWithText(AppSecondaryButton, 'Cancel'));
    Rect disableRect(WidgetTester tester) => tester
        .getRect(find.widgetWithText(AppPrimaryButton, 'Disable'));

    testWidgets('share one row at equal width when the labels fit',
        (tester) async {
      await openDisableDialog(tester, width: 640);

      final cancel = cancelRect(tester);
      final disable = disableRect(tester);
      expect(cancel.top, disable.top);
      expect(cancel.width, moreOrLessEquals(disable.width, epsilon: 0.5));
      expect(cancel.right, lessThan(disable.left));
    });

    testWidgets('stack at full width, primary on top, when a label is too wide',
        (tester) async {
      // The test font renders every glyph 16 px wide, so these labels
      // overflow half of a phone-sized dialog.
      await openDisableDialog(tester, width: 392);

      final cancel = cancelRect(tester);
      final disable = disableRect(tester);
      expect(disable.bottom, lessThanOrEqualTo(cancel.top));
      expect(cancel.width, moreOrLessEquals(disable.width, epsilon: 0.5));
      expect(cancel.left, moreOrLessEquals(disable.left, epsilon: 0.5));
    });
  });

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
      onBeginSetup: (token) {
        expect(token, 'fresh-jwt');
        return const TwoFactorSetupResult.success(
          TwoFactorSetup(
            secret: 'JBSWY3DPEHPK3PXP',
            uri: 'otpauth://totp/LNbits:alice?secret=JBSWY3DPEHPK3PXP',
          ),
        );
      },
      onConfirm: (token, __) {
        expect(token, 'fresh-jwt');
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

    await tester.tap(find.text('Enable two-step verification'));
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

    // Must explicitly confirm saved codes before acknowledging.
    await tester.tap(find.text('I have saved these codes in a safe place'));
    await tester.pumpAndSettle();
    await tester.tap(find.text("I've saved them"));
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
    expect(find.text('Disable two-step verification'), findsNothing);
    expect(
      find.text(
        'This server requires two-step verification and it cannot be disabled.',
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
      onDisable: (token) {
        expect(token, 'fresh-mfa-jwt');
        enrolled = false;
        return const TwoFactorDisableResult.success('post-disable-jwt');
      },
    );

    final provider = await _signedInProvider(service);
    await tester.pumpWidget(_wrapScreen(provider));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Disable two-step verification'));
    await tester.pumpAndSettle();

    await tester.tap(
      find.widgetWithText(AppPrimaryButton, 'Disable'),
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

  testWidgets(
      'reauthenticates and retries recovery acknowledgement once on authRejected',
      (tester) async {
    bool enrolled = false;
    int ackAttempts = 0;

    final service = _FakeAuthService(
      onGetStatus: (_) => TwoFactorStatusResult.loaded(
        TwoFactorStatus(
          available: true,
          mandatory: false,
          enrolled: enrolled,
          challenge: false,
          recoveryRemaining: enrolled ? 10 : 0,
          recoverySaved: ackAttempts >= 2,
          verificationRequired: false,
        ),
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
      onLogin: (_) => LoginResult.twoFactorRequired(
        challengeToken: 'chal-ack',
        enrollmentRequired: false,
        serverUrl: 'https://lnbits.test',
        username: 'alice',
      ),
      onVerifyTwoFactor: (_, __) => LoginResult.success(
        token: 'reauthed-ack-jwt',
        userId: 'user-1',
        serverUrl: 'https://lnbits.test',
        username: 'alice',
      ),
      onAcknowledge: (token) {
        ackAttempts++;
        if (ackAttempts == 1) {
          expect(token, 'rotated-mfa-jwt');
          return RecoveryAckResult.authRejected;
        }
        expect(token, 'reauthed-ack-jwt');
        return RecoveryAckResult.ok;
      },
    );

    final provider = await _signedInProvider(service);
    await tester.pumpWidget(_wrapScreen(provider));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Enable two-step verification'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byType(TextFormField));
    await tester.enterText(find.byType(TextFormField), '123456');
    await tester.ensureVisible(find.text('Verify'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();

    expect(find.text('rec-code-1\nrec-code-2'), findsOneWidget);

    await tester.tap(find.text('I have saved these codes in a safe place'));
    await tester.pumpAndSettle();

    // First confirm hits authRejected -> opens password + TOTP reauth dialog.
    await tester.tap(find.text("I've saved them"));
    await tester.pumpAndSettle();

    expect(find.text('Confirm your identity'), findsOneWidget);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'my-secret-pass');
    await tester.enterText(fields.at(1), '654321');
    await tester.tap(find.text('Continue').last);
    await tester.pumpAndSettle();

    expect(ackAttempts, 2);
    expect(service.lastAckToken, 'reauthed-ack-jwt');
    expect(find.text('Enabled'), findsOneWidget);
  });

  testWidgets('offers reauthentication when status check returns authRejected',
      (tester) async {
    bool reauthed = false;
    final service = _FakeAuthService(
      onGetStatus: (token) {
        if (!reauthed) {
          return const TwoFactorStatusResult.authRejected(null);
        }
        expect(token, 'reauthed-status-jwt');
        return const TwoFactorStatusResult.loaded(
          TwoFactorStatus(
            available: true,
            mandatory: false,
            enrolled: false,
            challenge: false,
            recoveryRemaining: 0,
            recoverySaved: false,
            verificationRequired: false,
          ),
        );
      },
      onLogin: (_) {
        reauthed = true;
        return LoginResult.success(
          token: 'reauthed-status-jwt',
          userId: 'user-1',
          serverUrl: 'https://lnbits.test',
          username: 'alice',
        );
      },
    );

    final provider = await _signedInProvider(service);
    await tester.pumpWidget(_wrapScreen(provider));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Confirm your identity to see your two-step verification status.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('complete this change'), findsNothing);
    expect(find.text('Confirm identity'), findsOneWidget);
    await tester.tap(find.text('Confirm identity'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), 'my-secret-pass');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Disabled'), findsOneWidget);
  });

  testWidgets(
      'shows Save session banner and retries persistence when storage write fails',
      (tester) async {
    final service = _FakeAuthService(
      onGetStatus: (_) => const TwoFactorStatusResult.loaded(
        TwoFactorStatus(
          available: true,
          mandatory: false,
          enrolled: false,
          challenge: false,
          recoveryRemaining: 0,
          recoverySaved: false,
          verificationRequired: false,
        ),
      ),
      onConfirm: (_, __) => const TwoFactorConfirmResult.success(
        token: 'rotated-mfa-jwt',
        recoveryCodes: [],
      ),
    );

    final provider = await _signedInProvider(service);
    service.failNextSaveSession = true;
    await provider.confirmAuthenticatedTwoFactor('123456');

    await tester.pumpWidget(_wrapScreen(provider));
    await tester.pumpAndSettle();

    expect(find.text('Save session'), findsOneWidget);
    await tester.tap(find.text('Save session'));
    await tester.pumpAndSettle();

    expect(provider.hasUnpersistedSessionToken, isFalse);
    expect(find.text('Save session'), findsNothing);
    expect(service.savedSession?.token, 'rotated-mfa-jwt');
  });

  test(
      'AuthProvider discards delayed reauthentication after switching accounts',
      () async {
    final completer = Completer<LoginResult>();
    final service = _FakeAuthService(
      onGetStatus: (_) => const TwoFactorStatusResult.unsupported(),
      onLogin: (_) => LoginResult.success(
        token: 'bob-jwt',
        userId: 'user-2',
        serverUrl: 'https://lnbits.test',
        username: 'bob',
      ),
    );
    service.onLoginAsync = (password) {
      if (password == 'alice-pass') return completer.future;
      return Future.value(
        LoginResult.success(
          token: 'bob-jwt',
          userId: 'user-2',
          serverUrl: 'https://lnbits.test',
          username: 'bob',
        ),
      );
    };

    final provider = await _signedInProvider(service);
    final pendingReauth = provider.reauthenticateForSecurity(
      password: 'alice-pass',
    );

    // User logs out of Alice and logs in as Bob before Alice's response arrives.
    await provider.logout();
    final bobLoggedIn = await provider.login(
      username: 'bob',
      password: 'bob-pass',
      serverUrl: 'https://lnbits.test',
    );
    expect(bobLoggedIn, isTrue);

    completer.complete(
      LoginResult.success(
        token: 'alice-fresh-jwt',
        userId: 'user-1',
        serverUrl: 'https://lnbits.test',
        username: 'alice',
      ),
    );
    final reauthResult = await pendingReauth;

    expect(reauthResult.outcome, ReauthOutcome.failed);
    expect(provider.sessionData?.username, 'bob');
    expect(provider.sessionData?.token, 'bob-jwt');
    expect(service.savedSession?.username, 'bob');
    expect(service.savedSession?.token, 'bob-jwt');
  });

  test(
      'AuthProvider retains rotated token and recovery codes when storage write fails',
      () async {
    final service = _FakeAuthService(
      onGetStatus: (_) => const TwoFactorStatusResult.unsupported(),
      onConfirm: (_, __) => const TwoFactorConfirmResult.success(
        token: 'rotated-mfa-jwt',
        recoveryCodes: ['code-a', 'code-b'],
      ),
    );

    final provider = await _signedInProvider(service);
    service.failNextSaveSession = true;

    final result = await provider.confirmAuthenticatedTwoFactor('123456');

    expect(result.outcome, TwoFactorConfirmOutcome.success);
    expect(result.recoveryCodes, ['code-a', 'code-b']);
    expect(provider.sessionData?.token, 'rotated-mfa-jwt');
    expect(provider.hasUnpersistedSessionToken, isTrue);

    final retried = await provider.retryPersistSession();
    expect(retried, isTrue);
    expect(provider.hasUnpersistedSessionToken, isFalse);
    expect(service.savedSession?.token, 'rotated-mfa-jwt');
  });
}
