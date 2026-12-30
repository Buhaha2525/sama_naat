/// Heure de Dakar d'un instant, quel que soit le fuseau réglé sur le téléphone.
///
/// Le Sénégal est à UTC+0 toute l'année, sans heure d'été : l'heure de Dakar
/// est donc l'heure UTC. Tout affichage passe par ici, jamais par `toLocal()`,
/// pour qu'il n'y ait qu'un endroit à changer si cette règle changeait.
DateTime heureDeDakar(DateTime instant) => instant.toUtc();

/// Jour du calendrier à Dakar, au format AAAA-MM-JJ attendu par le serveur.
String jourDeDakar(DateTime instant) =>
    heureDeDakar(instant).toIso8601String().substring(0, 10);
