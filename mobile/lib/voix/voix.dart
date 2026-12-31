import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'messages.dart';

/// La voix de l'application. Un nouveau message coupe le précédent.
abstract interface class Voix {
  /// [avant] est un son à jouer d'abord, comme le prénom enregistré d'un membre.
  Future<void> dire(
    Message message, {
    required String langue,
    Map<String, String> valeurs = const {},
    Uint8List? avant,
  });

  Future<void> taire();
}

/// Joue l'enregistrement s'il existe. Sinon, la voix française du téléphone lit
/// le texte : c'est provisoire, y compris pour le wolof, qu'aucun téléphone ne
/// sait lire et dont les enregistrements manquent encore.
class VoixDuTelephone implements Voix {
  final _lecteur = AudioPlayer();
  final _synthese = FlutterTts();
  Future<Set<String>>? _enregistrements;
  var _tour = 0;

  static Future<Set<String>> _lister() async =>
      (await AssetManifest.loadFromAssetBundle(rootBundle))
          .listAssets()
          .where((a) => a.startsWith('assets/voix/'))
          .toSet();

  @override
  Future<void> dire(
    Message message, {
    required String langue,
    Map<String, String> valeurs = const {},
    Uint8List? avant,
  }) async {
    final tour = ++_tour;
    try {
      await _couper();
      final connus = await (_enregistrements ??= _lister());
      if (tour != _tour) return;
      if (avant != null) {
        final fini = _lecteur.onPlayerComplete.first;
        await _lecteur.play(BytesSource(avant));
        await fini.timeout(const Duration(seconds: 5), onTimeout: () {});
        if (tour != _tour) return;
      }
      final fichier = 'assets/voix/$langue/${message.fichier}.m4a';
      if (connus.contains(fichier)) {
        await _lecteur.play(AssetSource(fichier.substring('assets/'.length)));
        return;
      }
      await _synthese.setLanguage('fr-FR');
      await _synthese.setSpeechRate(0.45);
      if (tour != _tour) return;
      await _synthese.speak(message.texte(valeurs));
    } catch (e) {
      // Sans son, l'écran reste utilisable : images, couleurs et texte.
      debugPrint('voix : $e');
    }
  }

  @override
  Future<void> taire() async {
    _tour++;
    try {
      await _couper();
    } catch (e) {
      debugPrint('voix : $e');
    }
  }

  Future<void> _couper() async {
    await _lecteur.stop();
    await _synthese.stop();
  }
}
