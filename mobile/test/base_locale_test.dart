import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:sama_naat/base/base_locale.dart';
import 'package:sama_naat/base/cle_base.dart';

class FauxCoffre implements Coffre {
  final valeurs = <String, String>{};

  @override
  Future<String?> lire(String nom) async => valeurs[nom];

  @override
  Future<void> ecrire(String nom, String valeur) async => valeurs[nom] = valeur;
}

void main() {
  // Fermer puis rouvrir la base est justement ce que ces tests vérifient.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory dossier;
  late FauxCoffre coffre;

  setUp(() {
    dossier = Directory.systemTemp.createTempSync('base_locale');
    coffre = FauxCoffre();
  });
  tearDown(() => dossier.deleteSync(recursive: true));

  Future<BaseLocale> ouvrir() =>
      ouvrirBaseLocale(coffre: coffre, dossier: dossier);

  test(
    'une opération survit à la fermeture, sans rien laisser en clair',
    () async {
      var base = await ouvrir();
      final id = await base.mettreEnAttente('encaissement', {
        'nom': 'Awa-Temoin',
      });
      // Base encore ouverte : le journal -wal est vérifié lui aussi.
      for (final f in dossier.listSync().whereType<File>()) {
        final texte = latin1.decode(f.readAsBytesSync());
        expect(texte, isNot(contains('Awa-Temoin')), reason: f.path);
        expect(texte, isNot(contains('SQLite format 3')), reason: f.path);
        expect(texte, isNot(contains('CREATE TABLE')), reason: f.path);
      }
      await base.close();

      base = await ouvrir();
      final attente = await base.aEnvoyer();
      expect(attente.single.id, id);
      expect(jsonDecode(attente.single.contenu), {'nom': 'Awa-Temoin'});
      await base.marquerEnvoyee(id);
      expect(await base.aEnvoyer(), isEmpty);
      await base.close();
    },
  );

  test('une autre clé ne peut pas lire la base', () async {
    await (await ouvrir()).close();
    coffre.valeurs.updateAll((_, _) => 'ab' * 32);
    await expectLater(ouvrir(), throwsA(anything));
  });

  test('sans sa clé, la base est mise de côté et non effacée', () async {
    final base = await ouvrir();
    await base.mettreEnAttente('encaissement', {});
    await base.close();
    coffre.valeurs.clear();

    final neuve = await ouvrir();
    expect(await neuve.aEnvoyer(), isEmpty);
    expect(
      dossier.listSync().where((f) => f.path.contains('illisible')),
      isNotEmpty,
    );
    await neuve.close();
  });

  test(
    'la date garde le même instant et les opérations gardent leur ordre',
    () async {
      final base = await ouvrir();
      final instant = DateTime.parse('2027-01-03T10:30:00+01:00');
      await base.mettreEnAttente('a', {}, maintenant: instant);
      // Horloge du téléphone reculée entre les deux.
      await base.mettreEnAttente('b', {}, maintenant: DateTime.utc(2020));
      final ops = await base.aEnvoyer();
      expect(ops.map((o) => o.genre), ['a', 'b']);
      expect(ops.first.creeeLe.toUtc(), DateTime.utc(2027, 1, 3, 9, 30));
      await base.close();
    },
  );

  test('un réglage se remplace', () async {
    final base = await ouvrir();
    expect(await base.lireReglage('langue'), isNull);
    await base.ecrireReglage('langue', 'fr');
    await base.ecrireReglage('langue', 'wo');
    expect(await base.lireReglage('langue'), 'wo');
    await base.close();
  });
}
