import 'package:material_ui/material_ui.dart';

import 'base/base_locale.dart';
import 'reseau/api.dart';

enum _Etat { attente, bon, mauvais }

/// Écran provisoire : montre que la base chiffrée s'ouvre et que le serveur
/// répond. Le choix de la langue (parcours P1) prendra sa place.
class EcranSocle extends StatefulWidget {
  const EcranSocle({super.key, required this.ouvrirBase, required this.api});

  final Future<BaseLocale> Function() ouvrirBase;
  final Api api;

  @override
  State<EcranSocle> createState() => _EcranSocleState();
}

class _EcranSocleState extends State<EcranSocle> {
  BaseLocale? _base;
  var _telephone = _Etat.attente;
  var _serveur = _Etat.attente;

  @override
  void initState() {
    super.initState();
    _ouvrirBase();
    _joindreServeur();
  }

  @override
  void dispose() {
    _base?.close();
    super.dispose();
  }

  Future<void> _ouvrirBase() async {
    try {
      final base = await widget.ouvrirBase();
      if (!mounted) {
        await base.close();
        return;
      }
      setState(() {
        _base = base;
        _telephone = _Etat.bon;
      });
    } catch (e, pile) {
      debugPrint('base locale : $e\n$pile');
      if (mounted) setState(() => _telephone = _Etat.mauvais);
    }
  }

  Future<void> _joindreServeur() async {
    try {
      await widget.api.etat();
      if (mounted) setState(() => _serveur = _Etat.bon);
    } catch (e) {
      debugPrint('serveur : $e');
      if (mounted) setState(() => _serveur = _Etat.mauvais);
    }
  }

  void _reessayer() {
    setState(() {
      _serveur = _Etat.attente;
      if (_base == null) _telephone = _Etat.attente;
    });
    if (_base == null) _ouvrirBase();
    _joindreServeur();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 24,
          children: [
            _Temoin(
              etat: _telephone,
              nom: 'Téléphone',
              bon: Icons.lock,
              mauvais: Icons.lock_open,
            ),
            _Temoin(
              etat: _serveur,
              nom: 'Serveur',
              bon: Icons.cloud_done,
              mauvais: Icons.cloud_off,
            ),
            if (_telephone == _Etat.mauvais || _serveur == _Etat.mauvais)
              SizedBox(
                height: 72,
                child: FilledButton(
                  onPressed: _reessayer,
                  child: const Icon(
                    Icons.refresh,
                    size: 40,
                    semanticLabel: 'Réessayer',
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Un état se lit par sa forme autant que par sa couleur (règle S12).
class _Temoin extends StatelessWidget {
  const _Temoin({
    required this.etat,
    required this.nom,
    required this.bon,
    required this.mauvais,
  });

  final _Etat etat;
  final String nom;
  final IconData bon;
  final IconData mauvais;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 8,
    children: [
      SizedBox.square(
        dimension: 96,
        child: switch (etat) {
          _Etat.attente => const Padding(
            padding: EdgeInsets.all(16),
            child: CircularProgressIndicator(),
          ),
          _Etat.bon => Icon(bon, size: 96, color: const Color(0xFF1E6B45)),
          _Etat.mauvais => Icon(
            mauvais,
            size: 96,
            color: const Color(0xFFA32A1C),
          ),
        },
      ),
      Text(nom, style: Theme.of(context).textTheme.titleLarge),
    ],
  );
}
