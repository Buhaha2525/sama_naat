import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../argent/fcfa.dart';
import '../entree/composants.dart';
import '../reseau/api.dart';
import '../temps/dakar.dart';
import '../tontines/types.dart';
import '../voix/messages.dart';
import 'brouillon.dart';
import 'creation.dart';

class EcransCreation extends StatelessWidget {
  const EcransCreation({super.key, required this.creation});

  final Creation creation;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: creation,
    builder: (context, _) {
      final c = creation;
      return PageVocale(
        // Chaque question repart du haut de l'écran.
        key: ValueKey((c.etape, c.numero)),
        titre: _titre(c),
        retour: c.revenir,
        ecouter: c.ecouter,
        occupe: c.occupe,
        refus: c.erreur?.texte(c.valeurs),
        enfants: [
          if (c.etape != EtapeCreation.reprise &&
              c.etape != EtapeCreation.creee)
            LinearProgressIndicator(
              value: c.avancement,
              minHeight: 10,
              borderRadius: BorderRadius.circular(5),
              color: vert,
              backgroundColor: bleuClair,
              semanticsLabel: 'Avancement',
            ),
          ..._corps(c),
        ],
      );
    },
  );

  static String _titre(Creation c) => switch (c.etape) {
    EtapeCreation.image => 'Image',
    EtapeCreation.nom => 'Nom',
    EtapeCreation.autre => 'Autre catégorie',
    EtapeCreation.resume => 'Résumé',
    EtapeCreation.reprise || EtapeCreation.creee => 'Nouvelle tontine',
    _ when c.plusieurs => 'Catégorie ${c.numero}',
    _ => 'Nouvelle tontine',
  };

  List<Widget> _corps(Creation c) {
    final suite = GrandBouton(
      icone: Icons.arrow_forward,
      texte: 'Continuer',
      couleur: vert,
      action: c.peutContinuer ? c.continuer : null,
    );
    return switch (c.etape) {
      EtapeCreation.reprise => [
        const GrandeImage(Icons.edit_note),
        const Texte('Continuer la tontine commencée ?', taille: 22),
        OuiNon(
          oui: 'Continuer',
          non: 'En faire une autre',
          quandOui: c.reprendre,
          quandNon: c.recommencer,
        ),
      ],
      EtapeCreation.type => [
        const Texte('Comment marche votre tontine ?', taille: 22),
        _Liste([
          for (final t in TypeTontine.values)
            if (c.tousLesTypes || t.index < 2 || t == c.categorie.type)
              _Choix(
                icone: t.icone,
                titre: t.nom,
                detail: t.detail,
                choisi: c.categorie.type == t,
                action: () => c.choisirType(t),
              ),
        ]),
        if (!c.tousLesTypes)
          GrandBouton(
            icone: Icons.add,
            texte: 'Autres possibilités',
            secondaire: true,
            action: c.montrerTousLesTypes,
          ),
        suite,
      ],
      EtapeCreation.image => [
        Center(
          child: ImageTontine(
            image: c.brouillon.image,
            couleur: c.brouillon.couleur,
            taille: 96,
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final MapEntry(key: code, value: (icone, nom))
                in imagesTontine.entries)
              _Vignette(
                choisi: c.brouillon.image == code,
                nom: nom,
                action: () => c.choisirImage(code),
                enfant: Icon(icone, size: 48, color: bleu),
              ),
          ],
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final MapEntry(key: code, value: nom)
                in couleursTontine.entries)
              _Pastille(
                couleur: couleurTontine(code),
                nom: nom,
                choisie: c.brouillon.couleur == code,
                action: () => c.choisirCouleur(code),
              ),
          ],
        ),
        suite,
      ],
      EtapeCreation.nom => [
        Texte(Message.direNom.texte()),
        _Dire(creation: c, indice: 'Nom de la tontine', max: 60),
        suite,
      ],
      EtapeCreation.nomCategorie => [
        if (c.categorie.type case final type?) GrandeImage(type.icone),
        Texte(Message.direNomCategorie.texte()),
        _Dire(creation: c, indice: 'Nom de la catégorie', max: 60),
        suite,
      ],
      EtapeCreation.regle => [
        Texte(Message.direRegle.texte()),
        _Dire(creation: c, indice: 'Votre règle', max: 500, lignes: 3),
        suite,
      ],
      EtapeCreation.montant => [
        const Texte('Combien donne chaque personne ?', taille: 22),
        Text(
          formaterFcfa(c.categorie.montant),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 44,
            fontWeight: FontWeight.bold,
            color: bleu,
          ),
        ),
        _Billets(ajouter: c.ajouterMontant),
        GrandBouton(
          icone: Icons.backspace_outlined,
          texte: 'Effacer',
          couleur: rouge,
          secondaire: true,
          action: c.categorie.montant > 0 ? c.effacerMontant : null,
        ),
        suite,
      ],
      EtapeCreation.frequence => [
        const Texte('Quand faut-il payer ?', taille: 22),
        _Liste([
          for (final f in Frequence.values)
            _Choix(
              icone: f.icone,
              titre: f.nom,
              choisi: c.categorie.frequence == f,
              action: () => c.choisirFrequence(f),
            ),
        ]),
        if (c.categorie.frequence == Frequence.autre)
          _PlusMoins(
            texte: Frequence.autre.enClair(c.categorie.intervalle),
            moins: () => c.changerIntervalle(-1),
            plus: () => c.changerIntervalle(1),
          ),
        suite,
      ],
      EtapeCreation.debut => [
        const Texte('Quel jour commence la tontine ?', taille: 22),
        _Dates(creation: c),
        suite,
      ],
      EtapeCreation.duree => [
        const Texte('Combien de temps garder l’argent ?', taille: 22),
        _Liste([
          for (final mois in dureesEnMois)
            _Choix(
              icone: Icons.lock_clock,
              titre: enMois(mois),
              choisi: c.categorie.duree == mois,
              action: () => c.choisirDuree(mois),
            ),
        ]),
        suite,
      ],
      EtapeCreation.membres => [
        const Texte('Qui participe ?', taille: 22),
        _Liste([
          _LignePersonne(
            photo: null,
            nom: 'Vous',
            choisie: c.categorie.moi,
            action: c.basculerMoi,
          ),
          for (final p in c.personnes ?? const <Membre>[])
            _LignePersonne(
              photo: c.photos[p.id],
              nom: p.prenom.isEmpty ? 'Sans nom écrit' : p.prenom,
              detail: p.numeroFin == null ? null : '•• ${p.numeroFin}',
              choisie: c.categorie.personnes.contains(p.id),
              action: () => c.basculerPersonne(p.id),
            ),
        ]),
        if (c.personnes == null)
          GrandBouton(
            icone: Icons.refresh,
            texte: 'Chercher les personnes',
            secondaire: true,
            action: c.occupe ? null : c.chargerPersonnes,
          )
        else if (c.personnes!.isEmpty)
          const Texte(
            'Vous ajouterez les autres membres après la création.',
            taille: 18,
          ),
        suite,
      ],
      EtapeCreation.autre => [
        const GrandeImage(Icons.library_add),
        const Texte('Ajouter une autre catégorie ?', taille: 22),
        const Texte(
          'Elle a ses propres membres, son montant et sa caisse.',
          taille: 18,
        ),
        if (c.brouillon.categories.length < categoriesMax)
          OuiNon(
            oui: 'Oui',
            non: 'Non',
            quandOui: c.ajouterCategorie,
            quandNon: c.pasDAutreCategorie,
          )
        else
          GrandBouton(
            icone: Icons.arrow_forward,
            texte: 'Continuer',
            couleur: vert,
            action: c.pasDAutreCategorie,
          ),
      ],
      EtapeCreation.resume => [
        _Reponse(
          debut: ImageTontine(
            image: c.brouillon.image,
            couleur: c.brouillon.couleur,
          ),
          titre: _nom(c.brouillon.nom),
          action: () => c.modifier(EtapeCreation.nom, 0),
          autreAction: () => c.modifier(EtapeCreation.image, 0),
        ),
        for (final (i, categorie) in c.brouillon.categories.indexed)
          _ResumeCategorie(creation: c, index: i, categorie: categorie),
        if (!c.brouillon.peutDemarrer)
          const Texte(
            'Il faut au moins deux membres dans chaque catégorie pour '
            'commencer. La tontine reste en brouillon.',
            taille: 18,
          ),
        GrandBouton(
          icone: c.brouillon.peutDemarrer ? Icons.check : Icons.edit_note,
          texte: c.brouillon.peutDemarrer
              ? 'Créer la tontine'
              : 'Garder en brouillon',
          couleur: vert,
          action: c.occupe ? null : c.creer,
        ),
        GrandBouton(
          icone: Icons.schedule,
          texte: 'Finir plus tard',
          secondaire: true,
          action: c.occupe ? null : c.quitter,
        ),
      ],
      EtapeCreation.creee => [
        c.resteBrouillon
            ? const GrandeImage(Icons.edit_note, couleur: ambre)
            : const GrandeImage(Icons.check_circle, couleur: vert),
        Texte(c.message.texte(c.valeurs), taille: 22),
        GrandBouton(
          icone: Icons.arrow_forward,
          texte: 'Voir la tontine',
          couleur: vert,
          action: () => c.terminer(c.brouillon.id),
        ),
      ],
    };
  }
}

