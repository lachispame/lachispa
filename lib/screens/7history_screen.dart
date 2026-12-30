import 'package:flutter/material.dart';
import '../core/utils/sats_formatter.dart';
import '../core/utils/transaction_day_grouper.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import '../providers/auth_provider.dart';
import '../providers/wallet_provider.dart';
import '../providers/currency_settings_provider.dart';
import '../models/transaction_info.dart';
import '../services/cleared_invoice_store.dart';
import '../l10n/generated/app_localizations.dart';
import '../theme/app_tokens.dart';
import '../widgets/app_header.dart';
import '../widgets/transaction_detail_sheet.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> with TickerProviderStateMixin {
  late AnimationController _staggerController;
  late Animation<double> _headerAnimation;
  late Animation<double> _listAnimation;
  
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
    // Staggered animation controller for snappy entrance effects
    _staggerController = AnimationController(
      duration: const Duration(milliseconds: 260),
      vsync: this,
    );

    // Header animation timing
    _headerAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _staggerController,
      curve: const Interval(0.0, 0.5, curve: Curves.easeOutCubic),
    ));

    // List animation timing
    _listAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _staggerController,
      curve: const Interval(0.2, 1.0, curve: Curves.easeOutCubic),
    ));
  }

  void _startAnimations() {
    _staggerController.forward();
  }

  @override
  void dispose() {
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

      // Drop hashes that have since been settled so local storage stays compact.
      final paidHashes = transactions
          .where((tx) => !tx.isPending && tx.paymentHash != null)
          .map((tx) => tx.paymentHash!);
      unawaited(ClearedInvoiceStore.instance.prunePaid(paidHashes));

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
    final visible = filterVisibleHistoryTransactions(
      _transactions,
      ClearedInvoiceStore.instance,
    );

    switch (_currentFilter) {
      case TransactionFilter.incoming:
        return visible.where((tx) => tx.isIncoming).toList();
      case TransactionFilter.outgoing:
        return visible.where((tx) => tx.isOutgoing).toList();
      case TransactionFilter.all:
      default:
        return visible;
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
    return AppHeader(
      title: AppLocalizations.of(context)!.history_title,
      trailing: _isLoading
          ? Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.outline),
              ),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(t.textPrimary),
                  ),
                ),
              ),
            )
          : AppHeaderIconButton(
              icon: Icons.refresh,
              enableHaptics: true,
              onPressed: _loadTransactions,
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

    final groupedItems = buildGroupedHistoryItems(filteredTransactions);
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final now = DateTime.now();

    return RefreshIndicator(
      onRefresh: _loadTransactions,
      color: t.accentSolid,
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.all(24),
        itemCount: groupedItems.length,
        itemBuilder: (context, index) {
          final item = groupedItems[index];
          return switch (item) {
            HistoryDayHeaderItem(:final localDay, :final isFirstGroup) =>
              _buildDaySectionHeader(
                formatTransactionDayHeader(
                  localDay: localDay,
                  now: now,
                  todayLabel: l10n.history_today_header,
                  yesterdayLabel: l10n.history_yesterday_header,
                  locale: localeTag,
                ),
                isFirstGroup,
                t,
              ),
            HistoryTransactionItem(:final transaction) =>
              _buildTransactionCard(transaction, index, t, localeTag),
          };
        },
      ),
    );
  }

  Future<void> _fetchCurrentRates() async {
    final currencies = transactionFiatCurrencies(_transactions);
    if (currencies.isEmpty) return;

    // Rates come from the LNbits server through the provider, which caches them.
    final rates =
        await context.read<CurrencySettingsProvider>().ratesFor(currencies);
    if (mounted) setState(() => _currentRates = rates);
  }

  /// Value of [tx] today in [currency]; null while the rate is not available.
  double? _getCurrentFiatValue(TransactionInfo tx, String currency) =>
      currentFiatValueOf(tx, currency, _currentRates);

  Widget _buildDaySectionHeader(String label, bool isFirstGroup, AppTokens t) {
    return Padding(
      padding: EdgeInsets.only(top: isFirstGroup ? 0 : 8, bottom: 12),
      child: Semantics(
        header: true,
        child: Text(
          label,
          style: TextStyle(
            color: t.textSecondary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
          ),
        ),
      ),
    );
  }

  Widget _buildTransactionCard(TransactionInfo transaction, int index, AppTokens t, String localeTag) {
    final iconColor = transactionColorFor(transaction, t);
    final canHide = transaction.isPending && transaction.paymentHash != null;
    final card = Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: t.outline,
        ),
      ),
      child: InkWell(
        onTap: () => showTransactionDetailsSheet(
          context,
          transaction,
          currentFiatValue: _getCurrentFiatValue,
          onHidePending: canHide
              ? () => _confirmHidePendingTransaction(transaction)
              : null,
        ),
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
                  transactionIconFor(transaction),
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
                      formatTransactionTime(timestamp: transaction.timestamp, locale: localeTag),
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

    if (canHide) {
      return Dismissible(
        key: ValueKey('pending_${transaction.paymentHash}'),
        direction: DismissDirection.horizontal,
        confirmDismiss: (direction) async {
          await _confirmHidePendingTransaction(transaction);
          return false;
        },
        background: _buildHideSwipeBackground(t, Alignment.centerLeft),
        secondaryBackground: _buildHideSwipeBackground(t, Alignment.centerRight),
        child: card,
      );
    }

    return card;
  }

  Widget _buildHideSwipeBackground(AppTokens t, Alignment alignment) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: t.statusWarning.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(16),
      ),
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Icon(Icons.visibility_off_outlined, color: t.statusWarning, size: 28),
    );
  }

  void _hidePendingTransaction(TransactionInfo transaction) {
    final hash = transaction.paymentHash;
    if (hash == null) return;

    unawaited(ClearedInvoiceStore.instance.add(hash));

    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).invoice_cleared_from_history),
      ),
    );
  }

  Future<void> _confirmHidePendingTransaction(TransactionInfo transaction) async {
    if (transaction.paymentHash == null) return;

    final l = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.clear_pending_confirm_title),
        content: Text(l.clear_pending_confirm_message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel_button),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.clear_pending_invoice),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    _hidePendingTransaction(transaction);
  }
}

/// Filters out locally-hidden pending transactions while keeping settled ones
/// visible (so an invoice hidden while pending reappears if it is later paid).
List<TransactionInfo> filterVisibleHistoryTransactions(
  List<TransactionInfo> transactions,
  ClearedInvoiceStore store,
) {
  return transactions
      .where(
        (tx) => !(tx.isPending &&
            tx.paymentHash != null &&
            store.contains(tx.paymentHash)),
      )
      .toList();
}

enum TransactionFilter {
  all,
  incoming,
  outgoing,
}