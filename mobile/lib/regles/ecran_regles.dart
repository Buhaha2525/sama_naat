import 'package:material_ui/material_ui.dart';

import '../argent/fcfa.dart';
import '../creation/creation.dart' show enMois;
import '../entree/composants.dart';
import '../temps/dakar.dart';
import '../tontines/types.dart';
import 'regles.dart';

class EcranRegles extends StatelessWidget {
  const EcranRegles({super.key, required this.regles});

  final ReglesTontine regles;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: regles,
    builder: (context, _) {
      final r = regles;
      return PageVocale(
        titre: 'Règles de la tontine',
        tontine: r.tontine,
        retour: r.revenir,
        ecouter: r.ecouter,
        occupe: r.occupe,
        refus: r.erreur?.texte(r.valeurs),
        enfants: switch (r.categories) {
          null when r.occupe => const [
            Center(child: CircularProgressIndicator()),
          ],
          null => [
            GrandBouton(
              icone: Icons.refresh,
              texte: 'Réessayer',
              action: r.charger,
            ),
          ],
          _ when r.demande != null => [
            GrandeImage(r.demande!.icone, couleur: r.demande!.couleur),
            Texte(r.messageEcran.texte(), taille: 22),
            OuiNon(
              oui: 'Oui',
              non: 'Non',
              quandOui: r.occupe ? null : r.confirmer,
              quandNon: r.occupe ? null : r.revenir,
            ),
          ],
          final categories => [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 16,
              children: [
                ImageTontine(
                  image: r.tontine.image,
                  couleur: r.tontine.couleur,
                  taille: 64,
                ),
                Flexible(child: BadgeEtat(r.etat)),
              ],
            ),
            if (r.nomSon case final son?)
              _Ecouter(texte: 'Écouter le nom', action: () => r.jouer(son)),
            for (final c in categories) _Categorie(regles: r, categorie: c),
            if (r.tontine.peutChangerEtat) ..._boutonsEtat(r),
          ],
        },
      );
    },
  );

  static List<Widget> _boutonsEtat(ReglesTontine r) {
    GrandBouton bouton(EtatTontine nouvel, String texte, IconData icone) =>
        GrandBouton(
          icone: icone,
          texte: texte,
          couleur: nouvel == EtatTontine.active
              ? vert
              : nouvel == EtatTontine.terminee
              ? rouge
              : bleu,
          secondaire: nouvel != EtatTontine.active,
          action: r.occupe ? null : () => r.demanderEtat(nouvel),
        );
    return [
      if (r.etat == EtatTontine.brouillon)
        bouton(EtatTontine.active, 'Commencer', Icons.play_arrow),
      if (r.etat == EtatTontine.pause)
        bouton(EtatTontine.active, 'Reprendre', Icons.play_arrow),
      if (r.etat == EtatTontine.active)
        bouton(EtatTontine.pause, 'Mettre en pause', Icons.pause),
      if (r.etat != EtatTontine.terminee)
        bouton(EtatTontine.terminee, 'Terminer', Icons.flag),
    ];
  }
}

class _Ecouter extends StatelessWidget {
  const _Ecouter({required this.texte, required this.action});

  final String texte;
  final VoidCallback action;

  @override
  Widget build(BuildContext context) => GrandBouton(
    icone: Icons.play_circle,
    texte: texte,
    secondaire: true,
    action: action,
  );
}

class _Categorie extends StatelessWidget {
  const _Categorie({required this.regles, required this.categorie});

  final ReglesTontine regles;
  final ReglesCategorie categorie;

  @override
  Widget build(BuildContext context) {
    final c = categorie;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: trait, width: 2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (c.nom.isNotEmpty) Texte(c.nom, taille: 22),
          if (c.nomSon case final son?)
            _Ecouter(texte: 'Écouter le nom', action: () => regles.jouer(son)),
          LigneRegle(icone: c.type.icone, titre: c.type.nom, detail: c.choix),
          if (c.regle.isNotEmpty)
            LigneRegle(icone: Icons.format_quote, titre: c.regle),
          if (c.regleSon case final son?)
            _Ecouter(
              texte: 'Écouter la règle',
              action: () => regles.jouer(son),
            ),
          if (c.montant case final montant?)
            LigneRegle(
              icone: Icons.payments_outlined,
              titre: formaterFcfa(montant),
              detail: c.frequence,
            ),
          LigneRegle(
            icone: Icons.hourglass_bottom,
            titre: c.duree == null
                ? c.type == TypeTontine.tour
                      ? 'Jusqu’au dernier tour'
                      : 'Sans date de fin'
                : 'Pendant ${enMois(c.duree!)}',
            detail: [
              if (c.debut case final debut?) 'Début : ${dateEnFrancais(debut)}',
              if (c.fin case final fin?) 'Fin : ${dateEnFrancais(fin)}',
            ].join('\n'),
          ),
          LigneRegle(
            icone: Icons.groups,
            titre: '${c.nombre} membre${c.nombre > 1 ? 's' : ''}',
          ),
        ],
      ),
    );
  }
}

/// Une image, puis ce qu'elle veut dire.
class LigneRegle extends StatelessWidget {
  const LigneRegle({
    super.key,
    required this.icone,
    required this.titre,
    this.detail,
  });

  final IconData icone;
  final String titre;
  final String? detail;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      Icon(icone, size: 36, color: bleu),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titre, style: const TextStyle(fontSize: 19, color: bleu)),
            if (detail case final detail? when detail.isNotEmpty)
              Text(detail, style: const TextStyle(fontSize: 15, color: bleu)),
          ],
        ),
      ),
    ],
  );
}
