import '../reseau/ecran_serveur.dart';
import '../temps/dakar.dart';
import '../tontines/ma_tontine.dart';
import '../tontines/types.dart';
import '../voix/messages.dart';
import '../voix/voix.dart';

/// Les règles d'une catégorie, avec celui qui les a choisies.
class ReglesCategorie {
  const ReglesCategorie({
    required this.type,
    required this.nom,
    required this.nombre,
    this.nomSon,
    this.duree,
    this.regle = '',
    this.regleSon,
    this.choisiPar = '',
    this.choisiLe,
    this.montant,
    this.frequence,
    this.debut,
    this.fin,
  });

  factory ReglesCategorie.fromJson(Map<String, Object?> json) {
    DateTime? date(String nom) => switch (json[nom]) {
      final String texte => DateTime.parse(texte),
      _ => null,
    };
    return ReglesCategorie(
      type: TypeTontine.parCode(json['genre']) ?? TypeTontine.libre,
      nom: json['nom'] as String? ?? '',
      nomSon: json['nom_son'] as String?,
      nombre: json['membres']! as int,
      duree: json['duree_mois'] as int?,
      regle: json['regle'] as String? ?? '',
      regleSon: json['regle_son'] as String?,
      choisiPar: json['choisi_par'] as String? ?? '',
      choisiLe: date('choisi_le'),
      montant: json['montant'] as int?,
      frequence: Frequence.parCode(json['frequence'])
          ?.enClair(json['intervalle_jours'] as int?),
      debut: date('debut'),
      fin: date('fin'),
    );
  }

  final TypeTontine type;
  final String nom;

  /// Identifiant du nom dit à la voix.
  final String? nomSon;
  final int nombre;

  /// En mois, quand l'argent est gardé.
  final int? duree;
  final String regle;
  final String? regleSon;
  final String choisiPar;
  final DateTime? choisiLe;
  final int? montant;
  final String? frequence;
  final DateTime? debut;
  final DateTime? fin;

  /// « Choisi par Khady le jeudi 31 décembre 2026 ».
  String? get choix => choisiLe == null
      ? null
      : 'Choisi par ${choisiPar.isEmpty ? 'le gérant' : choisiPar} '
            'le ${dateEnFrancais(heureDeDakar(choisiLe!))}';
}

/// « Règles de la tontine », visibles par tous les membres. Le gérant y change
/// aussi l'état de la tontine.
class ReglesTontine extends EcranServeur {
  ReglesTontine({
    required super.api,
    required super.session,
    required super.dire,
    required super.quitter,
    required super.sessionFermee,
    required this.voix,
    required this.tontine,
  });

  final Voix voix;
  final MaTontine tontine;

  /// Vide tant que la réponse n'est pas arrivée.
  List<ReglesCategorie>? categories;
  EtatTontine etat = EtatTontine.active;
  String? nomSon;

  /// État demandé, en attente du oui.
  EtatTontine? demande;

  @override
  Message get messageEcran => switch (demande) {
    EtatTontine.active =>
      etat == EtatTontine.brouillon
          ? Message.confirmerDemarrer
          : Message.confirmerReprise,
    EtatTontine.pause => Message.confirmerPause,
    EtatTontine.terminee => Message.confirmerFin,
    _ => Message.regles,
  };

  @override
  Map<String, String> get valeurs => {
    'resume': [
      for (final c in categories ?? const <ReglesCategorie>[]) ...[
        if (c.nom.isNotEmpty) '${c.nom}.',
        '${c.type.nom}.',
        if (c.montant case final montant?)
          'Chaque personne donne $montant francs, '
              '${c.frequence?.toLowerCase() ?? ''}.',
        if (c.fin case final fin?)
          'L’argent est gardé jusqu’au ${dateEnFrancais(fin)}.',
        if (c.choix case final choix?) '$choix.',
      ],
    ].join(' '),
  };

  Future<void> charger() => demander(() async {
    await _lire();
    annoncer();
  });

  Future<void> _lire() async {
    final json = await api.regles(session, tontine.id);
    etat = EtatTontine.parCode(json['etat']);
    nomSon = json['nom_son'] as String?;
    categories = [
      for (final c in json['categories']! as List<Object?>)
        ReglesCategorie.fromJson(c! as Map<String, Object?>),
    ];
    erreur = null;
  }

  Future<void> jouer(String son) => demander(() async {
    final contenu = await api.sonDeLaTontine(session, tontine.id, son);
    if (!ferme) await voix.jouer(contenu);
  });

  void demanderEtat(EtatTontine nouvel) {
    if (occupe) return;
    demande = nouvel;
    erreur = null;
    annoncer();
  }

  void revenir() {
    if (occupe) return;
    if (demande == null) return quitter();
    demande = null;
    erreur = null;
    annoncer();
  }

  Future<void> confirmer() => demander(() async {
    await api.changerEtat(session, tontine.id, demande!.code);
    etat = demande!;
    demande = null;
    erreur = null;
    annoncer();
  });
}
