import 'dart:convert';
import 'dart:typed_data';

import 'package:uuid/uuid.dart';

import '../temps/dakar.dart';
import '../tontines/types.dart';

/// Durées proposées pour garder l'argent, en mois. Le serveur a les mêmes.
const dureesEnMois = [3, 6, 12];
const montantMax = 10000000;
const categoriesMax = 5;
const membresPourDemarrer = 2;

/// Un nom ou une règle : écrit, dit à la voix, ou les deux.
class Dit {
  Dit({this.texte = '', this.son});

  factory Dit.fromJson(Object? json) {
    final j = json! as Map<String, Object?>;
    final son = j['son'] as String?;
    return Dit(
      texte: j['texte']! as String,
      son: son == null ? null : base64Decode(son),
    );
  }

  String texte;
  Uint8List? son;

  bool get vide => texte.trim().isEmpty && son == null;

  String? get sonEnTexte => son == null ? null : base64Encode(son!);

  Map<String, Object?> toJson() => {'texte': texte, 'son': sonEnTexte};
}

/// Une catégorie en préparation : ses membres, son montant et son calendrier.
class BrouillonCategorie {
  BrouillonCategorie();

  factory BrouillonCategorie.fromJson(Object? json) {
    final j = json! as Map<String, Object?>;
    final debut = j['debut'] as String?;
    return BrouillonCategorie()
      ..type = TypeTontine.parCode(j['type'])
      ..nom = Dit.fromJson(j['nom'])
      ..montant = j['montant']! as int
      ..frequence = Frequence.parCode(j['frequence'])
      ..intervalle = j['intervalle']! as int
      ..debut = debut == null ? null : DateTime.parse('${debut}T00:00:00Z')
      ..duree = j['duree'] as int?
      ..regle = Dit.fromJson(j['regle'])
      ..moi = j['moi']! as bool
      ..personnes.addAll((j['personnes']! as List<Object?>).cast<String>())
      ..membresVus = j['membres_vus']! as bool;
  }

  TypeTontine? type;
  Dit nom = Dit();
  int montant = 0;
  Frequence? frequence;

  /// Nombre de jours, pour [Frequence.autre] seulement.
  int intervalle = 10;

  /// Jour de Dakar.
  DateTime? debut;
  int? duree;
  Dit regle = Dit();
  bool moi = true;
  final personnes = <String>{};

  /// L'écran des membres a été validé.
  bool membresVus = false;

  int get nombre => personnes.length + (moi ? 1 : 0);

  Map<String, Object?> toJson() => {
    'type': type?.code,
    'nom': nom.toJson(),
    'montant': montant,
    'frequence': frequence?.code,
    'intervalle': intervalle,
    'debut': debut == null ? null : jourDeDakar(debut!),
    'duree': duree,
    'regle': regle.toJson(),
    'moi': moi,
    'personnes': personnes.toList(),
    'membres_vus': membresVus,
  };

  /// Ce que le serveur reçoit. Un choix qui ne sert plus, comme la durée d'une
  /// épargne devenue « chacun son tour », n'est pas envoyé.
  Map<String, Object?> pourLeServeur() => {
    'genre': type!.code,
    'nom': nom.texte.trim(),
    'nom_son': nom.sonEnTexte,
    'duree_mois': type!.garde ? duree : null,
    'regle': type == TypeTontine.libre ? regle.texte.trim() : '',
    'regle_son': type == TypeTontine.libre ? regle.sonEnTexte : null,
    'montant': montant,
    'frequence': frequence!.code,
    'intervalle_jours': frequence == Frequence.autre ? intervalle : null,
    'debut': jourDeDakar(debut!),
    'moi': moi,
    'personnes': personnes.toList(),
  };
}

/// Une tontine en préparation, gardée sur le téléphone jusqu'à sa création.
class BrouillonTontine {
  BrouillonTontine({String? id}) : id = id ?? const Uuid().v4();

  factory BrouillonTontine.fromJson(Map<String, Object?> j) =>
      BrouillonTontine(id: j['id']! as String)
        ..image = j['image'] as String?
        ..couleur = j['couleur']! as String
        ..nom = Dit.fromJson(j['nom'])
        ..autreVu = j['autre_vu']! as bool
        ..categories = [
          for (final c in j['categories']! as List<Object?>)
            BrouillonCategorie.fromJson(c),
        ];

  /// Le serveur le reconnaît si la même demande arrive deux fois.
  final String id;
  String? image;
  String couleur = couleursTontine.keys.first;
  Dit nom = Dit();
  List<BrouillonCategorie> categories = [BrouillonCategorie()];

  /// La personne a répondu qu'elle ne veut pas d'autre catégorie.
  bool autreVu = false;

  /// Chaque catégorie a assez de membres pour commencer.
  bool get peutDemarrer =>
      categories.every((c) => c.nombre >= membresPourDemarrer);

  Map<String, Object?> toJson() => {
    'id': id,
    'image': image,
    'couleur': couleur,
    'nom': nom.toJson(),
    'autre_vu': autreVu,
    'categories': [for (final c in categories) c.toJson()],
  };

  Map<String, Object?> pourLeServeur() => {
    'id': id,
    'nom': nom.texte.trim(),
    'nom_son': nom.sonEnTexte,
    'image': image,
    'couleur': couleur,
    'demarrer': peutDemarrer,
    'categories': [for (final c in categories) c.pourLeServeur()],
  };
}
