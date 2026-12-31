import 'dart:async';

import 'package:flutter/foundation.dart';

import '../voix/messages.dart';
import 'api.dart';

/// Dit un message dans la langue choisie, après [avant] s'il est donné.
typedef Dire = Future<void> Function(
  Message,
  Map<String, String> valeurs, {
  Uint8List? avant,
});

/// Base des écrans qui parlent au serveur : une demande à la fois, et chaque
/// refus devient une image et une voix.
abstract class EcranServeur extends ChangeNotifier {
  EcranServeur({
    required this.api,
    required this.session,
    required this.dire,
    required this.quitter,
    required this.sessionFermee,
  });

  final Api api;
  final String session;
  final Dire dire;
  final VoidCallback quitter;

  /// Ce téléphone a lui-même été bloqué.
  final VoidCallback sessionFermee;

  Message? erreur;
  bool occupe = false;
  var _ferme = false;

  @protected
  bool get ferme => _ferme;

  /// Ce que dit l'écran, hors refus.
  @protected
  Message get messageEcran;

  Message get message => erreur ?? messageEcran;
  Map<String, String> get valeurs => const {};

  Future<void> ecouter() => dire(message, valeurs);

  @override
  void dispose() {
    _ferme = true;
    super.dispose();
  }

  @protected
  void changer() {
    if (!_ferme) notifyListeners();
  }

  @protected
  void annoncer() {
    if (_ferme) return;
    changer();
    unawaited(ecouter());
  }

  /// Rien ne change à l'écran si la demande échoue.
  @protected
  Future<void> demander(Future<void> Function() action) async {
    if (occupe || _ferme) return;
    occupe = true;
    changer();
    try {
      await action();
    } on ErreurApi catch (e) {
      debugPrint('$e');
      if (_ferme) return;
      if (e.statut == 401) return sessionFermee();
      erreur = switch (e.code) {
        'interdit' => Message.interdit,
        'pas_assez_de_membres' => Message.pasAssezDeMembres,
        _ => Message.panne,
      };
      annoncer();
    } on Exception catch (e) {
      debugPrint('$e');
      erreur = estHorsLigne(e) ? Message.pasInternet : Message.panne;
      annoncer();
    } finally {
      occupe = false;
      changer();
    }
  }
}
