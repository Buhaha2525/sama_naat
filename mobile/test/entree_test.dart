import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sama_naat/acces/acces.dart';
import 'package:sama_naat/base/base_locale.dart';
import 'package:sama_naat/entree/composants.dart';
import 'package:sama_naat/entree/entree.dart';
import 'package:sama_naat/gestion/ecrans_gestion.dart';
import 'package:sama_naat/main.dart';
import 'package:sama_naat/reseau/api.dart';
import 'package:sama_naat/tontines/bandeau.dart';
import 'package:sama_naat/tontines/ma_tontine.dart';
import 'package:sama_naat/voix/messages.dart';

import 'faux.dart';

/// Un téléphone neuf devant un serveur dont on choisit les réponses.
class Monde {
  final coffre = FauxCoffre();
  final voix = FausseVoix();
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

void main() {
  // Relancer l'application ouvre une autre base, en mémoire elle aussi.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Monde m;
  setUp(() => m = Monde());

  testWidgets('du choix de la langue à l’accueil, voix à chaque écran', (
    t,
  ) async {
    m.sms.code = '4821'; // lu tout seul, comme sur Android
    await m.lancer(t);
    await toucher(t, 'Wolof');
    await toucher(t, 'QR');
    expect(m.derniere('/v1/entree')['jeton'], 'jeton-qr');
    expect(m.derniere('/v1/entree/code'), {'code': '4821'});

    expect(m.etape, Etape.cestToi);
    expect(find.text('Sira'), findsOneWidget);
    await toucher(t, 'Oui, c’est moi');
    expect(await m.acces.session(), isNull, reason: 'pas avant l’accord');
    await toucher(t, 'Oui, d’accord');
    expect(m.derniere('/v1/entree/fin'), {
      'reponse': 'accepte',
      'langue': 'wo',
      'plateforme': 'android',
      'texte_version': versionConsentement,
    });
    await taper(t, '1357');
    await taper(t, '1357');
    expect(m.etape, Etape.accueil);
    expect(await m.acces.session(), 'jeton');
    expect(m.voix.langue, 'wo');
    expect(m.voix.dits, [
      Message.langue,
      Message.scanner,
      Message.codeSms,
      Message.cestToi,
      Message.consentement,
      Message.choisirSecret,
      Message.repeterSecret,
      Message.bienvenue,
    ]);
    // Le code secret reste dans le téléphone.
    expect(m.demandes.where((d) => jsonEncode(d.$2).contains('1357')), isEmpty);
  });

  testWidgets('sans QR code ni numéro sur la fiche', (t) async {
    m.reponses['/v1/entree'] = (200, {'entree': 'e'});
    await m.lancer(t);
    await toucher(t, 'Français');
    await toucher(t, 'Taper un code à 6 chiffres');
    await taper(t, '482915');
    expect(m.derniere('/v1/entree')['code'], '482915');
    expect(m.etape, Etape.numero);
    await taper(t, '331234567');
    expect(m.entree!.erreur, Message.numeroInvalide);
    await taper(t, '775550142');
    expect(m.derniere('/v1/entree/sms'), {'numero': '+221775550142'});
    expect(m.etape, Etape.codeSms);
    await taper(t, '1234');
    expect(m.etape, Etape.cestToi);
  });

  for (final (code, motif) in [
    ('invitation_expiree', Message.codeExpire),
    ('invitation_utilisee', Message.codeUtilise),
    ('acces_bloque', Message.accesBloque),
  ]) {
    testWidgets('$code : on s’arrête et on peut rescanner', (t) async {
      m.reponses['/v1/entree'] = (410, {'code': code});
      await m.lancer(t);
      await toucher(t, 'Français');
      await toucher(t, 'QR');
      expect(m.etape, Etape.arret);
      expect(m.voix.dits.last, motif);
      await toucher(t, 'Scanner un autre code');
      expect(m.etape, Etape.scanner);
    });
  }

  testWidgets('un code SMS faux dit combien d’essais restent', (t) async {
    m.reponses['/v1/entree/code'] = (422, {'code': 'code_faux', 'reste': 3});
    await m.lancer(t);
    await toucher(t, 'Français');
    await toucher(t, 'QR');
    await taper(t, '1111');
    expect(m.etape, Etape.codeSms);
    expect(find.textContaining('restent : 3'), findsOneWidget);
  });

  testWidgets('sans Internet, l’écran reste et le dit', (t) async {
    m.reponses.clear();
    await m.lancer(t);
    await toucher(t, 'Français');
    await toucher(t, 'QR');
    expect(m.etape, Etape.scanner);
    expect(m.voix.dits.last, Message.pasInternet);
  });

  testWidgets('dire non ne garde rien', (t) async {
    for (final refus in ['pas_moi', 'refuse']) {
      m = Monde();
      await m.lancer(t);
      await toucher(t, 'Français');
      await toucher(t, 'QR');
      await taper(t, '1234');
      if (refus == 'refuse') await toucher(t, 'Oui, c’est moi');
      await toucher(t, 'Non');
      expect(m.derniere('/v1/entree/fin')['reponse'], refus);
      expect(m.etape, Etape.arret);
      expect(await m.acces.session(), isNull);
      expect(find.textContaining('Sira'), findsNothing);
    }
  });

  testWidgets('deux codes secrets différents : on recommence', (t) async {
    await m.acces.ouvrirSession('jeton');
    await m.lancer(t);
    expect(m.etape, Etape.choisirSecret, reason: 'application coupée avant');
    await taper(t, '1357');
    await taper(t, '1358');
    expect(m.etape, Etape.choisirSecret);
    expect(m.voix.dits.last, Message.secretDifferent);
  });

  group('déjà entré', () {
    setUp(() async {
      await m.acces.ouvrirSession('jeton');
      await m.acces.definirSecret('1357');
    });

    testWidgets('s’ouvre sans Internet avec le code secret', (t) async {
      m.reponses.clear();
      await m.lancer(t);
      expect(m.etape, Etape.ouvrir);
      expect(m.voix.dits.last, Message.ouvrirSecret);
      await taper(t, '1357');
      expect(m.etape, Etape.accueil);
    });

    testWidgets('s’ouvre avec l’empreinte ou le visage', (t) async {
      m.biometrie
        ..presente = true
        ..reussit = true;
      await m.lancer(t);
      expect(m.etape, Etape.accueil);
    });

    testWidgets('cinq codes faux bloquent, et le serveur l’apprend', (t) async {
      m.reponses.clear();
      await m.lancer(t);
      for (var i = 0; i < 5; i++) {
        await taper(t, '0000');
      }
      expect(m.etape, Etape.arret);
      expect(m.voix.dits.last, Message.accesBloque);
      expect(await m.acces.session(), isNull);
      expect(await m.acces.sessionAFermer(), 'jeton', reason: 'hors ligne');

      m.reponses['/v1/moi/blocage'] = (200, {});
      await m.lancer(t);
      expect(m.etape, Etape.langue);
      expect(await m.acces.sessionAFermer(), isNull);
    });

    testWidgets('un téléphone déclaré perdu se ferme', (t) async {
      m.reponses['/v1/moi'] = (401, {'code': 'session_bloquee'});
      await m.lancer(t);
      expect(m.etape, Etape.arret);
      expect(m.voix.dits.last, Message.telephoneFerme);
      expect(await m.acces.session(), isNull);
    });
  });

  group('le gérant', () {
    const sira = {
      'id': 's',
      'prenom': 'Sira',
      'numero_fin': '0177',
      'photo': false,
    };
    void membres({required bool entre}) =>
        m.reponses['/v1/tontines/t/membres'] = (
          200,
          {
            'membres': [
              {
                'id': 'k',
                'prenom': 'Khady',
                'moi': true,
                'entre': true,
                'roles': ['manager'],
              },
              {...sira, 'entre': entre},
            ],
          },
        );
    void role(String? role) => m.reponses['/v1/moi'] = (
      200,
      {
        'tontines': [
          {
            'tontine': 't',
            'nom': 'Marché Sandaga',
            'membre': 'k',
            'prenom': 'Khady',
            'roles': [?role],
            'droits': switch (role) {
              'manager' => ['voir_membres', 'inviter', 'bloquer_telephone'],
              'delegate' => ['voir_membres', 'inviter'],
              'treasurer' => ['voir_membres'],
              _ => <String>[],
            },
          },
        ],
      },
    );
    void etat(String etat) =>
        m.reponses['/v1/membres/s/invitation'] = (200, {'etat': etat});
    void invitation() => m.reponses['/v1/membres/s/invitation'] = (
      201,
      {'jeton': 'j', 'code': '482915', 'duree_s': 600},
    );

    setUp(() async {
      await m.acces.ouvrirSession('jeton');
      await m.acces.definirSecret('1357');
      role('manager');
      membres(entre: false);
      invitation();
    });

    Future<void> ouvrir(WidgetTester t) async {
      await m.lancer(t);
      await taper(t, '1357');
      await toucher(t, 'Les membres');
    }

    testWidgets('montre le QR code, puis voit entrer le membre', (t) async {
      await ouvrir(t);
      expect(find.text('Khady (vous)'), findsOneWidget, reason: 'il cotise');
      expect(find.text('Gérant'), findsNWidgets(2), reason: 'bandeau et ligne');
      await toucher(t, 'Sira');
      expect(find.text('Téléphone perdu'), findsNothing, reason: 'pas entrée');
      await toucher(t, 'Montrer son QR code');
      final qr = t.widget<QrAffiche>(find.byType(QrAffiche));
      expect(qr.texte, 'tontine:entree:j');
      expect(find.text('482 915'), findsOneWidget);
      expect(m.voix.dits.last, Message.montrerCode);

      etat('scannee');
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(m.voix.dits.last, Message.codeScanne);
      expect(find.byType(QrAffiche), findsNothing);
      etat('entree');
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(find.text('C’est fait. Sira est dans l’application.'), findsOne);

      membres(entre: true);
      await toucher(t, 'Les membres');
      await t.tap(find.byTooltip('Retour'));
      await t.pumpAndSettle();
      expect(m.etape, Etape.accueil);
    });

    testWidgets('un code périmé se refait', (t) async {
      await ouvrir(t);
      await toucher(t, 'Sira');
      await toucher(t, 'Montrer son QR code');
      etat('perimee');
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(m.voix.dits.last, Message.codePerime);
      invitation();
      await toucher(t, 'Nouveau code');
      expect(find.byType(QrAffiche), findsOneWidget);
    });

    testWidgets('bloque un téléphone perdu après confirmation', (t) async {
      membres(entre: true);
      m.reponses['/v1/membres/s/blocage'] = (200, {'telephones_bloques': 1});
      await ouvrir(t);
      await toucher(t, 'Sira');
      await toucher(t, 'Téléphone perdu');
      await toucher(t, 'Non');
      expect(m.demandes.where((d) => d.$1.endsWith('s/blocage')), isEmpty);
      await toucher(t, 'Téléphone perdu');
      await toucher(t, 'Oui');
      expect(m.demandes.where((d) => d.$1.endsWith('s/blocage')), hasLength(1));
      expect(m.voix.dits.last, Message.membreBloque);
      await toucher(t, 'Montrer un nouveau code');
      expect(find.byType(QrAffiche), findsOneWidget);
    });

    testWidgets('un gestionnaire invite sans pouvoir bloquer', (t) async {
      role('delegate');
      membres(entre: true);
      await ouvrir(t);
      await toucher(t, 'Sira');
      expect(find.text('Montrer son QR code'), findsOneWidget);
      expect(find.text('Téléphone perdu'), findsNothing);
    });

    testWidgets('un simple membre ne voit pas ces écrans', (t) async {
      role(null);
      await m.lancer(t);
      await taper(t, '1357');
      expect(m.etape, Etape.accueil);
      expect(find.text('Les membres'), findsNothing);
    });

    testWidgets('sans Internet, il le dit et permet de réessayer', (t) async {
      m.reponses.remove('/v1/tontines/t/membres');
      await ouvrir(t);
      expect(m.voix.dits.last, Message.pasInternet);
      membres(entre: false);
      await toucher(t, 'Réessayer');
      expect(find.text('Sira'), findsOneWidget);
    });

    testWidgets('son téléphone bloqué se ferme aussi ici', (t) async {
      await ouvrir(t);
      m.reponses['/v1/membres/s/invitation'] = (
        401,
        {'code': 'session_bloquee'},
      );
      await toucher(t, 'Sira');
      await toucher(t, 'Montrer son QR code');
      expect(m.etape, Etape.arret);
      expect(await m.acces.session(), isNull);
    });
  });

  group('les rôles', () {
    const marche = {
      'tontine': 't',
      'nom': 'Marché Sandaga',
      'membre': 'k',
      'prenom': 'Khady',
      'roles': ['manager'],
      'droits': ['voir_membres', 'inviter', 'bloquer_telephone', 'repartir'],
      'gerant': 'Khady',
      'membres': 20,
    };
    const thies = {
      'tontine': 'c',
      'nom': 'Couturières de Thiès',
      'membre': 'k2',
      'prenom': 'Khady',
      'roles': <String>[],
      'droits': <String>[],
      'gerant': 'Ndèye',
      'membres': 25,
    };
    void moi(List<Map<String, Object?>> tontines) =>
        m.reponses['/v1/moi'] = (200, {'tontines': tontines});
    Role bandeau(WidgetTester t) =>
        t.widget<BandeauRole>(find.byType(BandeauRole)).tontine.role;
    Color barre(WidgetTester t) =>
        t.widget<AppBar>(find.byType(AppBar)).backgroundColor!;
    Future<void> ouvrir(WidgetTester t) async {
      await m.lancer(t);
      await taper(t, '1357');
    }

    setUp(() async {
      await m.acces.ouvrirSession('jeton');
      await m.acces.definirSecret('1357');
      moi([thies, marche]);
      m.reponses['/v1/tontines/t/participation'] = (
        200,
        {
          'categories': [
            {
              'genre': 'turns',
              'nom': 'Semaine',
              'total_paye': 27000,
              'cotisation': {
                'montant': 5000,
                'paye': 2000,
                'le': '2027-01-03',
                'tour': 6,
                'etat': 'a_payer',
              },
              'tour': {
                'numero': 9,
                'le': '2027-01-24',
                'montant': 100000,
                'recu': false,
              },
              'paiements': [
                {
                  'montant': 5000,
                  'moyen': 'wave',
                  'etat': 'conteste',
                  'le': '2026-12-27T10:00:00Z',
                },
              ],
            },
          ],
        },
      );
    });

    testWidgets('gérant ici, simple membre là, en touchant sa photo', (
      t,
    ) async {
      await ouvrir(t);
      expect(m.etape, Etape.mesTontines, reason: 'deux tontines, aucune vue');
      expect(m.voix.dits.last, Message.mesTontines);
      expect(find.byType(BandeauRole), findsNothing);
      // Le gérant d'abord, quel que soit l'ordre du serveur.
      expect(
        t.getTopLeft(find.text('Marché Sandaga')).dy,
        lessThan(t.getTopLeft(find.text('Couturières de Thiès')).dy),
      );

      await toucher(t, 'Marché Sandaga');
      expect((bandeau(t), barre(t)), (Role.gerant, bleu));
      expect(m.voix.dits.last, Message.accueilGerant);
      expect(find.text('Les membres'), findsOneWidget);

      await t.tap(find.byTooltip('Mes tontines'));
      await t.pumpAndSettle();
      await toucher(t, 'Couturières de Thiès');
      expect((bandeau(t), barre(t)), (Role.membre, vert));
      expect(m.voix.dits.last, Message.accueilMembre);
      expect(find.text('Les membres'), findsNothing);
      expect(find.text('Gérant : Ndèye'), findsOneWidget);
      expect(find.text('Ma participation'), findsOneWidget);
    });

    testWidgets('« Ma participation » du gérant', (t) async {
      moi([marche]);
      await ouvrir(t);
      await toucher(t, 'Ma participation');
      expect(bandeau(t), Role.gerant);
      expect(m.voix.dits.last, Message.participation);
      for (final texte in [
        'Ma cotisation · Tour 6',
        'dimanche 3 janvier\nDéjà payé : 2\u00a0000\u00a0F',
        'À payer',
        'Mon tour · Tour 9',
        'dimanche 24 janvier',
        'À venir',
        'dimanche 27 décembre · Wave',
        'Contesté',
      ]) {
        expect(find.text(texte), findsOneWidget, reason: texte);
      }
      await t.tap(find.byTooltip('Retour'));
      await t.pumpAndSettle();
      expect(m.etape, Etape.accueil);
    });

    testWidgets('sa propre ligne, dans les membres, y mène aussi', (t) async {
      moi([marche]);
      m.reponses['/v1/tontines/t/membres'] = (
        200,
        {
          'membres': [
            {'id': 'k', 'prenom': 'Khady', 'moi': true, 'entre': true},
          ],
        },
      );
      await ouvrir(t);
      await toucher(t, 'Les membres');
      await toucher(t, 'Khady (vous)');
      expect(m.etape, Etape.participation);
      await t.tap(find.byTooltip('Retour'));
      await t.pumpAndSettle();
      expect(m.etape, Etape.gestion);
    });

    testWidgets('sans Internet, la page le dit et se réessaie', (t) async {
      moi([marche]);
      final reponse = m.reponses.remove('/v1/tontines/t/participation')!;
      await ouvrir(t);
      await toucher(t, 'Ma participation');
      expect(m.voix.dits.last, Message.pasInternet);
      m.reponses['/v1/tontines/t/participation'] = (
        200,
        {'categories': <Object>[]},
      );
      await toucher(t, 'Réessayer');
      expect(m.voix.dits.last, Message.aucuneParticipation);
      m.reponses['/v1/tontines/t/participation'] = reponse;
    });

    testWidgets('un trésorier voit les membres sans les inviter', (t) async {
      moi([
        {
          ...marche,
          'roles': ['treasurer'],
          'droits': ['voir_membres', 'encaisser', 'remettre'],
        },
      ]);
      m.reponses['/v1/tontines/t/membres'] = (
        200,
        {
          'membres': [
            {'id': 's', 'prenom': 'Sira', 'entre': true},
          ],
        },
      );
      await ouvrir(t);
      expect(bandeau(t), Role.tresorier);
      await toucher(t, 'Les membres');
      expect(m.voix.dits.last, Message.listeMembres);
      await toucher(t, 'Sira');
      expect(find.text('Montrer son QR code'), findsNothing);
      expect(find.text('Téléphone perdu'), findsNothing);
    });

    testWidgets('un rôle retiré change l’accueil', (t) async {
      moi([marche]);
      await ouvrir(t);
      expect(bandeau(t), Role.gerant);
      moi([
        {...marche, 'roles': <String>[], 'droits': <String>[]},
      ]);
      await toucher(t, 'Ma participation');
      await t.tap(find.byTooltip('Retour'));
      await t.pumpAndSettle();
      expect(bandeau(t), Role.membre);
      expect(find.text('Les membres'), findsNothing);
    });

    testWidgets('le rôle reste affiché sans Internet', (t) async {
      moi([marche]);
      final base = BaseLocale(NativeDatabase.memory());
      m.base = base;
      await base.ecrireReglage('tontines', jsonEncode([marche, thies]));
      await base.ecrireReglage('tontine_ouverte', 'c');
      m.reponses.clear();
      await ouvrir(t);
      expect(bandeau(t), Role.membre);
      expect(m.voix.dits.last, Message.accueilMembre);
    });
  });

  testWidgets('les boutons sont assez grands', (t) async {
    await m.lancer(t);
    for (final b in t.widgetList(find.byType(GrandBouton))) {
      expect(t.getSize(find.byWidget(b)).height, greaterThanOrEqualTo(72));
    }
  });

  test('chaque message est dans la liste à enregistrer', () {
    final liste = File('assets/voix/A_ENREGISTRER.txt').readAsStringSync();
    for (final message in Message.values) {
      expect(
        liste,
        contains('${message.fichier}\n  français : ${message.francais}\n'),
      );
    }
  });

  test('un prénom seulement enregistré ne laisse pas de trou', () {
    expect(Message.cestToi.texte(), 'Est-ce bien vous ?');
    expect(
      Message.bienvenue.texte({'tontine': 'la tontine'}),
      'Bienvenue. Vous êtes membre de la tontine.',
    );
  });
}
