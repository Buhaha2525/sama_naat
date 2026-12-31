import 'package:material_ui/material_ui.dart';

// Couleurs de la maquette.
const bleu = Color(0xFF16365C);
const vert = Color(0xFF1E6B45);
const rouge = Color(0xFFA32A1C);
const rougeClair = Color(0xFFFAE5E2);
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
