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

    test('leaves harmless text untouched', () {
      expect(
        redactText('Invoice created for 1000 sats'),
        'Invoice created for 1000 sats',
      );
    });
  });
}
