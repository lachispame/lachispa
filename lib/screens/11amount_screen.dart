import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/utils/sats_formatter.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import '../services/yadio_service.dart';
import '../services/invoice_service.dart';
import '../models/decoded_invoice.dart';
import '../models/wallet_info.dart';
import '../providers/auth_provider.dart';
import '../providers/wallet_provider.dart';
import '../providers/currency_settings_provider.dart';
import '../l10n/generated/app_localizations.dart';
import '../theme/app_tokens.dart';
import '../widgets/slide_to_pay.dart';
import '12invoice_confirm_screen.dart';
import 'payment_result_screen.dart';
import 'payment_status_poller.dart';

class AmountScreen extends StatefulWidget {
  final String destination;
  final String destinationType; // 'lnurl', 'lightning_address', or 'bolt11'
  final DecodedInvoice? decodedInvoice;

  const AmountScreen({
    super.key,
    required this.destination,
    required this.destinationType,
    this.decodedInvoice,
  });

  @override
  State<AmountScreen> createState() => _AmountScreenState();
}

class _AmountScreenState extends State<AmountScreen> {
  final YadioService _yadioService = YadioService();
  final InvoiceService _invoiceService = InvoiceService();
  
  String _amount = '0';
  String _selectedCurrency = 'sats';
  List<String> _currencies = ['sats'];
  
  final TextEditingController _commentController = TextEditingController();
  final FocusNode _commentFocusNode = FocusNode();
  
  Map<String, double>? _exchangeRates;
  bool _isLoadingRates = false;
  bool _isProcessingPayment = false;
  
  // Real-time conversion cache to avoid API calls on every input change
  int _cachedSatsAmount = 0;
  bool _isConverting = false;
  
