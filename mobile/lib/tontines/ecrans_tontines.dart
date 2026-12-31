import 'package:material_ui/material_ui.dart';

import '../entree/composants.dart';
import '../entree/entree.dart';
import 'ma_tontine.dart';
import 'types.dart';

/// Accueil d'une tontine. Il change avec le rôle : seuls les boutons permis
/// apparaissent.
class AccueilTontine extends StatelessWidget {
  const AccueilTontine({
    super.key,
    required this.entree,
    required this.tontine,
  });

  final Entree entree;
  final MaTontine tontine;

  @override
  Widget build(BuildContext context) {
    final e = entree, t = tontine, role = tontine.role;
    final prenom = t.prenom ?? e.fiche.prenom;
    return PageVocale(
      titre: prenom == null ? 'Bonjour' : 'Bonjour, $prenom',
      ecouter: e.ecouter,
      tontine: t,
      changer: e.tontines.length > 1 ? e.voirMesTontines : null,
      debut: _BoutonPhoto(entree: e),
      enfants: [
        if (t.image == null)
          GrandeImage(role.icone, couleur: role.couleur)
        else
          Center(
            child: ImageTontine(
              image: t.image,
              couleur: t.couleur,
              taille: 112,
            ),
          ),
        if (t.etat != EtatTontine.active) Center(child: BadgeEtat(t.etat)),
        Texte(role.message.texte(e.valeurs), taille: 24),
        if (role == Role.membre)
          if (t.gerant case final gerant? when gerant.isNotEmpty)
            Texte('Gérant : $gerant'),
        if (t.voitLesMembres)
          GrandBouton(
            icone: Icons.groups,
            texte: 'Les membres',
            couleur: role.couleur,
            action: e.ouvrirGestion,
          ),
        if (t.membre != null)
          GrandBouton(
            icone: Icons.payments_outlined,
            texte: 'Ma participation',
            couleur: role.couleur,
            secondaire: t.voitLesMembres,
            action: e.ouvrirParticipation,
          ),
        GrandBouton(
          icone: Icons.menu_book,
          texte: 'Règles de la tontine',
          couleur: role.couleur,
          secondaire: true,
          action: e.ouvrirRegles,
        ),
      ],
    );
  }
}

/// Toucher sa photo ouvre « Mes tontines ».
class _BoutonPhoto extends StatelessWidget {
  const _BoutonPhoto({required this.entree});

  final Entree entree;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: entree.voirMesTontines,
    tooltip: 'Mes tontines',
    padding: EdgeInsets.zero,
    icon: Container(
      padding: const EdgeInsets.all(2),
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      child: Portrait(photo: entree.maPhoto, taille: 52),
    ),
  );
}

/// « Mes tontines », classées par rôle.
class EcranMesTontines extends StatelessWidget {
  const EcranMesTontines({super.key, required this.entree});

  final Entree entree;

  @override
  Widget build(BuildContext context) {
    final e = entree;
    return PageVocale(
      titre: 'Mes tontines',
      ecouter: e.ecouter,
      retour: e.tontine == null ? null : e.revenirAccueil,
      enfants: [
        for (final role in Role.values)
          if (e.tontines.where((t) => t.role == role).toList() case final liste
              when liste.isNotEmpty)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Texte('Vous êtes ${role.nom.toLowerCase()}'),
                for (final t in liste)
                  _LigneTontine(
                    tontine: t,
                    ouverte: t.id == e.tontine?.id,
                    action: () => e.ouvrirTontine(t),
                  ),
              ],
            ),
        GrandBouton(
          icone: Icons.add_circle_outline,
          texte: 'Nouvelle tontine',
          action: e.ouvrirCreation,
        ),
      ],
    );
  }
}

class _LigneTontine extends StatelessWidget {
  const _LigneTontine({
    required this.tontine,
    required this.ouverte,
    required this.action,
  });

  final MaTontine tontine;
  final bool ouverte;
  final VoidCallback action;

  @override
  Widget build(BuildContext context) {
    final role = tontine.role;
    final gerant = tontine.gerant ?? '';
    final n = tontine.nombreMembres;
    return OutlinedButton(
      onPressed: action,
      style: OutlinedButton.styleFrom(
        foregroundColor: role.couleur,
        minimumSize: const Size.fromHeight(80),
        padding: const EdgeInsets.all(12),
        side: BorderSide(color: ouverte ? role.couleur : trait, width: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Row(
        spacing: 12,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: role.couleur,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              role.icone,
              size: 36,
              color: Colors.white,
              semanticLabel: role.nom,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tontine.nom.isEmpty ? 'Tontine' : tontine.nom,
                  style: const TextStyle(fontSize: 20),
                ),
                Text(
                  role == Role.membre && gerant.isNotEmpty
                      ? 'Gérant : $gerant'
                      : '$n membre${n > 1 ? 's' : ''}',
                  style: const TextStyle(fontSize: 15),
                ),
                if (tontine.etat != EtatTontine.active) BadgeEtat(tontine.etat),
              ],
            ),
          ),
          if (tontine.image == null)
            const Icon(Icons.chevron_right, size: 32)
          else
            ImageTontine(image: tontine.image, couleur: tontine.couleur),
        ],
      ),
    );
  }
}
