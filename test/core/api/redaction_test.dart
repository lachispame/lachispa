import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/core/api/redaction.dart';

void main() {
  group('redactForLog', () {
    test('redacts credential headers and keeps safe ones', () {
      final headers = <String, dynamic>{
        'X-Api-Key': 'abc123',
        'Authorization': 'Bearer eyJhbGciOiJIUzI1NiJ9.payload.sig',
        'Cookie': 'cookie_access_token=secret',
        'Content-Type': 'application/json',
      };

      final redacted = redactForLog(headers) as Map<String, dynamic>;

      expect(redacted['X-Api-Key'], redactedPlaceholder);
      expect(redacted['Authorization'], redactedPlaceholder);
      expect(redacted['Cookie'], redactedPlaceholder);
      expect(redacted['Content-Type'], 'application/json');
    });

    test('redacts credential fields in request and response bodies', () {
      final body = <String, dynamic>{
        'username': 'alice',
        'password': 'correct horse battery staple',
        'access_token': 'real-token',
        'two_factor_challenge': 'challenge-token',
        'two_factor_required': true,
      };

      final redacted = redactForLog(body) as Map<String, dynamic>;

      expect(redacted['username'], 'alice');
      expect(redacted['password'], redactedPlaceholder);
      expect(redacted['access_token'], redactedPlaceholder);
      expect(redacted['two_factor_challenge'], redactedPlaceholder);
      expect(redacted['two_factor_required'], true);
    });

    test('redacts usr as a credential key but keeps username', () {
      final redacted =
          redactForLog({'usr': 'secret-id', 'username': 'alice'})
              as Map<String, dynamic>;

      expect(redacted['usr'], redactedPlaceholder);
      expect(redacted['username'], 'alice');
    });

    test('redacts bolt11 invoices in payment payloads', () {
      final redacted = redactForLog({
        'out': true,
        'bolt11': 'lnbc1invoice',
        'amount': 1000,
      }) as Map<String, dynamic>;

      expect(redacted['out'], true);
      expect(redacted['amount'], 1000);
      expect(redacted['bolt11'], redactedPlaceholder);
    });

    test('walks nested maps and lists', () {
      final value = <String, dynamic>{
        'wallets': [
          {'id': 'wallet-1', 'admin_key': 'admin-secret', 'name': 'Wallet'},
        ],
      };

      final redacted = redactForLog(value) as Map<String, dynamic>;
      final wallet =
          (redacted['wallets'] as List).first as Map<String, dynamic>;

      expect(wallet['id'], 'wallet-1');
      expect(wallet['name'], 'Wallet');
      expect(wallet['admin_key'], redactedPlaceholder);
    });
  });

  group('redactText', () {
    test('scrubs bearer tokens', () {
      expect(
        redactText('Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.abc.def'),
        contains(redactedPlaceholder),
      );
      expect(
        redactText('Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.abc.def'),
        isNot(contains('eyJhbGciOiJIUzI1NiJ9')),
      );
    });

    test('scrubs api keys, cookies and password fields', () {
      final line =
          'X-Api-Key: 1234567890abcdef cookie_access_token=abc '
          '"password": "hunter2"';
      final redacted = redactText(line);

      expect(redacted, isNot(contains('1234567890abcdef')));
      expect(redacted, isNot(contains('abc')));
      expect(redacted, isNot(contains('hunter2')));
    });

    test('redacts the complete Authorization value including the scheme', () {
      final redacted = redactText('Authorization: Basic dXNlcjpwYXNz');

      expect(redacted, isNot(contains('Basic')));
      expect(redacted, isNot(contains('dXNlcjpwYXNz')));
    });

    test('redacts every cookie pair, not only the first', () {
      final redacted = redactText('Cookie: sid=abc; session=def');

      expect(redacted, isNot(contains('sid=abc')));
      expect(redacted, isNot(contains('session=def')));
    });

    test('redacts quoted authorization fields in JSON', () {
      final redacted = redactText(
        '{"Authorization":"Basic dXNlcjpwYXNz","user":"alice"}',
      );

      expect(redacted, isNot(contains('dXNlcjpwYXNz')));
      expect(redacted, contains('alice'));
    });

    test('redacts escaped quotes inside a quoted credential value', () {
      final redacted = redactText(
        '{"password":"pa\\"ss","user":"alice"}',
      );

      expect(redacted, isNot(contains('pa\\"ss')));
      expect(redacted, contains('alice'));
    });

    test('redacts unquoted colon assignments and Dart map text', () {
      final redacted = redactText(
        '{password: hunter2, adminkey: secret123, username: alice}',
      );

      expect(redacted, isNot(contains('hunter2')));
      expect(redacted, isNot(contains('secret123')));
      expect(redacted, contains('alice'));
    });

    test('redacts a bare unquoted assignment', () {
      expect(redactText('password: hunter2'), isNot(contains('hunter2')));
    });

    test('redacts payment preimages', () {
      final redacted = redactText('preimage: 0123456789abcdef');

      expect(redacted, isNot(contains('0123456789abcdef')));
    });

    test('redacts a complete query password and keeps the next parameter', () {
      final redacted = redactText(
        'https://example.invalid/?password=first,second&mode=test',
      );

      expect(redacted, isNot(contains('first')));
      expect(redacted, isNot(contains('second')));
      expect(redacted, contains('mode=test'));
    });

    test('keeps JSON quotes around a quoted credential value', () {
      final redacted = redactText('{"password": "hunter2", "user": "alice"}');

      expect(redacted, isNot(contains('hunter2')));
      expect(redacted, contains('"password": "<redacted>"'));
      expect(redacted, contains('alice'));
    });

    test('redacts usr as a query credential and keeps safe parameters', () {
      final redacted = redactText(
        'https://example.invalid/?password=abc&usr=def&mode=test',
      );

      expect(redacted, isNot(contains('abc')));
      expect(redacted, isNot(contains('def')));
      expect(redacted, contains('mode=test'));
    });

    test('leaves harmless text untouched', () {
      expect(
        redactText('Invoice created for 1000 sats'),
        'Invoice created for 1000 sats',
      );
    });

    test('redacts otpauth provisioning URIs and recovery_codes', () {
      final redactedUri = redactText(
        'uri=otpauth://totp/LNbits:alice?secret=JBSWY3DPEHPK3PXP&issuer=LNbits',
      );
      expect(redactedUri, isNot(contains('JBSWY3DPEHPK3PXP')));
      expect(redactedUri, contains(redactedPlaceholder));

      final redactedMap = redactForLog({
        'recovery_codes': ['code-1', 'code-2'],
        'enrolled': true,
      }) as Map<String, dynamic>;
      expect(redactedMap['recovery_codes'], redactedPlaceholder);
      expect(redactedMap['enrolled'], true);

      final redactedDartText = redactText(
        '{recovery_codes: [code-1, code-2], enrolled: true}',
      );
      expect(redactedDartText, isNot(contains('code-1')));
      expect(redactedDartText, isNot(contains('code-2')));
      expect(redactedDartText, contains('enrolled: true'));

      final redactedJsonText = redactText(
        '{"recovery_codes": ["code-1", "code-2"], "enrolled": true}',
      );
      expect(redactedJsonText, isNot(contains('code-1')));
      expect(redactedJsonText, isNot(contains('code-2')));
      expect(redactedJsonText, contains('"enrolled": true'));
    });
  });
}
