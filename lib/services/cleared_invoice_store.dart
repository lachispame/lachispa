import 'dart:collection';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists payment hashes of pending invoices hidden locally from the history
/// view.
///
/// LNbits does not expose a payment `DELETE` or invoice cancellation endpoint,
/// so cleared/expired pending invoices are filtered locally in the app while
/// remaining on the LNbits server until they expire.
class ClearedInvoiceStore {
  static final ClearedInvoiceStore _instance = ClearedInvoiceStore._();
  static ClearedInvoiceStore get instance => _instance;

  ClearedInvoiceStore._() : maxEntries = defaultMaxEntries;

  /// Creates an isolated instance for unit tests.
  ClearedInvoiceStore.forTesting({this.maxEntries = defaultMaxEntries});

  static const String storageKey = 'cleared_invoice_hashes';
  static const int defaultMaxEntries = 500;

  final int maxEntries;
  final LinkedHashSet<String> _hashes = LinkedHashSet<String>();

  Future<void> load() async {
    _hashes.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(storageKey);
      if (stored != null && stored.isNotEmpty) {
        final decoded = jsonDecode(stored);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is String && item.trim().isNotEmpty) {
              _hashes.add(item.trim());
            }
          }
          _enforceCap();
        }
      }
    } catch (_) {
      _hashes.clear();
    }
  }

  /// Adds [hash] synchronously to the in-memory set and persists asynchronously.
  Future<void> add(String hash) async {
    final clean = hash.trim();
    if (clean.isEmpty) return;

    // Refresh insertion order so recently hidden hashes are evicted last.
    _hashes.remove(clean);
    _hashes.add(clean);
    _enforceCap();
    await _persist();
  }

  /// Removes hashes that the server now reports as paid (`!tx.isPending`),
  /// keeping the local store compact.
  Future<void> prunePaid(Iterable<String> paidHashes) async {
    var changed = false;
    for (final hash in paidHashes) {
      if (_hashes.remove(hash)) {
        changed = true;
      }
    }
    if (changed) {
      await _persist();
    }
  }

  Future<void> remove(String hash) async {
    if (_hashes.remove(hash)) {
      await _persist();
    }
  }

  Future<void> clear() async {
    _hashes.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(storageKey);
    } catch (_) {}
  }

  bool contains(String? hash) => hash != null && _hashes.contains(hash);

  Set<String> get all => Set.unmodifiable(_hashes);

  void _enforceCap() {
    while (_hashes.length > maxEntries) {
      _hashes.remove(_hashes.first);
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(storageKey, jsonEncode(_hashes.toList()));
    } catch (_) {}
  }
}