String _nom(Dit dit) =>
    dit.texte.trim().isEmpty ? 'Nom dit à la voix' : dit.texte.trim();

class _Liste extends StatelessWidget {
  const _Liste(this.enfants);

  final List<Widget> enfants;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: enfants,
  );
}

/// Cadre à toucher. Choisi : un trait vert épais et une coche, pas seulement une
/// couleur.
class _Cadre extends StatelessWidget {
  const _Cadre({
    required this.choisi,
    required this.action,
    required this.enfant,
  });

  final bool choisi;
  final VoidCallback action;
  final Widget enfant;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: choisi,
    child: OutlinedButton(
      onPressed: action,
      style: OutlinedButton.styleFrom(
        foregroundColor: bleu,
        backgroundColor: choisi ? vertClair : Colors.white,
        minimumSize: const Size.fromHeight(72),
        padding: const EdgeInsets.all(12),
        side: BorderSide(color: choisi ? vert : trait, width: choisi ? 3 : 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: enfant,
    ),
  );
}

class _Coche extends StatelessWidget {
  const _Coche(this.choisi);

  final bool choisi;

  @override
  Widget build(BuildContext context) => Icon(
    choisi ? Icons.check_circle : Icons.radio_button_unchecked,
    size: 32,
    color: choisi ? vert : trait,
  );
}

class _Choix extends StatelessWidget {
  const _Choix({
    required this.icone,
    required this.titre,
    required this.choisi,
    required this.action,
    this.detail,
  });

