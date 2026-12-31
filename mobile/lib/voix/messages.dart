/// Ce que l'application dit à la voix. Tout écran a le sien.
///
/// [fichier] est le nom de l'enregistrement : `assets/voix/wo/P01.m4a`. Les
/// numéros P01 à P08 sont ceux de la maquette (MQ-05), les E.. sont nouveaux.
/// La liste à enregistrer est dans `assets/voix/A_ENREGISTRER.txt`.
enum Message {
  langue('P01', 'Bienvenue. Choisissez votre langue : wolof ou français.'),
  numero('E01', 'Tapez votre numéro de téléphone.'),
  scanner('P03', 'Placez le code du gérant dans le cadre.'),
  codeSms(
    'P04',
    'Tapez les 4 chiffres reçus par SMS. Ne donnez jamais ce code.',
  ),
  codeGerant('P05', 'Tapez les 6 chiffres donnés par votre gérant.'),
  cestToi('P06', '{prenom}, est-ce bien vous ?'),
  bienvenue('P07', 'Bienvenue {prenom}. Vous êtes membre de {tontine}.'),
  consentement(
    'E02',
    'L’application garde votre photo, votre prénom et vos paiements, pour que '
        'tout le monde sache qui a payé. Êtes-vous d’accord ? '
        'Touchez le vert pour oui, le rouge pour non.',
  ),
  choisirSecret(
    'E03',
    'Choisissez un code secret de 4 chiffres. '
        'Ne le donnez à personne, même au trésorier.',
  ),
  repeterSecret('E04', 'Tapez encore le même code secret.'),
  secretDifferent(
    'E05',
    'Les deux codes sont différents. Choisissez encore votre code secret.',
  ),
  ouvrir('E06', 'Posez votre doigt, ou tapez votre code secret.'),

  /// Téléphone sans empreinte ni visage.
  ouvrirSecret('E20', 'Tapez votre code secret.'),

  // Refus qui laissent continuer.
  codeFaux('E07', 'Ce code est faux. Essais qui restent : {reste}.'),
  mauvaisQr('E08', 'Ce n’est pas le code du gérant. Demandez-lui son QR code.'),
  numeroInvalide('E09', 'Ce numéro n’est pas bon. Tapez-le encore.'),
  attendreSms('E10', 'Attendez un peu avant de demander un autre SMS.'),
  smsNonEnvoye('E11', 'Le SMS n’est pas parti. Essayez encore.'),
  pasInternet('E12', 'Il n’y a pas d’Internet. Essayez encore plus tard.'),
  panne('E13', 'Cela n’a pas marché. Essayez encore.'),

  // Refus qui arrêtent : il faut un nouveau QR code.
  codeExpire(
    'P08',
    'Ce code ne marche plus. Demandez un autre code au gérant.',
  ),
  codeUtilise('E14', 'Ce code a déjà servi. Demandez un autre code au gérant.'),
  accesBloque('E15', 'Cinq codes faux. L’accès est bloqué. Appelez le gérant.'),
  telephoneFerme(
    'E16',
    'Votre compte est fermé sur ce téléphone. '
        'Demandez un nouveau QR code au gérant.',
  ),
  pasMaFiche(
    'E17',
    'D’accord. Dites au gérant que ce n’est pas la bonne personne.',
  ),
  consentementRefuse(
    'E18',
    'D’accord. Rien n’est ouvert. Parlez avec le gérant.',
  ),
  dejaMembre(
    'E19',
    'Ce numéro est déjà dans la tontine. Parlez avec le gérant.',
  ),

  // Écrans du gérant.
  membres('E21', 'Touchez la personne à inviter ou à bloquer.'),
  aucunMembre('E22', 'Il n’y a pas encore de membre dans la tontine.'),
  ficheMembre('E23', '{prenom}. Que voulez-vous faire ?'),
  montrerCode('E24', 'Montrez ce code à {prenom}. Il sert une seule fois.'),
  codeScanne('E25', '{prenom} a scanné le code. Attendez un peu.'),
  codePerime('E26', 'Ce code ne marche plus. Faites un nouveau code.'),
  membreEntre('E27', 'C’est fait. {prenom} est dans l’application.'),
  confirmerBlocage(
    'E28',
    'Bloquer le téléphone de {prenom} ? Touchez le vert pour bloquer, le rouge pour revenir.',
  ),
  membreBloque(
    'E29',
    'C’est fait. Le téléphone est bloqué. Pour un nouveau téléphone, montrez un nouveau code.',
  ),
  interdit('E30', 'Vous ne pouvez pas faire cela. Parlez avec le responsable.'),

  // Rôles.
  accueilGerant('E31', 'Ici, vous êtes gérant de {tontine}.'),
  accueilGestionnaire(
    'E32',
    'Ici, vous êtes gestionnaire de {tontine}. Vous aidez le gérant.',
  ),
  accueilTresorier('E33', 'Ici, vous êtes trésorier de {tontine}.'),
  accueilMembre('E34', 'Ici, vous êtes simple membre de {tontine}.'),
  mesTontines(
    'E35',
    'Choisissez une tontine. La clé veut dire gérant. La personne veut dire simple membre.',
  ),
  participation('E36', 'Voici votre cotisation, votre tour et vos paiements.'),
  aucuneParticipation('E37', 'Vous ne cotisez pas encore dans cette tontine.'),
  listeMembres('E38', 'Voici les membres de la tontine.'),
  etatMembre('E39', 'Voici {prenom}.');

  const Message(this.fichier, this.francais);

  final String fichier;
  final String francais;

  /// Texte français, avec les valeurs à la place des {accolades}. Un prénom
  /// absent, car il n'est qu'enregistré, disparaît proprement.
  String texte([Map<String, String> valeurs = const {}]) => francais
      .replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => valeurs[m[1]] ?? '')
      .replaceFirst(RegExp('^, est'), 'Est')
      .replaceAll(' .', '.');
}
