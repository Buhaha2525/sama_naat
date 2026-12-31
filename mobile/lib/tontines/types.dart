import 'package:material_ui/material_ui.dart';

import '../entree/composants.dart';
import '../voix/messages.dart';

/// Comment marche une catégorie. [code] est celui du serveur.
enum TypeTontine {
  tour(
    'turns',
    'Chacun son tour',
    'À chaque tour, une ou plusieurs personnes reçoivent',
    Icons.autorenew,
    Message.typeTour,
  ),
  epargne(
    'savings',
    'Épargne et partage',
    'On garde l’argent, puis on le partage',
    Icons.savings,
    Message.typeEpargne,
  ),
  fete(
    'event',
    'Fête ou événement',
    'Tabaski, mariage, baptême : l’argent sort ce jour-là',
    Icons.celebration,
    Message.typeFete,
  ),
  entraide(
    'aid',
    'Caisse d’entraide',
    'L’argent aide un membre en cas de coup dur',
    Icons.volunteer_activism,
    Message.typeEntraide,
  ),
  libre(
    'custom',
    'Autre règle',
    'Dites votre règle avec votre voix',
    Icons.mic,
    Message.typeLibre,
  );

  const TypeTontine(this.code, this.nom, this.detail, this.icone, this.message);

  final String code;
  final String nom;
  final String detail;
  final IconData icone;
  final Message message;

  /// L'argent est gardé pendant une durée.
  bool get garde => this == epargne || this == fete;

  static TypeTontine? parCode(Object? code) =>
      values.where((t) => t.code == code).firstOrNull;
}

enum Frequence {
  jour('daily', 'Chaque jour', Icons.today, Message.chaqueJour),
  semaine('weekly', 'Chaque semaine', Icons.view_week, Message.chaqueSemaine),
  quinzaine(
    'biweekly',
    'Toutes les deux semaines',
    Icons.date_range,
    Message.chaqueQuinzaine,
  ),
  mois('monthly', 'Chaque mois', Icons.calendar_month, Message.chaqueMois),
  autre('custom', 'Autre rythme', Icons.edit_calendar, Message.autreRythme);

  const Frequence(this.code, this.nom, this.icone, this.message);

  final String code;
  final String nom;
  final IconData icone;
  final Message message;

  /// « Tous les 10 jours » pour un rythme choisi.
  String enClair(int? intervalle) => this != autre || intervalle == null
      ? nom
      : intervalle == 1
      ? jour.nom
      : 'Tous les $intervalle jours';

  static Frequence? parCode(Object? code) =>
      values.where((f) => f.code == code).firstOrNull;
}

enum EtatTontine {
  brouillon('draft', 'Brouillon', Icons.edit_note, ambre, ambreClair),
  active('active', 'Active', Icons.check_circle, vert, vertClair),
  pause('suspended', 'En pause', Icons.pause_circle, ambre, ambreClair),
  terminee('finished', 'Terminée', Icons.flag, bleu, bleuClair);

  const EtatTontine(this.code, this.nom, this.icone, this.couleur, this.fond);

  final String code;
  final String nom;
  final IconData icone;
  final Color couleur;
  final Color fond;

  /// Un ancien serveur n'envoie pas d'état : ses tontines étaient actives.
  static EtatTontine parCode(Object? code) =>
      values.firstWhere((e) => e.code == code, orElse: () => active);
}

/// Un état se voit par une couleur, une forme et un mot.
class BadgeEtat extends StatelessWidget {
  const BadgeEtat(this.etat, {super.key});

  final EtatTontine etat;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: etat.fond,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        Icon(etat.icone, size: 24, color: etat.couleur),
        Text(etat.nom, style: TextStyle(fontSize: 17, color: etat.couleur)),
      ],
    ),
  );
}

/// Images proposées pour reconnaître une tontine sans lire son nom.
const imagesTontine = <String, (IconData, String)>{
  'panier': (Icons.shopping_basket, 'Commerce'),
  'maison': (Icons.home, 'Quartier'),
  'famille': (Icons.family_restroom, 'Famille'),
  'couture': (Icons.checkroom, 'Couture'),
  'poisson': (Icons.set_meal, 'Pêche'),
  'champ': (Icons.agriculture, 'Champs'),
  'fete': (Icons.celebration, 'Fête'),
  'ecole': (Icons.school, 'École'),
  'coeur': (Icons.favorite, 'Entraide'),
};

const couleursTontine = <String, String>{
  '#1E6B45': 'Vert',
  '#16365C': 'Bleu',
  '#A32A1C': 'Rouge',
  '#8A4B00': 'Marron',
  '#7A2E6E': 'Violet',
  '#46505C': 'Gris',
};

Color couleurTontine(String? code) {
  final valeur = code == null || code.length != 7
      ? null
      : int.tryParse(code.substring(1), radix: 16);
  return valeur == null ? bleu : Color(0xFF000000 | valeur);
}

class ImageTontine extends StatelessWidget {
  const ImageTontine({
    super.key,
    required this.image,
    required this.couleur,
    this.taille = 48,
  });

  final String? image;
  final String? couleur;
  final double taille;

  @override
  Widget build(BuildContext context) {
    final (icone, nom) = imagesTontine[image] ?? (Icons.groups, 'Tontine');
    return Container(
      width: taille,
      height: taille,
      decoration: BoxDecoration(
        color: couleurTontine(couleur),
        borderRadius: BorderRadius.circular(taille / 5),
      ),
      child: Icon(
        icone,
        size: taille * 0.64,
        color: Colors.white,
        semanticLabel: nom,
      ),
    );
  }
}
