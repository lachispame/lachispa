// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get welcome_title => 'Добро пожаловать в La Chispa!';

  @override
  String get welcome_subtitle => 'Lightning для всех';

  @override
  String get welcome_hero_prefix => 'Плати через';

  @override
  String get welcome_hero_tagline => 'Lightning, в твоём кармане.';

  @override
  String get welcome_powered_by => 'При поддержке';

  @override
  String get welcome_server_label => 'СЕРВЕР';

  @override
  String get welcome_server_change => 'Сменить';

  @override
  String get get_started_button => 'Начать';

  @override
  String get tap_to_start_hint => 'Просто как зажечь искру';

  @override
  String get choose_option_title =>
      'Подключитесь к вашему любимому серверу LNBits';

  @override
  String get create_new_wallet_title => 'Создать новый кошелек';

  @override
  String get create_new_wallet_subtitle => 'Настройте ваш Lightning кошелек';

  @override
  String get use_existing_wallet_title => 'Использовать существующий кошелек';

  @override
  String get use_existing_wallet_subtitle =>
      'Подключитесь к Lightning кошельку';

  @override
  String get server_settings_title => 'Текущий сервер';

  @override
  String get change_server_button => 'Изменить сервер';

  @override
  String get server_url_label => 'URL сервера';

  @override
  String get admin_label => 'Администратор';

  @override
  String get admin_key_label => 'Ключ администратора';

  @override
  String get invoice_key_label => 'Ключ счета';

  @override
  String get server_url_placeholder => 'https://demo.lnbits.com';

  @override
  String get admin_key_placeholder => 'Введите ключ администратора';

  @override
  String get invoice_key_placeholder => 'Введите ключ счета';

  @override
  String get connect_button => 'Подключить';

  @override
  String get connecting_button => 'ПОДКЛЮЧЕНИЕ...';

  @override
  String get connection_error_prefix => 'Ошибка подключения: ';

  @override
  String get login_title => 'Войти';

  @override
  String get username_label => 'Имя пользователя';

  @override
  String get password_label => 'Пароль';

  @override
  String get username_placeholder => 'Введите ваше имя пользователя';

  @override
  String get password_placeholder => 'Введите ваш пароль';

  @override
  String get login_button => 'Войти';

  @override
  String get logging_in_button => 'ВХОД...';

  @override
  String get no_account_question => 'Нет аккаунта? ';

  @override
  String get register_link => 'Зарегистрироваться';

  @override
  String get login_error_prefix => 'Ошибка входа: ';

  @override
  String get create_account_title => 'Создать аккаунт';

  @override
  String get signup_username_label => 'Имя пользователя';

  @override
  String get signup_password_label => 'Пароль';

  @override
  String get confirm_password_label => 'Подтвердите пароль';

  @override
  String get signup_username_placeholder => 'Введите имя пользователя';

  @override
  String get signup_password_placeholder => 'Введите пароль';

  @override
  String get confirm_password_placeholder => 'Повторите ваш пароль';

  @override
  String get create_account_button => 'Создать аккаунт';

  @override
  String get creating_account_button => 'СОЗДАНИЕ АККАУНТА...';

  @override
  String get already_have_account_question => 'Уже есть аккаунт? ';

  @override
  String get login_link => 'Войти';

  @override
  String get passwords_mismatch_error => 'Пароли не совпадают';

  @override
  String get account_creation_error_prefix => 'Ошибка создания аккаунта: ';

  @override
  String get wallet_title => 'Кошелек';

  @override
  String get balance_label => 'Баланс';

  @override
  String get receive_button => 'Получить';

  @override
  String get send_button => 'Отправить';

  @override
  String get history_button => 'История';

  @override
  String get settings_button => 'Настройки';

  @override
  String get loading_text => 'Загрузка...';

  @override
  String get history_title => 'История';

  @override
  String get loading_transactions_text => 'Загрузка транзакций...';

  @override
  String get no_transactions_text => 'Нет транзакций';

  @override
  String get no_transactions_description => 'У вас пока нет транзакций.';

  @override
  String get sent_label => 'Отправлено';

  @override
  String get received_label => 'Получено';

  @override
  String get pending_label => 'В ожидании';

  @override
  String get failed_label => 'Не удалось';

  @override
  String get loading_transactions_error_prefix =>
      'Ошибка загрузки транзакций: ';

  @override
  String get create_lnaddress_label => 'или вы также можете создать:';

  @override
  String get lightning_address_title => 'Lightning адрес';

  @override
  String get loading_address_text => 'Загрузка адреса...';

  @override
  String get your_lightning_address_label => 'Ваш Lightning адрес:';

  @override
  String get not_available_text => 'Недоступно';

  @override
  String get share_button => 'Поделиться';

  @override
  String get copy_button => 'Копировать';

  @override
  String get address_copied_message => 'Адрес скопирован в буфер обмена';

  @override
  String get loading_address_error_prefix =>
      'Ошибка загрузки Lightning адреса: ';

  @override
  String get settings_title => 'Информация';

  @override
  String get lightning_address_option => 'Lightning адрес';

  @override
  String get lightning_address_description => 'Просмотреть ваш Lightning адрес';

  @override
  String get logout_option => 'Выйти';

  @override
  String get logout_description => 'Выйти из текущего аккаунта';

  @override
  String get confirm_logout_title => 'Подтвердить выход';

  @override
  String get confirm_logout_message => 'Вы уверены, что хотите выйти?';

  @override
  String get cancel_button => 'Отмена';

  @override
  String get logout_confirm_button => 'Выйти';

  @override
  String get receive_title => 'Получить';

  @override
  String get amount_sats_label => 'Запрашиваемая сумма';

  @override
  String get amount_label => 'Сумма';

  @override
  String get currency_label => 'Валюта';

  @override
  String get description_label => 'Описание';

  @override
  String get amount_sats_placeholder => 'Введите сумму в сатоши';

  @override
  String get description_placeholder => 'Необязательное описание';

  @override
  String get optional_description_label => 'Описание (Необязательно)';

  @override
  String get copy_lightning_address => 'Копировать Lightning адрес';

  @override
  String get copy_lnurl => 'Копировать LNURL';

  @override
  String get generate_invoice_button => 'Создать счет';

  @override
  String get generating_button => 'СОЗДАНИЕ...';

  @override
  String get invoice_generated_message => 'Счет успешно создан';

  @override
  String get invoice_generation_error_prefix => 'Ошибка создания счета: ';

  @override
  String get send_title => 'Отправить';

  @override
  String get paste_invoice_placeholder => 'Вставьте счет, LNURL или адрес';

  @override
  String get paste_button => 'Вставить';

  @override
  String get scan_button => 'Сканировать';

  @override
  String get voucher_scan_title => 'Сканировать ваучер';

  @override
  String get voucher_scan_instructions =>
      'Наведите камеру на QR-код ваучера LNURL-withdraw';

  @override
  String get voucher_scan_subtitle =>
      'Приложение автоматически обнаружит ваучер и позволит вам его активировать';

  @override
  String get voucher_scan_button => 'Сканировать QR';

  @override
  String get voucher_tap_to_scan => 'Нажмите, чтобы открыть камеру';

  @override
  String get voucher_manual_input => 'Ввести код вручную';

  @override
  String get voucher_processing => 'Обработка...';

  @override
  String get voucher_manual_input_hint =>
      'Вставьте код ваучера LNURL-withdraw:';

  @override
  String get voucher_manual_input_placeholder => 'lnurl1...';

  @override
  String get process_button => 'Обработать';

  @override
  String get voucher_detected_title => 'Ваучер обнаружен';

  @override
  String get voucher_fixed_amount => 'Фиксированная сумма:';

  @override
  String get voucher_amount_range => 'Доступный диапазон:';

  @override
  String get voucher_amount_to_claim => 'Сумма к получению:';

  @override
  String voucher_min_max_hint(int min, int max) {
    return 'Мин: $min сатоши • Макс: $max сатоши';
  }

  @override
  String get voucher_claim_button => 'Активировать ваучер';

  @override
  String voucher_amount_invalid(int min, int max) {
    return 'Неверная сумма. Должна быть между $min и $max сатоши';
  }

  @override
  String get voucher_claimed_title => 'Ваучер активирован!';

  @override
  String get voucher_claimed_subtitle =>
      'Средства вскоре появятся в вашем кошельке.';

  @override
  String get voucher_invalid_code => 'Неверный код';

  @override
  String get voucher_not_valid_lnurl =>
      'Отсканированный код не является действительным ваучером LNURL-withdraw.';

  @override
  String get voucher_processing_error => 'Ошибка обработки ваучера';

  @override
  String get voucher_already_claimed => 'Ваучер уже активирован';

  @override
  String get voucher_already_claimed_desc =>
      'Этот ваучер уже был использован и не может быть активирован повторно.';

  @override
  String get voucher_expired => 'Ваучер истек';

  @override
  String get voucher_expired_desc =>
      'Этот ваучер истек и больше не действителен.';

  @override
  String get voucher_not_found => 'Ваучер не найден';

  @override
  String get voucher_not_found_desc =>
      'Этот ваучер не найден или мог быть удален.';

  @override
  String get voucher_server_error => 'Ошибка сервера';

  @override
  String get voucher_server_error_desc =>
      'Возникла проблема с сервером ваучеров. Попробуйте еще раз позже.';

  @override
  String get voucher_connection_error => 'Ошибка соединения';

  @override
  String get voucher_connection_error_desc =>
      'Проверьте подключение к интернету и попробуйте еще раз.';

  @override
  String get voucher_invalid_amount => 'Неверная сумма';

  @override
  String get voucher_invalid_amount_desc =>
      'Сумма ваучера недействительна или была повреждена.';

  @override
  String get voucher_insufficient_funds => 'Недостаточно средств';

  @override
  String get voucher_insufficient_funds_desc =>
      'У ваучера недостаточно доступных средств.';

  @override
  String get voucher_generic_error => 'Не удается обработать ваучер';

  @override
  String get voucher_generic_error_desc =>
      'Произошла неожиданная ошибка при обработке этого ваучера. Попробуйте еще раз или обратитесь в поддержку.';

  @override
  String get pay_button => 'ОПЛАТИТЬ';

  @override
  String get processing_button => 'ОБРАБОТКА...';

  @override
  String get payment_instruction_text =>
      'Вставьте Lightning счет, LNURL или адрес';

  @override
  String get payment_processing_error_prefix => 'Ошибка обработки платежа: ';

  @override
  String get no_active_session_error => 'Нет активной сессии';

  @override
  String get no_primary_wallet_error => 'Нет доступного основного кошелька';

  @override
  String get invoice_decoding_error_prefix => 'Ошибка декодирования счета: ';

  @override
  String get send_to_title => 'Отправить на';

  @override
  String get clear_button => 'C';

  @override
  String get decimal_button => '.';

  @override
  String get loading_rates_text => 'Загрузка курсов...';

  @override
  String get send_button_prefix => 'ОТПРАВИТЬ ';

  @override
  String get amount_processing_button => 'ОБРАБОТКА...';

  @override
  String get exchange_rates_error => 'Ошибка загрузки обменных курсов';

  @override
  String get invalid_amount_error => 'Введите действительную сумму';

  @override
  String get amount_payment_error_prefix => 'Ошибка обработки платежа: ';

  @override
  String get amount_no_session_error => 'Нет активной сессии';

  @override
  String get amount_no_wallet_error => 'Нет доступного основного кошелька';

  @override
  String get sending_lnurl_payment => 'Отправка LNURL платежа...';

  @override
  String get sending_lightning_payment =>
      'Отправка Lightning Address платежа...';

  @override
  String get lnurl_payment_pending =>
      'LNURL платеж ожидает - Обнаружен счет-холд';

  @override
  String get lnurl_payment_success => 'LNURL платеж успешно завершен!';

  @override
  String get lightning_payment_pending =>
      'Lightning Address платеж ожидает - Обнаружен счет-холд';

  @override
  String get lightning_payment_success =>
      'Lightning Address платеж успешно завершен!';

  @override
  String get insufficient_balance_error =>
      'Недостаточно средств для совершения платежа';

  @override
  String get payment_error_fee_reserve_required =>
      'Недостаточно средств для покрытия комиссий маршрутизации';

  @override
  String get payment_error_already_paid => 'Этот счёт уже оплачен';

  @override
  String get payment_error_still_pending =>
      'Платёж по этому счёту уже выполняется';

  @override
  String get payment_error_route_not_found => 'Маршрут для платежа не найден';

  @override
  String get payment_error_payment_not_found =>
      'Платёж не найден в этом кошельке';

  @override
  String payment_error_lnurl_generic(Object detail) {
    return 'Ошибка LNURL: $detail';
  }

  @override
  String get payment_error_auth =>
      'Ошибка аутентификации. Проверьте учётные данные.';

  @override
  String get payment_error_server =>
      'Ошибка сервера Lightning. Попробуйте ещё раз.';

  @override
  String get payment_result_completed_title => 'Платёж отправлен!';

  @override
  String get payment_result_completed_subtitle =>
      'Ваш платёж Lightning выполнен.';

  @override
  String get payment_result_pending_title => 'Платёж в обработке';

  @override
  String get payment_result_pending_subtitle =>
      'Ваш платёж ещё обрабатывается. Вы можете проверить его статус в Истории.';

  @override
  String get payment_result_failed_title => 'Платёж не выполнен';

  @override
  String get payment_result_failed_subtitle =>
      'Платёж не прошёл. Проверьте историю, прежде чем повторять.';

  @override
  String get payment_result_destination_label => 'Получатель';

  @override
  String get payment_result_fee_label => 'Комиссия';

  @override
  String get payment_result_time_label => 'Дата и время';

  @override
  String get payment_result_done_button => 'Готово';

  @override
  String get payment_received_title => 'Платёж получен!';

  @override
  String get payment_result_receipt_caption => 'Квитанция об оплате';

  @override
  String get payment_error_network =>
      'Ошибка подключения. Проверьте историю перед повторной попыткой.';

  @override
  String get payment_error_timeout =>
      'Превышено время ожидания. Проверьте историю перед повторной попыткой.';

  @override
  String payment_error_unknown(Object code) {
    return 'Неизвестная ошибка ($code)';
  }

  @override
  String get confirm_payment_title => 'Подтвердить платеж';

  @override
  String get invoice_description_label => 'Описание';

  @override
  String get no_description_text => 'Нет описания';

  @override
  String get invoice_status_label => 'Статус';

  @override
  String get expired_status => 'Истек';

  @override
  String get valid_status => 'Действителен';

  @override
  String get expiration_label => 'Истечение';

  @override
  String get payment_hash_label => 'Хеш платежа';

  @override
  String get recipient_label => 'Получатель';

  @override
  String get cancel_button_confirm => 'Отмена';

  @override
  String get pay_button_confirm => 'Оплатить';

  @override
  String get confirm_button => 'Подтвердить';

  @override
  String get expired_button_text => 'Истек';

  @override
  String get sending_button => 'Отправка...';

  @override
  String get invoice_expired_error => 'Счет истек и не может быть оплачен';

  @override
  String get amountless_invoice_error =>
      'Счет без суммы не поддерживается. Запросите счет с указанной суммой.';

  @override
  String payment_sent_status(Object status) {
    return 'Платеж отправлен - Статус: $status';
  }

  @override
  String get confirm_no_session_error => 'Нет активной сессии';

  @override
  String get confirm_no_wallet_error => 'Нет доступного основного кошелька';

  @override
  String get payment_pending_hold => 'Платеж ожидает - Обнаружен счет-холд';

  @override
  String get payment_completed_success => 'Платеж успешно завершен';

  @override
  String get payment_sent_status_prefix => 'Платеж отправлен - Статус: ';

  @override
  String get payment_sending_error_prefix => 'Ошибка отправки платежа: ';

  @override
  String get language_selector_title => 'Язык';

  @override
  String get language_selector_description => 'Изменить язык приложения';

  @override
  String get select_language => 'Выбрать язык';

  @override
  String get theme_selector_title => 'Тема';

  @override
  String get theme_selector_description => 'Изменить оформление приложения';

  @override
  String get select_theme => 'Выбрать тему';

  @override
  String get theme_lachispa => 'LaChispa';

  @override
  String get theme_light => 'Светлая';

  @override
  String get theme_dark => 'Тёмная';

  @override
  String get theme_pizzaday => 'Pizza Day';

  @override
  String get copy_invoice_button => 'Копировать счёт';

  @override
  String get invoice_copied_message => 'Счёт скопирован в буфер обмена';

  @override
  String get no_wallet_error => 'Нет доступного основного кошелька';

  @override
  String get invalid_session_error => 'Нет активной сессии';

  @override
  String get send_error_prefix => 'Ошибка обработки отправки: ';

  @override
  String get decode_invoice_error_prefix => 'Ошибка декодирования счета: ';

  @override
  String get payment_success => 'Платеж успешно завершен';

  @override
  String get expiry_label => 'Истечение';

  @override
  String get processing_text => 'обработка';

  @override
  String get paste_input_hint => 'Вставьте счет, LNURL или адрес';

  @override
  String get conversion_rate_error => 'Ошибка загрузки обменных курсов';

  @override
  String get instant_payments_feature => 'Мгновенные платежи';

  @override
  String get favorite_server_feature => 'С вашим любимым сервером';

  @override
  String get receive_info_text =>
      '• Поделитесь своим Lightning адресом для получения платежей любой суммы\n\n• QR-код автоматически разрешается в LNURL для максимальной совместимости\n\n• Платежи поступают непосредственно в этот кошелек';

  @override
  String get payment_description_example => 'Например: Оплата услуг';

  @override
  String get remember_password_label => 'Запомнить пароль';

  @override
  String get server_prefix => 'Сервер: ';

  @override
  String get login_subtitle =>
      'Введите ваши учетные данные для доступа к кошельку';

  @override
  String get username_required_error => 'Требуется имя пользователя';

  @override
  String get username_length_error =>
      'Имя пользователя должно содержать не менее 3 символов';

  @override
  String get password_required_error => 'Требуется пароль';

  @override
  String get password_length_error =>
      'Пароль должен содержать не менее 6 символов';

  @override
  String get saved_users_header => 'Сохраненные пользователи';

  @override
  String get tap_to_autocomplete_hint => 'Нажмите для автозаполнения пароля';

  @override
  String get delete_credentials_title => 'Удалить учетные данные';

  @override
  String get delete_credentials_message =>
      'Сняв этот флажок, сохраненные учетные данные для этого пользователя будут удалены.\n\nВы уверены, что хотите продолжить?';

  @override
  String get delete_credentials_cancel => 'Отмена';

  @override
  String get delete_credentials_confirm => 'Удалить';

  @override
  String get close_dialog => 'Закрыть';

  @override
  String get credentials_found_message =>
      'Учетные данные найдены - пароль будет запомнен';

  @override
  String get password_will_be_remembered => 'Пароль будет запомнен после входа';

  @override
  String get password_saved_successfully => 'Пароль успешно сохранен';

  @override
  String get password_save_failed => 'Не удалось сохранить пароль';

  @override
  String get about_app_subtitle => 'Lightning кошелек';

  @override
  String get about_app_description =>
      'Мобильное приложение для управления Bitcoin через Lightning Network с использованием LNBits в качестве бэкенда.';

  @override
  String get about_app_sister => 'Сестра ElCaju. При поддержке Cuba Bitcoin.';

  @override
  String get lightning_address_copy => 'Копировать';

  @override
  String get lightning_address_default => 'По умолчанию';

  @override
  String get lightning_address_delete => 'Удалить';

  @override
  String get lightning_address_is_default => 'По умолчанию';

  @override
  String get lightning_address_set_default => 'Установить по умолчанию';

  @override
  String get lightning_address_delete_title => 'Удалить Lightning-адрес';

  @override
  String lightning_address_delete_confirm(String address) {
    return 'Вы уверены, что хотите удалить $address?';
  }

  @override
  String get lightning_address_created_success => 'Lightning-адрес создан';

  @override
  String get lightning_address_deleted_success => 'Lightning-адрес удалён';

  @override
  String lightning_address_set_default_success(String address) {
    return '$address теперь ваш Lightning-адрес по умолчанию';
  }

  @override
  String get create_new_wallet_help => 'Создать новый кошелек';

  @override
  String get create_wallet_short_description =>
      'Чтобы создать новый кошелек, войдите в панель LNBits через браузер и используйте опцию \\\"Создать кошелек\\\".';

  @override
  String get create_wallet_detailed_instructions =>
      'Чтобы создать новый кошелек:\n\n1. Откройте веб-браузер\n2. Войдите на ваш сервер LNBits\n3. Войдите в свой аккаунт\n4. Найдите кнопку \"Создать кошелек\"\n5. Дайте имя вашему новому кошельку\n6. Вернитесь в LaChispa и обновите ваши кошельки\n\nНовый кошелек автоматически появится в вашем списке.';

  @override
  String get fixed_float_loading => 'Загрузка Fixed Float...';

  @override
  String get fixed_float_description =>
      'Обменивайте криптовалюты по\nфиксированным курсам без регистрации';

  @override
  String get fixed_float_webview_error =>
      'WebView недоступен на этой платформе.\nОткроется во внешнем браузере.';

  @override
  String get fixed_float_open_button => 'Открыть Fixed Float';

  @override
  String fixed_float_error_opening(String error) {
    return 'Ошибка открытия Fixed Float: $error';
  }

  @override
  String get fixed_float_external_browser =>
      'Откроет Fixed Float во внешнем браузере';

  @override
  String get fixed_float_within_app => 'Открывает Fixed Float в приложении';

  @override
  String get add_note_optional => 'Добавить заметку (необязательно)';

  @override
  String get currency_settings_title => 'Выбор валют';

  @override
  String get currency_settings_subtitle =>
      'Выберите ваши предпочитаемые валюты';

  @override
  String get available_currencies => 'Доступные валюты';

  @override
  String get selected_currencies => 'Выбранные валюты';

  @override
  String get select_currencies_hint => 'Выберите валюты из списка выше';

  @override
  String get preview_title => 'Предпросмотр';

  @override
  String get tap_to_cycle => 'Нажмите для переключения валют';

  @override
  String get calculating_text => 'Вычисление...';

  @override
  String get settings_screen_title => 'Настройки';

  @override
  String get about_title => 'Информация';

  @override
  String get currency_validation_info =>
      'При выборе валюты будет проверено, доступна ли она на этом сервере';

  @override
  String checking_currency_availability(Object currency) {
    return 'Проверка доступности $currency...';
  }

  @override
  String currency_added_successfully(Object currency) {
    return '$currency успешно добавлен';
  }

  @override
  String currency_not_available_on_server(
    Object currency,
    Object currencyName,
  ) {
    return '$currencyName ($currency) недоступна на этом сервере';
  }

  @override
  String error_checking_currency(Object currency, Object error) {
    return 'Ошибка при проверке $currency: $error';
  }

  @override
  String get deep_link_login_required_title => 'Требуется вход в систему';

  @override
  String get deep_link_login_required_message =>
      'Вы должны войти в свою учетную запись LaChispa для обработки этого платежа.';

  @override
  String get clear_invoice_button => 'Очистить счёт';

  @override
  String get invoice_cleared_message => 'Счёт очищен';

  @override
  String get invoice_monitoring_timeout_message =>
      'Мониторинг остановлен. Создайте новый счёт.';

  @override
  String get nfc_action_label => 'NFC';

  @override
  String get nfc_unavailable_message => 'NFC недоступен на этом устройстве';

  @override
  String get nfc_scanning_title => 'Приём через NFC';

  @override
  String get nfc_scanning_message => 'Поднесите Boltcard к телефону';

  @override
  String get nfc_charging_message => 'Списание...';

  @override
  String get nfc_invalid_tag_message => 'Неверный тег или это не Boltcard';

  @override
  String get nfc_charge_error_prefix => 'Ошибка приёма по NFC: ';

  @override
  String get nfc_charge_unknown_error => 'Неизвестная ошибка при списании';

  @override
  String get share_ready_message => 'Готово к отправке';

  @override
  String get lnurl_copied_message => 'LNURL скопирован в буфер обмена';

  @override
  String get qr_scanner_title => 'Сканировать QR';

  @override
  String get qr_scanner_instructions =>
      'Наведите камеру на QR-код\nчтобы сканировать счёт или адрес';

  @override
  String get api_error_unauthenticated => 'Неверные учётные данные';

  @override
  String get api_error_forbidden => 'У вас нет прав на эту операцию';

  @override
  String get api_error_registration_disabled =>
      'Этот сервер не разрешает публичную регистрацию';

  @override
  String get api_error_account_disabled =>
      'Эта учётная запись отключена на сервере';

  @override
  String get api_error_wallet_key_stale =>
      'Ключ вашего кошелька больше недействителен. Перезагрузите кошелёк.';

  @override
  String get api_error_rate_limited =>
      'Слишком много попыток. Подождите и повторите.';

  @override
  String get api_error_validation => 'Сервер отклонил отправленные данные';

  @override
  String get api_error_server => 'Сервер сейчас недоступен';

  @override
  String get api_error_network =>
      'Не удаётся подключиться к серверу. Проверьте соединение.';

  @override
  String get api_error_unknown => 'Неожиданная ошибка сервера';

  @override
  String get login_error_no_token => 'Сервер не вернул токен доступа.';

  @override
  String get session_end_token_revoked =>
      'Ваша сессия истекла или была отозвана сервером. Войдите снова.';

  @override
  String get session_end_account_disabled =>
      'Ваша учётная запись отключена на этом сервере.';

  @override
  String get session_end_unknown =>
      'Ваша сессия больше недействительна. Войдите снова.';

  @override
  String get two_factor_title => 'Двухэтапная проверка';

  @override
  String get two_factor_instructions =>
      'Введите 6-значный код из приложения-аутентификатора.';

  @override
  String get two_factor_code_label => 'Код';

  @override
  String get two_factor_verify => 'Подтвердить';

  @override
  String get two_factor_enrollment_title => 'Настройка проверки';

  @override
  String get two_factor_enrollment_instructions =>
      'Добавьте эту учётную запись в приложение-аутентификатор (Google Authenticator, Aegis и т. п.), затем введите сгенерированный код.';

  @override
  String get two_factor_secret_label => 'Ручной ключ';

  @override
  String get two_factor_invalid_code => 'Неверный код. Попробуйте снова.';

  @override
  String get two_factor_recovery_title => 'Коды восстановления';

  @override
  String get two_factor_recovery_instructions =>
      'Сохраните эти коды в надёжном месте. Они больше не будут показаны.';

  @override
  String get two_factor_continue => 'Продолжить';

  @override
  String get two_factor_cancel => 'Отмена';

  @override
  String get two_factor_use_recovery_code => 'Использовать код восстановления';

  @override
  String get two_factor_use_authenticator_code =>
      'Использовать код аутентификатора';

  @override
  String get two_factor_recovery_code_label => 'Код восстановления';

  @override
  String get two_factor_challenge_missing =>
      'Сервер не вернул запрос двухфакторной проверки.';

  @override
  String get two_factor_challenge_expired =>
      'Время проверки истекло. Войдите снова.';

  @override
  String get two_factor_enrollment_error =>
      'Не удалось начать настройку двухфакторной аутентификации.';

  @override
  String get two_factor_retry => 'Повторить';

  @override
  String get two_factor_recovery_ack_error =>
      'Не удалось подтвердить сохранение кодов на сервере. Попробуйте снова.';

  @override
  String get two_factor_recovery_code_instructions =>
      'Введите один из сохранённых кодов восстановления.';

  @override
  String get wallet_key_rotation_recovered =>
      'Сервер обновил ключи вашего кошелька, и они были обновлены автоматически. Если вы делились QR-кодом invoice key, создайте новый.';

  @override
  String get wallet_key_rotation_unrecoverable =>
      'Ключи вашего кошелька изменились на сервере, и их не удалось обновить. Войдите снова.';

  @override
  String session_end_token_revoked_version(String version) {
    return 'Сервер (последняя известная версия: LNbits $version) отозвал вашу сессию. Войдите снова.';
  }

  @override
  String about_app_version(String version) {
    return 'Версия LaChispa: $version';
  }

  @override
  String about_server_version(String version) {
    return 'Сервер LNbits: $version';
  }

  @override
  String get about_server_version_unknown => 'Сервер LNbits: версия неизвестна';

  @override
  String currency_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count валют',
      few: '$count валюты',
      one: '$count валюта',
    );
    return '$_temp0';
  }

  @override
  String get search_currencies_hint => 'Поиск валют...';

  @override
  String get search_select_currencies_hint => 'Поиск и выбор валют...';

  @override
  String get no_currencies_found => 'Валюты не найдены';

  @override
  String get no_currencies_available => 'Нет доступных валют';

  @override
  String get checking_session_text => 'Проверка сессии...';

  @override
  String get error_title => 'Ошибка';

  @override
  String get server_label_prefix => 'Сервер: ';

  @override
  String get signup_account_created =>
      'Аккаунт успешно создан! Добро пожаловать.';

  @override
  String get signup_subtitle => 'Создайте новый аккаунт для доступа к кошельку';

  @override
  String get signup_password_saved_confirmation =>
      'Я записал свой пароль в надёжном месте';

  @override
  String created_date_label(String date) {
    return 'Создано: $date';
  }

  @override
  String voucher_example_amount_hint(int amount) {
    return 'Напр.: $amount';
  }

  @override
  String voucher_amount_range_values(int min, int max) {
    return 'От $min до $max сатоши';
  }

  @override
  String get continue_button => 'Продолжить';

  @override
  String get slide_to_pay => 'Проведите для оплаты';

  @override
  String send_amount_button(String amount) {
    return 'Отправить $amount';
  }

  @override
  String get qr_from_gallery_button => 'Галерея';

  @override
  String get qr_decoding => 'Декодирование QR…';

  @override
  String get qr_not_found_in_image =>
      'QR-код не найден в выбранном изображении';

  @override
  String get error_loading_image => 'Ошибка загрузки изображения';

  @override
  String get history_then_label => 'Тогда';

  @override
  String get history_now_label => 'Сейчас';

  @override
  String get history_today_header => 'Сегодня';

  @override
  String get history_yesterday_header => 'Вчера';

  @override
  String get recent_activity_title => 'Недавняя активность';

  @override
  String get recent_activity_empty => 'Пока нет недавних транзакций';

  @override
  String get recent_activity_error =>
      'Не удалось загрузить недавнюю активность';

  @override
  String get retry_button => 'Повторить';

  @override
  String get transaction_detail_date => 'Дата';

  @override
  String get transaction_detail_original_amount => 'Исходная сумма';

  @override
  String get transaction_detail_original_rate => 'Исходный курс';

  @override
  String get transaction_detail_wallet_amount => 'Сумма в кошельке';

  @override
  String get transaction_detail_wallet_rate => 'Курс в кошельке';

  @override
  String get transaction_detail_fee => 'Комиссия';

  @override
  String get clear_pending_invoice => 'Скрыть из истории';

  @override
  String get clear_pending_confirm_title => 'Скрыть ожидающий счёт?';

  @override
  String get clear_pending_confirm_message =>
      'Этот ожидающий счёт будет скрыт из истории на этом устройстве. Он останется на сервере LNbits до истечения срока действия.';

  @override
  String get invoice_cleared_from_history => 'Счёт скрыт из истории';

  @override
  String get two_factor_settings_subtitle =>
      'Защитите аккаунт с помощью приложения-аутентификатора';

  @override
  String get two_factor_status_enabled => 'Включена';

  @override
  String get two_factor_status_disabled => 'Отключена';

  @override
  String get two_factor_status_unavailable => 'Недоступно на этом сервере';

  @override
  String get two_factor_unavailable_description =>
      'На этом сервере LNbits двухэтапная проверка отключена или используется более старая версия.';

  @override
  String get two_factor_disabled_description =>
      'Добавьте дополнительный уровень защиты для вашего аккаунта. При входе потребуется временный код из приложения-аутентификатора (Google Authenticator, Aegis и др.).';

  @override
  String get two_factor_enabled_description =>
      'Ваш аккаунт защищён двухэтапной проверкой.';

  @override
  String get two_factor_mandatory_notice =>
      'Этот сервер требует двухэтапную проверку; её нельзя отключить.';

  @override
  String two_factor_recovery_remaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Осталось $count кодов восстановления',
      few: 'Осталось $count кода восстановления',
      one: 'Остался 1 код восстановления',
      zero: 'Кодов восстановления не осталось',
    );
    return '$_temp0';
  }

  @override
  String get two_factor_recovery_not_saved_warning =>
      'Вы ещё не подтвердили сохранение кодов восстановления. Создайте новые коды восстановления, чтобы сохранить и подтвердить их.';

  @override
  String get two_factor_enable_button => 'Включить двухэтапную проверку';

  @override
  String get two_factor_disable_button => 'Отключить двухэтапную проверку';

  @override
  String get two_factor_regenerate_recovery_button =>
      'Создать новые коды восстановления';

  @override
  String get two_factor_open_authenticator_button =>
      'Открыть в приложении-аутентификаторе';

  @override
  String get two_factor_open_authenticator_error =>
      'Приложение-аутентификатор не найдено. Скопируйте ключ вручную.';

  @override
  String get two_factor_copy_secret => 'Скопировать ключ';

  @override
  String get two_factor_secret_copied => 'Ключ скопирован в буфер обмена';

  @override
  String get two_factor_copy_recovery_codes => 'Скопировать коды';

  @override
  String get two_factor_recovery_codes_copied =>
      'Коды восстановления скопированы в буфер обмена';

  @override
  String get two_factor_enabled_success =>
      'Двухэтапная проверка успешно включена.';

  @override
  String get two_factor_disabled_success => 'Двухэтапная проверка отключена.';

  @override
  String get two_factor_disable_confirm_title =>
      'Отключить двухэтапную проверку?';

  @override
  String get two_factor_disable_confirm_message =>
      'При входе больше не будут запрашиваться коды подтверждения, а текущие коды восстановления перестанут работать.';

  @override
  String get two_factor_regenerate_confirm_title =>
      'Создать новые коды восстановления?';

  @override
  String get two_factor_regenerate_confirm_message =>
      'Будут созданы 10 новых кодов, а прежние станут недействительными.';

  @override
  String get two_factor_reauth_title => 'Подтвердите личность';

  @override
  String get two_factor_reauth_password_message =>
      'В целях безопасности введите текущий пароль, чтобы продолжить.';

  @override
  String get two_factor_reauth_password_and_code_message =>
      'В целях безопасности введите текущий пароль и код из приложения-аутентификатора.';

  @override
  String get two_factor_reauth_invalid_password =>
      'Неверный пароль. Попробуйте ещё раз.';

  @override
  String get two_factor_already_enrolled =>
      'Двухэтапная проверка уже включена для этого аккаунта.';

  @override
  String get two_factor_recovery_ack_expired_notice =>
      'Двухэтапная проверка включена, но время подтверждения истекло. Убедитесь, что вы сохранили коды.';

  @override
  String get two_factor_status_load_error =>
      'Не удалось проверить статус двухэтапной проверки.';

  @override
  String get two_factor_disable_confirm_action => 'Отключить';

  @override
  String get two_factor_regenerate_confirm_action => 'Создать';

  @override
  String get two_factor_recovery_saved_button => 'Я сохранил их';

  @override
  String get two_factor_recovery_saved_checkbox =>
      'Я сохранил эти коды в надёжном месте';

  @override
  String get two_factor_paste_code => 'Вставить код';

  @override
  String get two_factor_code_or_recovery_hint =>
      '6-значный код или код восстановления';

  @override
  String get two_factor_reauth_required_error =>
      'Подтвердите личность ещё раз, чтобы завершить изменение.';

  @override
  String get two_factor_enrollment_code_expired_hint =>
      'Если код продолжает не подходить, ключ настройки мог истечь (5 мин). Создайте новый ключ и попробуйте снова.';

  @override
  String get two_factor_restart_enrollment_button => 'Создать новый ключ';

  @override
  String get two_factor_unpersisted_session_warning =>
      'Не удалось сохранить обновлённую сессию на этом устройстве. Повторите попытку, чтобы не выйти из аккаунта при следующем запуске.';

  @override
  String get two_factor_save_session_retry_button => 'Сохранить сессию';

  @override
  String get two_factor_session_saved_success =>
      'Сессия сохранена на этом устройстве.';

  @override
  String get two_factor_status_reauth_button => 'Подтвердить личность';

  @override
  String get two_factor_status_reauth_message =>
      'Подтвердите личность, чтобы увидеть статус двухэтапной проверки.';
}
