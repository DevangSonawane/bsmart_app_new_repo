import 'api_client.dart';

/// REST API wrapper for account email/phone verification endpoints.
///
/// Mirrors the React web app:
/// - POST /settings/account/verify-email/send
/// - POST /settings/account/verify-email/confirm { otp }
/// - POST /settings/account/verify-phone/send    { channel? }
/// - POST /settings/account/verify-phone/confirm { otp }
///
/// For phone verification, `channel` is `'sms'` (backend default) or
/// `'whatsapp'`. WhatsApp codes are delivered through the
/// `account_verification_otp` template and expire after 10 minutes. The
/// confirm call needs no channel: the backend checks for a WhatsApp code
/// first and falls back to SMS verification.
class AccountVerificationApi {
  static final AccountVerificationApi _instance =
      AccountVerificationApi._internal();
  factory AccountVerificationApi() => _instance;
  AccountVerificationApi._internal();

  final ApiClient _client = ApiClient();

  Future<Map<String, dynamic>> send({
    required String type,
    String? channel,
  }) async {
    final isPhone = type == 'phone';
    final path = isPhone
        ? '/settings/account/verify-phone/send'
        : '/settings/account/verify-email/send';
    final res = (isPhone && channel == 'whatsapp')
        ? await _client.post(path, body: <String, dynamic>{'channel': channel})
        : await _client.post(path);
    return res is Map<String, dynamic> ? res : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> confirm({
    required String type,
    required String otp,
  }) async {
    final path = type == 'phone'
        ? '/settings/account/verify-phone/confirm'
        : '/settings/account/verify-email/confirm';
    final res = await _client.post(path, body: <String, dynamic>{'otp': otp});
    return res is Map<String, dynamic> ? res : <String, dynamic>{};
  }
}
