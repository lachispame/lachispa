import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_it.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('it'),
    Locale('pt'),
    Locale('ru'),
  ];

  /// No description provided for @welcome_title.
  ///
  /// In es, this message translates to:
  /// **'¡Bienvenido a La Chispa!'**
  String get welcome_title;

  /// No description provided for @welcome_subtitle.
  ///
  /// In es, this message translates to:
  /// **'Lightning para todos'**
  String get welcome_subtitle;

  /// No description provided for @welcome_hero_prefix.
  ///
  /// In es, this message translates to:
  /// **'Paga con'**
  String get welcome_hero_prefix;

  /// No description provided for @welcome_hero_tagline.
  ///
  /// In es, this message translates to:
  /// **'Lightning, en tu bolsillo.'**
  String get welcome_hero_tagline;

  /// No description provided for @welcome_powered_by.
  ///
  /// In es, this message translates to:
  /// **'Impulsado por'**
  String get welcome_powered_by;

  /// No description provided for @welcome_server_label.
  ///
  /// In es, this message translates to:
  /// **'SERVIDOR'**
  String get welcome_server_label;

  /// No description provided for @welcome_server_change.
  ///
  /// In es, this message translates to:
  /// **'Cambiar'**
  String get welcome_server_change;

  /// No description provided for @get_started_button.
  ///
  /// In es, this message translates to:
  /// **'Comenzar'**
  String get get_started_button;

  /// No description provided for @tap_to_start_hint.
  ///
  /// In es, this message translates to:
  /// **'Tan fácil como encender una chispa'**
  String get tap_to_start_hint;

  /// No description provided for @choose_option_title.
  ///
  /// In es, this message translates to:
  /// **'Conecta con tu servidor LNBits favorito'**
  String get choose_option_title;

  /// No description provided for @create_new_wallet_title.
  ///
  /// In es, this message translates to:
  /// **'Crear Nueva Billetera'**
  String get create_new_wallet_title;

  /// No description provided for @create_new_wallet_subtitle.
  ///
  /// In es, this message translates to:
  /// **'Configurar tu propia billetera Lightning'**
  String get create_new_wallet_subtitle;

  /// No description provided for @use_existing_wallet_title.
  ///
  /// In es, this message translates to:
  /// **'Usar Billetera Existente'**
  String get use_existing_wallet_title;

  /// No description provided for @use_existing_wallet_subtitle.
  ///
  /// In es, this message translates to:
  /// **'Conectar a una billetera Lightning'**
  String get use_existing_wallet_subtitle;

  /// No description provided for @server_settings_title.
  ///
  /// In es, this message translates to:
  /// **'Servidor actual'**
  String get server_settings_title;

  /// No description provided for @change_server_button.
  ///
  /// In es, this message translates to:
  /// **'Cambiar servidor'**
  String get change_server_button;

  /// No description provided for @server_url_label.
  ///
  /// In es, this message translates to:
  /// **'URL del Servidor'**
  String get server_url_label;

  /// No description provided for @admin_label.
  ///
  /// In es, this message translates to:
  /// **'Administrador'**
  String get admin_label;

  /// No description provided for @admin_key_label.
  ///
  /// In es, this message translates to:
  /// **'Clave de Administrador'**
  String get admin_key_label;

  /// No description provided for @invoice_key_label.
  ///
  /// In es, this message translates to:
  /// **'Clave de Facturación'**
  String get invoice_key_label;

  /// No description provided for @server_url_placeholder.
  ///
  /// In es, this message translates to:
  /// **'https://demo.lnbits.com'**
  String get server_url_placeholder;

  /// No description provided for @admin_key_placeholder.
  ///
  /// In es, this message translates to:
  /// **'Ingresa la clave de administrador'**
  String get admin_key_placeholder;

  /// No description provided for @invoice_key_placeholder.
  ///
  /// In es, this message translates to:
  /// **'Ingresa la clave de facturación'**
  String get invoice_key_placeholder;

  /// No description provided for @connect_button.
  ///
  /// In es, this message translates to:
  /// **'Conectar'**
  String get connect_button;

  /// No description provided for @connecting_button.
  ///
  /// In es, this message translates to:
  /// **'CONECTANDO...'**
  String get connecting_button;

  /// No description provided for @connection_error_prefix.
  ///
  /// In es, this message translates to:
  /// **'Error de conexión: '**
  String get connection_error_prefix;

  /// No description provided for @login_title.
  ///
  /// In es, this message translates to:
  /// **'Iniciar Sesión'**
  String get login_title;

  /// No description provided for @username_label.
  ///
  /// In es, this message translates to:
  /// **'Nombre de Usuario'**
  String get username_label;

  /// No description provided for @password_label.
  ///
  /// In es, this message translates to:
  /// **'Contraseña'**
  String get password_label;

  /// No description provided for @username_placeholder.
  ///
  /// In es, this message translates to:
  /// **'Introduce tu nombre de usuario'**
  String get username_placeholder;

  /// No description provided for @password_placeholder.
  ///
  /// In es, this message translates to:
  /// **'Introduce tu contraseña'**
  String get password_placeholder;

  /// No description provided for @login_button.
  ///
  /// In es, this message translates to:
  /// **'Iniciar Sesión'**
  String get login_button;

  /// No description provided for @logging_in_button.
  ///
  /// In es, this message translates to:
  /// **'INICIANDO SESIÓN...'**
  String get logging_in_button;

  /// No description provided for @no_account_question.
  ///
  /// In es, this message translates to:
  /// **'¿No tienes cuenta? '**
  String get no_account_question;

  /// No description provided for @register_link.
  ///
  /// In es, this message translates to:
  /// **'Regístrate'**
  String get register_link;

  /// No description provided for @login_error_prefix.
  ///
  /// In es, this message translates to:
  /// **'Error en el inicio de sesión: '**
  String get login_error_prefix;

  /// No description provided for @create_account_title.
  ///
  /// In es, this message translates to:
  /// **'Crear Cuenta'**
  String get create_account_title;

  /// No description provided for @signup_username_label.
  ///
  /// In es, this message translates to:
  /// **'Nombre de Usuario'**
  String get signup_username_label;

  /// No description provided for @signup_password_label.
  ///
  /// In es, this message translates to:
  /// **'Contraseña'**
  String get signup_password_label;

  /// No description provided for @confirm_password_label.
  ///
  /// In es, this message translates to:
  /// **'Confirmar Contraseña'**
  String get confirm_password_label;

  /// No description provided for @signup_username_placeholder.
  ///
  /// In es, this message translates to:
  /// **'Introduce un nombre de usuario'**
  String get signup_username_placeholder;

  /// No description provided for @signup_password_placeholder.
  ///
  /// In es, this message translates to:
  /// **'Introduce una contraseña'**
  String get signup_password_placeholder;

  /// No description provided for @confirm_password_placeholder.
  ///
  /// In es, this message translates to:
  /// **'Repite tu contraseña'**
  String get confirm_password_placeholder;

  /// No description provided for @create_account_button.
  ///
  /// In es, this message translates to:
  /// **'Crear Cuenta'**
  String get create_account_button;

  /// No description provided for @creating_account_button.
  ///
  /// In es, this message translates to:
  /// **'CREANDO CUENTA...'**
  String get creating_account_button;

  /// No description provided for @already_have_account_question.
  ///
  /// In es, this message translates to:
  /// **'¿Ya tienes cuenta? '**
  String get already_have_account_question;

  /// No description provided for @login_link.
  ///
  /// In es, this message translates to:
  /// **'Iniciar Sesión'**
  String get login_link;

  /// No description provided for @passwords_mismatch_error.
  ///
  /// In es, this message translates to:
  /// **'Las contraseñas no coinciden'**
  String get passwords_mismatch_error;

  /// No description provided for @account_creation_error_prefix.
  ///
  /// In es, this message translates to:
  /// **'Error al crear cuenta: '**
  String get account_creation_error_prefix;

  /// No description provided for @wallet_title.
  ///
  /// In es, this message translates to:
  /// **'Billetera'**
  String get wallet_title;

  /// No description provided for @balance_label.
  ///
  /// In es, this message translates to:
  /// **'Saldo'**
  String get balance_label;

  /// No description provided for @receive_button.
  ///
  /// In es, this message translates to:
  /// **'Recibir'**
  String get receive_button;

  /// No description provided for @send_button.
  ///
  /// In es, this message translates to:
  /// **'Enviar'**
  String get send_button;

  /// No description provided for @history_button.
  ///
  /// In es, this message translates to:
  /// **'Historial'**
  String get history_button;

  /// No description provided for @settings_button.
  ///
  /// In es, this message translates to:
  /// **'Configuración'**
  String get settings_button;

  /// No description provided for @loading_text.
  ///
  /// In es, this message translates to:
  /// **'Cargando...'**
  String get loading_text;

  /// No description provided for @history_title.
  ///
  /// In es, this message translates to:
  /// **'Historial'**
  String get history_title;

  /// No description provided for @loading_transactions_text.
  ///
  /// In es, this message translates to:
  /// **'Cargando transacciones...'**
  String get loading_transactions_text;

  /// No description provided for @no_transactions_text.
  ///
  /// In es, this message translates to:
  /// **'No hay transacciones'**
  String get no_transactions_text;

  /// No description provided for @no_transactions_description.
  ///
  /// In es, this message translates to:
  /// **'Aún no has realizado ninguna transacción.'**
  String get no_transactions_description;

  /// No description provided for @sent_label.
  ///
  /// In es, this message translates to:
  /// **'Enviado'**
  String get sent_label;

  /// No description provided for @received_label.
  ///
  /// In es, this message translates to:
  /// **'Recibido'**
  String get received_label;

  /// No description provided for @pending_label.
  ///
  /// In es, this message translates to:
  /// **'Pendiente'**
  String get pending_label;

  /// No description provided for @failed_label.
  ///
  /// In es, this message translates to:
  /// **'Fallida'**
  String get failed_label;

  /// No description provided for @loading_transactions_error_prefix.
  ///
  /// In es, this message translates to:
  /// **'Error cargando transacciones: '**
  String get loading_transactions_error_prefix;

  /// No description provided for @create_lnaddress_label.
  ///
  /// In es, this message translates to:
  /// **'o también puedes crear una:'**
  String get create_lnaddress_label;

  /// No description provided for @lightning_address_title.
  ///
  /// In es, this message translates to:
  /// **'Dirección Lightning'**
  String get lightning_address_title;

  /// No description provided for @loading_address_text.
  ///
  /// In es, this message translates to:
  /// **'Cargando dirección...'**
  String get loading_address_text;

  /// No description provided for @your_lightning_address_label.
  ///
  /// In es, this message translates to:
  /// **'Tu dirección Lightning:'**
  String get your_lightning_address_label;

  /// No description provided for @not_available_text.
  ///
  /// In es, this message translates to:
  /// **'No disponible'**
  String get not_available_text;

  /// No description provided for @share_button.
  ///
  /// In es, this message translates to:
  /// **'Compartir'**
  String get share_button;

  /// No description provided for @copy_button.
  ///
  /// In es, this message translates to:
  /// **'Copiar'**
  String get copy_button;

  /// No description provided for @address_copied_message.
  ///
  /// In es, this message translates to:
  /// **'Dirección copiada al portapapeles'**
  String get address_copied_message;

  /// No description provided for @loading_address_error_prefix.
  ///
  /// In es, this message translates to:
  /// **'Error cargando dirección Lightning: '**
  String get loading_address_error_prefix;

  /// No description provided for @settings_title.
  ///
  /// In es, this message translates to:
  /// **'Acerca de'**
  String get settings_title;

  /// No description provided for @lightning_address_option.
  ///
  /// In es, this message translates to:
  /// **'Dirección Lightning'**
  String get lightning_address_option;

  /// No description provided for @lightning_address_description.
  ///
  /// In es, this message translates to:
  /// **'Ver tu dirección Lightning'**
  String get lightning_address_description;

  /// No description provided for @logout_option.
  ///
  /// In es, this message translates to:
  /// **'Cerrar Sesión'**
  String get logout_option;

  /// No description provided for @logout_description.
  ///
  /// In es, this message translates to:
  /// **'Desconectar de la cuenta actual'**
  String get logout_description;

  /// No description provided for @confirm_logout_title.
  ///
  /// In es, this message translates to:
  /// **'Confirmar Cierre de Sesión'**
  String get confirm_logout_title;

  /// No description provided for @confirm_logout_message.
  ///
  /// In es, this message translates to:
  /// **'¿Estás seguro de que deseas cerrar sesión?'**
  String get confirm_logout_message;

  /// No description provided for @cancel_button.
  ///
  /// In es, this message translates to:
  /// **'Cancelar'**
  String get cancel_button;

  /// No description provided for @logout_confirm_button.
  ///
  /// In es, this message translates to:
  /// **'Cerrar Sesión'**
  String get logout_confirm_button;

  /// No description provided for @receive_title.
  ///
  /// In es, this message translates to:
  /// **'Recibir'**
  String get receive_title;

  /// No description provided for @amount_sats_label.
  ///
  /// In es, this message translates to:
  /// **'Solicitar Monto'**
  String get amount_sats_label;

  /// No description provided for @amount_label.
  ///
  /// In es, this message translates to:
  /// **'Cantidad'**
  String get amount_label;

  /// No description provided for @currency_label.
  ///
  /// In es, this message translates to:
  /// **'Moneda'**
  String get currency_label;

  /// No description provided for @description_label.
  ///
  /// In es, this message translates to:
  /// **'Descripción'**
  String get description_label;

  /// No description provided for @amount_sats_placeholder.
  ///
  /// In es, this message translates to:
  /// **'Introduce el monto en sats'**
  String get amount_sats_placeholder;

  /// No description provided for @description_placeholder.
  ///
  /// In es, this message translates to:
  /// **'Descripción opcional'**
  String get description_placeholder;

  /// No description provided for @optional_description_label.
  ///
  /// In es, this message translates to:
  /// **'Descripción (Opcional)'**
  String get optional_description_label;

  /// No description provided for @copy_lightning_address.
  ///
  /// In es, this message translates to:
  /// **'Copiar Lightning Address'**
  String get copy_lightning_address;

  /// No description provided for @copy_lnurl.
  ///
  /// In es, this message translates to:
  /// **'Copiar LNURL'**
  String get copy_lnurl;

  /// No description provided for @generate_invoice_button.
  ///
  /// In es, this message translates to:
  /// **'Generar Factura'**
  String get generate_invoice_button;

  /// No description provided for @generating_button.
  ///
  /// In es, this message translates to:
  /// **'GENERANDO...'**
  String get generating_button;

  /// No description provided for @invoice_generated_message.
  ///
  /// In es, this message translates to:
  /// **'Factura generada correctamente'**
  String get invoice_generated_message;

  /// No description provided for @invoice_generation_error_prefix.
  ///
  /// In es, this message translates to:
  /// **'Error generando factura: '**
  String get invoice_generation_error_prefix;

  /// No description provided for @send_title.
  ///
  /// In es, this message translates to:
  /// **'Enviar'**
  String get send_title;

  /// No description provided for @paste_invoice_placeholder.
  ///
  /// In es, this message translates to:
  /// **'Pega factura, LNURL o dirección'**
  String get paste_invoice_placeholder;

  /// No description provided for @paste_button.
  ///
  /// In es, this message translates to:
  /// **'Pegar'**
  String get paste_button;

  /// No description provided for @scan_button.
  ///
  /// In es, this message translates to:
  /// **'Escanear'**
  String get scan_button;

  /// No description provided for @voucher_scan_title.
  ///
  /// In es, this message translates to:
  /// **'Escanear Voucher'**
  String get voucher_scan_title;

  /// No description provided for @voucher_scan_instructions.
  ///
  /// In es, this message translates to:
  /// **'Apunta tu cámara al código QR del voucher LNURL-withdraw'**
  String get voucher_scan_instructions;

  /// No description provided for @voucher_scan_subtitle.
  ///
  /// In es, this message translates to:
  /// **'La aplicación detectará automáticamente el voucher y te permitirá cobrarlo'**
  String get voucher_scan_subtitle;

  /// No description provided for @voucher_scan_button.
  ///
  /// In es, this message translates to:
  /// **'Escanear QR'**
  String get voucher_scan_button;

  /// No description provided for @voucher_tap_to_scan.
  ///
  /// In es, this message translates to:
  /// **'Toca para abrir la cámara'**
  String get voucher_tap_to_scan;

  /// No description provided for @voucher_manual_input.
  ///
  /// In es, this message translates to:
  /// **'Introducir código manualmente'**
  String get voucher_manual_input;

  /// No description provided for @voucher_processing.
  ///
  /// In es, this message translates to:
  /// **'Procesando...'**
  String get voucher_processing;

  /// No description provided for @voucher_manual_input_hint.
  ///
  /// In es, this message translates to:
  /// **'Pega el código LNURL-withdraw del voucher:'**
  String get voucher_manual_input_hint;

  /// No description provided for @voucher_manual_input_placeholder.
  ///
  /// In es, this message translates to:
  /// **'lnurl1...'**
  String get voucher_manual_input_placeholder;

  /// No description provided for @process_button.
  ///
  /// In es, this message translates to:
  /// **'Procesar'**
  String get process_button;

  /// No description provided for @voucher_detected_title.
  ///
  /// In es, this message translates to:
  /// **'Voucher Detectado'**
  String get voucher_detected_title;

  /// No description provided for @voucher_fixed_amount.
  ///
  /// In es, this message translates to:
  /// **'Cantidad fija:'**
  String get voucher_fixed_amount;

  /// No description provided for @voucher_amount_range.
  ///
  /// In es, this message translates to:
  /// **'Rango disponible:'**
  String get voucher_amount_range;

  /// No description provided for @voucher_amount_to_claim.
  ///
  /// In es, this message translates to:
  /// **'Cantidad a cobrar:'**
  String get voucher_amount_to_claim;

  /// No description provided for @voucher_min_max_hint.
  ///
  /// In es, this message translates to:
  /// **'Mínimo: {min} sats • Máximo: {max} sats'**
  String voucher_min_max_hint(int min, int max);

  /// No description provided for @voucher_claim_button.
  ///
  /// In es, this message translates to:
  /// **'Cobrar Voucher'**
  String get voucher_claim_button;

  /// No description provided for @voucher_amount_invalid.
  ///
  /// In es, this message translates to:
  /// **'Cantidad inválida. Debe estar entre {min} y {max} sats'**
  String voucher_amount_invalid(int min, int max);

  /// No description provided for @voucher_claimed_title.
  ///
  /// In es, this message translates to:
  /// **'¡Voucher cobrado!'**
  String get voucher_claimed_title;

  /// No description provided for @voucher_claimed_subtitle.
  ///
  /// In es, this message translates to:
  /// **'Los fondos aparecerán en tu wallet en unos momentos.'**
  String get voucher_claimed_subtitle;

  /// No description provided for @voucher_invalid_code.
  ///
  /// In es, this message translates to:
  /// **'Código no válido'**
  String get voucher_invalid_code;

  /// No description provided for @voucher_not_valid_lnurl.
  ///
  /// In es, this message translates to:
  /// **'El código escaneado no es un voucher LNURL-withdraw válido.'**
  String get voucher_not_valid_lnurl;

  /// No description provided for @voucher_processing_error.
  ///
  /// In es, this message translates to:
  /// **'Error procesando el voucher'**
  String get voucher_processing_error;

  /// No description provided for @voucher_already_claimed.
  ///
  /// In es, this message translates to:
  /// **'Voucher ya cobrado'**
  String get voucher_already_claimed;

  /// No description provided for @voucher_already_claimed_desc.
  ///
  /// In es, this message translates to:
  /// **'Este voucher ya fue usado y no puede ser cobrado nuevamente.'**
  String get voucher_already_claimed_desc;

  /// No description provided for @voucher_expired.
  ///
  /// In es, this message translates to:
  /// **'Voucher expirado'**
  String get voucher_expired;

  /// No description provided for @voucher_expired_desc.
  ///
  /// In es, this message translates to:
  /// **'Este voucher ha expirado y ya no es válido.'**
  String get voucher_expired_desc;

  /// No description provided for @voucher_not_found.
  ///
  /// In es, this message translates to:
  /// **'Voucher no encontrado'**
  String get voucher_not_found;

  /// No description provided for @voucher_not_found_desc.
  ///
  /// In es, this message translates to:
  /// **'Este voucher no pudo ser encontrado o puede haber sido eliminado.'**
  String get voucher_not_found_desc;

  /// No description provided for @voucher_server_error.
  ///
  /// In es, this message translates to:
  /// **'Error del servidor'**
  String get voucher_server_error;

  /// No description provided for @voucher_server_error_desc.
  ///
  /// In es, this message translates to:
  /// **'Hubo un problema con el servidor del voucher. Inténtalo de nuevo más tarde.'**
  String get voucher_server_error_desc;

  /// No description provided for @voucher_connection_error.
  ///
  /// In es, this message translates to:
  /// **'Error de conexión'**
  String get voucher_connection_error;

  /// No description provided for @voucher_connection_error_desc.
  ///
  /// In es, this message translates to:
  /// **'Verifica tu conexión a internet e inténtalo de nuevo.'**
  String get voucher_connection_error_desc;

  /// No description provided for @voucher_invalid_amount.
  ///
  /// In es, this message translates to:
  /// **'Cantidad inválida'**
  String get voucher_invalid_amount;

  /// No description provided for @voucher_invalid_amount_desc.
  ///
  /// In es, this message translates to:
  /// **'La cantidad del voucher no es válida o se ha corrompido.'**
  String get voucher_invalid_amount_desc;

  /// No description provided for @voucher_insufficient_funds.
  ///
  /// In es, this message translates to:
  /// **'Fondos insuficientes'**
  String get voucher_insufficient_funds;

  /// No description provided for @voucher_insufficient_funds_desc.
  ///
  /// In es, this message translates to:
  /// **'El voucher no tiene suficientes fondos disponibles.'**
  String get voucher_insufficient_funds_desc;

  /// No description provided for @voucher_generic_error.
  ///
  /// In es, this message translates to:
  /// **'No se pudo procesar el voucher'**
  String get voucher_generic_error;

  /// No description provided for @voucher_generic_error_desc.
  ///
  /// In es, this message translates to:
  /// **'Hubo un error inesperado procesando este voucher. Inténtalo de nuevo o contacta soporte.'**
  String get voucher_generic_error_desc;

  /// No description provided for @pay_button.
  ///
  /// In es, this message translates to:
  /// **'PAGAR'**
  String get pay_button;

  /// No description provided for @processing_button.
  ///
  /// In es, this message translates to:
  /// **'PROCESANDO...'**
  String get processing_button;

  /// No description provided for @payment_instruction_text.
  ///
  /// In es, this message translates to:
  /// **'Pega una factura Lightning, LNURL o dirección'**
  String get payment_instruction_text;

  /// No description provided for @payment_processing_error_prefix.
  ///
  /// In es, this message translates to:
  /// **'Error procesando el pago: '**
  String get payment_processing_error_prefix;

  /// No description provided for @no_active_session_error.
  ///
  /// In es, this message translates to:
  /// **'Sin sesión activa'**
  String get no_active_session_error;

  /// No description provided for @no_primary_wallet_error.
  ///
  /// In es, this message translates to:
  /// **'No hay wallet principal disponible'**
  String get no_primary_wallet_error;

  /// No description provided for @invoice_decoding_error_prefix.
  ///
  /// In es, this message translates to:
  /// **'Error decodificando factura: '**
  String get invoice_decoding_error_prefix;

  /// No description provided for @send_to_title.
  ///
  /// In es, this message translates to:
  /// **'Enviar a'**
  String get send_to_title;

  /// No description provided for @clear_button.
  ///
  /// In es, this message translates to:
  /// **'C'**
  String get clear_button;

  /// No description provided for @decimal_button.
  ///
  /// In es, this message translates to:
  /// **'.'**
  String get decimal_button;

  /// No description provided for @loading_rates_text.
  ///
  /// In es, this message translates to:
  /// **'Cargando tipo de cambio...'**
  String get loading_rates_text;

  /// No description provided for @send_button_prefix.
  ///
  /// In es, this message translates to:
  /// **'ENVIAR '**
  String get send_button_prefix;

  /// No description provided for @amount_processing_button.
  ///
  /// In es, this message translates to:
  /// **'PROCESANDO...'**
  String get amount_processing_button;

  /// No description provided for @exchange_rates_error.
  ///
  /// In es, this message translates to:
  /// **'Error cargando tipos de cambio'**
  String get exchange_rates_error;

  /// No description provided for @invalid_amount_error.
  ///
  /// In es, this message translates to:
  /// **'Por favor ingresa un monto válido'**
  String get invalid_amount_error;

  /// No description provided for @amount_payment_error_prefix.
  ///
  /// In es, this message translates to:
  /// **'Error procesando pago: '**
  String get amount_payment_error_prefix;

  /// No description provided for @amount_no_session_error.
  ///
  /// In es, this message translates to:
  /// **'Sin sesión activa'**
  String get amount_no_session_error;

  /// No description provided for @amount_no_wallet_error.
  ///
  /// In es, this message translates to:
  /// **'Sin billetera principal disponible'**
  String get amount_no_wallet_error;

  /// No description provided for @sending_lnurl_payment.
  ///
  /// In es, this message translates to:
  /// **'Enviando pago LNURL...'**
  String get sending_lnurl_payment;

  /// No description provided for @sending_lightning_payment.
  ///
  /// In es, this message translates to:
  /// **'Sending Lightning Address payment...'**
  String get sending_lightning_payment;

  /// No description provided for @lnurl_payment_pending.
  ///
  /// In es, this message translates to:
  /// **'Pago LNURL pendiente - Factura Hold detectada'**
  String get lnurl_payment_pending;

  /// No description provided for @lnurl_payment_success.
  ///
  /// In es, this message translates to:
  /// **'Pago LNURL completado exitosamente!'**
  String get lnurl_payment_success;

  /// No description provided for @lightning_payment_pending.
  ///
  /// In es, this message translates to:
  /// **'Pago Lightning Address pendiente - Factura Hold detectada'**
  String get lightning_payment_pending;

  /// No description provided for @lightning_payment_success.
  ///
  /// In es, this message translates to:
  /// **'Pago Lightning Address completado exitosamente!'**
  String get lightning_payment_success;

  /// No description provided for @insufficient_balance_error.
  ///
  /// In es, this message translates to:
  /// **'Saldo insuficiente para realizar el pago'**
  String get insufficient_balance_error;

  /// No description provided for @payment_error_fee_reserve_required.
  ///
  /// In es, this message translates to:
  /// **'Balance insuficiente para cubrir tarifas de ruta'**
  String get payment_error_fee_reserve_required;

  /// No description provided for @payment_error_already_paid.
  ///
  /// In es, this message translates to:
  /// **'Esta factura ya fue pagada'**
  String get payment_error_already_paid;

  /// No description provided for @payment_error_still_pending.
  ///
  /// In es, this message translates to:
  /// **'Ya hay un pago en proceso para esta factura'**
  String get payment_error_still_pending;

  /// No description provided for @payment_error_route_not_found.
  ///
  /// In es, this message translates to:
  /// **'No se encontró ruta para este pago'**
  String get payment_error_route_not_found;

  /// No description provided for @payment_error_payment_not_found.
  ///
  /// In es, this message translates to:
  /// **'El pago no existe en esta billetera'**
  String get payment_error_payment_not_found;

  /// No description provided for @payment_error_lnurl_generic.
  ///
  /// In es, this message translates to:
  /// **'Error LNURL: {detail}'**
  String payment_error_lnurl_generic(Object detail);

  /// No description provided for @payment_error_auth.
  ///
  /// In es, this message translates to:
  /// **'Error de autenticación. Verifica tus credenciales.'**
  String get payment_error_auth;

  /// No description provided for @payment_error_server.
  ///
  /// In es, this message translates to:
  /// **'Error del servidor Lightning. Intenta de nuevo.'**
  String get payment_error_server;

  /// No description provided for @payment_result_completed_title.
  ///
  /// In es, this message translates to:
  /// **'¡Pago enviado!'**
  String get payment_result_completed_title;

  /// No description provided for @payment_result_completed_subtitle.
  ///
  /// In es, this message translates to:
  /// **'Tu pago Lightning se ha completado.'**
  String get payment_result_completed_subtitle;

  /// No description provided for @payment_result_pending_title.
  ///
  /// In es, this message translates to:
  /// **'Pago pendiente'**
  String get payment_result_pending_title;

  /// No description provided for @payment_result_pending_subtitle.
  ///
  /// In es, this message translates to:
  /// **'Tu pago sigue en proceso. Puedes consultar su estado en el Historial.'**
  String get payment_result_pending_subtitle;

  /// No description provided for @payment_result_failed_title.
  ///
  /// In es, this message translates to:
  /// **'Pago fallido'**
  String get payment_result_failed_title;

  /// No description provided for @payment_result_failed_subtitle.
  ///
  /// In es, this message translates to:
  /// **'El pago no se completó. Revisa el Historial antes de reintentar.'**
  String get payment_result_failed_subtitle;

  /// No description provided for @payment_result_destination_label.
  ///
  /// In es, this message translates to:
  /// **'Destino'**
  String get payment_result_destination_label;

  /// No description provided for @payment_result_fee_label.
  ///
  /// In es, this message translates to:
  /// **'Comisión'**
  String get payment_result_fee_label;

  /// No description provided for @payment_result_time_label.
  ///
  /// In es, this message translates to:
  /// **'Fecha y hora'**
  String get payment_result_time_label;

  /// No description provided for @payment_result_done_button.
  ///
  /// In es, this message translates to:
  /// **'Listo'**
  String get payment_result_done_button;

  /// No description provided for @payment_received_title.
  ///
  /// In es, this message translates to:
  /// **'¡Pago recibido!'**
  String get payment_received_title;

  /// No description provided for @payment_result_receipt_caption.
  ///
  /// In es, this message translates to:
  /// **'Comprobante de pago'**
  String get payment_result_receipt_caption;

  /// No description provided for @payment_error_network.
  ///
  /// In es, this message translates to:
  /// **'Error de conexión. Revisa tu historial antes de reintentar.'**
  String get payment_error_network;

  /// No description provided for @payment_error_timeout.
  ///
  /// In es, this message translates to:
  /// **'Tiempo de espera agotado. Revisa tu historial antes de reintentar.'**
  String get payment_error_timeout;

  /// No description provided for @payment_error_unknown.
  ///
  /// In es, this message translates to:
  /// **'Error desconocido ({code})'**
  String payment_error_unknown(Object code);

  /// No description provided for @confirm_payment_title.
  ///
  /// In es, this message translates to:
  /// **'Confirmar Pago'**
  String get confirm_payment_title;

  /// No description provided for @invoice_description_label.
  ///
  /// In es, this message translates to:
  /// **'Descripción'**
  String get invoice_description_label;

  /// No description provided for @no_description_text.
  ///
  /// In es, this message translates to:
  /// **'Sin descripción'**
  String get no_description_text;

  /// No description provided for @invoice_status_label.
  ///
  /// In es, this message translates to:
  /// **'Estado'**
  String get invoice_status_label;

  /// No description provided for @expired_status.
  ///
  /// In es, this message translates to:
  /// **'Expirada'**
  String get expired_status;

  /// No description provided for @valid_status.
  ///
  /// In es, this message translates to:
  /// **'Válida'**
  String get valid_status;

  /// No description provided for @expiration_label.
  ///
  /// In es, this message translates to:
  /// **'Expiración'**
  String get expiration_label;

  /// No description provided for @payment_hash_label.
  ///
  /// In es, this message translates to:
  /// **'Hash de Pago'**
  String get payment_hash_label;

  /// No description provided for @recipient_label.
  ///
  /// In es, this message translates to:
  /// **'Destinatario'**
  String get recipient_label;

  /// No description provided for @cancel_button_confirm.
  ///
  /// In es, this message translates to:
  /// **'Cancelar'**
  String get cancel_button_confirm;

  /// No description provided for @pay_button_confirm.
  ///
  /// In es, this message translates to:
  /// **'Pagar'**
  String get pay_button_confirm;

  /// No description provided for @confirm_button.
  ///
  /// In es, this message translates to:
  /// **'Confirmar'**
  String get confirm_button;

  /// No description provided for @expired_button_text.
  ///
  /// In es, this message translates to:
  /// **'Expirada'**
  String get expired_button_text;

  /// No description provided for @sending_button.
  ///
  /// In es, this message translates to:
  /// **'Enviando...'**
  String get sending_button;

  /// No description provided for @invoice_expired_error.
  ///
  /// In es, this message translates to:
  /// **'La factura ha expirado y no se puede pagar'**
  String get invoice_expired_error;

  /// No description provided for @amountless_invoice_error.
  ///
  /// In es, this message translates to:
  /// **'Factura sin monto no soportada. Solicite una factura con un monto específico.'**
  String get amountless_invoice_error;

  /// No description provided for @payment_sent_status.
  ///
  /// In es, this message translates to:
  /// **'Pago enviado - Estado: {status}'**
  String payment_sent_status(Object status);

  /// No description provided for @confirm_no_session_error.
  ///
  /// In es, this message translates to:
  /// **'Sin sesión activa'**
  String get confirm_no_session_error;

  /// No description provided for @confirm_no_wallet_error.
  ///
  /// In es, this message translates to:
  /// **'No hay wallet principal disponible'**
  String get confirm_no_wallet_error;

  /// No description provided for @payment_pending_hold.
  ///
  /// In es, this message translates to:
  /// **'Pago pendiente - Factura Hold detectada'**
  String get payment_pending_hold;

  /// No description provided for @payment_completed_success.
  ///
  /// In es, this message translates to:
  /// **'Pago completado exitosamente'**
  String get payment_completed_success;

  /// No description provided for @payment_sent_status_prefix.
  ///
  /// In es, this message translates to:
  /// **'Pago enviado - Estado: '**
  String get payment_sent_status_prefix;

  /// No description provided for @payment_sending_error_prefix.
  ///
  /// In es, this message translates to:
  /// **'Error enviando pago: '**
  String get payment_sending_error_prefix;

  /// No description provided for @language_selector_title.
  ///
  /// In es, this message translates to:
  /// **'Idioma'**
  String get language_selector_title;

  /// No description provided for @language_selector_description.
  ///
  /// In es, this message translates to:
  /// **'Cambiar idioma de la aplicación'**
  String get language_selector_description;

  /// No description provided for @select_language.
  ///
  /// In es, this message translates to:
  /// **'Seleccionar idioma'**
  String get select_language;

  /// No description provided for @theme_selector_title.
  ///
  /// In es, this message translates to:
  /// **'Tema'**
  String get theme_selector_title;

  /// No description provided for @theme_selector_description.
  ///
  /// In es, this message translates to:
  /// **'Cambiar apariencia de la aplicación'**
  String get theme_selector_description;

  /// No description provided for @select_theme.
  ///
  /// In es, this message translates to:
  /// **'Seleccionar tema'**
  String get select_theme;

  /// No description provided for @theme_lachispa.
  ///
  /// In es, this message translates to:
  /// **'LaChispa'**
  String get theme_lachispa;

  /// No description provided for @theme_light.
  ///
  /// In es, this message translates to:
  /// **'Claro'**
  String get theme_light;

  /// No description provided for @theme_dark.
  ///
  /// In es, this message translates to:
  /// **'Oscuro'**
  String get theme_dark;

  /// No description provided for @theme_pizzaday.
  ///
  /// In es, this message translates to:
  /// **'Pizza Day'**
  String get theme_pizzaday;

  /// No description provided for @copy_invoice_button.
  ///
  /// In es, this message translates to:
  /// **'Copiar factura'**
  String get copy_invoice_button;

  /// No description provided for @invoice_copied_message.
  ///
  /// In es, this message translates to:
  /// **'Factura copiada al portapapeles'**
  String get invoice_copied_message;

  /// No description provided for @no_wallet_error.
  ///
  /// In es, this message translates to:
  /// **'Sin billetera principal disponible'**
  String get no_wallet_error;

  /// No description provided for @invalid_session_error.
  ///
  /// In es, this message translates to:
  /// **'Sin sesión activa'**
  String get invalid_session_error;

  /// No description provided for @send_error_prefix.
  ///
  /// In es, this message translates to:
  /// **'Error procesando el envío: '**
  String get send_error_prefix;

  /// No description provided for @decode_invoice_error_prefix.
  ///
  /// In es, this message translates to:
  /// **'Error decodificando factura: '**
  String get decode_invoice_error_prefix;

  /// No description provided for @payment_success.
  ///
  /// In es, this message translates to:
  /// **'Pago completado exitosamente'**
  String get payment_success;

  /// No description provided for @expiry_label.
  ///
  /// In es, this message translates to:
  /// **'Expiración'**
  String get expiry_label;

  /// No description provided for @processing_text.
  ///
  /// In es, this message translates to:
  /// **'procesando'**
  String get processing_text;

  /// No description provided for @paste_input_hint.
  ///
  /// In es, this message translates to:
  /// **'Pega factura, LNURL o dirección'**
  String get paste_input_hint;

  /// No description provided for @conversion_rate_error.
  ///
  /// In es, this message translates to:
  /// **'Error cargando tipos de cambio'**
  String get conversion_rate_error;

  /// No description provided for @instant_payments_feature.
  ///
  /// In es, this message translates to:
  /// **'Pagos instantáneos'**
  String get instant_payments_feature;

  /// No description provided for @favorite_server_feature.
  ///
  /// In es, this message translates to:
  /// **'Con tu servidor favorito'**
  String get favorite_server_feature;

  /// No description provided for @receive_info_text.
  ///
  /// In es, this message translates to:
  /// **'• Comparte tu Lightning Address para recibir pagos de cualquier monto\n\n• El código QR se resuelve automáticamente a LNURL para máxima compatibilidad\n\n• Los pagos se reciben directamente en esta billetera'**
  String get receive_info_text;

  /// No description provided for @payment_description_example.
  ///
  /// In es, this message translates to:
  /// **'Ej: Pago por servicios'**
  String get payment_description_example;

  /// No description provided for @remember_password_label.
  ///
  /// In es, this message translates to:
  /// **'Recordar contraseña'**
  String get remember_password_label;

  /// No description provided for @server_prefix.
  ///
  /// In es, this message translates to:
  /// **'Servidor: '**
  String get server_prefix;

  /// No description provided for @login_subtitle.
  ///
  /// In es, this message translates to:
  /// **'Ingresa tus credenciales para acceder a tu billetera'**
  String get login_subtitle;

  /// No description provided for @username_required_error.
  ///
  /// In es, this message translates to:
  /// **'El nombre de usuario es requerido'**
  String get username_required_error;

  /// No description provided for @username_length_error.
  ///
  /// In es, this message translates to:
  /// **'El nombre de usuario debe tener al menos 3 caracteres'**
  String get username_length_error;

  /// No description provided for @password_required_error.
  ///
  /// In es, this message translates to:
  /// **'La contraseña es requerida'**
  String get password_required_error;

  /// No description provided for @password_length_error.
  ///
  /// In es, this message translates to:
  /// **'La contraseña debe tener al menos 6 caracteres'**
  String get password_length_error;

  /// No description provided for @saved_users_header.
  ///
  /// In es, this message translates to:
  /// **'Usuarios guardados'**
  String get saved_users_header;

  /// No description provided for @tap_to_autocomplete_hint.
  ///
  /// In es, this message translates to:
  /// **'Toca para autocompletar contraseña'**
  String get tap_to_autocomplete_hint;

  /// No description provided for @delete_credentials_title.
  ///
  /// In es, this message translates to:
  /// **'Eliminar credenciales'**
  String get delete_credentials_title;

  /// No description provided for @delete_credentials_message.
  ///
  /// In es, this message translates to:
  /// **'Al desmarcar esta opción, las credenciales guardadas para este usuario serán eliminadas.\n\n¿Estás seguro de que quieres continuar?'**
  String get delete_credentials_message;

  /// No description provided for @delete_credentials_cancel.
  ///
  /// In es, this message translates to:
  /// **'Cancelar'**
  String get delete_credentials_cancel;

  /// No description provided for @delete_credentials_confirm.
  ///
  /// In es, this message translates to:
  /// **'Eliminar'**
  String get delete_credentials_confirm;

  /// No description provided for @close_dialog.
  ///
  /// In es, this message translates to:
  /// **'Cerrar'**
  String get close_dialog;

  /// No description provided for @credentials_found_message.
  ///
  /// In es, this message translates to:
  /// **'Credenciales encontradas - la contraseña será recordada'**
  String get credentials_found_message;

  /// No description provided for @password_will_be_remembered.
  ///
  /// In es, this message translates to:
  /// **'La contraseña será recordada después del login'**
  String get password_will_be_remembered;

  /// No description provided for @password_saved_successfully.
  ///
  /// In es, this message translates to:
  /// **'Contraseña guardada exitosamente'**
  String get password_saved_successfully;

  /// No description provided for @password_save_failed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar la contraseña'**
  String get password_save_failed;

  /// No description provided for @about_app_subtitle.
  ///
  /// In es, this message translates to:
  /// **'Billetera Lightning'**
  String get about_app_subtitle;

  /// No description provided for @about_app_description.
  ///
  /// In es, this message translates to:
  /// **'Una aplicación móvil para gestionar Bitcoin a través de Lightning Network usando LNBits como backend.'**
  String get about_app_description;

  /// No description provided for @about_app_sister.
  ///
  /// In es, this message translates to:
  /// **'Hermana de ElCaju. Impulsado por Cuba Bitcoin.'**
  String get about_app_sister;

  /// No description provided for @lightning_address_copy.
  ///
  /// In es, this message translates to:
  /// **'Copiar'**
  String get lightning_address_copy;

  /// No description provided for @lightning_address_default.
  ///
  /// In es, this message translates to:
  /// **'Por defecto'**
  String get lightning_address_default;

  /// No description provided for @lightning_address_delete.
  ///
  /// In es, this message translates to:
  /// **'Eliminar'**
  String get lightning_address_delete;

  /// No description provided for @lightning_address_is_default.
  ///
  /// In es, this message translates to:
  /// **'Es por defecto'**
  String get lightning_address_is_default;

  /// No description provided for @lightning_address_set_default.
  ///
  /// In es, this message translates to:
  /// **'Establecer como por defecto'**
  String get lightning_address_set_default;

  /// No description provided for @lightning_address_delete_title.
  ///
  /// In es, this message translates to:
  /// **'Eliminar dirección Lightning'**
  String get lightning_address_delete_title;

  /// No description provided for @lightning_address_delete_confirm.
  ///
  /// In es, this message translates to:
  /// **'¿Seguro que quieres eliminar {address}?'**
  String lightning_address_delete_confirm(String address);

  /// No description provided for @lightning_address_created_success.
  ///
  /// In es, this message translates to:
  /// **'Dirección Lightning creada'**
  String get lightning_address_created_success;

  /// No description provided for @lightning_address_deleted_success.
  ///
  /// In es, this message translates to:
  /// **'Dirección Lightning eliminada'**
  String get lightning_address_deleted_success;

  /// No description provided for @lightning_address_set_default_success.
  ///
  /// In es, this message translates to:
  /// **'{address} es ahora tu dirección Lightning por defecto'**
  String lightning_address_set_default_success(String address);

  /// No description provided for @create_new_wallet_help.
  ///
  /// In es, this message translates to:
  /// **'Crear nueva billetera'**
  String get create_new_wallet_help;

  /// No description provided for @create_wallet_short_description.
  ///
  /// In es, this message translates to:
  /// **'Para crear una nueva billetera, accede a tu panel LNBits desde el navegador y usa la opción \"Crear billetera\".'**
  String get create_wallet_short_description;

  /// No description provided for @create_wallet_detailed_instructions.
  ///
  /// In es, this message translates to:
  /// **'Para crear una nueva billetera:\n\n1. Abre tu navegador web\n2. Accede a tu servidor LNBits\n3. Inicia sesión con tu cuenta\n4. Busca el botón \"Crear billetera\"\n5. Asigna un nombre a tu nueva billetera\n6. Regresa a LaChispa y actualiza tus billeteras\n\nLa nueva billetera aparecerá automáticamente en tu lista.'**
  String get create_wallet_detailed_instructions;

  /// No description provided for @fixed_float_loading.
  ///
  /// In es, this message translates to:
  /// **'Cargando Fixed Float...'**
  String get fixed_float_loading;

  /// No description provided for @fixed_float_description.
  ///
  /// In es, this message translates to:
  /// **'Intercambia criptomonedas con\ntasas fijas y sin registro'**
  String get fixed_float_description;

  /// No description provided for @fixed_float_webview_error.
  ///
  /// In es, this message translates to:
  /// **'WebView no disponible en esta plataforma.\nSe abrirá en navegador externo.'**
  String get fixed_float_webview_error;

  /// No description provided for @fixed_float_open_button.
  ///
  /// In es, this message translates to:
  /// **'Abrir Fixed Float'**
  String get fixed_float_open_button;

  /// No description provided for @fixed_float_error_opening.
  ///
  /// In es, this message translates to:
  /// **'Error abriendo Fixed Float: {error}'**
  String fixed_float_error_opening(String error);

  /// No description provided for @fixed_float_external_browser.
  ///
  /// In es, this message translates to:
  /// **'Se abrirá Fixed Float en navegador externo'**
  String get fixed_float_external_browser;

  /// No description provided for @fixed_float_within_app.
  ///
  /// In es, this message translates to:
  /// **'Abre Fixed Float dentro de la aplicación'**
  String get fixed_float_within_app;

  /// No description provided for @add_note_optional.
  ///
  /// In es, this message translates to:
  /// **'Añadir una nota (opcional)'**
  String get add_note_optional;

  /// No description provided for @currency_settings_title.
  ///
  /// In es, this message translates to:
  /// **'Selección de Monedas'**
  String get currency_settings_title;

  /// No description provided for @currency_settings_subtitle.
  ///
  /// In es, this message translates to:
  /// **'Selecciona tus monedas preferidas'**
  String get currency_settings_subtitle;

  /// No description provided for @available_currencies.
  ///
  /// In es, this message translates to:
  /// **'Monedas Disponibles'**
  String get available_currencies;

  /// No description provided for @selected_currencies.
  ///
  /// In es, this message translates to:
  /// **'Monedas Seleccionadas'**
  String get selected_currencies;

  /// No description provided for @select_currencies_hint.
  ///
  /// In es, this message translates to:
  /// **'Selecciona monedas de la lista de arriba'**
  String get select_currencies_hint;

  /// No description provided for @preview_title.
  ///
  /// In es, this message translates to:
  /// **'Vista Previa'**
  String get preview_title;

  /// No description provided for @tap_to_cycle.
  ///
  /// In es, this message translates to:
  /// **'Toca para cambiar monedas'**
  String get tap_to_cycle;

  /// No description provided for @calculating_text.
  ///
  /// In es, this message translates to:
  /// **'Calculando...'**
  String get calculating_text;

  /// No description provided for @settings_screen_title.
  ///
  /// In es, this message translates to:
  /// **'Configuración'**
  String get settings_screen_title;

  /// No description provided for @about_title.
  ///
  /// In es, this message translates to:
  /// **'Acerca de'**
  String get about_title;

  /// No description provided for @currency_validation_info.
  ///
  /// In es, this message translates to:
  /// **'Al seleccionar una moneda, se verificará si está disponible en este servidor'**
  String get currency_validation_info;

  /// No description provided for @checking_currency_availability.
  ///
  /// In es, this message translates to:
  /// **'Verificando disponibilidad de {currency}...'**
  String checking_currency_availability(Object currency);

  /// No description provided for @currency_added_successfully.
  ///
  /// In es, this message translates to:
  /// **'{currency} agregado correctamente'**
  String currency_added_successfully(Object currency);

  /// No description provided for @currency_not_available_on_server.
  ///
  /// In es, this message translates to:
  /// **'{currencyName} ({currency}) no está disponible en este servidor'**
  String currency_not_available_on_server(Object currency, Object currencyName);

  /// No description provided for @error_checking_currency.
  ///
  /// In es, this message translates to:
  /// **'Error verificando {currency}: {error}'**
  String error_checking_currency(Object currency, Object error);

  /// No description provided for @deep_link_login_required_title.
  ///
  /// In es, this message translates to:
  /// **'Inicio de sesión requerido'**
  String get deep_link_login_required_title;

  /// No description provided for @deep_link_login_required_message.
  ///
  /// In es, this message translates to:
  /// **'Debes iniciar sesión en tu cuenta LaChispa para procesar este pago.'**
  String get deep_link_login_required_message;

  /// No description provided for @clear_invoice_button.
  ///
  /// In es, this message translates to:
  /// **'Limpiar factura'**
  String get clear_invoice_button;

  /// No description provided for @invoice_cleared_message.
  ///
  /// In es, this message translates to:
  /// **'Factura limpiada'**
  String get invoice_cleared_message;

  /// No description provided for @invoice_monitoring_timeout_message.
  ///
  /// In es, this message translates to:
  /// **'Monitoreo detenido. Genera una nueva factura.'**
  String get invoice_monitoring_timeout_message;

  /// No description provided for @nfc_action_label.
  ///
  /// In es, this message translates to:
  /// **'NFC'**
  String get nfc_action_label;

  /// No description provided for @nfc_unavailable_message.
  ///
  /// In es, this message translates to:
  /// **'NFC no disponible en este dispositivo'**
  String get nfc_unavailable_message;

  /// No description provided for @nfc_scanning_title.
  ///
  /// In es, this message translates to:
  /// **'Cobrar con NFC'**
  String get nfc_scanning_title;

  /// No description provided for @nfc_scanning_message.
  ///
  /// In es, this message translates to:
  /// **'Acerca la Boltcard al teléfono'**
  String get nfc_scanning_message;

  /// No description provided for @nfc_charging_message.
  ///
  /// In es, this message translates to:
  /// **'Cobrando...'**
  String get nfc_charging_message;

  /// No description provided for @nfc_invalid_tag_message.
  ///
  /// In es, this message translates to:
  /// **'Tag inválido o no es una Boltcard'**
  String get nfc_invalid_tag_message;

  /// No description provided for @nfc_charge_error_prefix.
  ///
  /// In es, this message translates to:
  /// **'Error en cobro NFC: '**
  String get nfc_charge_error_prefix;

  /// No description provided for @nfc_charge_unknown_error.
  ///
  /// In es, this message translates to:
  /// **'Error desconocido al cobrar'**
  String get nfc_charge_unknown_error;

  /// No description provided for @share_ready_message.
  ///
  /// In es, this message translates to:
  /// **'Listo para compartir'**
  String get share_ready_message;

  /// No description provided for @lnurl_copied_message.
  ///
  /// In es, this message translates to:
  /// **'LNURL copiado al portapapeles'**
  String get lnurl_copied_message;

  /// No description provided for @qr_scanner_title.
  ///
  /// In es, this message translates to:
  /// **'Escanear QR'**
  String get qr_scanner_title;

  /// No description provided for @qr_scanner_instructions.
  ///
  /// In es, this message translates to:
  /// **'Apunta la cámara al código QR\npara escanear la factura o dirección'**
  String get qr_scanner_instructions;

  /// No description provided for @api_error_unauthenticated.
  ///
  /// In es, this message translates to:
  /// **'Credenciales inválidas'**
  String get api_error_unauthenticated;

  /// No description provided for @api_error_forbidden.
  ///
  /// In es, this message translates to:
  /// **'No tienes permiso para esta operación'**
  String get api_error_forbidden;

  /// No description provided for @api_error_registration_disabled.
  ///
  /// In es, this message translates to:
  /// **'Este servidor no permite el registro público'**
  String get api_error_registration_disabled;

  /// No description provided for @api_error_account_disabled.
  ///
  /// In es, this message translates to:
  /// **'Esta cuenta está deshabilitada en el servidor'**
  String get api_error_account_disabled;

  /// No description provided for @api_error_wallet_key_stale.
  ///
  /// In es, this message translates to:
  /// **'La clave de tu billetera ya no es válida. Recarga la billetera.'**
  String get api_error_wallet_key_stale;

  /// No description provided for @api_error_rate_limited.
  ///
  /// In es, this message translates to:
  /// **'Demasiados intentos. Espera un momento e inténtalo de nuevo.'**
  String get api_error_rate_limited;

  /// No description provided for @api_error_validation.
  ///
  /// In es, this message translates to:
  /// **'El servidor rechazó los datos enviados'**
  String get api_error_validation;

  /// No description provided for @api_error_server.
  ///
  /// In es, this message translates to:
  /// **'El servidor no está disponible en este momento'**
  String get api_error_server;

  /// No description provided for @api_error_network.
  ///
  /// In es, this message translates to:
  /// **'No se puede conectar con el servidor. Revisa tu conexión.'**
  String get api_error_network;

  /// No description provided for @api_error_unknown.
  ///
  /// In es, this message translates to:
  /// **'Error inesperado del servidor'**
  String get api_error_unknown;

  /// No description provided for @login_error_no_token.
  ///
  /// In es, this message translates to:
  /// **'El servidor no devolvió un token de acceso.'**
  String get login_error_no_token;

  /// No description provided for @session_end_token_revoked.
  ///
  /// In es, this message translates to:
  /// **'Tu sesión expiró o el servidor la revocó. Vuelve a iniciar sesión.'**
  String get session_end_token_revoked;

  /// No description provided for @session_end_account_disabled.
  ///
  /// In es, this message translates to:
  /// **'Tu cuenta está deshabilitada en este servidor.'**
  String get session_end_account_disabled;

  /// No description provided for @session_end_unknown.
  ///
  /// In es, this message translates to:
  /// **'Tu sesión ya no es válida. Vuelve a iniciar sesión.'**
  String get session_end_unknown;

  /// No description provided for @two_factor_title.
  ///
  /// In es, this message translates to:
  /// **'Verificación en dos pasos'**
  String get two_factor_title;

  /// No description provided for @two_factor_instructions.
  ///
  /// In es, this message translates to:
  /// **'Introduce el código de 6 dígitos de tu aplicación de autenticación.'**
  String get two_factor_instructions;

  /// No description provided for @two_factor_code_label.
  ///
  /// In es, this message translates to:
  /// **'Código'**
  String get two_factor_code_label;

  /// No description provided for @two_factor_verify.
  ///
  /// In es, this message translates to:
  /// **'Verificar'**
  String get two_factor_verify;

  /// No description provided for @two_factor_enrollment_title.
  ///
  /// In es, this message translates to:
  /// **'Configurar verificación'**
  String get two_factor_enrollment_title;

  /// No description provided for @two_factor_enrollment_instructions.
  ///
  /// In es, this message translates to:
  /// **'Añade esta cuenta a tu aplicación de autenticación (Google Authenticator, Aegis, etc.) y después introduce el código generado.'**
  String get two_factor_enrollment_instructions;

  /// No description provided for @two_factor_secret_label.
  ///
  /// In es, this message translates to:
  /// **'Clave manual'**
  String get two_factor_secret_label;

  /// No description provided for @two_factor_invalid_code.
  ///
  /// In es, this message translates to:
  /// **'Código incorrecto. Inténtalo de nuevo.'**
  String get two_factor_invalid_code;

  /// No description provided for @two_factor_recovery_title.
  ///
  /// In es, this message translates to:
  /// **'Códigos de recuperación'**
  String get two_factor_recovery_title;

  /// No description provided for @two_factor_recovery_instructions.
  ///
  /// In es, this message translates to:
  /// **'Guarda estos códigos en un lugar seguro. No se volverán a mostrar.'**
  String get two_factor_recovery_instructions;

  /// No description provided for @two_factor_continue.
  ///
  /// In es, this message translates to:
  /// **'Continuar'**
  String get two_factor_continue;

  /// No description provided for @two_factor_cancel.
  ///
  /// In es, this message translates to:
  /// **'Cancelar'**
  String get two_factor_cancel;

  /// No description provided for @two_factor_use_recovery_code.
  ///
  /// In es, this message translates to:
  /// **'Usar un código de recuperación'**
  String get two_factor_use_recovery_code;

  /// No description provided for @two_factor_use_authenticator_code.
  ///
  /// In es, this message translates to:
  /// **'Usar código del autenticador'**
  String get two_factor_use_authenticator_code;

  /// No description provided for @two_factor_recovery_code_label.
  ///
  /// In es, this message translates to:
  /// **'Código de recuperación'**
  String get two_factor_recovery_code_label;

  /// No description provided for @two_factor_challenge_missing.
  ///
  /// In es, this message translates to:
  /// **'El servidor no devolvió el desafío de verificación en dos pasos.'**
  String get two_factor_challenge_missing;

  /// No description provided for @two_factor_challenge_expired.
  ///
  /// In es, this message translates to:
  /// **'La verificación caducó. Vuelve a iniciar sesión.'**
  String get two_factor_challenge_expired;

  /// No description provided for @two_factor_enrollment_error.
  ///
  /// In es, this message translates to:
  /// **'No se pudo iniciar la configuración de verificación en dos pasos.'**
  String get two_factor_enrollment_error;

  /// No description provided for @two_factor_retry.
  ///
  /// In es, this message translates to:
  /// **'Reintentar'**
  String get two_factor_retry;

  /// No description provided for @two_factor_recovery_ack_error.
  ///
  /// In es, this message translates to:
  /// **'No se pudo confirmar que guardaste los códigos. Inténtalo de nuevo.'**
  String get two_factor_recovery_ack_error;

  /// No description provided for @two_factor_recovery_code_instructions.
  ///
  /// In es, this message translates to:
  /// **'Introduce uno de los códigos de recuperación que guardaste.'**
  String get two_factor_recovery_code_instructions;

  /// No description provided for @wallet_key_rotation_recovered.
  ///
  /// In es, this message translates to:
  /// **'El servidor renovó las claves de tu billetera y se han actualizado automáticamente. Si compartiste un QR de invoice key, genera uno nuevo.'**
  String get wallet_key_rotation_recovered;

  /// No description provided for @wallet_key_rotation_unrecoverable.
  ///
  /// In es, this message translates to:
  /// **'Las claves de tu billetera cambiaron en el servidor y no se pudieron actualizar. Vuelve a iniciar sesión.'**
  String get wallet_key_rotation_unrecoverable;

  /// No description provided for @session_end_token_revoked_version.
  ///
  /// In es, this message translates to:
  /// **'El servidor (última versión conocida: LNbits {version}) revocó tu sesión. Vuelve a iniciar sesión.'**
  String session_end_token_revoked_version(String version);

  /// No description provided for @about_app_version.
  ///
  /// In es, this message translates to:
  /// **'Versión de LaChispa: {version}'**
  String about_app_version(String version);

  /// No description provided for @about_server_version.
  ///
  /// In es, this message translates to:
  /// **'Servidor LNbits: {version}'**
  String about_server_version(String version);

  /// No description provided for @about_server_version_unknown.
  ///
  /// In es, this message translates to:
  /// **'Servidor LNbits: versión desconocida'**
  String get about_server_version_unknown;

  /// Number of available currencies shown in settings
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 moneda} other{{count} monedas}}'**
  String currency_count(int count);

  /// No description provided for @search_currencies_hint.
  ///
  /// In es, this message translates to:
  /// **'Buscar monedas...'**
  String get search_currencies_hint;

  /// No description provided for @search_select_currencies_hint.
  ///
  /// In es, this message translates to:
  /// **'Buscar y seleccionar monedas...'**
  String get search_select_currencies_hint;

  /// No description provided for @no_currencies_found.
  ///
  /// In es, this message translates to:
  /// **'No se encontraron monedas'**
  String get no_currencies_found;

  /// No description provided for @no_currencies_available.
  ///
  /// In es, this message translates to:
  /// **'No hay monedas disponibles'**
  String get no_currencies_available;

  /// No description provided for @checking_session_text.
  ///
  /// In es, this message translates to:
  /// **'Verificando sesión...'**
  String get checking_session_text;

  /// No description provided for @error_title.
  ///
  /// In es, this message translates to:
  /// **'Error'**
  String get error_title;

  /// No description provided for @server_label_prefix.
  ///
  /// In es, this message translates to:
  /// **'Servidor: '**
  String get server_label_prefix;

  /// No description provided for @signup_account_created.
  ///
  /// In es, this message translates to:
  /// **'¡Cuenta creada exitosamente! Bienvenido.'**
  String get signup_account_created;

  /// No description provided for @signup_subtitle.
  ///
  /// In es, this message translates to:
  /// **'Crea una nueva cuenta para acceder a tu billetera'**
  String get signup_subtitle;

  /// No description provided for @signup_password_saved_confirmation.
  ///
  /// In es, this message translates to:
  /// **'He anotado mi contraseña en un lugar seguro'**
  String get signup_password_saved_confirmation;

  /// Creation date label for a Lightning Address
  ///
  /// In es, this message translates to:
  /// **'Creada: {date}'**
  String created_date_label(String date);

  /// Example amount placeholder in voucher claim input
  ///
  /// In es, this message translates to:
  /// **'Ej: {amount}'**
  String voucher_example_amount_hint(int amount);

  /// Voucher amount range with minimum and maximum values
  ///
  /// In es, this message translates to:
  /// **'De {min} a {max} sats'**
  String voucher_amount_range_values(int min, int max);

  /// No description provided for @continue_button.
  ///
  /// In es, this message translates to:
  /// **'Continuar'**
  String get continue_button;

  /// No description provided for @slide_to_pay.
  ///
  /// In es, this message translates to:
  /// **'Desliza para pagar'**
  String get slide_to_pay;

  /// Etiqueta del botón de envío con el monto en la pantalla de monto
  ///
  /// In es, this message translates to:
  /// **'Enviar {amount}'**
  String send_amount_button(String amount);

  /// No description provided for @qr_from_gallery_button.
  ///
  /// In es, this message translates to:
  /// **'Galería'**
  String get qr_from_gallery_button;

  /// No description provided for @qr_decoding.
  ///
  /// In es, this message translates to:
  /// **'Decodificando QR…'**
  String get qr_decoding;

  /// No description provided for @qr_not_found_in_image.
  ///
  /// In es, this message translates to:
  /// **'No se encontró ningún código QR en la imagen seleccionada'**
  String get qr_not_found_in_image;

  /// No description provided for @error_loading_image.
  ///
  /// In es, this message translates to:
  /// **'Error al cargar la imagen'**
  String get error_loading_image;

  /// Etiqueta del valor fiat al momento de la transacción
  ///
  /// In es, this message translates to:
  /// **'Entonces'**
  String get history_then_label;

  /// Etiqueta del valor fiat actual de la transacción
  ///
  /// In es, this message translates to:
  /// **'Ahora'**
  String get history_now_label;

  /// Encabezado de sección en el historial para las transacciones de hoy
  ///
  /// In es, this message translates to:
  /// **'Hoy'**
  String get history_today_header;

  /// Encabezado de sección en el historial para las transacciones de ayer
  ///
  /// In es, this message translates to:
  /// **'Ayer'**
  String get history_yesterday_header;

  /// Title of the recent activity preview section on Home
  ///
  /// In es, this message translates to:
  /// **'Actividad reciente'**
  String get recent_activity_title;

  /// Empty state for the recent activity preview
  ///
  /// In es, this message translates to:
  /// **'Aún no hay transacciones recientes'**
  String get recent_activity_empty;

  /// Error state for the recent activity preview
  ///
  /// In es, this message translates to:
  /// **'No se pudo cargar la actividad reciente'**
  String get recent_activity_error;

  /// Generic retry action
  ///
  /// In es, this message translates to:
  /// **'Reintentar'**
  String get retry_button;

  /// Label for the transaction date in the detail sheet
  ///
  /// In es, this message translates to:
  /// **'Fecha'**
  String get transaction_detail_date;

  /// Label for the original fiat amount in the detail sheet
  ///
  /// In es, this message translates to:
  /// **'Monto original'**
  String get transaction_detail_original_amount;

  /// Label for the original fiat rate in the detail sheet
  ///
  /// In es, this message translates to:
  /// **'Tasa original'**
  String get transaction_detail_original_rate;

  /// Label for the wallet fiat amount in the detail sheet
  ///
  /// In es, this message translates to:
  /// **'Monto en billetera'**
  String get transaction_detail_wallet_amount;

  /// Label for the wallet fiat rate in the detail sheet
  ///
  /// In es, this message translates to:
  /// **'Tasa en billetera'**
  String get transaction_detail_wallet_rate;

  /// Label for the transaction fee in the detail sheet
  ///
  /// In es, this message translates to:
  /// **'Comisión'**
  String get transaction_detail_fee;

  /// No description provided for @clear_pending_invoice.
  ///
  /// In es, this message translates to:
  /// **'Ocultar del historial'**
  String get clear_pending_invoice;

  /// No description provided for @clear_pending_confirm_title.
  ///
  /// In es, this message translates to:
  /// **'¿Ocultar factura pendiente?'**
  String get clear_pending_confirm_title;

  /// No description provided for @clear_pending_confirm_message.
  ///
  /// In es, this message translates to:
  /// **'Esta factura pendiente se ocultará del historial en este dispositivo. Seguirá existiendo en el servidor LNbits hasta que expire.'**
  String get clear_pending_confirm_message;

  /// No description provided for @invoice_cleared_from_history.
  ///
  /// In es, this message translates to:
  /// **'Factura ocultada del historial'**
  String get invoice_cleared_from_history;

  /// No description provided for @two_factor_settings_subtitle.
  ///
  /// In es, this message translates to:
  /// **'Protege tu cuenta con una aplicación de autenticación'**
  String get two_factor_settings_subtitle;

  /// No description provided for @two_factor_status_enabled.
  ///
  /// In es, this message translates to:
  /// **'Activada'**
  String get two_factor_status_enabled;

  /// No description provided for @two_factor_status_disabled.
  ///
  /// In es, this message translates to:
  /// **'Desactivada'**
  String get two_factor_status_disabled;

  /// No description provided for @two_factor_status_unavailable.
  ///
  /// In es, this message translates to:
  /// **'No disponible en este servidor'**
  String get two_factor_status_unavailable;

  /// No description provided for @two_factor_unavailable_description.
  ///
  /// In es, this message translates to:
  /// **'Este servidor LNbits no tiene habilitada la verificación en dos pasos o utiliza una versión anterior.'**
  String get two_factor_unavailable_description;

  /// No description provided for @two_factor_disabled_description.
  ///
  /// In es, this message translates to:
  /// **'Añade una capa extra de seguridad a tu cuenta. Al iniciar sesión se te pedirá un código temporal de tu aplicación de autenticación (Google Authenticator, Aegis, etc.).'**
  String get two_factor_disabled_description;

  /// No description provided for @two_factor_enabled_description.
  ///
  /// In es, this message translates to:
  /// **'Tu cuenta está protegida con verificación en dos pasos.'**
  String get two_factor_enabled_description;

  /// No description provided for @two_factor_mandatory_notice.
  ///
  /// In es, this message translates to:
  /// **'El servidor exige la verificación en dos pasos y no se puede desactivar.'**
  String get two_factor_mandatory_notice;

  /// Number of remaining 2FA recovery codes
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =0{No quedan códigos de recuperación} =1{Queda 1 código de recuperación} other{Quedan {count} códigos de recuperación}}'**
  String two_factor_recovery_remaining(int count);

  /// No description provided for @two_factor_recovery_not_saved_warning.
  ///
  /// In es, this message translates to:
  /// **'Aún no has confirmado el guardado de tus códigos de recuperación. Regenera tus códigos para guardarlos y confirmarlos.'**
  String get two_factor_recovery_not_saved_warning;

  /// No description provided for @two_factor_enable_button.
  ///
  /// In es, this message translates to:
  /// **'Activar verificación en dos pasos'**
  String get two_factor_enable_button;

  /// No description provided for @two_factor_disable_button.
  ///
  /// In es, this message translates to:
  /// **'Desactivar verificación en dos pasos'**
  String get two_factor_disable_button;

  /// No description provided for @two_factor_regenerate_recovery_button.
  ///
  /// In es, this message translates to:
  /// **'Regenerar códigos de recuperación'**
  String get two_factor_regenerate_recovery_button;

  /// No description provided for @two_factor_open_authenticator_button.
  ///
  /// In es, this message translates to:
  /// **'Abrir en aplicación de autenticación'**
  String get two_factor_open_authenticator_button;

  /// No description provided for @two_factor_open_authenticator_error.
  ///
  /// In es, this message translates to:
  /// **'No se encontró una aplicación de autenticación instalada. Copia la clave manual.'**
  String get two_factor_open_authenticator_error;

  /// No description provided for @two_factor_copy_secret.
  ///
  /// In es, this message translates to:
  /// **'Copiar clave'**
  String get two_factor_copy_secret;

  /// No description provided for @two_factor_secret_copied.
  ///
  /// In es, this message translates to:
  /// **'Clave copiada al portapapeles'**
  String get two_factor_secret_copied;

  /// No description provided for @two_factor_copy_recovery_codes.
  ///
  /// In es, this message translates to:
  /// **'Copiar códigos'**
  String get two_factor_copy_recovery_codes;

  /// No description provided for @two_factor_recovery_codes_copied.
  ///
  /// In es, this message translates to:
  /// **'Códigos de recuperación copiados al portapapeles'**
  String get two_factor_recovery_codes_copied;

  /// No description provided for @two_factor_enabled_success.
  ///
  /// In es, this message translates to:
  /// **'Verificación en dos pasos activada correctamente.'**
  String get two_factor_enabled_success;

  /// No description provided for @two_factor_disabled_success.
  ///
  /// In es, this message translates to:
  /// **'Verificación en dos pasos desactivada.'**
  String get two_factor_disabled_success;

  /// No description provided for @two_factor_disable_confirm_title.
  ///
  /// In es, this message translates to:
  /// **'¿Desactivar la verificación en dos pasos?'**
  String get two_factor_disable_confirm_title;

  /// No description provided for @two_factor_disable_confirm_message.
  ///
  /// In es, this message translates to:
  /// **'Tu cuenta dejará de pedir códigos de verificación al iniciar sesión y tus códigos de recuperación actuales dejarán de funcionar.'**
  String get two_factor_disable_confirm_message;

  /// No description provided for @two_factor_regenerate_confirm_title.
  ///
  /// In es, this message translates to:
  /// **'¿Regenerar códigos de recuperación?'**
  String get two_factor_regenerate_confirm_title;

  /// No description provided for @two_factor_regenerate_confirm_message.
  ///
  /// In es, this message translates to:
  /// **'Se generarán 10 códigos nuevos y los códigos anteriores dejarán de ser válidos.'**
  String get two_factor_regenerate_confirm_message;

  /// No description provided for @two_factor_reauth_title.
  ///
  /// In es, this message translates to:
  /// **'Confirma tu identidad'**
  String get two_factor_reauth_title;

  /// No description provided for @two_factor_reauth_password_message.
  ///
  /// In es, this message translates to:
  /// **'Por seguridad, introduce tu contraseña actual para continuar.'**
  String get two_factor_reauth_password_message;

  /// No description provided for @two_factor_reauth_password_and_code_message.
  ///
  /// In es, this message translates to:
  /// **'Por seguridad, introduce tu contraseña actual y un código de tu aplicación de autenticación.'**
  String get two_factor_reauth_password_and_code_message;

  /// No description provided for @two_factor_reauth_invalid_password.
  ///
  /// In es, this message translates to:
  /// **'Contraseña incorrecta. Inténtalo de nuevo.'**
  String get two_factor_reauth_invalid_password;

  /// No description provided for @two_factor_already_enrolled.
  ///
  /// In es, this message translates to:
  /// **'La verificación en dos pasos ya está activada en esta cuenta.'**
  String get two_factor_already_enrolled;

  /// No description provided for @two_factor_recovery_ack_expired_notice.
  ///
  /// In es, this message translates to:
  /// **'La verificación en dos pasos ya está activa, pero la confirmación expiró. Asegúrate de haber guardado los códigos.'**
  String get two_factor_recovery_ack_expired_notice;

  /// No description provided for @two_factor_status_load_error.
  ///
  /// In es, this message translates to:
  /// **'No se pudo consultar el estado de la verificación en dos pasos.'**
  String get two_factor_status_load_error;

  /// No description provided for @two_factor_disable_confirm_action.
  ///
  /// In es, this message translates to:
  /// **'Desactivar'**
  String get two_factor_disable_confirm_action;

  /// No description provided for @two_factor_regenerate_confirm_action.
  ///
  /// In es, this message translates to:
  /// **'Regenerar'**
  String get two_factor_regenerate_confirm_action;

  /// No description provided for @two_factor_recovery_saved_button.
  ///
  /// In es, this message translates to:
  /// **'Ya los guardé'**
  String get two_factor_recovery_saved_button;

  /// No description provided for @two_factor_recovery_saved_checkbox.
  ///
  /// In es, this message translates to:
  /// **'He guardado estos códigos en un lugar seguro'**
  String get two_factor_recovery_saved_checkbox;

  /// No description provided for @two_factor_paste_code.
  ///
  /// In es, this message translates to:
  /// **'Pegar código'**
  String get two_factor_paste_code;

  /// No description provided for @two_factor_code_or_recovery_hint.
  ///
  /// In es, this message translates to:
  /// **'Código de 6 dígitos o código de recuperación'**
  String get two_factor_code_or_recovery_hint;

  /// No description provided for @two_factor_reauth_required_error.
  ///
  /// In es, this message translates to:
  /// **'Confirma tu identidad de nuevo para completar este cambio.'**
  String get two_factor_reauth_required_error;

  /// No description provided for @two_factor_enrollment_code_expired_hint.
  ///
  /// In es, this message translates to:
  /// **'Si el código sigue fallando, la clave de configuración pudo haber caducado (5 min). Genera una nueva clave e inténtalo de nuevo.'**
  String get two_factor_enrollment_code_expired_hint;

  /// No description provided for @two_factor_restart_enrollment_button.
  ///
  /// In es, this message translates to:
  /// **'Generar nueva clave'**
  String get two_factor_restart_enrollment_button;

  /// No description provided for @two_factor_unpersisted_session_warning.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar tu sesión actualizada en el dispositivo. Reintenta para evitar que se cierre al reiniciar la app.'**
  String get two_factor_unpersisted_session_warning;

  /// No description provided for @two_factor_save_session_retry_button.
  ///
  /// In es, this message translates to:
  /// **'Guardar sesión'**
  String get two_factor_save_session_retry_button;

  /// No description provided for @two_factor_session_saved_success.
  ///
  /// In es, this message translates to:
  /// **'Sesión guardada en el dispositivo.'**
  String get two_factor_session_saved_success;

  /// No description provided for @two_factor_status_reauth_button.
  ///
  /// In es, this message translates to:
  /// **'Confirmar identidad'**
  String get two_factor_status_reauth_button;

  /// No description provided for @two_factor_status_reauth_message.
  ///
  /// In es, this message translates to:
  /// **'Confirma tu identidad para ver el estado de la verificación en dos pasos.'**
  String get two_factor_status_reauth_message;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'de',
    'en',
    'es',
    'fr',
    'it',
    'pt',
    'ru',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'it':
      return AppLocalizationsIt();
    case 'pt':
      return AppLocalizationsPt();
    case 'ru':
      return AppLocalizationsRu();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
