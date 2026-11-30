import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the phone's dialer with [phone] filled in, ready to call.
Future<void> callNumber(BuildContext context, String phone) async {
  final cleaned = phone.replaceAll(RegExp(r'[^\d+]'), '');
  final messenger = ScaffoldMessenger.of(context);
  var launched = false;
  try {
    launched = await launchUrl(Uri(scheme: 'tel', path: cleaned));
  } catch (_) {}
  if (!launched) {
    messenger.showSnackBar(
      SnackBar(content: Text('Could not open the dialer for $phone')),
    );
  }
}

/// Ugandan numbers are usually written locally ("0772 123456"); WhatsApp
/// links need them in international form without the plus ("256772123456").
String internationalDigits(String phone) {
  var digits = phone.replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('00')) digits = digits.substring(2);
  if (digits.startsWith('0')) digits = '256${digits.substring(1)}';
  return digits;
}

/// Opens a WhatsApp chat with [phone], with [message] typed in.
Future<void> openWhatsApp(BuildContext context, String phone,
    {String? message}) async {
  final uri = Uri.https('wa.me', '/${internationalDigits(phone)}', {
    if (message != null) 'text': message,
  });
  await openExternalUrl(context, uri,
      failure: 'Could not open WhatsApp for $phone');
}

/// Opens [uri] in the app that handles it (Maps, WhatsApp, the browser).
Future<void> openExternalUrl(BuildContext context, Uri uri,
    {String? failure}) async {
  final messenger = ScaffoldMessenger.of(context);
  var launched = false;
  try {
    launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!launched) {
    messenger.showSnackBar(
      SnackBar(content: Text(failure ?? 'Could not open $uri')),
    );
  }
}
