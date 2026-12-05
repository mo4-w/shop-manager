import 'package:url_launcher/url_launcher.dart';

/// Opens WhatsApp with a prefilled text; the user reviews and sends it.
class WhatsAppService {
  static Future<bool> sendText(
      {required String phone, required String text}) async {
    final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (clean.isEmpty) return false;
    final uri = Uri.https('wa.me', '/$clean', {'text': text});
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
