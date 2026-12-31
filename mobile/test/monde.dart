import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sama_naat/acces/acces.dart';
import 'package:sama_naat/base/base_locale.dart';
import 'package:sama_naat/entree/entree.dart';
import 'package:sama_naat/main.dart';
import 'package:sama_naat/reseau/api.dart';

import 'faux.dart';

/// Un téléphone neuf devant un serveur dont on choisit les réponses.
class Monde {
  final coffre = FauxCoffre();
  final voix = FausseVoix();
  final micro = FauxMicro();
  final biometrie = FausseBiometrie();
  final sms = FauxLecteurSms();
  final demandes = <(String, Map<String, Object?>)>[];

  /// Réponse par chemin ; un chemin absent veut dire « pas d'Internet ».
  final reponses = <String, (int, Map<String, Object?>)>{
    '/v1/entree': (200, {'entree': 'e', 'numero_fin': '0177'}),
    '/v1/entree/sms': (200, {'numero_fin': '0177'}),
    '/v1/entree/code': (
      200,
      {'prenom': 'Sira', 'tontine': 'Marché Sandaga', 'responsable': 'Khady'},
    ),
    '/v1/entree/fin': (200, {'session': 'jeton'}),
    '/v1/moi': (200, {}),
    '/v1/moi/blocage': (200, {}),
  };

  Acces get acces => Acces(coffre);
  Entree? entree;
  BaseLocale? base;

  Future<Entree> preparer() async => entree = Entree(
    base: base ?? BaseLocale(NativeDatabase.memory()),
    api: Api(
      client: MockClient((r) async {
        demandes.add((
          r.url.path,
          r.body.isEmpty
              ? const {}
              : jsonDecode(r.body) as Map<String, Object?>,
        ));
        final reponse = reponses[r.url.path];
        if (reponse == null) throw http.ClientException('pas de réseau');
        return http.Response.bytes(
          utf8.encode(jsonEncode(reponse.$2)),
          reponse.$1,
        );
      }),
    ),
    acces: acces,
    voix: voix,
    micro: micro,
    biometrie: biometrie,
    lecteurSms: sms,
    plateforme: 'android',
  );

  Future<void> lancer(WidgetTester t) async {
    // Petit téléphone : 360 x 640 points.
    t.view.physicalSize = const Size(720, 1280);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      Application(
        key: UniqueKey(),
        preparer: preparer,
        lecteurQr: (lu) => TextButton(
          onPressed: () => lu('tontine:entree:jeton-qr'),
          child: const Text('QR'),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Etape get etape => entree!.etape;
  Map<String, Object?> derniere(String chemin) =>
      demandes.lastWhere((d) => d.$1 == chemin).$2;
}

Future<void> toucher(WidgetTester t, String texte) async {
  final f = find.text(texte);
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> taper(WidgetTester t, String chiffres) async {
  for (final c in chiffres.split('')) {
    final f = find.widgetWithText(OutlinedButton, c);
    await t.ensureVisible(f);
    await t.tap(f);
    await t.pump();
  }
  await t.pumpAndSettle();
}
