import 'package:flutter/foundation.dart';
import 'package:sama_naat/acces/biometrie.dart';
import 'package:sama_naat/base/cle_base.dart';
import 'package:sama_naat/entree/lecteur_sms.dart';
import 'package:sama_naat/voix/messages.dart';
import 'package:sama_naat/voix/micro.dart';
import 'package:sama_naat/voix/voix.dart';

class FauxCoffre implements Coffre {
  final valeurs = <String, String>{};

  @override
  Future<String?> lire(String nom) async => valeurs[nom];

  @override
  Future<void> ecrire(String nom, String valeur) async => valeurs[nom] = valeur;

  @override
  Future<void> effacer(String nom) async => valeurs.remove(nom);
}

class FausseVoix implements Voix {
  final dits = <Message>[];

  /// Texte complet du dernier message, valeurs comprises.
  String dernier = '';
  final joues = <Uint8List>[];
  String? langue;

  @override
  Future<void> dire(
    Message message, {
    required String langue,
    Map<String, String> valeurs = const {},
    Uint8List? avant,
  }) async {
    dits.add(message);
    dernier = message.texte(valeurs);
    this.langue = langue;
  }

  @override
  Future<void> jouer(Uint8List son) async => joues.add(son);

  @override
  Future<void> taire() async {}
}

class FausseBiometrie implements Biometrie {
  bool presente = false;
  bool reussit = false;

  @override
  Future<bool> disponible() async => presente;

  @override
  Future<bool> verifier() async => reussit;
}

class FauxLecteurSms implements LecteurSms {
  /// Code « reçu » par SMS, lu tout seul.
  String? code;

  @override
  Future<String?> attendre() async => code;

  @override
  Future<void> arreter() async {}
}

class FauxMicro implements Micro {
  bool permis = true;

  /// Ce que la personne « dit ». Vide : rien n'est entendu.
  Uint8List? son = Uint8List.fromList([1, 2, 3]);

  @override
  Future<bool> demarrer() async => permis;

  @override
  Future<Uint8List?> arreter() async => son;

  @override
  Future<void> annuler() async {}
}
