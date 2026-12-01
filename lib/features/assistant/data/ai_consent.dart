import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/widgets/app_confirm_dialog.dart';

/// Remembers that the user agreed to send documents to Gemini, so the
/// question is asked only once.
class AiConsent {
  AiConsent([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'gemini_consent';
  final FlutterSecureStorage _storage;

  Future<bool> get given async => await _storage.read(key: _key) == 'yes';

  Future<void> give() => _storage.write(key: _key, value: 'yes');

  Future<void> withdraw() => _storage.delete(key: _key);
}

/// True when documents may go to Gemini. Asks once, the first time.
Future<bool> askGeminiConsent(BuildContext context) async {
  final consent = sl<AiConsent>();
  if (await consent.given) return true;
  if (!context.mounted) return false;
  final ok = await showAppConfirmDialog(
    context,
    title: 'Send documents to Gemini?',
    message:
        'The full text of each document is read by Google Gemini once, when '
        'you save it, and questions about it are answered from that text. '
        'Without this, the phone answers with the shorter on-phone rules.',
    confirmLabel: 'Send',
    cancelLabel: 'Keep on phone',
    icon: Icons.auto_awesome_outlined,
    danger: false,
  );
  if (ok) await consent.give();
  return ok;
}
