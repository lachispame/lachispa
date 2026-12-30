// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get welcome_title => '¡Bienvenido a La Chispa!';

  @override
  String get welcome_subtitle => 'Lightning para todos';

  @override
  String get welcome_hero_prefix => 'Paga con';

  @override
  String get welcome_hero_tagline => 'Lightning, en tu bolsillo.';

  @override
  String get welcome_powered_by => 'Impulsado por';

  @override
  String get welcome_server_label => 'SERVIDOR';

  @override
  String get welcome_server_change => 'Cambiar';

  @override
  String get get_started_button => 'Comenzar';

  @override
  String get tap_to_start_hint => 'Tan fácil como encender una chispa';

  @override
  String get choose_option_title => 'Conecta con tu servidor LNBits favorito';

  @override
  String get create_new_wallet_title => 'Crear Nueva Billetera';

  @override
  String get create_new_wallet_subtitle =>
      'Configurar tu propia billetera Lightning';

  @override
  String get use_existing_wallet_title => 'Usar Billetera Existente';

  @override
  String get use_existing_wallet_subtitle =>
      'Conectar a una billetera Lightning';

  @override
  String get server_settings_title => 'Servidor actual';

  @override
  String get change_server_button => 'Cambiar servidor';

  @override
  String get server_url_label => 'URL del Servidor';

  @override
  String get admin_label => 'Administrador';

  @override
  String get admin_key_label => 'Clave de Administrador';

  @override
  String get invoice_key_label => 'Clave de Facturación';

  @override
  String get server_url_placeholder => 'https://demo.lnbits.com';

  @override
  String get admin_key_placeholder => 'Ingresa la clave de administrador';

  @override
  String get invoice_key_placeholder => 'Ingresa la clave de facturación';

  @override
  String get connect_button => 'Conectar';

  @override
  String get connecting_button => 'CONECTANDO...';

  @override
  String get connection_error_prefix => 'Error de conexión: ';

  @override
  String get login_title => 'Iniciar Sesión';

  @override
  String get username_label => 'Nombre de Usuario';

  @override
  String get password_label => 'Contraseña';

  @override
  String get username_placeholder => 'Introduce tu nombre de usuario';

  @override
  String get password_placeholder => 'Introduce tu contraseña';

  @override
  String get login_button => 'Iniciar Sesión';

  @override
  String get logging_in_button => 'INICIANDO SESIÓN...';

  @override
  String get no_account_question => '¿No tienes cuenta? ';

  @override
  String get register_link => 'Regístrate';

  @override
  String get login_error_prefix => 'Error en el inicio de sesión: ';

  @override
  String get create_account_title => 'Crear Cuenta';

  @override
  String get signup_username_label => 'Nombre de Usuario';

  @override
  String get signup_password_label => 'Contraseña';

  @override
  String get confirm_password_label => 'Confirmar Contraseña';

  @override
  String get signup_username_placeholder => 'Introduce un nombre de usuario';

  @override
  String get signup_password_placeholder => 'Introduce una contraseña';

  @override
  String get confirm_password_placeholder => 'Repite tu contraseña';

  @override
  String get create_account_button => 'Crear Cuenta';

  @override
  String get creating_account_button => 'CREANDO CUENTA...';

  @override
  String get already_have_account_question => '¿Ya tienes cuenta? ';

  @override
  String get login_link => 'Iniciar Sesión';

  @override
  String get passwords_mismatch_error => 'Las contraseñas no coinciden';

  @override
  String get account_creation_error_prefix => 'Error al crear cuenta: ';

  @override
  String get wallet_title => 'Billetera';

  @override
  String get balance_label => 'Saldo';

  @override
  String get receive_button => 'Recibir';

  @override
  String get send_button => 'Enviar';

  @override
  String get history_button => 'Historial';

  @override
  String get settings_button => 'Configuración';

  @override
  String get loading_text => 'Cargando...';

  @override
  String get history_title => 'Historial';

  @override
  String get loading_transactions_text => 'Cargando transacciones...';

  @override
  String get no_transactions_text => 'No hay transacciones';

  @override
  String get no_transactions_description =>
      'Aún no has realizado ninguna transacción.';

  @override
  String get sent_label => 'Enviado';

  @override
  String get received_label => 'Recibido';

  @override
  String get pending_label => 'Pendiente';

  @override
  String get failed_label => 'Fallida';

  @override
  String get loading_transactions_error_prefix =>
      'Error cargando transacciones: ';

  @override
  String get create_lnaddress_label => 'o también puedes crear una:';

  @override
  String get lightning_address_title => 'Dirección Lightning';

  @override
  String get loading_address_text => 'Cargando dirección...';

  @override
  String get your_lightning_address_label => 'Tu dirección Lightning:';

  @override
  String get not_available_text => 'No disponible';

  @override
  String get share_button => 'Compartir';

  @override
  String get copy_button => 'Copiar';

  @override
  String get address_copied_message => 'Dirección copiada al portapapeles';

  @override
  String get loading_address_error_prefix =>
      'Error cargando dirección Lightning: ';

  @override
  String get settings_title => 'Acerca de';

  @override
  String get lightning_address_option => 'Dirección Lightning';

  @override
  String get lightning_address_description => 'Ver tu dirección Lightning';

  @override
  String get logout_option => 'Cerrar Sesión';

  @override
  String get logout_description => 'Desconectar de la cuenta actual';

  @override
  String get confirm_logout_title => 'Confirmar Cierre de Sesión';

  @override
  String get confirm_logout_message =>
      '¿Estás seguro de que deseas cerrar sesión?';

  @override
  String get cancel_button => 'Cancelar';

  @override
  String get logout_confirm_button => 'Cerrar Sesión';

  @override
  String get receive_title => 'Recibir';

  @override
  String get amount_sats_label => 'Solicitar Monto';

  @override
  String get amount_label => 'Cantidad';

  @override
  String get currency_label => 'Moneda';

  @override
  String get description_label => 'Descripción';

  @override
  String get amount_sats_placeholder => 'Introduce el monto en sats';

  @override
  String get description_placeholder => 'Descripción opcional';

  @override
  String get optional_description_label => 'Descripción (Opcional)';

  @override
  String get copy_lightning_address => 'Copiar Lightning Address';

  @override
  String get copy_lnurl => 'Copiar LNURL';

  @override
  String get generate_invoice_button => 'Generar Factura';

  @override
  String get generating_button => 'GENERANDO...';

  @override
  String get invoice_generated_message => 'Factura generada correctamente';

  @override
  String get invoice_generation_error_prefix => 'Error generando factura: ';

  @override
  String get send_title => 'Enviar';

  @override
  String get paste_invoice_placeholder => 'Pega factura, LNURL o dirección';

  @override
  String get paste_button => 'Pegar';

  @override
  String get scan_button => 'Escanear';

  @override
  String get voucher_scan_title => 'Escanear Voucher';

  @override
  String get voucher_scan_instructions =>
      'Apunta tu cámara al código QR del voucher LNURL-withdraw';

  @override
  String get voucher_scan_subtitle =>
      'La aplicación detectará automáticamente el voucher y te permitirá cobrarlo';

  @override
  String get voucher_scan_button => 'Escanear QR';

  @override
  String get voucher_tap_to_scan => 'Toca para abrir la cámara';

  @override
  String get voucher_manual_input => 'Introducir código manualmente';

  @override
  String get voucher_processing => 'Procesando...';

  @override
  String get voucher_manual_input_hint =>
      'Pega el código LNURL-withdraw del voucher:';

  @override
  String get voucher_manual_input_placeholder => 'lnurl1...';

  @override
  String get process_button => 'Procesar';

  @override
  String get voucher_detected_title => 'Voucher Detectado';

  @override
  String get voucher_fixed_amount => 'Cantidad fija:';

  @override
  String get voucher_amount_range => 'Rango disponible:';

  @override
  String get voucher_amount_to_claim => 'Cantidad a cobrar:';

  @override
  String voucher_min_max_hint(int min, int max) {
    return 'Mínimo: $min sats • Máximo: $max sats';
  }

  @override
  String get voucher_claim_button => 'Cobrar Voucher';

  @override
  String voucher_amount_invalid(int min, int max) {
    return 'Cantidad inválida. Debe estar entre $min y $max sats';
  }

  @override
  String get voucher_claimed_title => '¡Voucher cobrado!';

  @override
  String get voucher_claimed_subtitle =>
      'Los fondos aparecerán en tu wallet en unos momentos.';

  @override
  String get voucher_invalid_code => 'Código no válido';

  @override
  String get voucher_not_valid_lnurl =>
      'El código escaneado no es un voucher LNURL-withdraw válido.';

  @override
  String get voucher_processing_error => 'Error procesando el voucher';

  @override
  String get voucher_already_claimed => 'Voucher ya cobrado';

  @override
  String get voucher_already_claimed_desc =>
      'Este voucher ya fue usado y no puede ser cobrado nuevamente.';

  @override
  String get voucher_expired => 'Voucher expirado';

  @override
  String get voucher_expired_desc =>
      'Este voucher ha expirado y ya no es válido.';

  @override
  String get voucher_not_found => 'Voucher no encontrado';

  @override
  String get voucher_not_found_desc =>
      'Este voucher no pudo ser encontrado o puede haber sido eliminado.';

  @override
  String get voucher_server_error => 'Error del servidor';

  @override
  String get voucher_server_error_desc =>
      'Hubo un problema con el servidor del voucher. Inténtalo de nuevo más tarde.';

  @override
  String get voucher_connection_error => 'Error de conexión';

  @override
  String get voucher_connection_error_desc =>
      'Verifica tu conexión a internet e inténtalo de nuevo.';

  @override
  String get voucher_invalid_amount => 'Cantidad inválida';

  @override
  String get voucher_invalid_amount_desc =>
      'La cantidad del voucher no es válida o se ha corrompido.';

  @override
  String get voucher_insufficient_funds => 'Fondos insuficientes';

  @override
  String get voucher_insufficient_funds_desc =>
      'El voucher no tiene suficientes fondos disponibles.';

  @override
  String get voucher_generic_error => 'No se pudo procesar el voucher';

  @override
  String get voucher_generic_error_desc =>
      'Hubo un error inesperado procesando este voucher. Inténtalo de nuevo o contacta soporte.';

  @override
  String get pay_button => 'PAGAR';

  @override
  String get processing_button => 'PROCESANDO...';

  @override
  String get payment_instruction_text =>
      'Pega una factura Lightning, LNURL o dirección';

  @override
  String get payment_processing_error_prefix => 'Error procesando el pago: ';

  @override
  String get no_active_session_error => 'Sin sesión activa';

  @override
  String get no_primary_wallet_error => 'No hay wallet principal disponible';

  @override
  String get invoice_decoding_error_prefix => 'Error decodificando factura: ';

  @override
  String get send_to_title => 'Enviar a';

  @override
  String get clear_button => 'C';

  @override
  String get decimal_button => '.';

  @override
  String get loading_rates_text => 'Cargando tipo de cambio...';

  @override
  String get send_button_prefix => 'ENVIAR ';

  @override
  String get amount_processing_button => 'PROCESANDO...';

  @override
  String get exchange_rates_error => 'Error cargando tipos de cambio';

  @override
  String get invalid_amount_error => 'Por favor ingresa un monto válido';

  @override
  String get amount_payment_error_prefix => 'Error procesando pago: ';

  @override
  String get amount_no_session_error => 'Sin sesión activa';

  @override
  String get amount_no_wallet_error => 'Sin billetera principal disponible';

  @override
  String get sending_lnurl_payment => 'Enviando pago LNURL...';

  @override
  String get sending_lightning_payment =>
      'Sending Lightning Address payment...';

  @override
  String get lnurl_payment_pending =>
      'Pago LNURL pendiente - Factura Hold detectada';

  @override
  String get lnurl_payment_success => 'Pago LNURL completado exitosamente!';

  @override
  String get lightning_payment_pending =>
      'Pago Lightning Address pendiente - Factura Hold detectada';

  @override
  String get lightning_payment_success =>
      'Pago Lightning Address completado exitosamente!';

  @override
  String get insufficient_balance_error =>
      'Saldo insuficiente para realizar el pago';

  @override
  String get payment_error_fee_reserve_required =>
      'Balance insuficiente para cubrir tarifas de ruta';

  @override
  String get payment_error_already_paid => 'Esta factura ya fue pagada';

  @override
  String get payment_error_still_pending =>
      'Ya hay un pago en proceso para esta factura';

  @override
  String get payment_error_route_not_found =>
      'No se encontró ruta para este pago';

  @override
  String get payment_error_payment_not_found =>
      'El pago no existe en esta billetera';

  @override
  String payment_error_lnurl_generic(Object detail) {
    return 'Error LNURL: $detail';
  }

  @override
  String get payment_error_auth =>
      'Error de autenticación. Verifica tus credenciales.';

  @override
  String get payment_error_server =>
      'Error del servidor Lightning. Intenta de nuevo.';

  @override
  String get payment_result_completed_title => '¡Pago enviado!';

  @override
  String get payment_result_completed_subtitle =>
      'Tu pago Lightning se ha completado.';

  @override
  String get payment_result_pending_title => 'Pago pendiente';

  @override
  String get payment_result_pending_subtitle =>
      'Tu pago sigue en proceso. Puedes consultar su estado en el Historial.';

  @override
  String get payment_result_failed_title => 'Pago fallido';

  @override
  String get payment_result_failed_subtitle =>
      'El pago no se completó. Revisa el Historial antes de reintentar.';

  @override
  String get payment_result_destination_label => 'Destino';

  @override
  String get payment_result_fee_label => 'Comisión';

  @override
  String get payment_result_time_label => 'Fecha y hora';

  @override
  String get payment_result_done_button => 'Listo';

  @override
  String get payment_received_title => '¡Pago recibido!';

  @override
  String get payment_result_receipt_caption => 'Comprobante de pago';

  @override
  String get payment_error_network =>
      'Error de conexión. Revisa tu historial antes de reintentar.';

  @override
  String get payment_error_timeout =>
      'Tiempo de espera agotado. Revisa tu historial antes de reintentar.';

  @override
  String payment_error_unknown(Object code) {
    return 'Error desconocido ($code)';
  }

  @override
  String get confirm_payment_title => 'Confirmar Pago';

  @override
  String get invoice_description_label => 'Descripción';

  @override
  String get no_description_text => 'Sin descripción';

  @override
  String get invoice_status_label => 'Estado';

  @override
  String get expired_status => 'Expirada';

  @override
  String get valid_status => 'Válida';

  @override
  String get expiration_label => 'Expiración';

  @override
  String get payment_hash_label => 'Hash de Pago';

  @override
  String get recipient_label => 'Destinatario';

  @override
  String get cancel_button_confirm => 'Cancelar';

  @override
  String get pay_button_confirm => 'Pagar';

  @override
  String get confirm_button => 'Confirmar';

  @override
  String get expired_button_text => 'Expirada';

  @override
  String get sending_button => 'Enviando...';

  @override
  String get invoice_expired_error =>
      'La factura ha expirado y no se puede pagar';

  @override
  String get amountless_invoice_error =>
      'Factura sin monto no soportada. Solicite una factura con un monto específico.';

  @override
  String payment_sent_status(Object status) {
    return 'Pago enviado - Estado: $status';
  }

  @override
  String get confirm_no_session_error => 'Sin sesión activa';

  @override
  String get confirm_no_wallet_error => 'No hay wallet principal disponible';

  @override
  String get payment_pending_hold => 'Pago pendiente - Factura Hold detectada';

  @override
  String get payment_completed_success => 'Pago completado exitosamente';

  @override
  String get payment_sent_status_prefix => 'Pago enviado - Estado: ';

  @override
  String get payment_sending_error_prefix => 'Error enviando pago: ';

  @override
  String get language_selector_title => 'Idioma';

  @override
  String get language_selector_description => 'Cambiar idioma de la aplicación';

  @override
  String get select_language => 'Seleccionar idioma';

  @override
  String get theme_selector_title => 'Tema';

  @override
  String get theme_selector_description =>
      'Cambiar apariencia de la aplicación';

  @override
  String get select_theme => 'Seleccionar tema';

  @override
  String get theme_lachispa => 'LaChispa';

  @override
  String get theme_light => 'Claro';

  @override
  String get theme_dark => 'Oscuro';

  @override
  String get theme_pizzaday => 'Pizza Day';

  @override
  String get copy_invoice_button => 'Copiar factura';

  @override
  String get invoice_copied_message => 'Factura copiada al portapapeles';

  @override
  String get no_wallet_error => 'Sin billetera principal disponible';

  @override
  String get invalid_session_error => 'Sin sesión activa';

  @override
  String get send_error_prefix => 'Error procesando el envío: ';

  @override
  String get decode_invoice_error_prefix => 'Error decodificando factura: ';

  @override
  String get payment_success => 'Pago completado exitosamente';

  @override
  String get expiry_label => 'Expiración';

  @override
  String get processing_text => 'procesando';

  @override
  String get paste_input_hint => 'Pega factura, LNURL o dirección';

  @override
  String get conversion_rate_error => 'Error cargando tipos de cambio';

  @override
  String get instant_payments_feature => 'Pagos instantáneos';

  @override
  String get favorite_server_feature => 'Con tu servidor favorito';

  @override
  String get receive_info_text =>
      '• Comparte tu Lightning Address para recibir pagos de cualquier monto\n\n• El código QR se resuelve automáticamente a LNURL para máxima compatibilidad\n\n• Los pagos se reciben directamente en esta billetera';

  @override
  String get payment_description_example => 'Ej: Pago por servicios';

  @override
  String get remember_password_label => 'Recordar contraseña';

  @override
  String get server_prefix => 'Servidor: ';

  @override
  String get login_subtitle =>
      'Ingresa tus credenciales para acceder a tu billetera';

  @override
  String get username_required_error => 'El nombre de usuario es requerido';

  @override
  String get username_length_error =>
      'El nombre de usuario debe tener al menos 3 caracteres';

  @override
  String get password_required_error => 'La contraseña es requerida';

  @override
  String get password_length_error =>
      'La contraseña debe tener al menos 6 caracteres';

  @override
  String get saved_users_header => 'Usuarios guardados';

  @override
  String get tap_to_autocomplete_hint => 'Toca para autocompletar contraseña';

  @override
  String get delete_credentials_title => 'Eliminar credenciales';

  @override
  String get delete_credentials_message =>
      'Al desmarcar esta opción, las credenciales guardadas para este usuario serán eliminadas.\n\n¿Estás seguro de que quieres continuar?';

  @override
  String get delete_credentials_cancel => 'Cancelar';

  @override
  String get delete_credentials_confirm => 'Eliminar';

  @override
  String get close_dialog => 'Cerrar';

  @override
  String get credentials_found_message =>
      'Credenciales encontradas - la contraseña será recordada';

  @override
  String get password_will_be_remembered =>
      'La contraseña será recordada después del login';

  @override
  String get password_saved_successfully => 'Contraseña guardada exitosamente';

  @override
  String get password_save_failed => 'No se pudo guardar la contraseña';

  @override
  String get about_app_subtitle => 'Billetera Lightning';

  @override
  String get about_app_description =>
      'Una aplicación móvil para gestionar Bitcoin a través de Lightning Network usando LNBits como backend.';

  @override
  String get about_app_sister =>
      'Hermana de ElCaju. Impulsado por Cuba Bitcoin.';

  @override
  String get lightning_address_copy => 'Copiar';

  @override
  String get lightning_address_default => 'Por defecto';

  @override
  String get lightning_address_delete => 'Eliminar';

  @override
  String get lightning_address_is_default => 'Es por defecto';

  @override
  String get lightning_address_set_default => 'Establecer como por defecto';

  @override
  String get lightning_address_delete_title => 'Eliminar dirección Lightning';

  @override
  String lightning_address_delete_confirm(String address) {
    return '¿Seguro que quieres eliminar $address?';
  }

  @override
  String get lightning_address_created_success => 'Dirección Lightning creada';

  @override
  String get lightning_address_deleted_success =>
      'Dirección Lightning eliminada';

  @override
  String lightning_address_set_default_success(String address) {
    return '$address es ahora tu dirección Lightning por defecto';
  }

  @override
  String get create_new_wallet_help => 'Crear nueva billetera';

  @override
  String get create_wallet_short_description =>
      'Para crear una nueva billetera, accede a tu panel LNBits desde el navegador y usa la opción \"Crear billetera\".';

  @override
  String get create_wallet_detailed_instructions =>
      'Para crear una nueva billetera:\n\n1. Abre tu navegador web\n2. Accede a tu servidor LNBits\n3. Inicia sesión con tu cuenta\n4. Busca el botón \"Crear billetera\"\n5. Asigna un nombre a tu nueva billetera\n6. Regresa a LaChispa y actualiza tus billeteras\n\nLa nueva billetera aparecerá automáticamente en tu lista.';

  @override
  String get fixed_float_loading => 'Cargando Fixed Float...';

  @override
  String get fixed_float_description =>
      'Intercambia criptomonedas con\ntasas fijas y sin registro';

  @override
  String get fixed_float_webview_error =>
      'WebView no disponible en esta plataforma.\nSe abrirá en navegador externo.';

  @override
  String get fixed_float_open_button => 'Abrir Fixed Float';

  @override
  String fixed_float_error_opening(String error) {
    return 'Error abriendo Fixed Float: $error';
  }

  @override
  String get fixed_float_external_browser =>
      'Se abrirá Fixed Float en navegador externo';

  @override
  String get fixed_float_within_app =>
      'Abre Fixed Float dentro de la aplicación';

  @override
  String get add_note_optional => 'Añadir una nota (opcional)';

  @override
  String get currency_settings_title => 'Selección de Monedas';

  @override
  String get currency_settings_subtitle => 'Selecciona tus monedas preferidas';

  @override
  String get available_currencies => 'Monedas Disponibles';

  @override
  String get selected_currencies => 'Monedas Seleccionadas';

  @override
  String get select_currencies_hint =>
      'Selecciona monedas de la lista de arriba';

  @override
  String get preview_title => 'Vista Previa';

  @override
  String get tap_to_cycle => 'Toca para cambiar monedas';

  @override
  String get calculating_text => 'Calculando...';

  @override
  String get settings_screen_title => 'Configuración';

  @override
  String get about_title => 'Acerca de';

  @override
  String get currency_validation_info =>
      'Al seleccionar una moneda, se verificará si está disponible en este servidor';

  @override
  String checking_currency_availability(Object currency) {
    return 'Verificando disponibilidad de $currency...';
  }

  @override
  String currency_added_successfully(Object currency) {
    return '$currency agregado correctamente';
  }

  @override
  String currency_not_available_on_server(
    Object currency,
    Object currencyName,
  ) {
    return '$currencyName ($currency) no está disponible en este servidor';
  }

  @override
  String error_checking_currency(Object currency, Object error) {
    return 'Error verificando $currency: $error';
  }

  @override
  String get deep_link_login_required_title => 'Inicio de sesión requerido';

  @override
  String get deep_link_login_required_message =>
      'Debes iniciar sesión en tu cuenta LaChispa para procesar este pago.';

  @override
  String get clear_invoice_button => 'Limpiar factura';

  @override
  String get invoice_cleared_message => 'Factura limpiada';

  @override
  String get invoice_monitoring_timeout_message =>
      'Monitoreo detenido. Genera una nueva factura.';

  @override
  String get nfc_action_label => 'NFC';

  @override
  String get nfc_unavailable_message => 'NFC no disponible en este dispositivo';

  @override
  String get nfc_scanning_title => 'Cobrar con NFC';

  @override
  String get nfc_scanning_message => 'Acerca la Boltcard al teléfono';

  @override
  String get nfc_charging_message => 'Cobrando...';

  @override
  String get nfc_invalid_tag_message => 'Tag inválido o no es una Boltcard';

  @override
  String get nfc_charge_error_prefix => 'Error en cobro NFC: ';

  @override
  String get nfc_charge_unknown_error => 'Error desconocido al cobrar';

  @override
  String get share_ready_message => 'Listo para compartir';

  @override
  String get lnurl_copied_message => 'LNURL copiado al portapapeles';

  @override
  String get qr_scanner_title => 'Escanear QR';

  @override
  String get qr_scanner_instructions =>
      'Apunta la cámara al código QR\npara escanear la factura o dirección';

  @override
  String get api_error_unauthenticated => 'Credenciales inválidas';

  @override
  String get api_error_forbidden => 'No tienes permiso para esta operación';

  @override
  String get api_error_registration_disabled =>
      'Este servidor no permite el registro público';

  @override
  String get api_error_account_disabled =>
      'Esta cuenta está deshabilitada en el servidor';

  @override
  String get api_error_wallet_key_stale =>
      'La clave de tu billetera ya no es válida. Recarga la billetera.';

  @override
  String get api_error_rate_limited =>
      'Demasiados intentos. Espera un momento e inténtalo de nuevo.';

  @override
  String get api_error_validation => 'El servidor rechazó los datos enviados';

  @override
  String get api_error_server =>
      'El servidor no está disponible en este momento';

  @override
  String get api_error_network =>
      'No se puede conectar con el servidor. Revisa tu conexión.';

  @override
  String get api_error_unknown => 'Error inesperado del servidor';

  @override
  String get login_error_no_token =>
      'El servidor no devolvió un token de acceso.';

  @override
  String get session_end_token_revoked =>
      'Tu sesión expiró o el servidor la revocó. Vuelve a iniciar sesión.';

  @override
  String get session_end_account_disabled =>
      'Tu cuenta está deshabilitada en este servidor.';

  @override
  String get session_end_unknown =>
      'Tu sesión ya no es válida. Vuelve a iniciar sesión.';

  @override
  String get two_factor_title => 'Verificación en dos pasos';

  @override
  String get two_factor_instructions =>
      'Introduce el código de 6 dígitos de tu aplicación de autenticación.';

  @override
  String get two_factor_code_label => 'Código';

  @override
  String get two_factor_verify => 'Verificar';

  @override
  String get two_factor_enrollment_title => 'Configurar verificación';

  @override
  String get two_factor_enrollment_instructions =>
      'Añade esta cuenta a tu aplicación de autenticación (Google Authenticator, Aegis, etc.) y después introduce el código generado.';

  @override
  String get two_factor_secret_label => 'Clave manual';

  @override
  String get two_factor_invalid_code =>
      'Código incorrecto. Inténtalo de nuevo.';

  @override
  String get two_factor_recovery_title => 'Códigos de recuperación';

  @override
  String get two_factor_recovery_instructions =>
      'Guarda estos códigos en un lugar seguro. No se volverán a mostrar.';

  @override
  String get two_factor_continue => 'Continuar';

  @override
  String get two_factor_cancel => 'Cancelar';

  @override
  String get two_factor_use_recovery_code => 'Usar un código de recuperación';

  @override
  String get two_factor_use_authenticator_code =>
      'Usar código del autenticador';

  @override
  String get two_factor_recovery_code_label => 'Código de recuperación';

  @override
  String get two_factor_challenge_missing =>
      'El servidor no devolvió el desafío de verificación en dos pasos.';

  @override
  String get two_factor_challenge_expired =>
      'La verificación caducó. Vuelve a iniciar sesión.';

  @override
  String get two_factor_enrollment_error =>
      'No se pudo iniciar la configuración de verificación en dos pasos.';

  @override
  String get two_factor_retry => 'Reintentar';

  @override
  String get two_factor_recovery_ack_error =>
      'No se pudo confirmar que guardaste los códigos. Inténtalo de nuevo.';

  @override
  String get two_factor_recovery_code_instructions =>
      'Introduce uno de los códigos de recuperación que guardaste.';

  @override
  String get wallet_key_rotation_recovered =>
      'El servidor renovó las claves de tu billetera y se han actualizado automáticamente. Si compartiste un QR de invoice key, genera uno nuevo.';

  @override
  String get wallet_key_rotation_unrecoverable =>
      'Las claves de tu billetera cambiaron en el servidor y no se pudieron actualizar. Vuelve a iniciar sesión.';

  @override
  String session_end_token_revoked_version(String version) {
    return 'El servidor (última versión conocida: LNbits $version) revocó tu sesión. Vuelve a iniciar sesión.';
  }

  @override
  String about_app_version(String version) {
    return 'Versión de LaChispa: $version';
  }

  @override
  String about_server_version(String version) {
    return 'Servidor LNbits: $version';
  }

  @override
  String get about_server_version_unknown =>
      'Servidor LNbits: versión desconocida';

  @override
  String currency_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count monedas',
      one: '1 moneda',
    );
    return '$_temp0';
  }

  @override
  String get search_currencies_hint => 'Buscar monedas...';

  @override
  String get search_select_currencies_hint => 'Buscar y seleccionar monedas...';

  @override
  String get no_currencies_found => 'No se encontraron monedas';

  @override
  String get no_currencies_available => 'No hay monedas disponibles';

  @override
  String get checking_session_text => 'Verificando sesión...';

  @override
  String get error_title => 'Error';

  @override
  String get server_label_prefix => 'Servidor: ';

  @override
  String get signup_account_created =>
      '¡Cuenta creada exitosamente! Bienvenido.';

  @override
  String get signup_subtitle =>
      'Crea una nueva cuenta para acceder a tu billetera';

  @override
  String get signup_password_saved_confirmation =>
      'He anotado mi contraseña en un lugar seguro';

  @override
  String created_date_label(String date) {
    return 'Creada: $date';
  }

  @override
  String voucher_example_amount_hint(int amount) {
    return 'Ej: $amount';
  }

  @override
  String voucher_amount_range_values(int min, int max) {
    return 'De $min a $max sats';
  }

  @override
  String get continue_button => 'Continuar';

  @override
  String get slide_to_pay => 'Desliza para pagar';

  @override
  String send_amount_button(String amount) {
    return 'Enviar $amount';
  }

  @override
  String get qr_from_gallery_button => 'Galería';

  @override
  String get qr_decoding => 'Decodificando QR…';

  @override
  String get qr_not_found_in_image =>
      'No se encontró ningún código QR en la imagen seleccionada';

  @override
  String get error_loading_image => 'Error al cargar la imagen';

  @override
  String get history_then_label => 'Entonces';

  @override
  String get history_now_label => 'Ahora';

  @override
  String get history_today_header => 'Hoy';

  @override
  String get history_yesterday_header => 'Ayer';

  @override
  String get recent_activity_title => 'Actividad reciente';

  @override
  String get recent_activity_empty => 'Aún no hay transacciones recientes';

  @override
  String get recent_activity_error => 'No se pudo cargar la actividad reciente';

  @override
  String get retry_button => 'Reintentar';

  @override
  String get transaction_detail_date => 'Fecha';

  @override
  String get transaction_detail_original_amount => 'Monto original';

  @override
  String get transaction_detail_original_rate => 'Tasa original';

  @override
  String get transaction_detail_wallet_amount => 'Monto en billetera';

  @override
  String get transaction_detail_wallet_rate => 'Tasa en billetera';

  @override
  String get transaction_detail_fee => 'Comisión';

  @override
  String get clear_pending_invoice => 'Ocultar del historial';

  @override
  String get clear_pending_confirm_title => '¿Ocultar factura pendiente?';

  @override
  String get clear_pending_confirm_message =>
      'Esta factura pendiente se ocultará del historial en este dispositivo. Seguirá existiendo en el servidor LNbits hasta que expire.';

  @override
  String get invoice_cleared_from_history => 'Factura ocultada del historial';

  @override
  String get two_factor_settings_subtitle =>
      'Protege tu cuenta con una aplicación de autenticación';

  @override
  String get two_factor_status_enabled => 'Activada';

  @override
  String get two_factor_status_disabled => 'Desactivada';

  @override
  String get two_factor_status_unavailable => 'No disponible en este servidor';

  @override
  String get two_factor_unavailable_description =>
      'Este servidor LNbits no tiene habilitada la verificación en dos pasos o utiliza una versión anterior.';

  @override
  String get two_factor_disabled_description =>
      'Añade una capa extra de seguridad a tu cuenta. Al iniciar sesión se te pedirá un código temporal de tu aplicación de autenticación (Google Authenticator, Aegis, etc.).';

  @override
  String get two_factor_enabled_description =>
      'Tu cuenta está protegida con verificación en dos pasos.';

  @override
  String get two_factor_mandatory_notice =>
      'El servidor exige la verificación en dos pasos y no se puede desactivar.';

  @override
  String two_factor_recovery_remaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Quedan $count códigos de recuperación',
      one: 'Queda 1 código de recuperación',
      zero: 'No quedan códigos de recuperación',
    );
    return '$_temp0';
  }

  @override
  String get two_factor_recovery_not_saved_warning =>
      'Aún no has confirmado el guardado de tus códigos de recuperación. Regenera tus códigos para guardarlos y confirmarlos.';

  @override
  String get two_factor_enable_button => 'Activar verificación en dos pasos';

  @override
  String get two_factor_disable_button =>
      'Desactivar verificación en dos pasos';

  @override
  String get two_factor_regenerate_recovery_button =>
      'Regenerar códigos de recuperación';

  @override
  String get two_factor_open_authenticator_button =>
      'Abrir en aplicación de autenticación';

  @override
  String get two_factor_open_authenticator_error =>
      'No se encontró una aplicación de autenticación instalada. Copia la clave manual.';

  @override
  String get two_factor_copy_secret => 'Copiar clave';

  @override
  String get two_factor_secret_copied => 'Clave copiada al portapapeles';

  @override
  String get two_factor_copy_recovery_codes => 'Copiar códigos';

  @override
  String get two_factor_recovery_codes_copied =>
      'Códigos de recuperación copiados al portapapeles';

  @override
  String get two_factor_enabled_success =>
      'Verificación en dos pasos activada correctamente.';

  @override
  String get two_factor_disabled_success =>
      'Verificación en dos pasos desactivada.';

  @override
  String get two_factor_disable_confirm_title =>
      '¿Desactivar la verificación en dos pasos?';

  @override
  String get two_factor_disable_confirm_message =>
      'Tu cuenta dejará de pedir códigos de verificación al iniciar sesión y tus códigos de recuperación actuales dejarán de funcionar.';

  @override
  String get two_factor_regenerate_confirm_title =>
      '¿Regenerar códigos de recuperación?';

  @override
  String get two_factor_regenerate_confirm_message =>
      'Se generarán 10 códigos nuevos y los códigos anteriores dejarán de ser válidos.';

  @override
  String get two_factor_reauth_title => 'Confirma tu identidad';

  @override
  String get two_factor_reauth_password_message =>
      'Por seguridad, introduce tu contraseña actual para continuar.';

  @override
  String get two_factor_reauth_password_and_code_message =>
      'Por seguridad, introduce tu contraseña actual y un código de tu aplicación de autenticación.';

  @override
  String get two_factor_reauth_invalid_password =>
      'Contraseña incorrecta. Inténtalo de nuevo.';

  @override
  String get two_factor_already_enrolled =>
      'La verificación en dos pasos ya está activada en esta cuenta.';

  @override
  String get two_factor_recovery_ack_expired_notice =>
      'La verificación en dos pasos ya está activa, pero la confirmación expiró. Asegúrate de haber guardado los códigos.';

  @override
  String get two_factor_status_load_error =>
      'No se pudo consultar el estado de la verificación en dos pasos.';

  @override
  String get two_factor_disable_confirm_action => 'Desactivar';

  @override
  String get two_factor_regenerate_confirm_action => 'Regenerar';

  @override
  String get two_factor_recovery_saved_button => 'Ya los guardé';

  @override
  String get two_factor_recovery_saved_checkbox =>
      'He guardado estos códigos en un lugar seguro';

  @override
  String get two_factor_paste_code => 'Pegar código';

  @override
  String get two_factor_code_or_recovery_hint =>
      'Código de 6 dígitos o código de recuperación';

  @override
  String get two_factor_reauth_required_error =>
      'Confirma tu identidad de nuevo para completar este cambio.';

  @override
  String get two_factor_enrollment_code_expired_hint =>
      'Si el código sigue fallando, la clave de configuración pudo haber caducado (5 min). Genera una nueva clave e inténtalo de nuevo.';

  @override
  String get two_factor_restart_enrollment_button => 'Generar nueva clave';

  @override
  String get two_factor_unpersisted_session_warning =>
      'No se pudo guardar tu sesión actualizada en el dispositivo. Reintenta para evitar que se cierre al reiniciar la app.';

  @override
  String get two_factor_save_session_retry_button => 'Guardar sesión';

  @override
  String get two_factor_session_saved_success =>
      'Sesión guardada en el dispositivo.';

  @override
  String get two_factor_status_reauth_button => 'Confirmar identidad';

  @override
  String get two_factor_status_reauth_message =>
      'Confirma tu identidad para ver el estado de la verificación en dos pasos.';
}
