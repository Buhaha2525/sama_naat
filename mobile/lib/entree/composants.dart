import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../tontines/bandeau.dart';
import '../tontines/ma_tontine.dart';

// Couleurs de la maquette.
const bleu = Color(0xFF16365C);
const vert = Color(0xFF1E6B45);
const rouge = Color(0xFFA32A1C);
const rougeClair = Color(0xFFFAE5E2);
const vertClair = Color(0xFFE1F0E8);
const ambre = Color(0xFF8A4B00);
const ambreClair = Color(0xFFFCEFD9);
const bleuClair = Color(0xFFE9EFF6);
const trait = Color(0xFFC5D2E0);

/// Grand bouton : une image, puis un mot pour ceux qui lisent.
class GrandBouton extends StatelessWidget {
  const GrandBouton({
    super.key,
    required this.icone,
    required this.texte,
    required this.action,
    this.couleur = bleu,
    this.secondaire = false,
  });

  final IconData icone;
  final String texte;
  final VoidCallback? action;
  final Color couleur;
  final bool secondaire;

  @override
  Widget build(BuildContext context) {
    final contenu = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 12,
      children: [
        Icon(icone, size: 32),
        Flexible(child: Text(texte, style: const TextStyle(fontSize: 18))),
      ],
    );
    final forme = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 72),
      child: secondaire
          ? OutlinedButton(
              onPressed: action,
              style: OutlinedButton.styleFrom(
                foregroundColor: couleur,
                side: BorderSide(color: couleur, width: 2),
                shape: forme,
              ),
              child: contenu,
            )
          : FilledButton(
              onPressed: action,
              style: FilledButton.styleFrom(
                backgroundColor: couleur,
                shape: forme,
              ),
              child: contenu,
            ),
    );
  }
}

/// Chiffres à toucher. [quandComplet] part tout seul au dernier chiffre.
class PaveChiffres extends StatefulWidget {
  const PaveChiffres({
    super.key,
    required this.longueur,
    required this.quandComplet,
    this.cache = false,
    this.actif = true,
  });

  final int longueur;
  final ValueChanged<String> quandComplet;

  /// Code secret : montre des points au lieu des chiffres.
  final bool cache;
  final bool actif;

  @override
  State<PaveChiffres> createState() => _PaveChiffresState();
}

class _PaveChiffresState extends State<PaveChiffres> {
  var _saisie = '';

  void _toucher(String t) {
    if (t == '⌫') {
      if (_saisie.isEmpty) return;
      setState(() => _saisie = _saisie.substring(0, _saisie.length - 1));
      return;
    }
    if (_saisie.length >= widget.longueur) return;
    setState(() => _saisie += t);
    if (_saisie.length == widget.longueur) {
      final complet = _saisie;
      setState(() => _saisie = '');
      widget.quandComplet(complet);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    spacing: 16,
    children: [
      Semantics(
        label: '${_saisie.length} chiffres sur ${widget.longueur}',
        excludeSemantics: true,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 6,
          children: [
            for (var i = 0; i < widget.longueur; i++)
              Flexible(
                child: Container(
                  width: 44,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(
                      color: i == _saisie.length ? bleu : trait,
                      width: 2,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    i >= _saisie.length
                        ? ''
                        : widget.cache
                        ? '●'
                        : _saisie[i],
                    style: const TextStyle(fontSize: 26, color: bleu),
                  ),
                ),
              ),
          ],
        ),
      ),
      for (final rangee in const ['123', '456', '789', ' 0⌫'])
        Row(
          spacing: 10,
          children: [
            for (final t in rangee.split(''))
              Expanded(
                child: SizedBox(
                  height: 60,
                  child: t == ' '
                      ? null
                      : OutlinedButton(
                          onPressed: widget.actif ? () => _toucher(t) : null,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: bleu,
                            backgroundColor: Colors.white,
                            side: const BorderSide(color: trait),
                            padding: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: t == '⌫'
                              ? const Icon(
                                  Icons.backspace_outlined,
                                  size: 28,
                                  semanticLabel: 'Effacer',
                                )
                              : Text(t, style: const TextStyle(fontSize: 28)),
                        ),
                ),
              ),
          ],
        ),
    ],
  );
}

/// Cadre commun à tous les écrans : le retour, le titre et, toujours, le
/// haut-parleur pour réécouter.
class PageVocale extends StatelessWidget {
  const PageVocale({
    super.key,
    required this.titre,
    required this.ecouter,
    required this.enfants,
    this.retour,
    this.occupe = false,
    this.refus,
    this.tontine,
    this.changer,
    this.debut,
  });

