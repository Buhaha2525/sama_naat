import 'package:material_ui/material_ui.dart';

import '../argent/fcfa.dart';
import '../entree/composants.dart';
import '../temps/dakar.dart';
import '../voix/messages.dart';
import 'participation.dart';

class EcranParticipation extends StatelessWidget {
  const EcranParticipation({super.key, required this.participation});

  final MaParticipation participation;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: participation,
    builder: (context, _) {
      final p = participation;
      return PageVocale(
        titre: 'Ma participation',
        tontine: p.tontine,
        retour: p.revenir,
        ecouter: p.ecouter,
        occupe: p.occupe,
        refus: p.erreur?.texte(p.valeurs),
        enfants: switch (p.categories) {
          null when p.occupe => const [
            Center(child: CircularProgressIndicator()),
          ],
          null => [
            GrandBouton(
              icone: Icons.refresh,
              texte: 'Réessayer',
              action: p.charger,
            ),
          ],
          [] => [
            const GrandeImage(Icons.payments_outlined),
            Texte(Message.aucuneParticipation.texte(), taille: 22),
          ],
          final categories => [
            for (final c in categories) _Categorie(categorie: c),
          ],
        },
      );
    },
  );
}

class _Categorie extends StatelessWidget {
  const _Categorie({required this.categorie});

  final Participation categorie;

  @override
  Widget build(BuildContext context) {
    final c = categorie;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (c.nom.isNotEmpty) Texte(c.nom),
        if (c.cotisation case final due?)
          _Carte(
            icone: Icons.payments_outlined,
            titre: due.tour == null
                ? 'Ma cotisation'
                : 'Ma cotisation · Tour ${due.tour}',
            montant: due.montant,
            detail: [
              jourEnFrancais(due.le),
              if (!due.payee && due.paye > 0)
                'Déjà payé : ${formaterFcfa(due.paye)}',
            ].join('\n'),
            etat: due.payee ? _Etat.paye : _Etat.aPayer,
          )
        else
          const _Carte(
            icone: Icons.payments_outlined,
            titre: 'Ma cotisation',
            detail: 'Rien à payer pour le moment',
          ),
        if (c.tour case final tour?)
          _Carte(
            icone: Icons.event,
            titre: 'Mon tour · Tour ${tour.numero}',
            montant: tour.montant,
            detail: jourEnFrancais(tour.le),
            etat: tour.recu ? _Etat.recu : _Etat.aVenir,
          )
        else if (c.genre == 'turns')
          const _Carte(
            icone: Icons.event,
            titre: 'Mon tour',
            detail: 'Pas encore choisi',
          ),
        if (c.paiements.isNotEmpty) ...[
          Texte('Mes paiements · ${formaterFcfa(c.totalPaye)}'),
          for (final p in c.paiements) _LignePaiement(paiement: p),
        ],
      ],
    );
  }
}

/// Un état se voit par une couleur, une forme et un mot.
enum _Etat {
  paye('Payé', Icons.check_circle, vert, vertClair),
  recu('Reçu', Icons.check_circle, vert, vertClair),
  aPayer('À payer', Icons.schedule, ambre, ambreClair),
  aVenir('À venir', Icons.event, bleu, bleuClair),
  enAttente('En attente', Icons.schedule, ambre, ambreClair),
  conteste('Contesté', Icons.warning_amber, rouge, rougeClair),
  annule('Annulé', Icons.cancel_outlined, rouge, rougeClair);

  const _Etat(this.mot, this.icone, this.couleur, this.fond);

  final String mot;
  final IconData icone;
  final Color couleur;
  final Color fond;

  static _Etat paiement(String code) => switch (code) {
    'paye' => paye,
    'conteste' => conteste,
    'annule' => annule,
    _ => enAttente,
  };
}

class _Badge extends StatelessWidget {
  const _Badge(this.etat);

  final _Etat etat;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: etat.fond,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Icon(etat.icone, size: 22, color: etat.couleur),
        Text(etat.mot, style: TextStyle(fontSize: 16, color: etat.couleur)),
      ],
    ),
  );
}

class _Carte extends StatelessWidget {
  const _Carte({
    required this.icone,
    required this.titre,
    required this.detail,
    this.montant,
    this.etat,
  });

  final IconData icone;
  final String titre;
  final String detail;
  final int? montant;
  final _Etat? etat;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      border: Border.all(color: trait, width: 2),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      spacing: 12,
      children: [
        Icon(icone, size: 44, color: bleu),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(titre, style: const TextStyle(fontSize: 16, color: bleu)),
              if (montant case final montant?)
                Text(
                  formaterFcfa(montant),
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                    color: bleu,
                  ),
                ),
              Text(detail, style: const TextStyle(fontSize: 16, color: bleu)),
              if (etat case final etat?) _Badge(etat),
            ],
          ),
        ),
      ],
    ),
  );
}

class _LignePaiement extends StatelessWidget {
  const _LignePaiement({required this.paiement});

  final Paiement paiement;

  @override
  Widget build(BuildContext context) {
    final p = paiement;
    final (icone, moyen) = switch (p.moyen) {
      'wave' => (Icons.phone_android, 'Wave'),
      'orange_money' => (Icons.phone_android, 'Orange Money'),
      _ => (Icons.payments, 'Espèces'),
    };
    return Row(
      spacing: 12,
      children: [
        Icon(icone, size: 36, color: bleu),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                formaterFcfa(p.montant),
                style: const TextStyle(fontSize: 20, color: bleu),
              ),
              Text(
                '${jourEnFrancais(heureDeDakar(p.le))} · $moyen',
                style: const TextStyle(fontSize: 15, color: bleu),
              ),
            ],
          ),
        ),
        _Badge(_Etat.paiement(p.etat)),
      ],
    );
  }
}
