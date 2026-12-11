import '../core/api/api_error.dart';

/// Lightning Network wallet information
class WalletInfo {
  final String id;
  final String name;
  final String adminKey;
  final String inKey;
  final int balanceMsat;

  WalletInfo({
    required this.id,
    required this.name,
    required this.adminKey,
    required this.inKey,
    required this.balanceMsat,
  });

  int get balanceSats => balanceMsat ~/ 1000;
  String get balanceFormatted => '$balanceSats sats';

  factory WalletInfo.fromJson(Map<String, dynamic> json) {
    return WalletInfo(
      id: json['id'] as String,
      name: json['name'] as String,
      adminKey: json['adminkey'] ?? json['admin_key'] ?? json['adminKey'] ?? '',
      inKey: json['inkey'] ?? json['in_key'] ?? json['inKey'] ?? '',
      balanceMsat: json['balance_msat'] ?? json['balance'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'adminkey': adminKey,
      'inkey': inKey,
      'balance_msat': balanceMsat,
    };
  }

  @override
  String toString() {
    return 'WalletInfo(id: $id, name: $name, balance: $balanceSats sats)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is WalletInfo && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}

/// Detailed wallet balance
class WalletBalance {
  final String id;
  final String name;
  final int balanceMsat;

  WalletBalance({
    required this.id,
    required this.name,
    required this.balanceMsat,
  });

  int get balanceSats => balanceMsat ~/ 1000;
  String get balanceFormatted => '$balanceSats sats';

  factory WalletBalance.fromJson(Map<String, dynamic> json) {
    return WalletBalance(
      // With an invoice key, `GET /api/v1/wallet` omits the wallet id.
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      balanceMsat: json['balance'] as int? ?? 0,
    );
  }

  @override
  String toString() {
    return 'WalletBalance(id: $id, name: $name, balance: $balanceSats sats)';
  }
}

class WalletException implements Exception {
  final String message;

  /// Normalized classification when the failure came from the API layer.
  final ApiError? apiError;

  WalletException(this.message, {this.apiError});

  @override
  String toString() => 'WalletException: $message';
}