  final String titre;
  final VoidCallback ecouter;
  final List<Widget> enfants;

  /// Vide : le bouton « retour » du téléphone quitte l'application.
  final VoidCallback? retour;
  final bool occupe;

  /// Texte du dernier refus.
  final String? refus;

  /// Tontine de cet écran : son bandeau rappelle toujours le rôle.
  final MaTontine? tontine;

  /// Bouton du bandeau pour passer à une autre tontine.
  final VoidCallback? changer;

  /// À la place du retour : sa photo, sur l'accueil.
  final Widget? debut;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: retour == null,
    onPopInvokedWithResult: (parti, _) {
      if (!parti) retour?.call();
    },
    child: Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: tontine?.role.couleur ?? bleu,
        foregroundColor: Colors.white,
        toolbarHeight: debut == null ? 64 : 76,
        leadingWidth: debut == null ? null : 76,
        automaticallyImplyLeading: false,
        leading: retour == null
            ? debut
            : IconButton(
                onPressed: retour,
                icon: const Icon(Icons.arrow_back, size: 32),
                tooltip: 'Retour',
              ),
        title: Text(titre),
        actions: [
          IconButton(
            onPressed: ecouter,
            icon: const Icon(Icons.volume_up, size: 36),
            tooltip: 'Écouter',
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: occupe
              ? const LinearProgressIndicator(minHeight: 4)
              : const SizedBox(height: 4),
        ),
      ),
      body: Column(
        children: [
          if (tontine case final tontine?)
            BandeauRole(tontine: tontine, changer: changer),
          Expanded(
            child: SafeArea(
              top: false,
              child: LayoutBuilder(
                builder: (context, place) => SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: place.maxHeight - 40,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 20,
                      children: [
                        if (refus case final refus?) Refus(texte: refus),
                        ...enfants,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class Texte extends StatelessWidget {
  const Texte(this.texte, {super.key, this.taille = 20});

  final String texte;
  final double taille;

  @override
  Widget build(BuildContext context) => Text(
    texte,
    textAlign: TextAlign.center,
    style: TextStyle(fontSize: taille, color: bleu),
  );
}

class GrandeImage extends StatelessWidget {
  const GrandeImage(
    this.icone, {
    super.key,
    this.couleur = bleu,
    this.taille = 112,
  });

  final IconData icone;
  final Color couleur;
  final double taille;

  @override
  Widget build(BuildContext context) =>
      Icon(icone, size: taille, color: couleur);
}

/// Un refus se voit par sa forme autant que par sa couleur (règle S12).
class Refus extends StatelessWidget {
  const Refus({super.key, required this.texte});

  final String texte;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: rougeClair,
      border: Border.all(color: rouge, width: 2),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      spacing: 12,
      children: [
        const Icon(Icons.warning_amber, size: 40, color: rouge),
        Expanded(
          child: Text(
            texte,
            style: const TextStyle(fontSize: 18, color: rouge),
          ),
        ),
      ],
    ),
  );
}

class Portrait extends StatelessWidget {
  const Portrait({super.key, required this.photo, this.taille = 180});

  final double taille;

  final Uint8List? photo;

  Widget get _vide => Icon(Icons.person, size: taille * 0.78, color: bleu);

  @override
  Widget build(BuildContext context) => Container(
    width: taille,
    height: taille,
    clipBehavior: Clip.antiAlias,
    alignment: Alignment.center,
    decoration: const BoxDecoration(color: bleuClair, shape: BoxShape.circle),
    child: photo == null
        ? _vide
        : Image.memory(
            photo!,
            width: taille,
            height: taille,
            fit: BoxFit.cover,
            semanticLabel: 'Photo',
            errorBuilder: (_, _, _) => _vide,
          ),
  );
}

/// ✖ rouge à gauche, ✔ vert à droite, toujours à la même place.
class OuiNon extends StatelessWidget {
  const OuiNon({
    super.key,
    required this.oui,
    required this.non,
    required this.quandOui,
    required this.quandNon,
  });

  final String oui;
  final String non;
  final VoidCallback? quandOui;
  final VoidCallback? quandNon;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 16,
    children: [
      Expanded(
        child: GrandBouton(
          icone: Icons.close,
          texte: non,
          couleur: rouge,
          action: quandNon,
        ),
      ),
      Expanded(
        child: GrandBouton(
          icone: Icons.check,
          texte: oui,
          couleur: vert,
          action: quandOui,
        ),
      ),
    ],
  );
}
