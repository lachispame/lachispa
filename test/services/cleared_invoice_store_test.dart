import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/services/cleared_invoice_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ClearedInvoiceStore (#107 / #112)', () {
    test('adds, persists and reloads hidden invoice hashes', () async {
      SharedPreferences.setMockInitialValues({});
      final store = ClearedInvoiceStore.forTesting();

      await store.add('hash-1');
      await store.add('hash-2');
      await store.add('   '); // ignored

      expect(store.contains('hash-1'), isTrue);
      expect(store.contains('hash-2'), isTrue);
      expect(store.contains(null), isFalse);
      expect(store.all, hasLength(2));

      final reloaded = ClearedInvoiceStore.forTesting();
      await reloaded.load();
      expect(reloaded.contains('hash-1'), isTrue);
      expect(reloaded.contains('hash-2'), isTrue);
    });

    test('prunePaid removes hashes that became paid and persists', () async {
      SharedPreferences.setMockInitialValues({});
      final store = ClearedInvoiceStore.forTesting();

      await store.add('paid-hash');
      await store.add('still-pending');

      await store.prunePaid(['paid-hash', 'unrelated']);

      expect(store.contains('paid-hash'), isFalse);
      expect(store.contains('still-pending'), isTrue);

      final reloaded = ClearedInvoiceStore.forTesting();
      await reloaded.load();
      expect(reloaded.contains('paid-hash'), isFalse);
      expect(reloaded.contains('still-pending'), isTrue);
    });

    test('enforces FIFO maxEntries cap so storage stays bounded', () async {
      SharedPreferences.setMockInitialValues({});
      final store = ClearedInvoiceStore.forTesting(maxEntries: 3);

      await store.add('h1');
      await store.add('h2');
      await store.add('h3');
      await store.add('h4');

      expect(store.all, ['h2', 'h3', 'h4']);
      expect(store.contains('h1'), isFalse);
    });

    test('recovers cleanly from corrupt stored JSON', () async {
      SharedPreferences.setMockInitialValues({
        ClearedInvoiceStore.storageKey: '{corrupt',
      });
      final store = ClearedInvoiceStore.forTesting();

      await store.load();
      expect(store.all, isEmpty);

      await store.add('fresh');
      expect(store.contains('fresh'), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(jsonDecode(prefs.getString(ClearedInvoiceStore.storageKey)!), [
        'fresh',
      ]);
    });
  });
}
