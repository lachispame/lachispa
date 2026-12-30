import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/models/transaction_info.dart';

void main() {
  group('TransactionInfo fiat metadata parsing (#117)', () {
    test('parses fiat from memo fallback for incoming and outgoing payments', () {
      final outgoing = TransactionInfo.fromJson({
        'payment_hash': 'h1',
        'wallet_id': 'w1',
        'amount': -50000000, // -50,000 sats
        'memo': 'Payment to shop@lachispa.me | 25.00 CUP',
        'time': 1700000000,
        'pending': false,
      });

      expect(outgoing.originalFiatCurrency, 'CUP');
      expect(outgoing.originalFiatAmount, 25.0);
      expect(outgoing.originalFiatRate, closeTo(2000.0, 0.01));
      expect(outgoing.displayAmount, contains('-25.00 CUP'));
    });

    test('parses USD from memo fallback without excluding USD', () {
      final tx = TransactionInfo.fromJson({
        'payment_hash': 'h2',
        'wallet_id': 'w1',
        'amount': 10000000, // 10,000 sats
        'memo': '10.50 USD',
        'time': 1700000000.5,
        'pending': false,
      });

      expect(tx.originalFiatCurrency, 'USD');
      expect(tx.originalFiatAmount, 10.5);
    });

    test('does not misclassify SATS or BTC in memo as a fiat currency', () {
      final tx = TransactionInfo.fromJson({
        'payment_hash': 'h3',
        'wallet_id': 'w1',
        'amount': 50000,
        'memo': 'Tip of 50 SATS for coffee',
        'time': '2026-12-01T10:00:00Z',
        'pending': false,
      });

      expect(tx.originalFiatCurrency, isNull);
      expect(tx.originalFiatAmount, isNull);
    });

    test('ignores number + uppercase word in free-text memos', () {
      for (final memo in [
        'Pedido 42 ABC',
        'Top 10 USA',
        'Factura 2026 INV pagada',
        '10.50 USD - Coffee',
      ]) {
        final tx = TransactionInfo.fromJson({
          'payment_hash': 'h4',
          'wallet_id': 'w1',
          'amount': 5000000,
          'memo': memo,
          'time': 1700000000,
          'pending': false,
        });

        expect(tx.originalFiatCurrency, isNull, reason: memo);
        expect(tx.originalFiatAmount, isNull, reason: memo);
      }
    });

    test('prefers extra.fiat_* over the memo', () {
      final tx = TransactionInfo.fromJson({
        'payment_hash': 'h5',
        'wallet_id': 'w1',
        'amount': -50000000,
        'memo': 'Gracias',
        'time': 1700000000,
        'pending': false,
        'extra': {
          'comment': 'Gracias',
          'fiat_currency': 'CUP',
          'fiat_amount': 25.0,
          'fiat_rate': 2000.0,
        },
      });

      expect(tx.originalFiatCurrency, 'CUP');
      expect(tx.originalFiatAmount, 25.0);
      expect(tx.originalFiatRate, 2000.0);
      expect(tx.comment, 'Gracias');
    });
  });
}