  final IconData icone;
  final String titre;
  final String? detail;
  final bool choisi;
  final VoidCallback action;

  @override
  Widget build(BuildContext context) => _Cadre(
    choisi: choisi,
    action: action,
    enfant: Row(
      spacing: 12,
      children: [
        Icon(icone, size: 40),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titre, style: const TextStyle(fontSize: 19)),
              if (detail case final detail?)
                Text(detail, style: const TextStyle(fontSize: 14)),
            ],
          ),
        ),
        _Coche(choisi),
      ],
    ),
  );
}

class _LignePersonne extends StatelessWidget {
  const _LignePersonne({
    required this.photo,
    required this.nom,
    required this.choisie,
    required this.action,
    this.detail,
  });

  final Uint8List? photo;
  final String nom;
  final String? detail;
  final bool choisie;
  final VoidCallback action;

  @override
  Widget build(BuildContext context) => _Cadre(
    choisi: choisie,
    action: action,
    enfant: Row(
      spacing: 12,
      children: [
        Portrait(photo: photo, taille: 56),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(nom, style: const TextStyle(fontSize: 20)),
              if (detail case final detail?)
                Text(detail, style: const TextStyle(fontSize: 15)),
            ],
          ),
        ),
        _Coche(choisie),
      ],
    ),
  );
}

class _Vignette extends StatelessWidget {
  const _Vignette({
    required this.choisi,
    required this.nom,
    required this.action,
    required this.enfant,
  });

  final bool choisi;
  final String nom;
  final VoidCallback action;
  final Widget enfant;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 96,
    height: 96,
    child: _Cadre(
      choisi: choisi,
      action: action,
      enfant: FittedBox(
        child: Column(
          children: [
            enfant,
            Text(nom, style: const TextStyle(fontSize: 14)),
          ],
        ),
      ),
    ),
  );
}

