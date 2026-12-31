/// Heure de Dakar d'un instant, quel que soit le fuseau réglé sur le téléphone.
///
/// Le Sénégal est à UTC+0 toute l'année, sans heure d'été : l'heure de Dakar
/// est donc l'heure UTC. Tout affichage passe par ici, jamais par `toLocal()`,
/// pour qu'il n'y ait qu'un endroit à changer si cette règle changeait.
DateTime heureDeDakar(DateTime instant) => instant.toUtc();

/// Jour du calendrier à Dakar, au format AAAA-MM-JJ attendu par le serveur.
String jourDeDakar(DateTime instant) =>
    heureDeDakar(instant).toIso8601String().substring(0, 10);

const _jours = [
  'lundi',
  'mardi',
  'mercredi',
  'jeudi',
  'vendredi',
  'samedi',
  'dimanche',
];
const _mois = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

/// « dimanche 3 janvier 2027 », pour une date qui peut être lointaine.
String dateEnFrancais(DateTime jour) => '${jourEnFrancais(jour)} ${jour.year}';

/// « dimanche 3 janvier ». [jour] est déjà un jour de Dakar.
String jourEnFrancais(DateTime jour) =>
    '${_jours[jour.weekday - 1]} ${jour.day == 1 ? '1er' : jour.day} '
    '${_mois[jour.month - 1]}';
