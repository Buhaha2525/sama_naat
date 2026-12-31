import 'package:material_ui/material_ui.dart';

import '../entree/composants.dart';
import '../voix/messages.dart';
import 'types.dart';

/// Rôle montré pour une tontine, du plus au moins responsable. Une couleur, une
/// image et un mot : le rôle se comprend sans lire.
enum Role {
  gerant('manager', 'Gérant', Icons.key, bleu, Message.accueilGerant),
  gestionnaire(
    'delegate',
    'Gestionnaire',
    Icons.manage_accounts,
    bleu,
    Message.accueilGestionnaire,
  ),
  tresorier(
    'treasurer',
    'Trésorier',
    Icons.savings,
    bleu,
    Message.accueilTresorier,
  ),
  membre('member', 'Simple membre', Icons.person, vert, Message.accueilMembre);

  const Role(this.code, this.nom, this.icone, this.couleur, this.message);

  /// Code du serveur.
  final String code;
  final String nom;
  final IconData icone;
  final Color couleur;
  final Message message;

  /// Le rôle le plus responsable. Sans rôle connu : simple membre.
  static Role principal(List<String> codes) =>
      values.firstWhere((r) => codes.contains(r.code), orElse: () => membre);
}

/// Une tontine de la personne, avec ce qu'elle a le droit d'y faire. Le serveur
/// vérifie chaque droit ; ici, ils servent à ne montrer que les bons boutons.
class MaTontine {
  const MaTontine({
    required this.id,
    this.nom = '',
    this.etat = EtatTontine.active,
    this.image,
    this.couleur,
    this.membre,
    this.prenom,
    this.aUnePhoto = false,
    this.roles = const [],
    this.droits = const {},
    this.gerant,
    this.nombreMembres = 0,
  });

  factory MaTontine.fromJson(Map<String, Object?> json) => MaTontine(
    id: json['tontine']! as String,
    nom: json['nom'] as String? ?? '',
    etat: EtatTontine.parCode(json['etat']),
    image: json['image'] as String?,
    couleur: json['couleur'] as String?,
    membre: json['membre'] as String?,
    prenom: json['prenom'] as String?,
    aUnePhoto: json['photo'] == true,
    roles: _textes(json['roles']),
    droits: _textes(json['droits']).toSet(),
    gerant: json['gerant'] as String?,
    nombreMembres: json['membres'] as int? ?? 0,
  );

  static List<String> _textes(Object? json) =>
      (json as List<Object?>? ?? const []).whereType<String>().toList();

  static List<MaTontine> liste(Object? json) => [
    for (final t in json as List<Object?>? ?? const [])
      MaTontine.fromJson(t! as Map<String, Object?>),
  ];

  final String id;
  final String nom;
  final EtatTontine etat;

  /// Image et couleur choisies par le gérant, pour la reconnaître sans lire.
  final String? image;
  final String? couleur;

  /// Sa fiche de membre. Vide si la personne a un rôle sans cotiser.
  final String? membre;
  final String? prenom;
  final bool aUnePhoto;
  final List<String> roles;
  final Set<String> droits;
  final String? gerant;
  final int nombreMembres;

  Role get role => Role.principal(roles);
  bool get voitLesMembres => droits.contains('voir_membres');
  bool get peutInviter => droits.contains('inviter');
  bool get peutChangerEtat => droits.contains('changer_etat');
  bool get peutBloquer => droits.contains('bloquer_telephone');

  Map<String, Object?> toJson() => {
    'tontine': id,
    'nom': nom,
    'etat': etat.code,
    'image': image,
    'couleur': couleur,
    'membre': membre,
    'prenom': prenom,
    'photo': aUnePhoto,
    'roles': roles,
    'droits': droits.toList(),
    'gerant': gerant,
    'membres': nombreMembres,
  };
}
