import '../reseau/ecran_serveur.dart';
import '../tontines/ma_tontine.dart';
import '../voix/messages.dart';

/// Ce que la personne donne et reçoit dans une catégorie. Les montants et les
/// états viennent du serveur : le téléphone ne calcule rien.
class Participation {
  const Participation({
    required this.genre,
    required this.nom,
    required this.totalPaye,
    required this.paiements,
    this.cotisation,
    this.tour,
  });

  factory Participation.fromJson(Map<String, Object?> json) => Participation(
    genre: json['genre']! as String,
    nom: json['nom'] as String? ?? '',
    totalPaye: json['total_paye']! as int,
    cotisation: switch (json['cotisation']) {
      final Map<String, Object?> c => (
        montant: c['montant']! as int,
        paye: c['paye']! as int,
        le: DateTime.parse(c['le']! as String),
        tour: c['tour'] as int?,
        payee: c['etat'] == 'paye',
      ),
      _ => null,
    },
    tour: switch (json['tour']) {
      final Map<String, Object?> t => (
        numero: t['numero']! as int,
        le: DateTime.parse(t['le']! as String),
        montant: t['montant']! as int,
        recu: t['recu'] == true,
      ),
      _ => null,
    },
    paiements: [
      for (final p in json['paiements']! as List<Object?>)
        if (p case final Map<String, Object?> p)
          (
            montant: p['montant']! as int,
            moyen: p['moyen']! as String,
            etat: p['etat']! as String,
            le: DateTime.parse(p['le']! as String),
          ),
    ],
  );

  /// `turns`, `savings`, `event` ou `aid`.
  final String genre;
  final String nom;
  final int totalPaye;
  final Cotisation? cotisation;

  /// Vide tant que le gérant n'a pas validé de part pour cette personne.
  final MonTour? tour;
  final List<Paiement> paiements;
}

typedef Cotisation = ({
  int montant,
  int paye,
  DateTime le,
  int? tour,
  bool payee,
});
typedef MonTour = ({int numero, DateTime le, int montant, bool recu});

/// [etat] vaut `paye`, `en_attente`, `conteste` ou `annule`.
typedef Paiement = ({int montant, String moyen, String etat, DateTime le});

/// « Ma participation » : la même page pour le gérant et pour les autres.
class MaParticipation extends EcranServeur {
  MaParticipation({
    required super.api,
    required super.session,
    required super.dire,
    required super.quitter,
    required super.sessionFermee,
    required this.tontine,
  });

  final MaTontine tontine;

  /// Vide tant que la réponse n'est pas arrivée.
  List<Participation>? categories;

  @override
  Message get messageEcran => categories?.isEmpty ?? false
      ? Message.aucuneParticipation
      : Message.participation;

  Future<void> charger() => demander(() async {
    categories = [
      for (final c in await api.participation(session, tontine.id))
        Participation.fromJson(c),
    ];
    erreur = null;
    annoncer();
  });

  void revenir() => quitter();
}
