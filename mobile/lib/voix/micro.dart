import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Enregistre un nom ou une règle dits à la voix.
abstract interface class Micro {
  /// Faux si la personne refuse le micro, ou s'il n'y en a pas.
  Future<bool> demarrer();

  /// Le son en MP4 (AAC), ou rien s'il est vide.
  Future<Uint8List?> arreter();

  Future<void> annuler();
}

class MicroDuTelephone implements Micro {
  // Créé au premier usage : ouvrir l'application ne touche pas au micro.
  late final _enregistreur = AudioRecorder();
  var _utilise = false;

  @override
  Future<bool> demarrer() async {
    try {
      _utilise = true;
      if (!await _enregistreur.hasPermission()) return false;
      final dossier = await getTemporaryDirectory();
      await _enregistreur.start(
        // La voix seule : environ 3 Ko par seconde.
        const RecordConfig(bitRate: 24000, sampleRate: 16000, numChannels: 1),
        path: '${dossier.path}/voix.m4a',
      );
      return true;
    } catch (e) {
      debugPrint('micro : $e');
      return false;
    }
  }

  @override
  Future<Uint8List?> arreter() async {
    try {
      final chemin = await _enregistreur.stop();
      if (chemin == null) return null;
      final fichier = File(chemin);
      final son = await fichier.readAsBytes();
      await fichier.delete();
      return son.isEmpty ? null : son;
    } catch (e) {
      debugPrint('micro : $e');
      return null;
    }
  }

  @override
  Future<void> annuler() async {
    if (!_utilise) return;
    try {
      await _enregistreur.cancel();
    } catch (e) {
      debugPrint('micro : $e');
    }
  }
}
