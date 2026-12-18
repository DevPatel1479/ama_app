import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Single source of truth for the firm's public contact channels and safe
/// external URL launching.
class FirmContact {
  FirmContact._();

  static const String phoneE164 = '+919289622596';
  static const String phoneDisplay = '+91 92896 22596';
  static const String whatsappNumber = '919289622596';
  static const String supportEmail = 'notify@amalegalsolutions.com';
  static const String websiteUrl = 'https://www.amalegalsolutions.com';
  static const String defaultWhatsappMessage =
      'Hi AMA Legal Solutions, I need legal help.';

  /// Opens the phone dialer with the firm's number (or a custom sanitized phone).
  static Future<void> call(BuildContext context, {String? phone}) async {
    final raw = (phone != null && phone.trim().isNotEmpty)
        ? phone.trim()
        : phoneE164;
    final sanitized = raw.replaceAll(RegExp(r'[^0-9+]'), '');
    if (sanitized.isEmpty) {
      if (context.mounted) {
        _showError(context, 'Phone number is unavailable.');
      }
      return;
    }
    final ok = await _launch(Uri(scheme: 'tel', path: sanitized));
    if (!ok && context.mounted) {
      _showError(context, "Couldn't open the dialer. Please call $sanitized");
    }
  }

  /// Opens the email client addressed to [to] (defaults to [supportEmail]).
  static Future<bool> email(
    BuildContext context, {
    String? to,
    String? subject,
    String? body,
  }) async {
    final target = (to != null && to.trim().isNotEmpty)
        ? to.trim()
        : supportEmail;
    final queryParams = <String, String>{};
    if (subject != null && subject.trim().isNotEmpty) {
      queryParams['subject'] = subject.trim();
    }
    if (body != null && body.trim().isNotEmpty) {
      queryParams['body'] = body.trim();
    }
    final uri = Uri(
      scheme: 'mailto',
      path: target,
      queryParameters: queryParams.isEmpty ? null : queryParams,
    );
    final ok = await _launch(uri);
    if (!ok && context.mounted) {
      _showError(context, "Couldn't open email app. Please email $target");
    }
    return ok;
  }

  /// Opens WhatsApp chat with the firm, pre-filled with [message].
  /// Optionally targets a specific [phone] (digits with country code, e.g. `919289622596`).
  static Future<void> whatsapp(
    BuildContext context, {
    String? message,
    String? phone,
  }) async {
    final target = (phone != null && phone.trim().isNotEmpty)
        ? phone.trim().replaceAll(RegExp(r'[^0-9]'), '')
        : whatsappNumber;
    if (target.isEmpty) {
      if (context.mounted) {
        _showError(context, 'WhatsApp number is unavailable.');
      }
      return;
    }
    final text = Uri.encodeComponent(message ?? defaultWhatsappMessage);
    final ok = await _launch(Uri.parse('https://wa.me/$target?text=$text'));
    if (!ok && context.mounted) {
      _showError(context, "Couldn't open WhatsApp. Please message +$target");
    }
  }

  /// Safely opens an external HTTP/HTTPS or app-scheme URL.
  static Future<bool> openUrl(
    BuildContext? context,
    String rawUrl, {
    String? errorMessage,
  }) async {
    var trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return false;
    if (!trimmed.contains('://') &&
        !trimmed.startsWith('mailto:') &&
        !trimmed.startsWith('tel:')) {
      trimmed = 'https://$trimmed';
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme) {
      if (context != null && context.mounted) {
        _showError(context, errorMessage ?? 'Invalid link.');
      }
      return false;
    }
    final ok = await _launch(uri);
    if (!ok && context != null && context.mounted) {
      _showError(context, errorMessage ?? "Couldn't open link.");
    }
    return ok;
  }

  static Future<bool> _launch(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  static void _showError(BuildContext context, String msg) {
    ScaffoldMessenger.maybeOf(
      context,
    )?.showSnackBar(SnackBar(content: Text(msg)));
  }
}
