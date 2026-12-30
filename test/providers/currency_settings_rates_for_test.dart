import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/providers/currency_settings_provider.dart';
import 'package:lachispa/services/currency_rates_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeRatesService extends CurrencyRatesService {
  final List<String> rateRequests = [];

  @override
  Future<List<String>> getAvailableCurrencies({required String serverUrl}) async {
    return ['USD', 'CUP'];
  }

  @override
  Future<Map<String, double>> getExchangeRates({
    List<String>? currencies,
    required String serverUrl,
  }) async {
    final key = (currencies ?? const <String>[]).join(',');
    rateRequests.add(key);
    switch (key) {
      case 'ZAR':
        return {'ZAR': 1800000.0};
      case 'ABC':
        throw Exception('No rates available from current server');
      default:
        return {'USD': 100000.0, 'CUP': 40000000.0};
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CurrencySettingsProvider.ratesFor (#117)', () {
    late _FakeRatesService service;
    late CurrencySettingsProvider provider;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      service = _FakeRatesService();
      provider = CurrencySettingsProvider(ratesService: service);
      await provider.updateServerUrl('https://lnbits.test');
      service.rateRequests.clear();
    });

    test('serves selected currencies from the existing rates cache', () async {
      final rates = await provider.ratesFor({'USD', 'CUP'});

      expect(rates, {'USD': 100000.0, 'CUP': 40000000.0});
      expect(service.rateRequests, isEmpty);
    });

    test('requests another currency from the server once and caches it',
        () async {
      final first = await provider.ratesFor({'USD', 'ZAR'});
      final second = await provider.ratesFor({'USD', 'ZAR'});

      expect(first['ZAR'], 1800000.0);
      expect(second, first);
      expect(service.rateRequests, ['ZAR']);
    });

    test('a currency without a rate is left out and not requested again',
        () async {
      final first = await provider.ratesFor({'ABC', 'ZAR'});
      final second = await provider.ratesFor({'ABC'});

      expect(first, {'ZAR': 1800000.0});
      expect(second, isEmpty);
      expect(service.rateRequests.where((r) => r == 'ABC').length, 1);
    });

    test('changing the server drops the cached rates', () async {
      await provider.ratesFor({'ZAR'});
      await provider.updateServerUrl('https://other.test');
      service.rateRequests.clear();

      await provider.ratesFor({'ZAR'});

      expect(service.rateRequests, ['ZAR']);
    });
  });
}
