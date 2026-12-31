import 'package:material_ui/material_ui.dart';

import 'ma_tontine.dart';

/// En haut de chaque écran d'une tontine : bleu avec une clé pour le gérant,
/// vert avec une personne pour le simple membre (MQ-08).
class BandeauRole extends StatelessWidget {
  const BandeauRole({super.key, required this.tontine, this.changer});

  final MaTontine tontine;

  /// Présent sur l'accueil si la personne a plusieurs tontines.
  final VoidCallback? changer;

  @override
  Widget build(BuildContext context) {
    final role = tontine.role;
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      // Plus foncé que la barre du titre, de la même couleur.
      color: Color.lerp(role.couleur, Colors.black, 0.25),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        spacing: 12,
        children: [
          Icon(role.icone, size: 32, color: Colors.white),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  role.nom,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                if (tontine.nom.isNotEmpty)
                  Text(
                    tontine.nom,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, color: Colors.white),
                  ),
              ],
            ),
          ),
          if (changer != null)
            IconButton(
              onPressed: changer,
              icon: const Icon(Icons.swap_horiz, size: 36, color: Colors.white),
              tooltip: 'Changer de tontine',
            ),
        ],
      ),
    );
  }
}
