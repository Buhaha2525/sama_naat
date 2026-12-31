import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sama_naat/base/base_locale.dart';
import 'package:sama_naat/creation/creation.dart';
import 'package:sama_naat/entree/entree.dart';
import 'package:sama_naat/temps/dakar.dart';
import 'package:sama_naat/voix/messages.dart';

import 'monde.dart';

const _marche = {
  'tontine': 't',
  'nom': 'Marché Sandaga',
  'membre': 'k',
  'prenom': 'Khady',
  'roles': ['manager'],
  'droits': ['voir_membres', 'inviter', 'changer_etat'],
  'gerant': 'Khady',
  'membres': 20,
  'etat': 'active',
  'image': 'panier',
  'couleur': '#1E6B45',
};

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Monde m;
  setUp(() async {
    m = Monde();
    await m.acces.ouvrirSession('jeton');
    await m.acces.definirSecret('1357');
    m.reponses['/v1/moi'] = (
      200,
      {
        'tontines': [_marche],
      },
    );
    m.reponses['/v1/connaissances'] = (
      200,
      {
        'personnes': [
          {'id': 's', 'prenom': 'Sira', 'numero_fin': '0177'},
          {'id': 'f', 'prenom': 'Fatou'},
        ],
      },
    );
    m.reponses['/v1/tontines'] = (201, {'etat': 'active'});
  });

  Creation creation() => m.entree!.creation!;
  EtapeCreation etape() => creation().etape;

  Future<void> commencer(WidgetTester t) async {
    await m.lancer(t);
    await taper(t, '1357');
    await t.tap(find.byTooltip('Mes tontines'));
    await t.pumpAndSettle();
    await toucher(t, 'Nouvelle tontine');
  }

  Future<void> retour(WidgetTester t) async {
    await t.tap(find.byTooltip('Retour'));
    await t.pumpAndSettle();
  }

  Future<void> suite(WidgetTester t) => toucher(t, 'Continuer');

  Future<void> repondre(WidgetTester t, List<String> choix) async {
    for (final c in choix) {
      await toucher(t, c);
    }
    await suite(t);
  }

  /// Du type jusqu'à « Une autre catégorie ? ».
  Future<void> premiere(WidgetTester t) async {
    await repondre(t, ['Chacun son tour']);
    await repondre(t, ['Commerce']);
    await t.enterText(find.byType(TextField), 'Marché');
    await t.pumpAndSettle();
    await suite(t);
    await repondre(t, ['+ 5\u00a0000\u00a0F']);
    await repondre(t, ['Chaque semaine']);
    await repondre(t, ['Demain']);
    await repondre(t, ['Sira']);
  }

  testWidgets('une question par écran, puis deux catégories séparées', (
    t,
  ) async {
    await commencer(t);
    expect(m.voix.dits.last, Message.choisirType);
    await toucher(t, 'Épargne et partage');
    expect(m.voix.dits.last, Message.typeEpargne, reason: 'le choix se dit');
    await premiere(t);
    expect(etape(), EtapeCreation.autre);

    // La première catégorie n'avait pas besoin de nom ; maintenant, si.
    await toucher(t, 'Oui');
    expect((etape(), creation().numero), (EtapeCreation.nomCategorie, 1));
    await t.enterText(find.byType(TextField), 'Semaine');
    await t.pumpAndSettle();
    await suite(t);
    expect((etape(), creation().numero), (EtapeCreation.type, 2));
    await repondre(t, ['Épargne et partage']);
    await t.enterText(find.byType(TextField), 'Tabaski');
    await t.pumpAndSettle();
    await suite(t);
    await repondre(t, ['+ 10\u00a0000\u00a0F', '+ 500\u00a0F']);
    await repondre(t, ['Chaque mois']);
    await repondre(t, ['Aujourd’hui']);
    await repondre(t, ['6 mois']);
    await repondre(t, ['Vous', 'Sira', 'Fatou']);
    await toucher(t, 'Non');

    expect(etape(), EtapeCreation.resume);
    expect(m.voix.dits.last, Message.resume);
    for (final dit in [
      'Marché.',
      'Catégorie 1, Semaine. Chacun son tour. Chaque personne donne 5000 '
          'francs, chaque semaine,',
      'Catégorie 2, Tabaski. Épargne et partage. Chaque personne donne 10500 '
          'francs, chaque mois,',
      'gardé 6 mois. 2 personnes.',
    ]) {
      expect(m.voix.dernier, contains(dit));
    }
    expect(m.demandes.where((d) => d.$1 == '/v1/tontines'), isEmpty);

    await toucher(t, 'Créer la tontine');
    final envoi = m.derniere('/v1/tontines');
    final aujourdhui = DateTime.now();
    expect(envoi['nom'], 'Marché');
    expect(envoi['image'], 'panier');
    expect(envoi['demarrer'], true);
    expect(envoi['categories'], [
      {
        'genre': 'turns',
        'nom': 'Semaine',
        'nom_son': null,
        'duree_mois': null,
        'regle': '',
        'regle_son': null,
        'montant': 5000,
        'frequence': 'weekly',
        'intervalle_jours': null,
        'debut': jourDeDakar(aujourdhui.add(const Duration(days: 1))),
        'moi': true,
        'personnes': ['s'],
      },
      {
        'genre': 'savings',
        'nom': 'Tabaski',
        'nom_son': null,
        'duree_mois': 6,
        'regle': '',
        'regle_son': null,
        'montant': 10500,
        'frequence': 'monthly',
        'intervalle_jours': null,
        'debut': jourDeDakar(aujourdhui),
        'moi': false,
        'personnes': ['s', 'f'],
      },
    ]);
    expect(m.voix.dits.last, Message.tontineCreee);

    m.reponses['/v1/moi'] = (
      200,
      {
        'tontines': [
          _marche,
          {..._marche, 'tontine': envoi['id'], 'nom': 'Marché'},
        ],
      },
    );
    await toucher(t, 'Voir la tontine');
    expect(m.etape, Etape.accueil);
    expect(m.entree!.tontine!.id, envoi['id']);
    expect(await m.entree!.base.lireReglage('nouvelle_tontine'), '');
  });

  testWidgets('le nom et la règle se disent à la voix', (t) async {
    await commencer(t);
    await toucher(t, 'Autres possibilités');
    await repondre(t, ['Autre règle']);
    await repondre(t, ['Famille', 'Commerce']);

    m.micro.permis = false;
    await t.tap(find.byTooltip('Parler'));
    await t.pumpAndSettle();
    expect(m.voix.dits.last, Message.microRefuse);
    m.micro.permis = true;

    Future<void> parler() async {
      await t.tap(find.byTooltip('Parler'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Arrêter'));
      await t.pumpAndSettle();
    }

    m.micro.son = null;
    await parler();
    expect(m.voix.dits.last, Message.sonVide);
    expect(creation().peutContinuer, isFalse);
    m.micro.son = Uint8List.fromList([1, 2, 3]);
    await parler();
    expect(m.voix.joues, hasLength(1), reason: 'rejoué aussitôt');
    await suite(t);

    await repondre(t, ['+ 500\u00a0F']);
    await toucher(t, 'Autre rythme');
    await t.ensureVisible(find.byTooltip('Moins'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Moins'));
    await t.pumpAndSettle();
    expect(find.text('Tous les 9 jours'), findsOneWidget);
    await suite(t);
    await repondre(t, ['Aujourd’hui']);

    // Sans second appui, le micro s'arrête tout seul.
    expect(etape(), EtapeCreation.regle);
    await t.tap(find.byTooltip('Parler'));
    await t.pump();
    await t.pump(const Duration(seconds: Creation.secondesRegle));
    await t.pumpAndSettle();
    expect(creation().enregistre, isFalse);
    await suite(t);
    await repondre(t, ['Fatou']);
    await toucher(t, 'Non');
    await toucher(t, 'Créer la tontine');
    final envoi = m.derniere('/v1/tontines');
    final categorie = (envoi['categories']! as List<Object?>).single! as Map;
    expect(envoi['nom'], '');
    expect(envoi['nom_son'], base64Encode([1, 2, 3]));
    expect(categorie['regle_son'], base64Encode([1, 2, 3]));
    expect(categorie['intervalle_jours'], 9);
  });

  testWidgets('seul, le gérant garde un brouillon', (t) async {
    m.reponses['/v1/connaissances'] = (200, {'personnes': <Object>[]});
    m.reponses['/v1/tontines'] = (201, {'etat': 'draft'});
    await commencer(t);
    await repondre(t, ['Chacun son tour']);
    await repondre(t, ['Commerce']);
    await t.enterText(find.byType(TextField), 'Marché');
    await t.pumpAndSettle();
    await suite(t);
    await repondre(t, ['+ 5\u00a0000\u00a0F']);
    await repondre(t, ['Chaque jour']);
    await repondre(t, ['Aujourd’hui']);
    await toucher(t, 'Vous');
    expect(creation().peutContinuer, isFalse, reason: 'personne');
    await repondre(t, ['Vous']);
    await toucher(t, 'Non');
    expect(m.voix.dits.last, Message.resumeBrouillon);
    await toucher(t, 'Garder en brouillon');
    expect(m.derniere('/v1/tontines')['demarrer'], false);
    expect(m.voix.dits.last, Message.brouillonGarde);
  });

  testWidgets('une réponse se change depuis le résumé, et y ramène', (t) async {
    await commencer(t);
    await premiere(t);
    await toucher(t, 'Non');
    await toucher(t, '5\u00a0000\u00a0F');
    expect(etape(), EtapeCreation.montant);
    await toucher(t, 'Effacer');
    await repondre(t, ['+ 2\u00a0000\u00a0F']);
    expect(etape(), EtapeCreation.resume);
    // Un autre type demande une durée.
    await toucher(t, 'Chacun son tour');
    await repondre(t, ['Épargne et partage']);
    expect(etape(), EtapeCreation.duree);
    await repondre(t, ['1 an']);
    expect(etape(), EtapeCreation.resume);
    expect(find.text('Pendant 1 an'), findsOneWidget);
  });

  testWidgets('une catégorie ajoutée par erreur s’abandonne', (t) async {
    await commencer(t);
    await premiere(t);
    await toucher(t, 'Oui');
    await t.enterText(find.byType(TextField), 'Semaine');
    await t.pumpAndSettle();
    await suite(t);
    expect((etape(), creation().numero), (EtapeCreation.type, 2));
    await retour(t);
    expect(etape(), EtapeCreation.autre);
    await toucher(t, 'Non');
    expect(etape(), EtapeCreation.resume);
    expect(creation().brouillon.categories, hasLength(1));
  });

  testWidgets('sans Internet, rien n’est perdu, même en fermant', (t) async {
    final envoi = m.reponses.remove('/v1/tontines')!;
    final base = m.base = BaseLocale(NativeDatabase.memory());
    await commencer(t);
    await premiere(t);
    await toucher(t, 'Non');
    await toucher(t, 'Créer la tontine');
    expect(m.voix.dits.last, Message.pasInternet);
    expect(etape(), EtapeCreation.resume);
    final id = creation().brouillon.id;
    final garde = await base.lireReglage('nouvelle_tontine');

    m.base = BaseLocale(NativeDatabase.memory());
    await m.base!.ecrireReglage('nouvelle_tontine', garde!);
    m.reponses['/v1/tontines'] = envoi;
    await commencer(t);
    expect(m.voix.dits.last, Message.reprendreCreation);
    await toucher(t, 'Continuer');
    expect(etape(), EtapeCreation.resume);
    await toucher(t, 'Créer la tontine');
    expect(m.derniere('/v1/tontines')['id'], id, reason: 'même demande');
    expect(etape(), EtapeCreation.creee);
  });

  testWidgets('les refus du serveur ramènent à la bonne question', (t) async {
    await commencer(t);
    await premiere(t);
    await toucher(t, 'Non');
    m.reponses['/v1/tontines'] = (409, {'code': 'date_passee'});
    await toucher(t, 'Créer la tontine');
    expect(etape(), EtapeCreation.debut);
    expect(m.voix.dits.last, Message.datePassee);
    await repondre(t, ['Dans une semaine']);

    m.reponses['/v1/tontines'] = (409, {'code': 'membre_introuvable'});
    m.reponses['/v1/connaissances'] = (200, {'personnes': <Object>[]});
    await toucher(t, 'Créer la tontine');
    expect(etape(), EtapeCreation.membres);
    expect(m.voix.dits.last, Message.membreParti);
    expect(creation().categorie.personnes, isEmpty);
    await suite(t);

    m.reponses['/v1/tontines'] = (409, {'code': 'deja_creee'});
    await toucher(t, 'Garder en brouillon');
    expect(m.voix.dits.last, Message.dejaCreee);
  });

  group('« Règles de la tontine »', () {
    void regles(String etat) => m.reponses['/v1/tontines/t/regles'] = (
      200,
      {
        'nom': 'Marché Sandaga',
        'etat': etat,
        'categories': [
          {
            'id': 'c',
            'nom': 'Tabaski',
            'genre': 'savings',
            'duree_mois': 6,
            'choisi_par': 'Khady',
            'choisi_le': '2026-12-31T23:30:00Z',
            'montant': 10000,
            'frequence': 'monthly',
            'debut': '2027-01-03',
            'fin': '2027-07-03',
            'membres': 12,
          },
        ],
      },
    );

    Future<void> ouvrir(WidgetTester t) async {
      await m.lancer(t);
      await taper(t, '1357');
      await toucher(t, 'Règles de la tontine');
    }

    testWidgets('un simple membre voit le type, son auteur et la date', (
      t,
    ) async {
      m.reponses['/v1/moi'] = (
        200,
        {
          'tontines': [
            {..._marche, 'roles': <String>[], 'droits': <String>[]},
          ],
        },
      );
      regles('active');
      await ouvrir(t);
      for (final texte in [
        'Épargne et partage',
        'Choisi par Khady le jeudi 31 décembre 2026',
        'Pendant 6 mois',
        '10\u00a0000\u00a0F',
        'Chaque mois',
        '12 membres',
      ]) {
        expect(find.text(texte), findsOneWidget, reason: texte);
      }
      expect(m.voix.dernier, contains('Choisi par Khady le jeudi 31 décembre'));
      expect(find.text('Mettre en pause'), findsNothing);
      expect(find.text('Terminer'), findsNothing);
    });

    testWidgets('le gérant change l’état après confirmation', (t) async {
      regles('active');
      m.reponses['/v1/tontines/t/etat'] = (200, {});
      await ouvrir(t);
      await toucher(t, 'Mettre en pause');
      expect(m.voix.dits.last, Message.confirmerPause);
      await toucher(t, 'Non');
      expect(m.demandes.where((d) => d.$1.endsWith('/etat')), isEmpty);
      await toucher(t, 'Mettre en pause');
      await toucher(t, 'Oui');
      expect(m.derniere('/v1/tontines/t/etat'), {'etat': 'suspended'});
      expect(find.text('En pause'), findsOneWidget);
      expect(find.text('Reprendre'), findsOneWidget);
    });

    testWidgets('un brouillon sans membre ne commence pas', (t) async {
      regles('draft');
      m.reponses['/v1/tontines/t/etat'] = (
        409,
        {'code': 'pas_assez_de_membres'},
      );
      await ouvrir(t);
      await toucher(t, 'Commencer');
      await toucher(t, 'Oui');
      expect(m.voix.dits.last, Message.pasAssezDeMembres);
    });
  });
}