  // Debounce timer for currency conversions to reduce API load
  Timer? _conversionTimer;
  
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeCurrencies();
    });
    _loadExchangeRates();
    _updateConversion();
  }
  
  void _initializeCurrencies() async {
    final currencyProvider = context.read<CurrencySettingsProvider>();
    final authProvider = context.read<AuthProvider>();
    
    print('[AMOUNT_SCREEN] Initializing currencies...');
    print('[AMOUNT_SCREEN] Server URL: ${authProvider.currentServer}');
    
    // Ensure provider has server URL configured
    if (authProvider.currentServer != null) {
      await currencyProvider.updateServerUrl(authProvider.currentServer);
      
      // Force load exchange rates to ensure they're available
      await currencyProvider.loadExchangeRates(forceRefresh: true);
      
      print('[AMOUNT_SCREEN] Available currencies: ${currencyProvider.availableCurrencies}');
      print('[AMOUNT_SCREEN] Exchange rates loaded: ${currencyProvider.availableCurrencies.isNotEmpty}');
    }
    
    final displaySequence = currencyProvider.displaySequence;
    
    if (mounted) {
      setState(() {
        _currencies = displaySequence.isNotEmpty ? displaySequence : ['sats'];
        // Ensure selected currency is valid
        if (!_currencies.contains(_selectedCurrency)) {
          _selectedCurrency = _currencies.first;
        }
      });
    }
    
    print('[AMOUNT_SCREEN] Final currencies: $_currencies');
    print('[AMOUNT_SCREEN] Selected currency: $_selectedCurrency');
  }

  @override
  void dispose() {
    _conversionTimer?.cancel();
    _commentController.dispose();
    _commentFocusNode.dispose();
    _yadioService.dispose();
    _invoiceService.dispose();
    super.dispose();
  }

  Future<void> _loadExchangeRates() async {
    setState(() {
      _isLoadingRates = true;
    });

    try {
      final rates = await _yadioService.getExchangeRates();
      if (!mounted) return;
      setState(() {
        _exchangeRates = rates;
      });
    } catch (e) {
      if (mounted) {
        _showErrorSnackBar(AppLocalizations.of(context).conversion_rate_error);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingRates = false;
        });
      }
    }
  }

  static const int _maxIntegerDigits = 16;
  static const int _maxDecimalDigits = 8;

  void _onNumberPressed(String number) {
    if (_isProcessingPayment) return;
    HapticFeedback.selectionClick();
    final dotIndex = _amount.indexOf('.');
    if (dotIndex != -1) {
      final decimalDigits = _amount.length - dotIndex - 1;
      if (decimalDigits >= _maxDecimalDigits) return;
    } else if (_amount != '0' && _amount.length >= _maxIntegerDigits) {
      return;
    }

    setState(() {
      if (_amount == '0') {
        _amount = number;
      } else {
        _amount += number;
      }
    });
    _updateConversion();
  }

  void _onDecimalPressed() {
    if (_isProcessingPayment) return;
    HapticFeedback.selectionClick();
    if (!_amount.contains('.')) {
      setState(() {
        _amount += '.';
      });
    }
    _updateConversion();
  }

  void _onClearPressed() {
    if (_isProcessingPayment) return;
    HapticFeedback.selectionClick();
    setState(() {
      _amount = '0';
      _cachedSatsAmount = 0;
    });
  }

  void _onDeletePressed() {
    if (_isProcessingPayment) return;
    HapticFeedback.selectionClick();
    setState(() {
      if (_amount.length > 1) {
        _amount = _amount.substring(0, _amount.length - 1);
      } else {
        _amount = '0';
      }
    });
    _updateConversion();
  }

  void _onZerosPressed(String zeros) {
    if (_isProcessingPayment) return;
    HapticFeedback.selectionClick();
    if (_amount == '0') return;

    final dotIndex = _amount.indexOf('.');
    final int remaining;
    if (dotIndex != -1) {
      final decimalDigits = _amount.length - dotIndex - 1;
      remaining = _maxDecimalDigits - decimalDigits;
    } else {
      remaining = _maxIntegerDigits - _amount.length;
    }
    if (remaining <= 0) return;

    final toAppend =
        zeros.length <= remaining ? zeros : zeros.substring(0, remaining);

    setState(() {
      _amount += toAppend;
    });
    _updateConversion();
  }

  void _toggleCurrency() {
    if (_isProcessingPayment) return;
    HapticFeedback.selectionClick();
    // Get fresh currency list from provider
    final currencyProvider = context.read<CurrencySettingsProvider>();
    final availableCurrencies = currencyProvider.displaySequence;
    
    if (availableCurrencies.isEmpty) {
      // Fallback to sats only
      setState(() {
        _currencies = ['sats'];
        _selectedCurrency = 'sats';
      });
      return;
    }
    
    setState(() {
      _currencies = availableCurrencies;
      final currentIndex = _currencies.indexOf(_selectedCurrency);
      final nextIndex = (currentIndex + 1) % _currencies.length;
      _selectedCurrency = _currencies[nextIndex];
    });
    _updateConversion();
  }

  Future<int> _getAmountInSats() async {
    final amount = double.tryParse(_amount) ?? 0.0;
    final currency = _selectedCurrency;
    
    print('[AMOUNT_SCREEN] Converting $amount $currency to sats');
    
    if (currency == 'sats') {
      return amount.round();
    }
    
    // Use INVERSE conversion from the working convertSatsToFiat method
    // This ensures we use exactly the same rates as home_screen
    try {
      final currencyProvider = context.read<CurrencySettingsProvider>();

      print('[AMOUNT_SCREEN] Using inverse conversion method for consistency');

      // Step 1: Get rate by converting 1 BTC (100M sats) to fiat
      const oneBtcInSats = 100000000; // 1 BTC = 100M sats
      final oneBtcInFiat = await currencyProvider.convertSatsToFiat(oneBtcInSats, currency);

      print('[AMOUNT_SCREEN] Rate check: $oneBtcInSats sats = $oneBtcInFiat $currency');

      // Step 2: Parse the result to get numeric rate
      final fiatString = oneBtcInFiat.replaceAll(RegExp(r'[^\d.]'), ''); // Remove non-numeric chars
      final oneBtcRate = double.tryParse(fiatString);

      if (oneBtcRate == null || oneBtcRate <= 0) {
        throw Exception('Invalid rate obtained: $oneBtcInFiat');
      }

      print('[AMOUNT_SCREEN] Parsed rate: 1 BTC = $oneBtcRate $currency');

      // Step 3: Calculate sats using inverse proportion
      final btcAmount = amount / oneBtcRate;
      final satsAmount = (btcAmount * 100000000).round();

      print('[AMOUNT_SCREEN] Conversion successful: $amount $currency = $satsAmount sats');

      return satsAmount;
    } catch (e) {
      print('[AMOUNT_SCREEN] Error with inverse conversion: $e');

      // Fallback to YadioService as last resort
      try {
        print('[AMOUNT_SCREEN] Trying YadioService fallback');
        final sats = await _yadioService.convertToSats(
          amount: amount,
          currency: currency,
        );
        print('[AMOUNT_SCREEN] YadioService conversion: $amount $currency = $sats sats');
        return sats;
      } catch (fallbackError) {
        print('[AMOUNT_SCREEN] All conversion methods failed: $fallbackError');
        return 0;
      }
    }
  }

  String _formatDisplayAmount() {
    final amount = double.tryParse(_amount) ?? 0.0;
    
    if (_selectedCurrency == 'sats') {
      return SatsFormatter.formatWithUnit(amount.round());
    } else {
      return '$amount $_selectedCurrency';
    }
  }

  void _updateConversion() {
    if (_selectedCurrency == 'sats') {
      setState(() {
        _cachedSatsAmount = (double.tryParse(_amount) ?? 0.0).round();
      });
      return;
    }
    
    // Cancel previous timer if exists to prevent multiple API calls
    _conversionTimer?.cancel();
    
    // Show "calculating..." state immediately for UX feedback
    if (!_isConverting) {
      setState(() {
        _isConverting = true;
      });
    }
    
    // Wait 800ms before making API request (debounce for user input)
    _conversionTimer = Timer(const Duration(milliseconds: 800), () async {
      try {
        final satsAmount = await _getAmountInSats();
        if (mounted) {
          setState(() {
            _cachedSatsAmount = satsAmount;
            _isConverting = false;
          });
        }
      } catch (e) {
        print('Error updating conversion: $e');
        if (mounted) {
          setState(() {
            _isConverting = false;
          });
        }
      }
    });
  }

  String _getConversionText() {
    if (_selectedCurrency == 'sats') {
      return '';
    }
    
    if (_isConverting) {
      return ' / ${AppLocalizations.of(context)!.calculating_text}...';
    }
    
    if (_cachedSatsAmount > 0) {
      return ' / ${SatsFormatter.formatWithUnit(_cachedSatsAmount)}';
    }
    
    return ' / -- sats';
  }

  Future<void> _processPayment() async {
    if (_isProcessingPayment) return;

    setState(() {
      _isProcessingPayment = true;
    });

    var leavingScreen = false;
    try {
      print('[AMOUNT_SCREEN] === STARTING PAYMENT PROCESS ===');
      print('[AMOUNT_SCREEN] Amount: $_amount $_selectedCurrency');
      print('[AMOUNT_SCREEN] Cached sats: $_cachedSatsAmount');

      // ALWAYS recalculate sats amount for payment to ensure accuracy
      // Cache is only for display, payment must use fresh calculation
      final satsAmount = await _getAmountInSats();

      if (!mounted) return;

      print('[AMOUNT_SCREEN] Final sats amount for payment: $satsAmount');

      if (satsAmount <= 0) {
        print('[AMOUNT_SCREEN] Invalid sats amount: $satsAmount');
        _showErrorSnackBar(AppLocalizations.of(context).invalid_amount_error);
        return;
      }

      // Process payment based on destination type (LNURL vs Lightning Address)
      print('[AMOUNT_SCREEN] Processing payment with $satsAmount sats');
      // Extract fiat data if user entered amount in fiat currency
      final bool isFiat = _selectedCurrency != 'sats';
      final double? fiatAmount = isFiat ? double.tryParse(_amount) : null;
      final String? fiatCurrency = isFiat ? _selectedCurrency : null;
      final double? fiatRate = (isFiat && fiatAmount != null && satsAmount > 0)
          ? satsAmount / fiatAmount
          : null;

      if (fiatCurrency != null) {
        print('[AMOUNT_SCREEN] Original fiat: $fiatAmount $fiatCurrency (rate: $fiatRate sats/$fiatCurrency)');
      }
      if (widget.destinationType == 'bolt11') {
        await _processBolt11Payment(satsAmount,
            originalFiatCurrency: fiatCurrency,
            originalFiatAmount: fiatAmount,
            originalFiatRate: fiatRate);
      } else if (widget.destinationType == 'lnurl') {
        leavingScreen = await _processLNURLPayment(
          satsAmount,
          originalFiatCurrency: fiatCurrency,
          originalFiatAmount: fiatAmount,
          originalFiatRate: fiatRate,
        );
      } else if (widget.destinationType == 'lightning_address') {
        leavingScreen = await _processLightningAddressPayment(
          satsAmount,
          originalFiatCurrency: fiatCurrency,
          originalFiatAmount: fiatAmount,
          originalFiatRate: fiatRate,
        );
      }
    } catch (e) {
      if (mounted) {
        _showErrorSnackBar(
          '${AppLocalizations.of(context).send_error_prefix}$e',
        );
      }
    } finally {
      if (mounted && !leavingScreen) {
        setState(() {
          _isProcessingPayment = false;
        });
      }
    }
  }

  Future<void> _processBolt11Payment(int satsAmount, {
    String? originalFiatCurrency,
    double? originalFiatAmount,
    double? originalFiatRate,
  }) async {
    if (widget.decodedInvoice == null) {
      throw Exception('Missing decodedInvoice for bolt11 payment');
    }

    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => InvoiceConfirmScreen(
            decodedInvoice: widget.decodedInvoice!,
            overrideAmountSats: satsAmount,
            originalFiatCurrency: originalFiatCurrency,
            originalFiatAmount: originalFiatAmount,
            originalFiatRate: originalFiatRate,
          ),
        ),
      );
    }
  }

  Future<bool> _processLNURLPayment(
    int satsAmount, {
    String? originalFiatCurrency,
    double? originalFiatAmount,
    double? originalFiatRate,
  }) async {
    try {
      print('[AMOUNT_SCREEN] Processing LNURL payment: ${widget.destination}');
      print('[AMOUNT_SCREEN] Amount: $satsAmount sats');
      
      // Get required providers for authentication and wallet access
      final authProvider = context.read<AuthProvider>();
      final walletProvider = context.read<WalletProvider>();
      
      if (authProvider.sessionData == null) {
        throw Exception(AppLocalizations.of(context).invalid_session_error);
      }
      
      if (walletProvider.primaryWallet == null) {
        throw Exception(AppLocalizations.of(context).no_wallet_error);
      }
      
      final session = authProvider.sessionData!;
      final wallet = walletProvider.primaryWallet!;
      
      // Snapshot what the receipt will show before the request goes out.
      final commentText = _commentController.text.trim();
      final comment = commentText.isEmpty ? null : commentText;
      final fiatEquivalent = _selectedCurrency == 'sats'
          ? null
          : '$_amount $_selectedCurrency';
      
      // Send payment directly to LNURL using LNBits
      final paymentResult = await _invoiceService.sendPaymentToLNURL(
        serverUrl: session.serverUrl,
        adminKey: wallet.adminKey,
        lnurl: widget.destination,
        amountSats: satsAmount,
        comment: comment,
        originalFiatCurrency: originalFiatCurrency,
        originalFiatAmount: originalFiatAmount,
        originalFiatRate: originalFiatRate,
      );

      if (!mounted) return false;
      
      // Only the status is logged; the response carries payment secrets.
      print(
        '[AMOUNT_SCREEN] LNURL payment status: '
        '${paymentResult['status'] ?? 'unknown'}',
      );
      
      return _showPaymentResult(
        paymentResult,
        satsAmount,
        walletProvider: walletProvider,
        wallet: wallet,
        serverUrl: session.serverUrl,
        comment: comment,
        fiatEquivalent: fiatEquivalent,
      );
      
    } catch (e) {
      print('[AMOUNT_SCREEN] Error processing LNURL: $e');
      if (!mounted) return false;
      
      // Show specific error message to user based on error type
      String errorMessage = 'Error procesando pago LNURL';
      
      if (e.toString().contains('not found') || e.toString().contains('no encontrada')) {
        errorMessage = 'LNURL no encontrada';
      } else if (e.toString().contains('Minimum amount') || e.toString().contains('Minimum amount')) {
        errorMessage = e.toString();
      } else if (e.toString().contains('Maximum amount') || e.toString().contains('Maximum amount')) {
        errorMessage = e.toString();
      } else if (e.toString().contains('Insufficient balance') || e.toString().contains('Saldo insuficiente')) {
        errorMessage = 'Saldo insuficiente para realizar el pago';
      } else if (e.toString().contains('authentication') || e.toString().contains('authentication')) {
        errorMessage = 'Authentication error. Please try logging in again.';
      } else if (e.toString().contains('Timeout')) {
        errorMessage = 'Request timeout. Please check your connection.';
      }
      
      _showErrorSnackBar(errorMessage);
      return false;
    }
  }

  Future<bool> _processLightningAddressPayment(
    int satsAmount, {
    String? originalFiatCurrency,
    double? originalFiatAmount,
    double? originalFiatRate,
  }) async {
    try {
      print('[AMOUNT_SCREEN] Processing Lightning Address payment: ${widget.destination}');
      print('[AMOUNT_SCREEN] Amount: $satsAmount sats');
      
      // Get required providers for authentication and wallet access
      final authProvider = context.read<AuthProvider>();
      final walletProvider = context.read<WalletProvider>();
      
      if (authProvider.sessionData == null) {
        throw Exception(AppLocalizations.of(context).invalid_session_error);
      }
      
      if (walletProvider.primaryWallet == null) {
        throw Exception(AppLocalizations.of(context).no_wallet_error);
      }
      
      final session = authProvider.sessionData!;
      final wallet = walletProvider.primaryWallet!;
      
      // Snapshot what the receipt will show before the request goes out.
      final commentText = _commentController.text.trim();
      final comment = commentText.isEmpty ? null : commentText;
      final fiatEquivalent = _selectedCurrency == 'sats'
          ? null
          : '$_amount $_selectedCurrency';
      
      // Send payment directly to Lightning Address using LNBits
      final paymentResult = await _invoiceService.sendPaymentToLightningAddress(
        serverUrl: session.serverUrl,
        adminKey: wallet.adminKey,
        lightningAddress: widget.destination,
        amountSats: satsAmount,
        comment: comment,
        invoiceKey: wallet.inKey,
        originalFiatCurrency: originalFiatCurrency,
        originalFiatAmount: originalFiatAmount,
        originalFiatRate: originalFiatRate,
      );

      if (!mounted) return false;
      
      // Only the status is logged; the response carries payment secrets.
      print(
        '[AMOUNT_SCREEN] Payment status: '
        '${paymentResult['status'] ?? 'unknown'}',
      );
      
      return _showPaymentResult(
        paymentResult,
        satsAmount,
        walletProvider: walletProvider,
        wallet: wallet,
        serverUrl: session.serverUrl,
        comment: comment,
        fiatEquivalent: fiatEquivalent,
      );
      
    } catch (e) {
      print('[AMOUNT_SCREEN] Error processing Lightning Address: $e');
      if (!mounted) return false;
      
      // Show specific error message to user based on error type
      String errorMessage = 'Error procesando pago';
      
      if (e.toString().contains('not found') || e.toString().contains('no encontrada')) {
        errorMessage = 'Lightning Address no encontrada';
      } else if (e.toString().contains('Minimum amount') || e.toString().contains('Minimum amount')) {
        errorMessage = e.toString();
      } else if (e.toString().contains('Maximum amount') || e.toString().contains('Maximum amount')) {
        errorMessage = e.toString();
      } else if (e.toString().contains('Insufficient balance') || e.toString().contains('Saldo insuficiente')) {
        errorMessage = 'Saldo insuficiente para realizar el pago';
      } else if (e.toString().contains('authentication') || e.toString().contains('authentication')) {
        errorMessage = 'Authentication error. Please try logging in again.';
      } else if (e.toString().contains('Timeout')) {
        errorMessage = 'Request timeout. Please check your connection.';
      }
      
      _showErrorSnackBar(errorMessage);
      return false;
    }
  }

  /// Replaces this screen with the payment receipt. Returns `true` when the
  /// screen is being left, `false` when the payment was reported as failed.
  bool _showPaymentResult(
    Map<String, dynamic> paymentResult,
    int satsAmount, {
    required WalletProvider walletProvider,
    required WalletInfo wallet,
    required String serverUrl,
    String? comment,
    String? fiatEquivalent,
  }) {
    final status = PaymentResultStatus.fromLnbits(paymentResult['status']);
    if (status == PaymentResultStatus.failed) {
      _showErrorSnackBar(AppLocalizations.of(context).payment_error_server);
      return false;
    }

    // Refresh in the background: the receipt must not wait for the network.
    unawaited(
      walletProvider
          .refreshPrimaryBalance(serverUrl: serverUrl)
          .catchError((Object _) {}),
    );

    final rawFee = paymentResult['fee'];
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => PaymentResultScreen(
          status: status,
          amountSats: satsAmount,
          fiatEquivalent: fiatEquivalent,
          description: comment,
          destination: widget.destination,
          feeMsat: rawFee is num ? rawFee.toInt() : null,
          timestamp: DateTime.now(),
          pollStatus: status == PaymentResultStatus.pending
              ? buildPaymentStatusPoller(
                  invoiceService: _invoiceService,
                  walletProvider: walletProvider,
                  serverUrl: serverUrl,
                  wallet: wallet,
                  paymentHash: paymentResult['payment_hash'],
                )
              : null,
        ),
      ),
    );
    return true;
  }

  void _showErrorSnackBar(String message) {
    final t = context.tokens;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            // White content on saturated status background; not a themable surface.
            const Icon(Icons.error, color: Colors.white),
            const SizedBox(width: 8),
            Text(message),
          ],
        ),
        backgroundColor: t.statusUnhealthy.withValues(alpha: 0.9),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Widget _buildNumberButton(String text, VoidCallback onPressed, bool isMobile, AppTokens t) {
    return SizedBox(
      height: isMobile ? 48 : 56,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: t.surface,
          foregroundColor: t.textPrimary,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: t.outline,
              width: 1,
            ),
          ),
          shadowColor: Colors.transparent,
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: isMobile ? 18 : 20,
            fontWeight: FontWeight.w600,
            color: t.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton(String text, VoidCallback onPressed, AppTokens t, {IconData? icon, required bool isMobile}) {
    return SizedBox(
      height: isMobile ? 48 : 56,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: t.surface,
          foregroundColor: t.textPrimary,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: t.outline,
              width: 1,
            ),
          ),
          shadowColor: Colors.transparent,
        ),
        child: icon != null
            ? Icon(icon, color: t.textPrimary, size: isMobile ? 18 : 20)
            : Text(
                text,
                style: TextStyle(
                  fontSize: (text == '00' || text == '000' || text == 'sats' || text == 'CUP' || text == 'USD')
                      ? (isMobile ? 12 : 14)
                      : (isMobile ? 14 : 16),
                  fontWeight: FontWeight.w600,
                  color: t.textPrimary,
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Consumer<CurrencySettingsProvider>(
      builder: (context, currencyProvider, child) {
        return Scaffold(
          resizeToAvoidBottomInset: true,
          body: LayoutBuilder(
        builder: (context, constraints) {
          final screenWidth = constraints.maxWidth;
          final isMobile = screenWidth < 768;

          return Container(
            width: double.infinity,
            height: double.infinity,
            decoration: BoxDecoration(gradient: t.backgroundGradient),
            child: SafeArea(
              child: Column(
                children: [
                  // Header with navigation
                  Container(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                    child: Column(
                      children: [
                        // Row with back button
                        Row(
                          children: [
                            // Back button
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: t.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: t.outline,
                                  width: 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.1),
                                    blurRadius: 8,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: IconButton(
                                icon: Icon(
                                  Icons.arrow_back,
                                  color: t.textPrimary,
                                  size: 20,
                                ),
                                onPressed: () {
                                  Navigator.pop(context);
                                },
                                padding: EdgeInsets.zero,
                              ),
                            ),
                          ],
                        ),
                        
                        SizedBox(height: isMobile ? 0 : 4),
                        
                        // Title and recipient
                        Column(
                          children: [
                            Text(
                              AppLocalizations.of(context)!.send_to_title,
                              style: TextStyle(
                                fontSize: isMobile ? 40 : 48,
                                fontWeight: FontWeight.w700,
                                color: t.textPrimary,
                                height: 1.1,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              widget.destination,
                              style: TextStyle(
                                fontSize: isMobile ? 18 : 20,
                                fontWeight: FontWeight.w400,
                                color: t.textPrimary.withValues(alpha: 0.8),
                              ),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  
                  // Main content
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.symmetric(
                        horizontal: isMobile ? 24.0 : 32.0,
                        vertical: 16.0,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight - 200,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(height: isMobile ? 8 : 12),
                          
                          // Amount display
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Column(
                              children: [
                                if (_selectedCurrency == 'sats')
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      _formatDisplayAmount(),
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: isMobile ? 38 : 48,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: const [FontFeature.tabularFigures()],
                                        color: t.textPrimary,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  )
                                else
                                  // Display fiat amount with sats conversion side by side
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          _formatDisplayAmount(),
                                          maxLines: 1,
                                          style: TextStyle(
                                            fontSize: isMobile ? 38 : 48,
                                            fontWeight: FontWeight.w700,
                                            fontFeatures: const [FontFeature.tabularFigures()],
                                            color: t.textPrimary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Text(
                                        _isConverting
                                            ? '(${AppLocalizations.of(context)!.calculating_text}...)'
                                            : '(≈ ${SatsFormatter.formatWithUnit(_cachedSatsAmount)})',
                                        style: TextStyle(
                                          fontSize: isMobile ? 18 : 22,
                                          fontWeight: FontWeight.w400,
                                          fontFeatures: const [FontFeature.tabularFigures()],
                                          color: t.textPrimary.withValues(alpha: 0.7),
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                          
                          SizedBox(height: isMobile ? 12 : 20),
                          
                          // Numeric keypad
                          Flexible(
                            child: Container(
                              decoration: BoxDecoration(
                                color: t.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: t.outline,
                                  width: 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.1),
                                    blurRadius: 20,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Padding(
                                padding: EdgeInsets.all(isMobile ? 12.0 : 16.0),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(child: _buildNumberButton('1', () => _onNumberPressed('1'), isMobile, t)),
                                        SizedBox(width: isMobile ? 8 : 12),
                                        Expanded(child: _buildNumberButton('2', () => _onNumberPressed('2'), isMobile, t)),
                                        SizedBox(width: isMobile ? 8 : 12),
                                        Expanded(child: _buildNumberButton('3', () => _onNumberPressed('3'), isMobile, t)),
                                        SizedBox(width: isMobile ? 8 : 12),
                                        Expanded(child: _buildActionButton('⌫', _onDeletePressed, t, icon: Icons.backspace_outlined, isMobile: isMobile)),
                                      ],
                                    ),

                                    SizedBox(height: isMobile ? 8 : 12),

                                    Row(
                                      children: [
                                        Expanded(child: _buildNumberButton('4', () => _onNumberPressed('4'), isMobile, t)),
                                        SizedBox(width: isMobile ? 8 : 12),
                                        Expanded(child: _buildNumberButton('5', () => _onNumberPressed('5'), isMobile, t)),
                                        SizedBox(width: isMobile ? 8 : 12),
                                        Expanded(child: _buildNumberButton('6', () => _onNumberPressed('6'), isMobile, t)),
                                        SizedBox(width: isMobile ? 8 : 12),
                                        Expanded(child: _buildActionButton('00', () => _onZerosPressed('00'), t, isMobile: isMobile)),
                                      ],
                                    ),

                                    SizedBox(height: isMobile ? 8 : 12),

                                    Row(
                                      children: [
                                        Expanded(child: _buildNumberButton('7', () => _onNumberPressed('7'), isMobile, t)),
                                        SizedBox(width: isMobile ? 8 : 12),
                                        Expanded(child: _buildNumberButton('8', () => _onNumberPressed('8'), isMobile, t)),
                                        SizedBox(width: isMobile ? 8 : 12),
                                        Expanded(child: _buildNumberButton('9', () => _onNumberPressed('9'), isMobile, t)),
                                        SizedBox(width: isMobile ? 8 : 12),
                                        Expanded(child: _buildActionButton('000', () => _onZerosPressed('000'), t, isMobile: isMobile)),
                                      ],
                                    ),

                                    SizedBox(height: isMobile ? 8 : 12),

                                    Row(
                                      children: [
                                        Expanded(child: _buildActionButton('.', _onDecimalPressed, t, isMobile: isMobile)),
                                        SizedBox(width: isMobile ? 8 : 12),
                                        Expanded(child: _buildNumberButton('0', () => _onNumberPressed('0'), isMobile, t)),
                                        SizedBox(width: isMobile ? 8 : 12),
                                        Expanded(child: _buildActionButton('C', _onClearPressed, t, isMobile: isMobile)),
                                        SizedBox(width: isMobile ? 8 : 12),
                                        Expanded(child: _buildActionButton(_selectedCurrency, _toggleCurrency, t, isMobile: isMobile)),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          
                          const SizedBox(height: 16),

                          // Comment field (hidden for bolt11 - invoice has its own description)
                          if (widget.destinationType != 'bolt11')
                          Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: t.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: t.outline,
                                width: 1,
                              ),
                            ),
                            child: TextField(
                              key: const Key('comment_field'),
                              controller: _commentController,
                              focusNode: _commentFocusNode,
                              maxLines: 2,
                              maxLength: 150,
                              style: TextStyle(
                                color: t.textPrimary,
                                fontSize: 16,
                              ),
                              decoration: InputDecoration(
                                hintText: AppLocalizations.of(context)!.add_note_optional,
                                hintStyle: TextStyle(
                                  color: t.textPrimary.withValues(alpha: 0.6),
                                  fontSize: 16,
                                ),
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.all(16),
                                counterStyle: TextStyle(
                                  color: t.textTertiary,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                          
                          const SizedBox(height: 16),

                          if (widget.destinationType != 'bolt11')
                            SlideToPay(
                              label: isMobile
                                  ? AppLocalizations.of(context).slide_to_pay
                                  : AppLocalizations.of(context).send_amount_button(
                                      _selectedCurrency != 'sats'
                                          ? '${_formatDisplayAmount()}${_getConversionText()}'
                                          : _formatDisplayAmount(),
                                    ),
                              processingLabel:
                                  AppLocalizations.of(context).processing_text,
                              isLoading: _isProcessingPayment,
                              isDisabled: (double.tryParse(_amount) ?? 0) <= 0,
                              useButtonFallback: !isMobile,
                              onConfirm: _processPayment,
                            )
                          else
                            SizedBox(
                              width: double.infinity,
                              height: 64,
                              child: ElevatedButton(
                                onPressed: (double.tryParse(_amount) ?? 0) > 0 && !_isProcessingPayment
                                    ? _processPayment
                                    : null,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: (double.tryParse(_amount) ?? 0) > 0
                                      ? t.accentSolid
                                      : t.surface,
                                  foregroundColor: t.accentForeground,
                                  disabledBackgroundColor: _isProcessingPayment
                                      ? t.accentSolid
                                      : t.surface,
                                  disabledForegroundColor: _isProcessingPayment
                                      ? t.accentForeground
                                      : t.textPrimary.withValues(alpha: 0.4),
                                  elevation: (double.tryParse(_amount) ?? 0) > 0 ? 8 : 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: BorderSide(
                                      color: (double.tryParse(_amount) ?? 0) > 0
                                          ? t.accentSolid
                                          : t.outline,
                                      width: 1,
                                    ),
                                  ),
                                  shadowColor: (double.tryParse(_amount) ?? 0) > 0
                                      ? t.accentSolid.withValues(alpha: 0.3)
                                      : Colors.transparent,
                                ),
                                child: _isProcessingPayment
                                    ? Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              valueColor: AlwaysStoppedAnimation<Color>(t.accentForeground),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Text(
                                            AppLocalizations.of(context).processing_text.toUpperCase(),
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                              color: t.accentForeground,
                                            ),
                                          ),
                                        ],
                                      )
                                    : Text(
                                        AppLocalizations.of(context).continue_button,
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: (double.tryParse(_amount) ?? 0) > 0
                                              ? t.accentForeground
                                              : t.textPrimary.withValues(alpha: 0.4),
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                              ),
                            ),


                          // Compact loading indicator for exchange rates
                          if (_isLoadingRates) ...[
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      t.textPrimary.withValues(alpha: 0.6),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  AppLocalizations.of(context)!.loading_text,
                                  style: TextStyle(
                                    color: t.textPrimary.withValues(alpha: 0.6),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ] else ...[
                            const SizedBox(height: 8),
                          ],
                          
                          // Extra space for keyboard
                          const SizedBox(height: 60),
                        ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
        );
      },
    );
  }
}