class _Pastille extends StatelessWidget {
  const _Pastille({
    required this.couleur,
    required this.nom,
    required this.choisie,
    required this.action,
  });

  final Color couleur;
  final String nom;
  final bool choisie;
  final VoidCallback action;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: action,
    tooltip: nom,
    isSelected: choisie,
    style: IconButton.styleFrom(
      backgroundColor: couleur,
      minimumSize: const Size.square(56),
    ),
    icon: Icon(
      Icons.check,
      size: 32,
      color: choisie ? Colors.white : Colors.transparent,
    ),
  );
}

/// Les pièces et les billets connus de tous : on les touche pour les ajouter.
class _Billets extends StatelessWidget {
  const _Billets({required this.ajouter});

  final ValueChanged<int> ajouter;

  static const _valeurs = [
    [(100, Color(0xFF6B6B6B)), (500, Color(0xFF7A5A2E))],
    [(1000, Color(0xFFA32A1C)), (2000, Color(0xFF1F5FA8))],
    [(5000, Color(0xFF1E6B45)), (10000, Color(0xFF6A3580))],
  ];

  @override
  Widget build(BuildContext context) => Column(
    spacing: 12,
    children: [
      for (final rangee in _valeurs)
        Row(
          spacing: 12,
          children: [
            for (final (valeur, couleur) in rangee)
              Expanded(
                child: SizedBox(
                  height: 64,
                  child: FilledButton(
                    onPressed: () => ajouter(valeur),
                    style: FilledButton.styleFrom(
                      backgroundColor: couleur,
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      '+ ${formaterFcfa(valeur)}',
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                ),
              ),
          ],
        ),
    ],
  );
}

class _PlusMoins extends StatelessWidget {
  const _PlusMoins({
    required this.texte,
    required this.moins,
    required this.plus,
  });

  final String texte;
  final VoidCallback moins;
  final VoidCallback plus;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton.outlined(
        onPressed: moins,
        tooltip: 'Moins',
        iconSize: 40,
        icon: const Icon(Icons.remove, color: bleu),
      ),
      Expanded(child: Texte(texte, taille: 22)),
      IconButton.outlined(
        onPressed: plus,
        tooltip: 'Plus',
        iconSize: 40,
        icon: const Icon(Icons.add, color: bleu),
      ),
    ],
  );
}

class _Dates extends StatelessWidget {
  const _Dates({required this.creation});

  final Creation creation;

  @override
  Widget build(BuildContext context) {
    final c = creation;
    final auj = c.aujourdhui;
    final debut = c.categorie.debut;
    final choix = {
      'Aujourd’hui': auj,
      'Demain': DateTime.utc(auj.year, auj.month, auj.day + 1),
      'Dans une semaine': DateTime.utc(auj.year, auj.month, auj.day + 7),
    };
    // En fin de mois, le 1er peut déjà être proposé sous un autre nom : deux
    // lignes pour le même jour seraient cochées ensemble.
    final premier = DateTime.utc(auj.year, auj.month + 1);
    if (!choix.containsValue(premier)) {
      choix['Le 1er du mois prochain'] = premier;
    }
    void decaler(int jours) {
      final d = debut ?? auj;
      c.choisirDebut(DateTime.utc(d.year, d.month, d.day + jours));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        for (final MapEntry(key: nom, value: jour) in choix.entries)
          _Choix(
            icone: Icons.event,
            titre: nom,
            detail: dateEnFrancais(jour),
            choisi: debut == jour,
            action: () => c.choisirDebut(jour),
          ),
        if (debut != null)
          _PlusMoins(
            texte: dateEnFrancais(debut),
            moins: () => decaler(-1),
            plus: () => decaler(1),
          ),
      ],
    );
  }
}

/// Dire ou écrire : le micro d'abord, le clavier pour ceux qui écrivent.
class _Dire extends StatefulWidget {
  const _Dire({
    required this.creation,
    required this.indice,
    required this.max,
    this.lignes = 1,
  });

  final Creation creation;
  final String indice;
  final int max;
  final int lignes;

  @override
  State<_Dire> createState() => _DireState();
}

class _DireState extends State<_Dire> {
  late final _saisie = TextEditingController(text: widget.creation.dit.texte);

