import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:smart_auth/smart_auth.dart';

/// Lit le code du SMS à la place de la personne.
abstract interface class LecteurSms {
  /// À appeler avant de demander le SMS. Null si rien n'a été lu.
  Future<String?> attendre();
  Future<void> arreter();
}

/// Android livre le SMS à l'application sans demander de permission, si le SMS
/// finit par la signature de l'application (SMS_SIGNATURE_ANDROID du serveur).
/// Sur iPhone, c'est le clavier qui propose le code.
class LecteurSmsDuTelephone implements LecteurSms {
  @override
  Future<String?> attendre() async {
    if (!Platform.isAndroid) return null;
    if (kDebugMode) {
      final s = await SmartAuth.instance.getAppSignature();
      debugPrint('SMS_SIGNATURE_ANDROID=${s.data}');
    }
    final sms = await SmartAuth.instance.getSmsWithRetrieverApi(
      matcher: r'\d{4}',
    );
    return sms.data?.code;
  }

  @override
  Future<void> arreter() async {
    if (Platform.isAndroid) {
      await SmartAuth.instance.removeSmsRetrieverApiListener();
    }
  }
}
