import 'package:flutter/material.dart';
import '../core/utils/sats_formatter.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'dart:async';
import 'dart:math' as math;
import '../providers/auth_provider.dart';
import '../providers/wallet_provider.dart';
import '../models/transaction_info.dart';
import '../l10n/generated/app_localizations.dart';
import '../theme/app_tokens.dart';
import '../services/yadio_service.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> with TickerProviderStateMixin {
  late AnimationController _glowController;
  late AnimationController _staggerController;
  late Animation<double> _glowAnimation;
  late Animation<double> _headerAnimation;
  late Animation<double> _listAnimation;
  
  final YadioService _yadioService = YadioService();
  List<TransactionInfo> _transactions = [];
  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';
  Map<String, double> _currentRates = {};
  
  TransactionFilter _currentFilter = TransactionFilter.all;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _startAnimations();
    
    // Load transactions after first frame to avoid blocking UI
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadTransactions();
    });
  }

  void _setupAnimations() {
    // Glow animation for title effect
    _glowController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    )..repeat(reverse: true);

    // Staggered animation controller for entrance effects
    _staggerController = AnimationController(
      duration: const Duration(milliseconds: 1400),
      vsync: this,
    );

    _glowAnimation = Tween<double>(
      begin: 0.3,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _glowController,
      curve: Curves.easeInOut,
    ));

    // Header animation timing
    _headerAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _staggerController,
      curve: const Interval(0.0, 0.3, curve: Curves.easeOutCubic),
    ));

    // List animation timing
    _listAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _staggerController,
      curve: const Interval(0.2, 0.8, curve: Curves.easeOutCubic),
    ));
  }

  void _startAnimations() {
    _staggerController.forward();
  }

  @override
  void dispose() {
    _glowController.dispose();
    _staggerController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadTransactions() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _hasError = false;
      _errorMessage = '';
    });

    try {
      final authProvider = context.read<AuthProvider>();
      final walletProvider = context.read<WalletProvider>();

      if (!authProvider.isLoggedIn || walletProvider.primaryWallet == null) {
        throw Exception('No active session or primary wallet');
      }

      print('=== DEBUG TRANSACTION RESPONSE ===');
      print('Server URL: ${authProvider.currentServer}');
      print('Wallet ID: ${walletProvider.primaryWallet!.id}');
      
      final transactions = await walletProvider.getWalletTransactions(
        limit: 50,
      );

      print('=== PARSED TRANSACTIONS DEBUG ===');
      print('Total transactions: ${transactions.length}');
      
      for (int i = 0; i < transactions.length && i < 3; i++) {
        final tx = transactions[i];
        print('--- Transaction $i ---');
        print('Amount: ${tx.amount} msat (${tx.amountSats} sats)');
        print('Memo: ${tx.memo}');
        print('Type: ${tx.type}');
        print('Status: ${tx.status}');
        print('Wallet Fiat: ${tx.fiatAmount} ${tx.fiatCurrency} (rate: ${tx.fiatRate})');
        print('Original Fiat: ${tx.originalFiatAmount} ${tx.originalFiatCurrency} (rate: ${tx.originalFiatRate})');
        print('Display: ${tx.displayAmount}');
        print('JSON toString: ${tx.toString()}');
      }
      print('=== END DEBUG ===');

      if (mounted) {
        setState(() {
          _transactions = transactions;
          _isLoading = false;
        });
        _fetchCurrentRates();
      }
    } catch (e) {
      print('=== ERROR LOADING TRANSACTIONS ===');
      print('Error: $e');
      print('=== END ERROR ===');
      
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  List<TransactionInfo> get _filteredTransactions {
    switch (_currentFilter) {
      case TransactionFilter.incoming:
        return _transactions.where((tx) => tx.isIncoming).toList();
      case TransactionFilter.outgoing:
        return _transactions.where((tx) => tx.isOutgoing).toList();
      case TransactionFilter.all:
      default:
        return _transactions;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: t.backgroundGradient),
        child: SafeArea(
          child: Column(
            children: [
              AnimatedBuilder(
                animation: _headerAnimation,
                builder: (context, child) {
                  return SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, -0.3),
                      end: Offset.zero,
                    ).animate(_headerAnimation),
                    child: FadeTransition(
                      opacity: _headerAnimation,
                      child: _buildHeader(t),
                    ),
                  );
                },
              ),

              AnimatedBuilder(
                animation: _headerAnimation,
                builder: (context, child) {
                  return SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, -0.2),
                      end: Offset.zero,
                    ).animate(_headerAnimation),
                    child: FadeTransition(
                      opacity: _headerAnimation,
                      child: _buildFilters(t),
                    ),
                  );
                },
              ),

              Expanded(
                child: AnimatedBuilder(
                  animation: _listAnimation,
                  builder: (context, child) {
                    return SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.3),
                        end: Offset.zero,
                      ).animate(_listAnimation),
                      child: FadeTransition(
                        opacity: _listAnimation,
                        child: _buildTransactionsList(t),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(AppTokens t) {
    return Container(
      padding: const EdgeInsets.all(24),
      child: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: t.outline,
              ),
            ),
            child: IconButton(
              onPressed: () => Navigator.pop(context),
              icon: Icon(
                Icons.arrow_back_ios,
                color: t.textPrimary,
                size: 20,
              ),
              padding: const EdgeInsets.all(12),
              constraints: const BoxConstraints(
                minWidth: 48,
                minHeight: 48,
              ),
            ),
          ),

          const SizedBox(width: 16),

          Expanded(
            child: AnimatedBuilder(
              animation: _glowAnimation,
              builder: (context, child) {
                return Container(
                  decoration: BoxDecoration(
                    boxShadow: [
                      BoxShadow(
                        color: t.accentSolid.withValues(alpha: _glowAnimation.value * 0.3),
                        blurRadius: 20,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Text(
                    AppLocalizations.of(context)!.history_title,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: t.textPrimary,
                      shadows: [
                        Shadow(
                          color: t.accentSolid.withValues(alpha: _glowAnimation.value * 0.8),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          Container(
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: t.outline,
              ),
            ),
            child: IconButton(
              onPressed: _isLoading ? null : _loadTransactions,
              icon: _isLoading
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(t.textPrimary),
                      ),
                    )
                  : Icon(
                      Icons.refresh,
                      color: t.textPrimary,
                      size: 20,
                    ),
              padding: const EdgeInsets.all(12),
              constraints: const BoxConstraints(
                minWidth: 48,
                minHeight: 48,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters(AppTokens t) {
    return Container(
      height: 50,
      margin: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: TransactionFilter.values.map((filter) {
                  final isSelected = _currentFilter == filter;
                  return Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: _buildFilterChip(filter, isSelected, t),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(TransactionFilter filter, bool isSelected, AppTokens t) {
    return GestureDetector(
      onTap: () {
        setState(() {
          _currentFilter = filter;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? t.accentSolid.withValues(alpha: 0.3)
              : t.inputFill,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? t.accentSolid
                : t.outline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _getFilterIcon(filter),
              size: 16,
              color: isSelected ? t.textPrimary : t.textPrimary.withValues(alpha: 0.7),
            ),
            const SizedBox(width: 8),
            Text(
              _getFilterLabel(filter),
              style: TextStyle(
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected ? t.textPrimary : t.textPrimary.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getFilterIcon(TransactionFilter filter) {
    switch (filter) {
      case TransactionFilter.all:
        return Icons.list;
      case TransactionFilter.incoming:
        return Icons.arrow_downward;
      case TransactionFilter.outgoing:
        return Icons.arrow_upward;
    }
  }

  String _getFilterLabel(TransactionFilter filter) {
    switch (filter) {
      case TransactionFilter.all:
        return AppLocalizations.of(context)!.history_title;
      case TransactionFilter.incoming:
        return AppLocalizations.of(context)!.received_label;
      case TransactionFilter.outgoing:
        return AppLocalizations.of(context)!.sent_label;
    }
  }

  /// Determine appropriate icon for transaction based on status and type
  IconData _getTransactionIcon(TransactionInfo transaction) {
    // Show pending icon for pending transactions regardless of type
    if (transaction.isPending) {
      return Icons.access_time;
    }
    
    // Show error icon for failed transactions
    if (transaction.isFailed) {
      return Icons.error_outline;
    }
    
    // Show arrow based on direction for completed transactions
    if (transaction.isIncoming) {
      return Icons.arrow_downward_rounded;
    } else {
      return Icons.arrow_upward_rounded;
    }
  }

  /// Get transaction status label based on status and type
  String _getTransactionStatusLabel(TransactionInfo transaction) {
    if (transaction.isPending) {
      return AppLocalizations.of(context)!.pending_label;
    }
    
    if (transaction.isFailed) {
      return AppLocalizations.of(context)!.failed_label;
    }
    
    // For completed transactions, show direction
    return transaction.isIncoming 
        ? AppLocalizations.of(context)!.received_label 
        : AppLocalizations.of(context)!.sent_label;
  }

  /// Get transaction status for details modal
  String _getTransactionStatus(TransactionInfo transaction) {
    if (transaction.isPending) {
      return AppLocalizations.of(context)!.pending_label;
    }
    
    if (transaction.isFailed) {
      return AppLocalizations.of(context)!.failed_label;
    }
    
    return AppLocalizations.of(context)!.valid_status;
  }

  /// Determine appropriate color for transaction based on status and type
  Color _getTransactionIconColor(TransactionInfo transaction, AppTokens t) {
    // Show warning color for pending transactions regardless of type
    if (transaction.isPending) {
      return t.statusWarning;
    }

    // Show error color for failed transactions
    if (transaction.isFailed) {
      return t.statusUnhealthy;
    }

    // Show color based on direction for completed transactions
    if (transaction.isIncoming) {
      return t.statusHealthy;
    } else {
      return t.statusUnhealthy;
    }
  }

  Widget _buildTransactionsList(AppTokens t) {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(t.accentSolid),
            ),
            const SizedBox(height: 16),
            Text(
              AppLocalizations.of(context)!.loading_transactions_text,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: 16,
              ),
            ),
          ],
        ),
      );
    }

    if (_hasError) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: t.statusUnhealthy.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 16),
            Text(
              AppLocalizations.of(context)!.loading_transactions_error_prefix,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: t.textPrimary.withValues(alpha: 0.7),
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _loadTransactions,
              style: ElevatedButton.styleFrom(
                backgroundColor: t.accentSolid,
                foregroundColor: t.accentForeground,
              ),
              child: Text(AppLocalizations.of(context)!.connect_button),
            ),
          ],
        ),
      );
    }

    final filteredTransactions = _filteredTransactions;

    if (filteredTransactions.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.receipt_long,
              size: 64,
              color: t.textPrimary.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 16),
            Text(
              AppLocalizations.of(context)!.no_transactions_text,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              AppLocalizations.of(context)!.no_transactions_description,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: t.textPrimary.withValues(alpha: 0.7),
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadTransactions,
      color: t.accentSolid,
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.all(24),
        itemCount: filteredTransactions.length,
        itemBuilder: (context, index) {
          final transaction = filteredTransactions[index];
          return _buildTransactionCard(transaction, index, t);
        },
      ),
    );
  }

  Future<void> _fetchCurrentRates() async {
    final currencies = <String>{};
    for (final tx in _transactions) {
      if (tx.originalFiatCurrency != null) {
        currencies.add(tx.originalFiatCurrency!);
      } else if (tx.fiatCurrency != null) {
        currencies.add(tx.fiatCurrency!);
      }
    }
    if (currencies.isEmpty) return;

    try {
      final rates = await _yadioService.getExchangeRates(currencies: currencies);
      if (mounted) setState(() => _currentRates = rates);
    } catch (e) {
      print('[HISTORY] Error fetching rates: $e');
    }
  }

  double? _getCurrentFiatValue(TransactionInfo tx, String currency) {
    final btcUsd = _currentRates['BTC'];
    final currencyPerUsd = _currentRates[currency];
    if (btcUsd == null || currencyPerUsd == null) return null;

    final sats = tx.amountSats.abs();
    final btcValue = sats / 100000000.0;
    final usdValue = btcValue * btcUsd;
    return usdValue * currencyPerUsd;
  }

  Widget _buildTransactionCard(TransactionInfo transaction, int index, AppTokens t) {
    final iconColor = _getTransactionIconColor(transaction, t);
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: t.outline,
        ),
      ),
      child: InkWell(
        onTap: () => _showTransactionDetails(transaction),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Leading icon
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _getTransactionIcon(transaction),
                  color: iconColor,
                  size: 24,
                ),
              ),

              const SizedBox(width: 16),

              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      transaction.displayMemo.isEmpty ? AppLocalizations.of(context)!.no_description_text : transaction.displayMemo,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      transaction.formattedDate,
                      style: TextStyle(
                        color: t.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    if (transaction.isPending) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: t.statusWarning,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            AppLocalizations.of(context)!.pending_label,
                            style: TextStyle(
                              color: t.statusWarning,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),

              // Amount column
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    SatsFormatter.formatSignedWithUnit(
                      transaction.amountSats,
                      isIncoming: transaction.type == TransactionType.incoming,
                    ),
                    style: TextStyle(
                      color: iconColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (transaction.originalFiatAmount != null && transaction.originalFiatCurrency != null) ...[
                    Text(
                      '${AppLocalizations.of(context)!.history_then_label}: ${transaction.originalFiatAmount!.toStringAsFixed(2)} ${transaction.originalFiatCurrency}',
                      style: TextStyle(
                        color: t.textPrimary.withValues(alpha: 0.7),
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      '${AppLocalizations.of(context)!.history_now_label}: ${_getCurrentFiatValue(transaction, transaction.originalFiatCurrency!)?.toStringAsFixed(2) ?? '...'} ${transaction.originalFiatCurrency}',
                      style: TextStyle(
                        color: iconColor.withValues(alpha: 0.8),
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ] else if (transaction.fiatAmount != null && transaction.fiatCurrency != null) ...[
                    Text(
                      '${AppLocalizations.of(context)!.history_then_label}: ${transaction.fiatAmount!.toStringAsFixed(2)} ${transaction.fiatCurrency}',
                      style: TextStyle(
                        color: t.textPrimary.withValues(alpha: 0.7),
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      '${AppLocalizations.of(context)!.history_now_label}: ${_getCurrentFiatValue(transaction, transaction.fiatCurrency!)?.toStringAsFixed(2) ?? '...'} ${transaction.fiatCurrency}',
                      style: TextStyle(
                        color: iconColor.withValues(alpha: 0.8),
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showTransactionDetails(TransactionInfo transaction) {
    final t = context.tokens;
    final iconColor = _getTransactionIconColor(transaction, t);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.5,
        builder: (context, scrollController) => Container(
          decoration: BoxDecoration(
            color: t.dialogBackground,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
          ),
          child: SingleChildScrollView(
            controller: scrollController,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _getTransactionIcon(transaction),
                    color: iconColor,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _getTransactionStatusLabel(transaction),
                        style: TextStyle(
                          color: t.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            SatsFormatter.formatSignedWithUnit(
                              transaction.amountSats,
                              isIncoming: transaction.type == TransactionType.incoming,
                            ),
                            style: TextStyle(
                              color: iconColor,
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          if (transaction.originalFiatAmount != null && transaction.originalFiatCurrency != null) ...[
                            Text(
                              '${AppLocalizations.of(context)!.history_then_label}: ${transaction.originalFiatAmount!.toStringAsFixed(2)} ${transaction.originalFiatCurrency}',
                              style: TextStyle(
                                color: t.textSecondary,
                                fontSize: 16,
                                fontWeight: FontWeight.w400,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                            Text(
                              '${AppLocalizations.of(context)!.history_now_label}: ${_getCurrentFiatValue(transaction, transaction.originalFiatCurrency!)?.toStringAsFixed(2) ?? '...'} ${transaction.originalFiatCurrency}',
                              style: TextStyle(
                                color: iconColor.withValues(alpha: 0.8),
                                fontSize: 18,
                                fontWeight: FontWeight.w500,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ] else if (transaction.fiatAmount != null && transaction.fiatCurrency != null) ...[
                            Text(
                              '${AppLocalizations.of(context)!.history_then_label}: ${transaction.fiatAmount!.toStringAsFixed(2)} ${transaction.fiatCurrency}',
                              style: TextStyle(
                                color: t.textSecondary,
                                fontSize: 16,
                                fontWeight: FontWeight.w400,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                            Text(
                              '${AppLocalizations.of(context)!.history_now_label}: ${_getCurrentFiatValue(transaction, transaction.fiatCurrency!)?.toStringAsFixed(2) ?? '...'} ${transaction.fiatCurrency}',
                              style: TextStyle(
                                color: iconColor.withValues(alpha: 0.8),
                                fontSize: 18,
                                fontWeight: FontWeight.w500,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            if (transaction.invoice != null && transaction.invoice!.isNotEmpty) ...[
              _buildInvoiceQRSection(transaction, t),
              const SizedBox(height: 24),
            ],

            _buildDetailRow(t, AppLocalizations.of(context)!.history_date_label, transaction.formattedDate),
            _buildDetailRow(t, AppLocalizations.of(context)!.history_description_label, transaction.displayMemo.isEmpty ? AppLocalizations.of(context)!.no_description_text : transaction.displayMemo),
            if (transaction.originalFiatAmount != null && transaction.originalFiatCurrency != null) ...[
              _buildDetailRow(t, AppLocalizations.of(context)!.history_then_label, '${transaction.originalFiatAmount!.toStringAsFixed(2)} ${transaction.originalFiatCurrency}'),
              _buildDetailRow(t, AppLocalizations.of(context)!.history_now_label, '${_getCurrentFiatValue(transaction, transaction.originalFiatCurrency!)?.toStringAsFixed(2) ?? '...'} ${transaction.originalFiatCurrency}'),
              if (transaction.originalFiatRate != null)
                _buildDetailRow(t, AppLocalizations.of(context)!.history_original_rate_label, '${transaction.originalFiatRate!.toStringAsFixed(4)} sats/${transaction.originalFiatCurrency}'),
            ] else if (transaction.fiatAmount != null && transaction.fiatCurrency != null) ...[
              _buildDetailRow(t, AppLocalizations.of(context)!.history_then_label, '${transaction.fiatAmount!.toStringAsFixed(2)} ${transaction.fiatCurrency}'),
              _buildDetailRow(t, AppLocalizations.of(context)!.history_now_label, '${_getCurrentFiatValue(transaction, transaction.fiatCurrency!)?.toStringAsFixed(2) ?? '...'} ${transaction.fiatCurrency}'),
              if (transaction.fiatRate != null)
                _buildDetailRow(t, AppLocalizations.of(context)!.history_wallet_rate_label, '${transaction.fiatRate!.toStringAsFixed(2)} sats/${transaction.fiatCurrency}'),
            ],
            if (transaction.paymentHash != null)
              _buildDetailRow(t, AppLocalizations.of(context)!.history_hash_label, transaction.paymentHash!, copyable: true),
            if (transaction.fee != null)
              _buildDetailRow(t, AppLocalizations.of(context)!.history_fee_label, '${(transaction.fee! / 1000).toStringAsFixed(3)} sats'),
            _buildDetailRow(t, AppLocalizations.of(context)!.invoice_status_label, _getTransactionStatus(transaction)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInvoiceQRSection(TransactionInfo transaction, AppTokens t) {
    final invoice = transaction.invoice!;
    final l = AppLocalizations.of(context)!;
    return Column(
      children: [
        Center(
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: t.outlineStrong),
            ),
            child: QrImageView(
              data: invoice,
              version: QrVersions.auto,
              // Cap at 300 on wide screens; shrink to fit narrow phones (sheet
              // padding 24*2 + container padding 8*2 = 64 logical pixels reserved).
              size: math.min(300.0, MediaQuery.of(context).size.width - 64),
              backgroundColor: Colors.white,
              errorCorrectionLevel: QrErrorCorrectLevel.H,
              eyeStyle: const QrEyeStyle(
                eyeShape: QrEyeShape.square,
                color: Colors.black,
              ),
              dataModuleStyle: const QrDataModuleStyle(
                dataModuleShape: QrDataModuleShape.square,
                color: Colors.black,
              ),
              embeddedImage: const AssetImage('Logo/chispalogoredondo.png'),
              embeddedImageStyle: const QrEmbeddedImageStyle(
                size: Size(60, 60),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => _copyInvoice(invoice),
            icon: Icon(Icons.copy, size: 18, color: t.textPrimary),
            label: Text(
              l.copy_invoice_button,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: t.outlineStrong, width: 1),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _copyInvoice(String invoice) async {
    await Clipboard.setData(ClipboardData(text: invoice));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context)!.invoice_copied_message),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget _buildDetailRow(AppTokens t, String label, String value, {bool copyable = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: TextStyle(
                color: t.textSecondary,
                fontSize: 14,
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: copyable ? () {
                // TODO: Implement clipboard copy
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(AppLocalizations.of(context)!.address_copied_message)),
                );
              } : null,
              child: Text(
                value,
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  decoration: copyable ? TextDecoration.underline : null,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum TransactionFilter {
  all,
  incoming,
  outgoing,
}