  @override
  void dispose() {
    _saisie.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.creation;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Center(
          child: IconButton.filled(
            onPressed: c.basculerMicro,
            tooltip: c.enregistre ? 'Arrêter' : 'Parler',
            style: IconButton.styleFrom(
              backgroundColor: c.enregistre ? rouge : bleu,
              minimumSize: const Size.square(112),
            ),
            icon: Icon(c.enregistre ? Icons.stop : Icons.mic, size: 64),
          ),
        ),
        if (c.enregistre)
          const Texte('Parlez. Touchez encore pour finir.')
        else if (c.dit.son != null)
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: GrandBouton(
                  icone: Icons.play_circle,
                  texte: 'Réécouter',
                  secondaire: true,
                  action: c.reecouter,
                ),
              ),
              IconButton(
                onPressed: c.effacerSon,
                tooltip: 'Effacer la voix',
                iconSize: 36,
                icon: const Icon(Icons.delete_outline, color: rouge),
              ),
            ],
          ),
        TextField(
          controller: _saisie,
          readOnly: c.enregistre,
          maxLines: widget.lignes,
          textCapitalization: TextCapitalization.sentences,
          inputFormatters: [LengthLimitingTextInputFormatter(widget.max)],
          style: const TextStyle(fontSize: 20, color: bleu),
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.edit),
            labelText: '${widget.indice} (si vous écrivez)',
          ),
          onChanged: c.ecrire,
        ),
      ],
    );
  }
}

/// Une ligne du résumé : la toucher permet de changer la réponse.
class _Reponse extends StatelessWidget {
  const _Reponse({
    required this.debut,
    required this.titre,
    required this.action,
    this.autreAction,
  });

  final Widget debut;
  final String titre;
  final VoidCallback action;

  /// En touchant l'image, si elle se change à part.
  final VoidCallback? autreAction;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: action,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Row(
        spacing: 12,
        children: [
          if (autreAction case final autre?)
            InkWell(onTap: autre, child: debut)
          else
            debut,
          Expanded(
            child: Text(
              titre,
              style: const TextStyle(fontSize: 19, color: bleu),
            ),
          ),
          const Icon(Icons.edit, size: 24, color: bleu),
        ],
      ),
    ),
  );
}

class _ResumeCategorie extends StatelessWidget {
  const _ResumeCategorie({
    required this.creation,
    required this.index,
    required this.categorie,
  });

  final Creation creation;
  final int index;
  final BrouillonCategorie categorie;

  @override
  Widget build(BuildContext context) {
    final c = categorie;
    _Reponse ligne(IconData icone, String titre, EtapeCreation question) =>
        _Reponse(
          debut: Icon(icone, size: 36, color: bleu),
          titre: titre,
          action: () => creation.modifier(question, index),
        );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: trait, width: 2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (creation.plusieurs)
            ligne(Icons.label, _nom(c.nom), EtapeCreation.nomCategorie),
          ligne(c.type!.icone, c.type!.nom, EtapeCreation.type),
          ligne(
            Icons.payments_outlined,
            formaterFcfa(c.montant),
            EtapeCreation.montant,
          ),
          ligne(
            c.frequence!.icone,
            c.frequence!.enClair(c.intervalle),
            EtapeCreation.frequence,
          ),
          ligne(Icons.event, dateEnFrancais(c.debut!), EtapeCreation.debut),
          if (c.type!.garde)
            ligne(
              Icons.lock_clock,
              'Pendant ${enMois(c.duree!)}',
              EtapeCreation.duree,
            ),
          if (c.type == TypeTontine.libre)
            ligne(
              Icons.format_quote,
              c.regle.texte.trim().isEmpty
                  ? 'Règle dite à la voix'
                  : c.regle.texte.trim(),
              EtapeCreation.regle,
            ),
          ligne(
            Icons.groups,
            '${c.nombre} membre${c.nombre > 1 ? 's' : ''}',
            EtapeCreation.membres,
          ),
          if (creation.plusieurs)
            TextButton.icon(
              onPressed: () => creation.retirerCategorie(index),
              icon: const Icon(Icons.delete_outline, size: 28, color: rouge),
              label: const Text(
                'Retirer cette catégorie',
                style: TextStyle(fontSize: 16, color: rouge),
              ),
            ),
        ],
      ),
    );
  }
}
