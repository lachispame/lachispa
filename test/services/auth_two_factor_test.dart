import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/services/auth_service.dart';

void main() {
  group('extractTwoFactorChallengeToken', () {
    test('returns null without headers', () {
      expect(extractTwoFactorChallengeToken(null), isNull);
      expect(extractTwoFactorChallengeToken([]), isNull);
    });

    test('reads the challenge cookie value', () {
      final token = extractTwoFactorChallengeToken([
        'two_factor_challenge=abc.def.ghi; HttpOnly; Path=/; SameSite=lax',
      ]);
      expect(token, 'abc.def.ghi');
    });

    test('ignores unrelated cookies and finds the challenge', () {
      final token = extractTwoFactorChallengeToken([
        'cookie_access_token=other; Path=/',
        'two_factor_challenge=challenge-value; Max-Age=300',
      ]);
      expect(token, 'challenge-value');
    });

    test('handles folded cookie headers', () {
      final token = extractTwoFactorChallengeToken([
        'foo=bar; Path=/, two_factor_challenge=folded; Max-Age=300',
      ]);
      expect(token, 'folded');
    });
  });
}
