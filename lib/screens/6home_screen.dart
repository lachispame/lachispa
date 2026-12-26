import 'package:flutter/material.dart';
import '../core/utils/sats_formatter.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:async';
import 'deposit_spark_controller.dart';
import '../core/utils/transaction_date_formatter.dart';
import '../models/transaction_info.dart';
import '../providers/auth_provider.dart';
import '../providers/wallet_provider.dart';
import '../providers/server_provider.dart';
import '../services/transaction_detector.dart';
import '../providers/currency_settings_provider.dart';
import '../providers/theme_provider.dart';
import '../services/app_info_service.dart';
import '../l10n/generated/app_localizations.dart';
import '../theme/app_tokens.dart';
import '../widgets/qr_scanner_widget.dart';
import '../widgets/transaction_detail_sheet.dart';
import '7history_screen.dart';
import '9receive_screen.dart';
import '10send_screen.dart';
import '14fixed_float_screen.dart';
import '17settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver, TickerProviderStateMixin {
  bool _walletsInitialized = false;
  bool _balanceVisible = true;
  bool _isInHistory = false;
  
  // Auto-refresh timer
  Timer? _autoRefreshTimer;
  bool _isRefreshing = false;
  
  // Currency toggle with new system
  int _currentCurrencyIndex = 0;
  
  // Currency conversion state management
  final Map<String, String> _conversionResults = {};
  final Set<String> _activeConversions = {};
  final Map<String, Future<String>?> _conversionFutures = {};
  
  // Transaction detector
  final TransactionDetector _transactionDetector = TransactionDetector();
  StreamSubscription? _sparkSubscription;

  // Recent activity preview
  WalletProvider? _walletProvider;
  List<TransactionInfo> _recentTransactions = const [];
  bool _recentLoading = true;
  bool _recentHasError = false;
  String? _recentTxWalletId;
  int _recentTxSeq = 0;
  
  // Staggered animations
  late AnimationController _staggerController;
  late AnimationController _flashController;
  late AnimationController _glowController;
  late final Ticker _sparkTicker;
  late AnimationController _celebrationController;
  late Animation<double> _headerAnimation;
  late Animation<double> _userInfoAnimation;
  late Animation<double> _balanceAnimation;
  late Animation<double> _buttonsAnimation;
  late Animation<double> _bottomNavAnimation;
  late Animation<double> _flashAnimation;
  late Animation<double> _glowAnimation;
  late Animation<double> _celebrationAnimation;
  
  // Spark effects system
  bool _showDepositSpark = false;
  Duration _lastSparkElapsed = Duration.zero;
  final DepositSparkController _depositSpark = DepositSparkController();
  
  // Interactive states
  bool _sendButtonPressed = false;
  bool _receiveButtonPressed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    
    _setupAnimations();
    _startAnimations();
    
    // Initialize after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeWallets();
      _attachWalletProvider();
      _loadRecentTransactions();
      _startAutoRefresh(); // Only starts when HomeScreen is active
      _initializeSparkEffect();
      _refreshServerVersion();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reactivate auto-refresh when returning to HomeScreen
    if (mounted) {
      _startAutoRefresh();
    }
  }

  @override
  void deactivate() {
    // Pause auto-refresh when navigating away from HomeScreen
    _stopAutoRefresh();
    super.deactivate();
  }
  
  void _setupAnimations() {
    // Staggered animation controller - 1600ms duration
    _staggerController = AnimationController(
      duration: const Duration(milliseconds: 1600),
      vsync: this,
    );
    
    // Spark ticker - vsync-driven only while a deposit spark is active
    _sparkTicker = createTicker(_onSparkTick);
    
    // Flash controller for currency change
    _flashController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    
    // Glow animation controller - 2000ms with reverse
    _glowController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    )..repeat(reverse: true);
    
    // Celebration animation controller - 600ms
    _celebrationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    
    // Header animation - Interval 0.0-0.2
    _headerAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _staggerController,
      curve: const Interval(0.0, 0.2, curve: Curves.easeOutCubic),
    ));
    
    // User info animation - Interval 0.125-0.325 (200ms delay)
    _userInfoAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _staggerController,
      curve: const Interval(0.125, 0.325, curve: Curves.easeOutCubic),
    ));
    
    // Balance animation - Interval 0.25-0.45 (400ms delay)
    _balanceAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _staggerController,
      curve: const Interval(0.25, 0.45, curve: Curves.easeOutCubic),
    ));
    
    // Buttons animation - Interval 0.375-0.575 (600ms delay)
    _buttonsAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _staggerController,
      curve: const Interval(0.375, 0.575, curve: Curves.easeOutCubic),
    ));
    
    // Bottom nav animation - Interval 0.5-0.7 (800ms delay)
    _bottomNavAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _staggerController,
      curve: const Interval(0.5, 0.7, curve: Curves.easeOutCubic),
    ));
    
    // Flash animation for currency change
    _flashAnimation = Tween<double>(begin: 1.0, end: 0.3).animate(
      CurvedAnimation(parent: _flashController, curve: Curves.easeInOut),
    );
    
    // Glow animation for title with variable blur 20-30px
    _glowAnimation = Tween<double>(
      begin: 0.3,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _glowController,
      curve: Curves.easeInOut,
    ));
    
    // Celebration animation for balance card
    _celebrationAnimation = Tween<double>(
      begin: 1.0,
      end: 1.05,
    ).animate(CurvedAnimation(
      parent: _celebrationController,
      curve: Curves.easeOut,
    ));
  }
  
  void _startAnimations() {
    _staggerController.forward();
  }
  
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _walletProvider?.removeListener(_onWalletProviderChanged);
    _autoRefreshTimer?.cancel();
    _staggerController.dispose();
    _flashController.dispose();
    _glowController.dispose();
    _sparkTicker.dispose();
    _celebrationController.dispose();
    _depositSpark.dispose();
    _sparkSubscription?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Handle auto-refresh according to app state
    if (state == AppLifecycleState.resumed) {
      _startAutoRefresh();
    } else if (state == AppLifecycleState.paused) {
      _stopAutoRefresh();
    }
  }

  // Initialize user wallets (optimized)
  void _initializeWallets() {
    if (_walletsInitialized) return;
    
    final authProvider = context.read<AuthProvider>();
    final walletProvider = context.read<WalletProvider>();
    
    if (authProvider.isLoggedIn && !walletProvider.isInitialized) {
      print('[HOME_SCREEN] Initializing wallets...');
      _walletsInitialized = true;
      
      // Initialize wallets immediately without waiting
      walletProvider.initializeWallets(
        serverUrl: authProvider.currentServer ?? '',
        authToken: authProvider.sessionData?.token ?? '',
        username: authProvider.sessionData?.username,
      ).then((_) {
        if (mounted) _showKeyRotationNotice();
      }).catchError((error) {
        print('[HOME_SCREEN] Error initializing wallets: $error');
        // Retry in 2 seconds if it fails
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted && !walletProvider.isInitialized) {
            _walletsInitialized = false;
            _initializeWallets();
          }
        });
      });
    }
  }

  // Reads the LNbits version once per session. Best effort: it never blocks
  // the UI and never surfaces an error.
  void _refreshServerVersion() {
    final session = context.read<AuthProvider>().sessionData;
    if (session == null ||
        session.token.isEmpty ||
        session.serverUrl.isEmpty) {
      return;
    }
    context.read<ServerProvider>().refreshServerVersion(
          serverUrl: session.serverUrl,
          authToken: session.token,
        );
  }

  // Auto-refresh every 5 seconds ONLY when HomeScreen is active
  // Automatically pauses when user navigates to other screens
  void _startAutoRefresh() {
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _refreshBalance(showFeedback: false);
    });
  }

  void _stopAutoRefresh() {
    _autoRefreshTimer?.cancel();
  }


  void _toggleBalanceVisibility() {
    setState(() {
      _balanceVisible = !_balanceVisible;
    });
  }

  // Refresh with visual feedback and deposit detection
  Future<void> _refreshBalance({
    bool showFeedback = false,
    bool reloadRecentOnDeposit = true,
  }) async {
    final authProvider = context.read<AuthProvider>();
    final walletProvider = context.read<WalletProvider>();
    
    if (!authProvider.isLoggedIn || _isRefreshing) return;
    
    if (showFeedback) {
      setState(() {
        _isRefreshing = true;
      });
    }
    
    final previousBalance = walletProvider.primaryBalance;
    
    try {
      await walletProvider.refreshPrimaryBalance(
        serverUrl: authProvider.currentServer ?? '',
      );
      if (mounted) _showKeyRotationNotice();

      // Check if there's a new deposit
      final newBalance = walletProvider.primaryBalance;
      if (newBalance > previousBalance) {
        final difference = newBalance - previousBalance;
        print('[HOME_SCREEN] New deposit detected! +$difference sats');
        
        // Activate celebration effects
        createDepositSpark();
        depositCelebration();
        
        // Notify transaction detector
        _transactionDetector.triggerDepositSpark(difference);

        // Show the new incoming payment in the recent activity preview.
        // Pull-to-refresh already reloads it in parallel, so it opts out to
        // avoid a duplicate request.
        if (reloadRecentOnDeposit) {
          unawaited(_loadRecentTransactions(force: true));
        }
        
        // Visual feedback
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  // White content on saturated status background; not a themable surface.
                  const Icon(Icons.check_circle, color: Colors.white),
                  const SizedBox(width: 8),
                  Text(
                    '${AppLocalizations.of(context)!.received_label}! ${SatsFormatter.formatSignedWithUnit(difference, isIncoming: true)}',
                  ),
                ],
              ),
              backgroundColor: context.tokens.statusHealthy.withValues(alpha: 0.9),
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (error) {
      print('[HOME_SCREEN] Error refrescando balance: $error');
    } finally {
      if (showFeedback && mounted) {
        setState(() {
          _isRefreshing = false;
        });
      }
    }
  }

  void _attachWalletProvider() {
    final walletProvider = context.read<WalletProvider>();
    if (identical(_walletProvider, walletProvider)) return;
    _walletProvider?.removeListener(_onWalletProviderChanged);
    _walletProvider = walletProvider;
    walletProvider.addListener(_onWalletProviderChanged);
  }

  /// Reloads the preview when the active wallet changes, so rows from the
  /// previous wallet never stay on screen.
  void _onWalletProviderChanged() {
    if (!mounted) return;
    final wallet = _walletProvider?.primaryWallet;
    if (wallet == null) {
      final loadingWallets = _walletProvider?.isLoading ?? false;
      if (_recentTxWalletId != null ||
          _recentTransactions.isNotEmpty ||
          _recentHasError ||
          _recentLoading != loadingWallets) {
        _recentTxSeq++;
        setState(() {
          _recentTxWalletId = null;
          _recentTransactions = const [];
          _recentHasError = false;
          _recentLoading = loadingWallets;
        });
      }
      return;
    }
    if (wallet.id != _recentTxWalletId) {
      _loadRecentTransactions();
    }
  }

  /// Loads up to five recent transactions for the active wallet.
  ///
  /// Responses (and errors) are discarded when they belong to a superseded
  /// request or to a wallet that is no longer active.
  Future<void> _loadRecentTransactions({
    bool force = false,
    bool showFailureFeedback = false,
  }) async {
    if (!mounted) return;
    final walletProvider = _walletProvider ?? context.read<WalletProvider>();
    final wallet = walletProvider.primaryWallet;

    if (wallet == null) {
      final loadingWallets = walletProvider.isLoading;
      if (_recentTxWalletId != null ||
          _recentTransactions.isNotEmpty ||
          _recentHasError ||
          _recentLoading != loadingWallets) {
        setState(() {
          _recentTxWalletId = null;
          _recentTransactions = const [];
          _recentHasError = false;
          _recentLoading = loadingWallets;
        });
      }
      return;
    }

    if (!force && _recentLoading && _recentTxWalletId == wallet.id) return;

    final walletChanged = _recentTxWalletId != wallet.id;
    final requestId = ++_recentTxSeq;
    final walletId = wallet.id;
    setState(() {
      _recentTxWalletId = walletId;
      if (walletChanged) {
        _recentTransactions = const [];
      }
      _recentLoading = true;
      _recentHasError = false;
    });

    try {
      final transactions = await walletProvider.getWalletTransactions(limit: 5);
      if (!_isCurrentRecentRequest(requestId, walletId)) return;
      setState(() {
        _recentTransactions = transactions.take(5).toList(growable: false);
        _recentLoading = false;
        _recentHasError = false;
      });
    } catch (error) {
      if (!_isCurrentRecentRequest(requestId, walletId)) return;
      final hadRows = _recentTransactions.isNotEmpty;
      setState(() {
        _recentLoading = false;
        _recentHasError = true;
      });
      if (showFailureFeedback && hadRows && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).recent_activity_error),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  bool _isCurrentRecentRequest(int requestId, String walletId) {
    if (!mounted) return false;
    if (requestId != _recentTxSeq) return false;
    if (_recentTxWalletId != walletId) return false;
    final activeWalletId = _walletProvider?.primaryWallet?.id;
    return activeWalletId == walletId;
  }

  /// Pull-to-refresh: updates the balance and the recent activity together,
  /// keeping the last known balance visible while it runs.
  Future<void> _handlePullToRefresh() async {
    await Future.wait<void>([
      _refreshBalance(reloadRecentOnDeposit: false),
      _loadRecentTransactions(force: true, showFailureFeedback: true),
    ]);
  }


  /// Explains an automatic recovery after the operator rotated wallet keys.
  void _showKeyRotationNotice() {
    final walletProvider = context.read<WalletProvider>();
    final notice = walletProvider.consumeKeyRotationNotice();
    if (notice == null || !mounted) return;

    final l10n = AppLocalizations.of(context)!;
    final recovered = notice == WalletKeyRotation.recovered;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              recovered ? Icons.key : Icons.lock_outline,
              color: Colors.white,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                recovered
                    ? l10n.wallet_key_rotation_recovered
                    : l10n.wallet_key_rotation_unrecoverable,
              ),
            ),
          ],
        ),
        backgroundColor: recovered
            ? context.tokens.statusHealthy.withValues(alpha: 0.9)
            : context.tokens.statusWarning,
        duration: Duration(seconds: recovered ? 6 : 10),
        action: recovered
            ? null
            : SnackBarAction(
                label: l10n.logout_option,
                textColor: Colors.white,
                onPressed: () async {
                  final authProvider = context.read<AuthProvider>();
                  await authProvider.logout();
                  walletProvider.reset();
                  if (mounted) {
                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      '/',
                      (route) => false,
                    );
                  }
                },
              ),
      ),
    );
  }

  // Cyclic denomination toggle with animation using new system
  void _toggleCurrency() {
    final currencyProvider = context.read<CurrencySettingsProvider>();
    final displaySequence = currencyProvider.displaySequence;
    
    if (displaySequence.isEmpty) {
      // No currencies available (server failed) - stay in sats
      print('[HOME_SCREEN] No currencies available, staying in sats mode');
      return;
    }
    
    if (displaySequence.length == 1) {
      // Only sats available - no toggle needed
      print('[HOME_SCREEN] Only sats available, no toggle needed');
      return;
    }
    
    _flashController.forward().then((_) {
      setState(() {
        _currentCurrencyIndex = (_currentCurrencyIndex + 1) % displaySequence.length;
        // Clear conversion cache when currency changes
        _conversionResults.clear();
        _activeConversions.clear();
        _conversionFutures.clear();
      });
      _flashController.reverse();
      
      print('[HOME_SCREEN] Toggled to currency: ${displaySequence[_currentCurrencyIndex]}');
    });
  }

  // Format main balance according to selected currency using new system
  String _formatMainBalanceSync(int balanceSats, CurrencySettingsProvider currencyProvider) {
    final displaySequence = currencyProvider.displaySequence;
    
    if (displaySequence.isEmpty) {
      // Server failed - show only sats
      return _balanceVisible ? '$balanceSats sats' : '••• sats';
    }
    
    final currency = displaySequence[_currentCurrencyIndex];
    
    if (!_balanceVisible) {
      return currency == 'sats' ? '••• sats' : '••• $currency';
    }
    
    if (currency == 'sats') {
      return '$balanceSats sats';
    }
    
    // For fiat currencies, we'll use FutureBuilder in the UI
    // This function is just for the loading state
    return AppLocalizations.of(context)!.calculating_text ?? 'Loading...';
  }

  // Format secondary balance (sats) to show below when not in sats using new system
  String? _formatSecondaryBalance(int balanceSats, CurrencySettingsProvider currencyProvider) {
    if (!_balanceVisible) return null;
    
    final displaySequence = currencyProvider.displaySequence;
    if (displaySequence.isEmpty) return null;
    
    final currency = displaySequence[_currentCurrencyIndex];
    
    // Only show sats below when we're in another currency
    if (currency == 'sats') {
      return null;
    }
    
    return SatsFormatter.formatWithUnit(balanceSats);
  }

  /// Determines balance font size based on selected currency using new system
  double _getBalanceFontSize(bool isMobile, CurrencySettingsProvider currencyProvider) {
    final displaySequence = currencyProvider.displaySequence;
    if (displaySequence.isEmpty) {
      return isMobile ? 36 : 42; // Default to sats size
    }
    
    final currency = displaySequence[_currentCurrencyIndex];
    
    // For sats, use normal size
    if (currency == 'sats') {
      return isMobile ? 36 : 42;
    }
    
    // For fiat currencies, use smaller size
    return isMobile ? 28 : 34;
  }

  /// Build balance display widget (main + optional secondary balance)
  Widget _buildBalanceDisplay(String mainBalance, String? secondaryBalance, bool isMobile, CurrencySettingsProvider currencyProvider) {
    return Column(
      key: ValueKey('${_currentCurrencyIndex}_${DateTime.now().millisecondsSinceEpoch}'),
      children: [
        // Main balance
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            mainBalance,
            maxLines: 1,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: _getBalanceFontSize(isMobile, currencyProvider),
              fontWeight: FontWeight.bold,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: context.read<ThemeProvider>().current == AppTheme.pizzaday
                  ? context.tokens.accentSolid
                  : context.tokens.textPrimary,
            ),
          ),
        ),
        // Secondary balance (sats) when not in sats mode
        if (secondaryBalance != null) ...[
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              secondaryBalance,
              maxLines: 1,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: isMobile ? 16 : 18,
                fontWeight: FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: context.tokens.textPrimary.withValues(alpha: 0.7),
              ),
            ),
          ),
        ],
      ],
    );
  }


  // Initialize spark effects system
  void _initializeSparkEffect() {
    _sparkSubscription = _transactionDetector.sparkTriggerStream.listen((shouldTrigger) {
      if (shouldTrigger && mounted) {
        print('[HOME_SCREEN] Transaction event detected!');
        createDepositSpark();
      }
    });
  }

  void _showTransactionHistory(BuildContext context) {
    setState(() {
      _isInHistory = true;
    });
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const HistoryScreen(),
      ),
    ).then((_) {
      // Reset state when returning from history
      if (mounted) {
        setState(() {
          _isInHistory = false;
        });
      }
    });
  }

  void _openWalletSelector() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => _buildWalletSelectorSheet(),
    );
  }

  void _goToSend(BuildContext context) {
    // Loading state with visual feedback
    setState(() => _sendButtonPressed = true);
    
    // Actual navigation to send screen
    Future.delayed(const Duration(milliseconds: 150), () {
      if (mounted) {
        setState(() => _sendButtonPressed = false);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const SendScreen(),
          ),
        ).then((_) {
          if (mounted) _loadRecentTransactions(force: true);
        });
      }
    });
  }

  void _goToReceive(BuildContext context) {
    // Loading state with visual feedback
    setState(() => _receiveButtonPressed = true);
    
    // Actual navigation to receive screen
    Future.delayed(const Duration(milliseconds: 150), () {
      if (mounted) {
        setState(() => _receiveButtonPressed = false);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const ReceiveScreen(),
          ),
        ).then((_) {
          if (mounted) _loadRecentTransactions(force: true);
        });
      }
    });
  }


  
  // Create celebration sparks for deposits
  void createDepositSpark() {
    if (!mounted) return;

    print('[HOME_SCREEN] Activating deposit spark!');
    final isPizzaDay = context.read<ThemeProvider>().current == AppTheme.pizzaday;

    _depositSpark.start(
      screenSize: MediaQuery.of(context).size,
      isPizzaDay: isPizzaDay,
      onTimeout: _stopDepositSpark,
    );

    if (!_sparkTicker.isActive) {
      _lastSparkElapsed = Duration.zero;
      _sparkTicker.start();
    }

    if (!_showDepositSpark) {
      setState(() {
        _showDepositSpark = true;
      });
    }

    // Activate deposit celebration
    depositCelebration();
  }

  // Celebration animation for deposits
  void depositCelebration() {
    if (!mounted) return;

    // Balance card scale animation: 1.0 → 1.05 → 1.0
    _celebrationController.reset();
    _celebrationController.forward().then((_) {
      if (mounted) {
        _celebrationController.reverse();
      }
    });
  }

  void _onSparkTick(Duration elapsed) {
    final dt = elapsed - _lastSparkElapsed;
    _lastSparkElapsed = elapsed;
    if (!_depositSpark.tick(dt)) {
      _stopDepositSpark();
    }
  }

  void _stopDepositSpark() {
    if (_sparkTicker.isActive) {
      _sparkTicker.stop();
    }
    _lastSparkElapsed = Duration.zero;
    if (mounted && _showDepositSpark) {
      setState(() {
        _showDepositSpark = false;
      });
    }
  }
  
  void _openQrScanner() {
    var handled = false;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (scannerContext) => QRScannerWidget(
          onScanned: (String scannedData) {
            if (handled) return;
            handled = true;
            final payload = scannedData.trim();
            Navigator.pop(scannerContext);
            if (!mounted || payload.isEmpty) return;
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => SendScreen(initialPaymentData: payload),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Get stable future for currency conversion
  Future<String> _getStableConversionFuture(
    int sats,
    String currency,
    CurrencySettingsProvider currencyProvider,
    AuthProvider authProvider,
  ) {
    final key = '${sats}_$currency';
    
    // Return existing future if available
    if (_conversionFutures[key] != null) {
      return _conversionFutures[key]!;
    }
    
    // Create new future and cache it
    final future = _performConversion(sats, currency, currencyProvider, authProvider);
    _conversionFutures[key] = future;
    return future;
  }

  /// Perform the actual conversion using CurrencyProvider
  Future<String> _performConversion(
    int sats, 
    String currency, 
    CurrencySettingsProvider currencyProvider,
    AuthProvider authProvider,
  ) async {
    final key = '${sats}_$currency';
    
    // Return cached result if available
    if (_conversionResults.containsKey(key)) {
      print('[HOME_SCREEN] Using cached result for $currency: ${_conversionResults[key]}');
      return _conversionResults[key]!;
    }
    
    // Prevent multiple concurrent calls for same conversion
    if (_activeConversions.contains(key)) {
      print('[HOME_SCREEN] Conversion already in progress for $currency');
      // Wait a bit for the active conversion to complete
      for (int i = 0; i < 10; i++) {
        await Future.delayed(const Duration(milliseconds: 100));
        if (_conversionResults.containsKey(key)) {
          return _conversionResults[key]!;
        }
      }
      return '--';
    }
    
    _activeConversions.add(key);
    
    try {
      print('[HOME_SCREEN] Starting conversion: $sats sats to $currency');
      
      // Use the proper CurrencySettingsProvider method that handles all API logic
      final result = await currencyProvider.convertSatsToFiat(sats, currency)
          .timeout(
        const Duration(seconds: 10), // Reasonable timeout for API calls
        onTimeout: () {
          print('[HOME_SCREEN] Provider conversion timeout for $currency');
          return '--';
        },
      );
      
      _conversionResults[key] = result;
      print('[HOME_SCREEN] Conversion completed for $currency: $result');
      return result;
      
    } catch (e) {
      print('[HOME_SCREEN] Conversion failed for $currency: $e');
      _conversionResults[key] = '--';
      return '--';
    } finally {
      _activeConversions.remove(key);
    }
  }
  

  @override
  Widget build(BuildContext context) {
    // Determine if it's mobile
    final isMobile = MediaQuery.of(context).size.width < 600;

    return Consumer3<AuthProvider, WalletProvider, CurrencySettingsProvider>(
      builder: (context, authProvider, walletProvider, currencyProvider, child) {
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Container(
            decoration: BoxDecoration(gradient: context.tokens.backgroundGradient),
            child: Column(
              children: [
                // Main content
                Expanded(
                  child: Stack(
                    children: [
                      if (context.read<ThemeProvider>().current == AppTheme.pizzaday)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(painter: _PizzaDoughPainter()),
                          ),
                        ),
                      if (context.read<ThemeProvider>().current == AppTheme.pizzaday)
                        _buildPizzaEmojiBackground(),
                      SafeArea(
                        child: Column(
                          children: [
                            // Animated header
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
                                    child: _buildHeader(context),
                                  ),
                                );
                              },
                            ),
                            
                            // Animated user information
                            AnimatedBuilder(
                              animation: _userInfoAnimation,
                              builder: (context, child) {
                                return SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0, 0.3),
                                    end: Offset.zero,
                                  ).animate(_userInfoAnimation),
                                  child: FadeTransition(
                                    opacity: _userInfoAnimation,
                                    child: _buildUserInfo(),
                                  ),
                                );
                              },
                            ),
                            
                            // Main content
                            Expanded(
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  return RefreshIndicator(
                                    onRefresh: _handlePullToRefresh,
                                    color: context.tokens.accentSolid,
                                    backgroundColor: context.tokens.surface,
                                    child: SingleChildScrollView(
                                      physics:
                                          const AlwaysScrollableScrollPhysics(),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 24,
                                      ),
                                      child: ConstrainedBox(
                                        constraints: BoxConstraints(
                                          minHeight: constraints.maxHeight,
                                        ),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            // Animated balance card
                                            AnimatedBuilder(
                                              animation: _balanceAnimation,
                                              builder: (context, child) {
                                                return SlideTransition(
                                                  position: Tween<Offset>(
                                                    begin: const Offset(0, 0.3),
                                                    end: Offset.zero,
                                                  ).animate(_balanceAnimation),
                                                  child: FadeTransition(
                                                    opacity: _balanceAnimation,
                                                    child: _buildBalanceCard(
                                                      context,
                                                      isMobile,
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),

                                            const SizedBox(height: 32),

                                            // Animated action buttons
                                            AnimatedBuilder(
                                              animation: _buttonsAnimation,
                                              builder: (context, child) {
                                                return SlideTransition(
                                                  position: Tween<Offset>(
                                                    begin: const Offset(0, 0.3),
                                                    end: Offset.zero,
                                                  ).animate(_buttonsAnimation),
                                                  child: FadeTransition(
                                                    opacity: _buttonsAnimation,
                                                    child: _buildActionButtons(
                                                      context,
                                                      isMobile,
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),

                                            const SizedBox(height: 32),

                                            // Recent activity preview
                                            AnimatedBuilder(
                                              animation: _bottomNavAnimation,
                                              builder: (context, child) {
                                                return SlideTransition(
                                                  position: Tween<Offset>(
                                                    begin: const Offset(0, 0.3),
                                                    end: Offset.zero,
                                                  ).animate(_bottomNavAnimation),
                                                  child: FadeTransition(
                                                    opacity: _bottomNavAnimation,
                                                    child:
                                                        _buildRecentActivity(
                                                      context,
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),

                                            const SizedBox(height: 24),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
          
                      // Particle system with z-index 100 (overlay)
                      if (_showDepositSpark &&
                          context.read<ThemeProvider>().current != AppTheme.pizzaday)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: SparkPainter(
                                _depositSpark.particles,
                                repaint: _depositSpark,
                              ),
                              size: Size.infinite,
                              willChange: true,
                            ),
                          ),
                        ),
                      if (_showDepositSpark &&
                          context.read<ThemeProvider>().current == AppTheme.pizzaday)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: AnimatedBuilder(
                              animation: _depositSpark,
                              builder: (context, child) {
                                return Stack(
                                  children: _depositSpark.pizzaParticles
                                      .map((p) => Positioned(
                                            left: p.x - p.size / 2,
                                            top: p.y - p.size / 2,
                                            child: Opacity(
                                              opacity: p.opacity.clamp(0.0, 1.0),
                                              child: Text(
                                                '🍕',
                                                style: TextStyle(fontSize: p.size),
                                              ),
                                            ),
                                          ))
                                      .toList(),
                                );
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              
                // Fixed history button at the bottom
                SafeArea(
                  top: false,
                  child: AnimatedBuilder(
                    animation: _bottomNavAnimation,
                    builder: (context, child) {
                      return SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.3),
                          end: Offset.zero,
                        ).animate(_bottomNavAnimation),
                        child: FadeTransition(
                          opacity: _bottomNavAnimation,
                          child: _buildHistoryButton(context),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          // Navigation drawer
          drawer: _buildDrawer(context, authProvider, walletProvider),
        );
      },
    );
  }
  
  static const _toppingEmojis = ['🍄', '🍅', '🍍', '🥩', '🥓', '🫑', '🧅', '🫒'];

  Widget _buildPizzaEmojiBackground() {
    final toppings = [
      (left: 12.0,  right: null, top: 60.0,  size: 40.0, angle: -0.3, i: 0),
      (left: null,  right: 18.0, top: 140.0, size: 34.0, angle: 0.9,  i: 1),
      (left: 55.0,  right: null, top: 290.0, size: 38.0, angle: -1.1, i: 2),
      (left: null,  right: 40.0, top: 380.0, size: 32.0, angle: 0.4,  i: 3),
      (left: 8.0,   right: null, top: 500.0, size: 42.0, angle: 1.4,  i: 4),
      (left: null,  right: 15.0, top: 590.0, size: 36.0, angle: -0.7, i: 5),
      (left: 110.0, right: null, top: 175.0, size: 30.0, angle: 1.0,  i: 6),
      (left: null,  right: 90.0, top: 465.0, size: 34.0, angle: -1.5, i: 7),
      (left: 70.0,  right: null, top: 690.0, size: 38.0, angle: 0.2,  i: 0),
      (left: null,  right: 60.0, top: 740.0, size: 30.0, angle: -0.5, i: 1),
      (left: 30.0,  right: null, top: 830.0, size: 36.0, angle: 0.7,  i: 2),
      (left: null,  right: 35.0, top: 250.0, size: 32.0, angle: -0.9, i: 3),
    ];
    return IgnorePointer(
      child: Opacity(
        opacity: 0.22,
        child: Stack(
          fit: StackFit.expand,
          children: toppings.map((t) => Positioned(
            left: t.left,
            right: t.right,
            top: t.top,
            child: Transform.rotate(
              angle: t.angle,
              child: Text(
                _toppingEmojis[t.i % _toppingEmojis.length],
                style: TextStyle(fontSize: t.size),
              ),
            ),
          )).toList(),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
      child: Row(
        children: [
          // Menu button with glassmorphism
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: context.tokens.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: context.tokens.outline,
                width: 1,
              ),
            ),
            child: IconButton(
              icon: Icon(
                Icons.menu,
                color: context.tokens.textPrimary,
                size: 24,
              ),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          ),
          
          const Spacer(),
          
          // 'LaChispa' title with animated glow (20-30px variable blur)
          AnimatedBuilder(
            animation: _glowAnimation,
            builder: (context, child) {
              return Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'LaChispa',
                  style: TextStyle(
                                        fontSize: 40,
                    fontWeight: FontWeight.bold,
                    color: context.tokens.textPrimary,
                  shadows: [
                    Shadow(
                      offset: const Offset(0, 0),
                      blurRadius: 20 + (10 * _glowAnimation.value), // 20-30px blur
                      color: context.tokens.accentSolid.withValues(
                        alpha: 0.3 + (0.4 * _glowAnimation.value), // More intensity
                      ),
                    ),
                    Shadow(
                      offset: const Offset(0, 0),
                      blurRadius: 10 + (5 * _glowAnimation.value), // Glow adicional
                      color: context.tokens.accentSolid.withValues(
                        alpha: 0.2 + (0.3 * _glowAnimation.value),
                      ),
                    ),
                  ],
                ),
                ),
              );
            },
          ),
          
          const Spacer(),
          
          // Direct QR scanner button
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: context.tokens.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: context.tokens.outline,
                width: 1,
              ),
            ),
            child: IconButton(
              tooltip: AppLocalizations.of(context).qr_scanner_title,
              icon: Icon(
                Icons.qr_code_scanner,
                color: context.tokens.textPrimary,
                size: 24,
              ),
              onPressed: _openQrScanner,
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildUserInfo() {
    return Consumer2<AuthProvider, WalletProvider>(
      builder: (context, authProvider, walletProvider, child) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              if (walletProvider.primaryWallet != null) ...[
                GestureDetector(
                  onTap: () => _openWalletSelector(),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: context.tokens.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: context.tokens.outline,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.account_balance_wallet,
                          size: 14,
                          color: context.tokens.textPrimary.withValues(alpha: 0.7),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          walletProvider.primaryWallet!.name,
                          style: TextStyle(
                                                        fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: context.tokens.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.keyboard_arrow_down,
                          size: 16,
                          color: context.tokens.textPrimary.withValues(alpha: 0.7),
                        ),
                      ],
                    ),
                  ),
                ),
              ] else if (walletProvider.isLoading) ...[
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 1,
                        valueColor: AlwaysStoppedAnimation<Color>(context.tokens.textPrimary.withValues(alpha: 0.7)),
                      ),
                    ),
                    SizedBox(width: 8),
                    Text(
                      AppLocalizations.of(context)!.loading_text,
                      style: TextStyle(
                                                fontSize: 12,
                        color: context.tokens.textPrimary.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  String _extractDomain(String url) {
    try {
      Uri uri = Uri.parse(url);
      return uri.host;
    } catch (e) {
      return url.replaceAll('https://', '').replaceAll('http://', '');
    }
  }
  
  Widget _buildBalanceCard(BuildContext context, bool isMobile) {
    return Center(
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxWidth: 400),
        child: AnimatedBuilder(
          animation: _celebrationAnimation,
          builder: (context, child) {
            return Transform.scale(
              scale: _celebrationAnimation.value,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 32,
                ),
                decoration: BoxDecoration(
                  color: context.tokens.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: context.tokens.outline,
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Text(
                      AppLocalizations.of(context)!.balance_label,
                      style: TextStyle(
                                                fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: context.tokens.textPrimary.withValues(alpha: 0.8),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Expanded(
                          child: AnimatedBuilder(
                            animation: _flashAnimation,
                            builder: (context, child) {
                              return Opacity(
                                opacity: _isRefreshing ? 0.5 : _flashAnimation.value,
                                child: GestureDetector(
                                  onTap: _toggleCurrency,
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 300),
                                    child: Consumer2<WalletProvider, CurrencySettingsProvider>(
                                      builder: (context, walletProvider, currencyProvider, child) {
                                        final balance = walletProvider.primaryBalance;
                                        final displaySequence = currencyProvider.displaySequence;
                                        
                                        // Show balance with new system
                                        if (walletProvider.primaryWallet == null) {
                                          final mainBalance = walletProvider.isLoading
                                              ? (AppLocalizations.of(context)!.loading_text ?? 'Loading...')
                                              : '0 sats';
                                          return _buildBalanceDisplay(mainBalance, null, isMobile, currencyProvider);
                                        }
                                        
                                        // Server failed or no currencies - show only sats
                                        if (displaySequence.isEmpty) {
                                          final mainBalance = _balanceVisible
                                              ? SatsFormatter.formatWithUnit(balance)
                                              : '••• sats';
                                          return _buildBalanceDisplay(mainBalance, null, isMobile, currencyProvider);
                                        }
                                        
                                        final currency = displaySequence[_currentCurrencyIndex];
                                        
                                        // Sats mode
                                        if (currency == 'sats') {
                                          final mainBalance = _balanceVisible
                                              ? SatsFormatter.formatWithUnit(balance)
                                              : '••• sats';
                                          return _buildBalanceDisplay(mainBalance, null, isMobile, currencyProvider);
                                        }
                                        
                                        // Fiat mode - use FutureBuilder for conversion with stable future
                                        return FutureBuilder<String>(
                                          future: _getStableConversionFuture(balance, currency, currencyProvider, context.read<AuthProvider>()),
                                          builder: (context, snapshot) {
                                            String mainBalance;
                                            
                                            if (!_balanceVisible) {
                                              mainBalance = '••• $currency';
                                            } else if (snapshot.connectionState == ConnectionState.waiting) {
                                              // Still loading
                                              mainBalance = AppLocalizations.of(context)!.calculating_text ?? 'Calculando...';
                                            } else if (snapshot.hasError) {
                                              // Show error message instead of resetting
                                              print('[HOME_SCREEN] Currency conversion error for $currency: ${snapshot.error}');
                                              mainBalance = _balanceVisible ? 'Error $currency' : '••• $currency';
                                            } else if (snapshot.hasData) {
                                              final value = snapshot.data!;
                                              if (value == '--') {
                                                // Show error message instead of resetting
                                                print('[HOME_SCREEN] Currency conversion failed for $currency');
                                                mainBalance = _balanceVisible ? 'Error $currency' : '••• $currency';
                                              } else {
                                                // Successful conversion - use currency code format
                                                mainBalance = '$currency $value';
                                              }
                                            } else {
                                              // Fallback case
                                              print('[HOME_SCREEN] FutureBuilder in unexpected state for $currency');
                                              mainBalance = _balanceVisible
                                                  ? SatsFormatter.formatWithUnit(balance)
                                                  : '••• sats';
                                            }
                                            
                                            final secondaryBalance = _formatSecondaryBalance(balance, currencyProvider);
                                            return _buildBalanceDisplay(mainBalance, secondaryBalance, isMobile, currencyProvider);
                                          },
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 16),
                        // Balance visibility toggle
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          decoration: BoxDecoration(
                            color: context.tokens.surface,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: IconButton(
                            icon: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 200),
                              child: Icon(
                                _balanceVisible
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                                key: ValueKey(_balanceVisible),
                                color: context.tokens.textSecondary,
                                size: 24,
                              ),
                            ),
                            onPressed: _toggleBalanceVisibility,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
  
  Widget _buildActionButtons(BuildContext context, bool isMobile) {
    return Center(
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxWidth: 400),
        child: Row(
          children: [
            // Send button with interactive states
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                height: 56,
                transform: Matrix4.identity()
                  ..scale(_sendButtonPressed ? 0.95 : 1.0),
                decoration: BoxDecoration(
                  gradient: context.tokens.accentGradient,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: context.tokens.accentSolid.withValues(
                        alpha: _sendButtonPressed ? 0.5 : 0.3,
                      ),
                      blurRadius: _sendButtonPressed ? 8 : 12,
                      offset: Offset(0, _sendButtonPressed ? 3 : 6),
                    ),
                    BoxShadow(
                      color: context.tokens.ctaShadow,
                      blurRadius: _sendButtonPressed ? 6 : 10,
                      offset: Offset(0, _sendButtonPressed ? 2 : 4),
                    ),
                  ],
                ),
                child: GestureDetector(
                  onTapDown: (_) => setState(() => _sendButtonPressed = true),
                  onTapUp: (_) => setState(() => _sendButtonPressed = false),
                  onTapCancel: () => setState(() => _sendButtonPressed = false),
                  onTap: () => _goToSend(context),
                  child: Container(
                    width: double.infinity,
                    height: 56,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          AppLocalizations.of(context)!.send_button,
                          style: TextStyle(
                                                        fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: context.tokens.accentForeground,
                          ),
                        ),
                        SizedBox(width: 8),
                        Icon(
                          Icons.north_east,
                          color: context.tokens.accentForeground,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            // Receive button with interactive states
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                height: 56,
                transform: Matrix4.identity()
                  ..scale(_receiveButtonPressed ? 0.95 : 1.0),
                decoration: BoxDecoration(
                  color: _receiveButtonPressed
                      ? context.tokens.outline
                      : context.tokens.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: context.tokens.outlineStrong,
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: context.tokens.ctaShadow,
                      blurRadius: _receiveButtonPressed ? 6 : 10,
                      offset: Offset(0, _receiveButtonPressed ? 2 : 4),
                    ),
                  ],
                ),
                child: GestureDetector(
                  onTapDown: (_) => setState(() => _receiveButtonPressed = true),
                  onTapUp: (_) => setState(() => _receiveButtonPressed = false),
                  onTapCancel: () => setState(() => _receiveButtonPressed = false),
                  onTap: () => _goToReceive(context),
                  child: Container(
                    width: double.infinity,
                    height: 56,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.south_east,
                          color: context.tokens.textPrimary,
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Text(
                          AppLocalizations.of(context)!.receive_button,
                          style: TextStyle(
                                                        fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: context.tokens.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildRecentActivity(BuildContext context) {
    final t = context.tokens;
    final l = AppLocalizations.of(context);
    final hasRows = _recentTransactions.isNotEmpty;
    final showInitialLoading = _recentLoading && !hasRows;
    final showError = !_recentLoading && _recentHasError;
    final showEmpty = !_recentLoading && !_recentHasError && !hasRows;

    return Center(
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxWidth: 400),
        child: Material(
          color: t.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: t.outline),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l.recent_activity_title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: t.textPrimary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => _showTransactionHistory(context),
                  style: TextButton.styleFrom(
                    foregroundColor: t.accentBright,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(48, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    l.see_all_button,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (showInitialLoading)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(t.accentSolid),
                    ),
                  ),
                ),
              )
            else ...[
              if (showError)
                Row(
                  children: [
                    Icon(
                      Icons.cloud_off_outlined,
                      color: t.statusUnhealthy,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l.recent_activity_error,
                        style: TextStyle(
                          color: t.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _loadRecentTransactions(force: true),
                      style: TextButton.styleFrom(
                        foregroundColor: t.accentBright,
                        minimumSize: const Size(48, 36),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        l.retry_button,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              if (showError && hasRows) const SizedBox(height: 4),
              if (hasRows)
                ..._recentTransactions.map(
                  (transaction) =>
                      _buildRecentTransactionRow(context, transaction, t),
                )
              else if (showEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    children: [
                      Icon(
                        Icons.receipt_long,
                        color: t.textPrimary.withValues(alpha: 0.4),
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l.recent_activity_empty,
                          style: TextStyle(
                            color: t.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRecentTransactionRow(
    BuildContext context,
    TransactionInfo transaction,
    AppTokens t,
  ) {
    final l = AppLocalizations.of(context);
    final iconColor = transactionColorFor(transaction, t);
    final trimmedMemo = transaction.displayMemo.trim();
    final memo = trimmedMemo.isEmpty ? l.no_description_text : trimmedMemo;

    return InkWell(
      onTap: () => showTransactionDetailsSheet(context, transaction),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                transactionIconFor(transaction),
                color: iconColor,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    memo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          formatTransactionDate(context, transaction.timestamp),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      if (transaction.isPending) ...[
                        const SizedBox(width: 6),
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: t.statusWarning,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          l.pending_label,
                          style: TextStyle(
                            color: t.statusWarning,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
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
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (transaction.fiatAmount != null &&
                    transaction.fiatCurrency != null)
                  Text(
                    '${transaction.type == TransactionType.incoming ? '+' : '-'}${transaction.fiatAmount!.toStringAsFixed(2)} ${transaction.fiatCurrency}',
                    style: TextStyle(
                      color: iconColor.withValues(alpha: 0.8),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWalletSelectorSheet() {
    return Consumer<WalletProvider>(
      builder: (context, walletProvider, child) {
        return Container(
          decoration: BoxDecoration(
            color: context.tokens.dialogBackground,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(24),
                child: Row(
                  children: [
                    Icon(
                      Icons.account_balance_wallet,
                      color: context.tokens.textPrimary,
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      AppLocalizations.of(context)!.wallet_title,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: context.tokens.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(
                        Icons.close,
                        color: context.tokens.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              
              // Wallets List
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  itemCount: walletProvider.wallets.length,
                  itemBuilder: (context, index) {
                    final wallet = walletProvider.wallets[index];
                    final isSelected = walletProvider.primaryWallet?.id == wallet.id;
                    
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: isSelected 
                            ? context.tokens.accentSolid.withValues(alpha: 0.3)
                            : context.tokens.inputFill,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected 
                              ? context.tokens.accentSolid
                              : context.tokens.outline,
                        ),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(16),
                        leading: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: isSelected 
                                ? context.tokens.accentSolid.withValues(alpha: 0.3)
                                : context.tokens.outline,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.account_balance_wallet,
                            color: isSelected ? context.tokens.accentBright : context.tokens.textPrimary.withValues(alpha: 0.7),
                            size: 24,
                          ),
                        ),
                        title: Text(
                          wallet.name,
                          style: TextStyle(
                            color: context.tokens.textPrimary,
                            fontSize: 16,
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                          ),
                        ),
                        subtitle: Text(
                          SatsFormatter.formatWithUnit(wallet.balanceSats),
                          style: TextStyle(
                            color: isSelected ? context.tokens.textAccent : context.tokens.textPrimary.withValues(alpha: 0.7),
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        trailing: isSelected
                            ? Icon(
                                Icons.check_circle,
                                color: context.tokens.accentBright,
                                size: 24,
                              )
                            : null,
                        onTap: () {
                          walletProvider.setPrimaryWallet(wallet);
                          Navigator.pop(context);
                          
                          // Show feedback
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('${AppLocalizations.of(context)!.wallet_title} "${wallet.name}" seleccionada'),
                              backgroundColor: context.tokens.accentSolid,
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
              
              // Info Section
              Container(
                margin: const EdgeInsets.all(24),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.tokens.inputFill,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: context.tokens.outline,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: context.tokens.accentBright,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppLocalizations.of(context)!.create_new_wallet_title,
                          style: TextStyle(
                            color: context.tokens.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppLocalizations.of(context)!.create_wallet_short_description,
                      style: TextStyle(
                        color: context.tokens.textPrimary.withValues(alpha: 0.7),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _showWalletCreationInfo();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: context.tokens.accentSolid,
                          foregroundColor: context.tokens.accentForeground,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        child: Text(
                          AppLocalizations.of(context)!.server_settings_title,
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showWalletCreationInfo() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.tokens.dialogBackground,
        title: Row(
          children: [
            Icon(
              Icons.add_circle_outline,
              color: context.tokens.accentBright,
            ),
            SizedBox(width: 8),
            Text(
              AppLocalizations.of(context)!.create_new_wallet_title,
              style: TextStyle(color: context.tokens.textPrimary),
            ),
          ],
        ),
        content: Text(
          AppLocalizations.of(context)!.create_wallet_detailed_instructions,
          style: TextStyle(
            color: context.tokens.textPrimary.withValues(alpha: 0.7),
            fontSize: 14,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              AppLocalizations.of(context)!.cancel_button,
              style: TextStyle(color: context.tokens.textAccent),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryButton(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(24), // Margin according to style guide
      child: Container(
        height: 56, // Standard button height
        decoration: BoxDecoration(
          color: context.tokens.surface, // Glassmorphism
          borderRadius: BorderRadius.circular(16), // Standard border radius
          border: Border.all(
            color: context.tokens.outline,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _showTransactionHistory(context),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.history,
                  color: _isInHistory ? context.tokens.accentBright : context.tokens.textPrimary,
                  size: 20, // Icon size according to guide
                ),
                const SizedBox(width: 12),
                Text(
                  AppLocalizations.of(context)!.history_title,
                  style: TextStyle(
                                        fontSize: 16,
                    fontWeight: FontWeight.w500, // Weight for secondary buttons
                    color: _isInHistory ? context.tokens.textAccent : context.tokens.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDrawer(BuildContext context, AuthProvider authProvider, WalletProvider walletProvider) {
    return Drawer(
      backgroundColor: context.tokens.dialogBackground,
      child: Container(
        decoration: BoxDecoration(gradient: context.tokens.backgroundGradient),
        child: SafeArea(
          child: Column(
            children: [
              // Drawer header
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Avatar and username
                    Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: context.tokens.accentSolid,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            Icons.person,
                            color: context.tokens.textPrimary,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                authProvider.currentUser ?? 'User',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: context.tokens.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _extractDomain(authProvider.currentServer ?? ''),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: context.tokens.textPrimary.withValues(alpha: 0.7),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Current wallet information
                    if (walletProvider.primaryWallet != null)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: context.tokens.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: context.tokens.outline,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.account_balance_wallet,
                              color: context.tokens.accentBright,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    walletProvider.primaryWallet!.name,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: context.tokens.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    SatsFormatter.formatWithUnit(
                                      walletProvider.primaryWallet!.balanceSats,
                                    ),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: context.tokens.textAccent,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),

              // Menu options
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    
                    _buildDrawerItem(
                      icon: Icons.settings,
                      title: AppLocalizations.of(context)!.settings_button,
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const SettingsScreen(),
                          ),
                        );
                      },
                    ),
                    
                    _buildDrawerItem(
                      icon: Icons.swap_horiz,
                      title: 'Fixed Float',
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const FixedFloatScreen(),
                          ),
                        );
                      },
                    ),
                    
                    _buildDrawerItem(
                      icon: Icons.info_outline,
                      title: AppLocalizations.of(context)!.about_title,
                      onTap: () {
                        Navigator.pop(context);
                        _showAboutDialog();
                      },
                    ),
                  ],
                ),
              ),

              // Footer with logout
              Container(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      height: 1,
                      color: context.tokens.outline,
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          _showLogoutConfirmation(authProvider);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: context.tokens.statusUnhealthy.withValues(alpha: 0.2),
                          foregroundColor: context.tokens.statusUnhealthy,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        icon: const Icon(Icons.logout, size: 18),
                        label: Text(
                          AppLocalizations.of(context)!.logout_option,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDrawerItem({
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: context.tokens.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: context.tokens.outline, width: 1),
          ),
          child: Icon(
            icon,
            color: context.tokens.accentBright,
            size: 20,
          ),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: context.tokens.textPrimary,
          ),
        ),
        subtitle: subtitle != null 
          ? Text(
              subtitle,
              style: TextStyle(
                fontSize: 14,
                color: context.tokens.textPrimary.withValues(alpha: 0.7),
              ),
            )
          : null,
        onTap: onTap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
    );
  }

  void _showAboutDialog() {
    final l = AppLocalizations.of(context)!;
    final subtitle = l.about_app_subtitle;
    final description = l.about_app_description;
    final sister = l.about_app_sister;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.tokens.dialogBackground,
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset(
                  'Logo/chispabordesredondos.png',
                  width: 40,
                  height: 40,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'LaChispa',
              style: TextStyle(color: context.tokens.textPrimary),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              subtitle,
              style: TextStyle(
                color: context.tokens.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              style: TextStyle(
                color: context.tokens.textPrimary.withValues(alpha: 0.7),
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 8),
            Builder(builder: (context) {
              final t = context.tokens;
              final base = TextStyle(color: t.textPrimary.withValues(alpha: 0.7), fontSize: 13);
              final link = base.copyWith(color: t.accentBright, fontWeight: FontWeight.w500);
              final elcajuIdx = sister.indexOf('ElCaju');
              final bitcoinIdx = sister.indexOf('Cuba Bitcoin');
              return Text.rich(TextSpan(style: base, children: [
                TextSpan(text: sister.substring(0, elcajuIdx)),
                TextSpan(
                  text: 'ElCaju',
                  style: link,
                  recognizer: TapGestureRecognizer()..onTap = () => launchUrl(Uri.parse('https://elcaju.me'), mode: LaunchMode.externalApplication),
                ),
                TextSpan(text: sister.substring(elcajuIdx + 6, bitcoinIdx)),
                TextSpan(
                  text: 'Cuba Bitcoin',
                  style: link,
                  recognizer: TapGestureRecognizer()..onTap = () => launchUrl(Uri.parse('https://cubabitcoin.org'), mode: LaunchMode.externalApplication),
                ),
                TextSpan(text: sister.substring(bitcoinIdx + 12)),
              ]));
            }),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.tokens.accentSolid.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.code,
                    color: context.tokens.accentBright,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Consumer<ServerProvider>(
                      builder: (context, serverProvider, _) {
                        final serverVersion = serverProvider.serverVersion;
                        final versionStyle = TextStyle(
                          color: context.tokens.textAccent,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        );
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.about_app_version(AppInfoService.version),
                              style: versionStyle,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              serverVersion == null
                                  ? l.about_server_version_unknown
                                  : l.about_server_version(serverVersion),
                              style: versionStyle,
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              AppLocalizations.of(context)!.cancel_button,
              style: TextStyle(color: context.tokens.textAccent),
            ),
          ),
        ],
      ),
    );
  }

  void _showLogoutConfirmation(AuthProvider authProvider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.tokens.dialogBackground,
        title: Text(
          AppLocalizations.of(context)!.logout_option,
          style: TextStyle(color: context.tokens.textPrimary),
        ),
        content: Text(
          AppLocalizations.of(context)!.confirm_logout_message,
          style: TextStyle(color: context.tokens.textPrimary.withValues(alpha: 0.7)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              AppLocalizations.of(context)!.cancel_button,
              style: TextStyle(color: context.tokens.textTertiary),
            ),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await authProvider.logout();
              // Reset WalletProvider to clear previous session data
              final walletProvider = Provider.of<WalletProvider>(context, listen: false);
              walletProvider.reset();
              if (mounted) {
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  '/',
                  (route) => false,
                );
              }
            },
            child: Text(
              AppLocalizations.of(context)!.logout_option,
              style: TextStyle(color: context.tokens.statusUnhealthy),
            ),
          ),
        ],
      ),
    );
  }
}

class SparkPainter extends CustomPainter {
  final List<SparkParticle> particles;

  SparkPainter(this.particles, {super.repaint});

  @override
  void paint(Canvas canvas, Size size) {
    // Optimized particle rendering
    if (particles.isEmpty) return;
    
    // Particle colors are intrinsic to the visual effect (CustomPainter, no context)
    const primaryColor = Color(0xFF5B73FF); // Glow exterior
    const secondaryColor = Color(0xFF4C63F7); // Glow interior
    
    // Draw particles with z-index 100 (overlay)
    for (final particle in particles) {
      final alpha = particle.opacity;
      if (alpha <= 0.01) continue; // Skip nearly invisible particles

      final center = Offset(particle.x, particle.y);
      final scaledSize = particle.size;
      
      // Check if particle is on screen (optimization)
      if (center.dx < -scaledSize * 2 || center.dx > size.width + scaledSize * 2 ||
          center.dy < -scaledSize * 2 || center.dy > size.height + scaledSize * 2) {
        continue;
      }

      // 1. Glow exterior (sutil)
      final glowPaint2 = Paint()
        ..color = primaryColor.withValues(alpha: alpha * 0.4)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0);
      
      canvas.drawCircle(center, scaledSize * 2, glowPaint2);

      // 2. Inner glow (more intense)
      final glowPaint1 = Paint()
        ..color = secondaryColor.withValues(alpha: alpha * 0.8)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0);
      
      canvas.drawCircle(center, scaledSize * 1.5, glowPaint1);

      // 3. Main particle (solid)
      final particlePaint = Paint()
        ..color = primaryColor.withValues(alpha: alpha * 0.9);
      
      canvas.drawCircle(center, scaledSize, particlePaint);
    }
  }

  @override
  bool shouldRepaint(covariant SparkPainter oldDelegate) => false;
}

class _PizzaDoughPainter extends CustomPainter {
  void _blob(Canvas canvas, List<Offset> pts, Color color) {
    final paint = Paint()..color = color..style = PaintingStyle.fill;
    final path = Path();
    final n = pts.length;
    path.moveTo((pts[0].dx + pts[n - 1].dx) / 2, (pts[0].dy + pts[n - 1].dy) / 2);
    for (int i = 0; i < n; i++) {
      final curr = pts[i];
      final next = pts[(i + 1) % n];
      path.quadraticBezierTo(curr.dx, curr.dy, (curr.dx + next.dx) / 2, (curr.dy + next.dy) / 2);
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  void paint(Canvas canvas, Size s) {
    // Mostaza — manchas grandes tipo pincelada
    _blob(canvas, [
      Offset(s.width * 0.0,  s.height * 0.10),
      Offset(s.width * 0.38, s.height * 0.04),
      Offset(s.width * 0.48, s.height * 0.22),
      Offset(s.width * 0.12, s.height * 0.30),
    ], const Color(0x18F7AD45));

    _blob(canvas, [
      Offset(s.width * 0.55, s.height * 0.55),
      Offset(s.width * 0.95, s.height * 0.50),
      Offset(s.width * 0.98, s.height * 0.72),
      Offset(s.width * 0.60, s.height * 0.75),
    ], const Color(0x15F7AD45));

    _blob(canvas, [
      Offset(s.width * 0.10, s.height * 0.72),
      Offset(s.width * 0.45, s.height * 0.68),
      Offset(s.width * 0.50, s.height * 0.84),
      Offset(s.width * 0.08, s.height * 0.88),
    ], const Color(0x14F7AD45));

    // Tomate — manchas irregulares más pequeñas
    _blob(canvas, [
      Offset(s.width * 0.62, s.height * 0.12),
      Offset(s.width * 0.90, s.height * 0.08),
      Offset(s.width * 0.96, s.height * 0.26),
      Offset(s.width * 0.68, s.height * 0.28),
    ], const Color(0x12BB3E00));

    _blob(canvas, [
      Offset(s.width * 0.02, s.height * 0.42),
      Offset(s.width * 0.30, s.height * 0.38),
      Offset(s.width * 0.34, s.height * 0.54),
      Offset(s.width * 0.04, s.height * 0.56),
    ], const Color(0x10BB3E00));

    _blob(canvas, [
      Offset(s.width * 0.50, s.height * 0.86),
      Offset(s.width * 0.82, s.height * 0.82),
      Offset(s.width * 0.88, s.height * 0.96),
      Offset(s.width * 0.48, s.height * 0.98),
    ], const Color(0x11BB3E00));
  }

  @override
  bool shouldRepaint(_PizzaDoughPainter _) => false;
}
