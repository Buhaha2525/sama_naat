import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'cle_base.dart';

part 'base_locale.g.dart';

/// Opérations faites sur le téléphone et pas encore reçues par le serveur.
///
/// [id] est créé ici et envoyé tel quel : c'est lui qui évite les doublons.
@DataClassName('OperationEnAttente')
class OperationsEnAttente extends Table {
  TextColumn get id => text()();
  TextColumn get genre => text()();
  TextColumn get contenu => text()();
  DateTimeColumn get creeeLe => dateTime()();
  IntColumn get essais => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Petits réglages du téléphone, comme la langue ou la dernière mise à jour.
class Reglages extends Table {
  TextColumn get nom => text()();
  TextColumn get valeur => text()();

  @override
  Set<Column> get primaryKey => {nom};
}

@DriftDatabase(tables: [OperationsEnAttente, Reglages])
class BaseLocale extends _$BaseLocale {
  BaseLocale(super.e);

  // À chaque changement de table : augmenter ce numéro et ajouter une étape onUpgrade.
  @override
  int get schemaVersion => 1;

  /// Garde une opération jusqu'à son envoi, et renvoie son identifiant.
  Future<String> mettreEnAttente(
    String genre,
    Map<String, Object?> contenu, {
    DateTime? maintenant,
  }) async {
    final id = const Uuid().v4();
    await into(operationsEnAttente).insert(
      OperationsEnAttenteCompanion.insert(
        id: id,
        genre: genre,
        contenu: jsonEncode(contenu),
        creeeLe: (maintenant ?? DateTime.now()).toUtc(),
      ),
    );
    return id;
  }

  /// Opérations à envoyer, dans l'ordre où elles ont été faites.
  Future<List<OperationEnAttente>> aEnvoyer() => (select(
    operationsEnAttente,
  )..orderBy([(t) => OrderingTerm.asc(t.rowId)])).get();

  /// À appeler seulement quand le serveur a confirmé la réception.
  Future<void> marquerEnvoyee(String id) =>
      (delete(operationsEnAttente)..where((t) => t.id.equals(id))).go();

  Future<String?> lireReglage(String nom) async => (await (select(
    reglages,
  )..where((t) => t.nom.equals(nom))).getSingleOrNull())?.valeur;

  Future<void> ecrireReglage(String nom, String valeur) => into(
    reglages,
  ).insertOnConflictUpdate(ReglagesCompanion.insert(nom: nom, valeur: valeur));
}

/// Ouvre la base chiffrée de l'application.
Future<BaseLocale> ouvrirBaseLocale({
  Coffre coffre = const CoffreDuTelephone(),
  Directory? dossier,
}) async {
  final parent = dossier ?? await getApplicationSupportDirectory();
  final fichier = File('${parent.path}/registre.sqlite');
  final cle = await lireOuCreerCle(coffre);
  if (cle.nouvelle && fichier.existsSync()) {
    // Une base sans sa clé (téléphone restauré) est illisible. On la met de
    // côté, sans l'effacer, et l'application repart des données du serveur.
    final suffixe = 'illisible-${DateTime.now().millisecondsSinceEpoch}';
    for (final fin in ['', '-wal', '-shm']) {
      final f = File('${fichier.path}$fin');
      if (f.existsSync()) f.renameSync('${fichier.path}.$suffixe$fin');
    }
  }
  final base = BaseLocale(ouvrirFichierChiffre(fichier, cle.hex));
  // Première requête : échoue tout de suite si la clé n'est pas la bonne.
  try {
    await base.customSelect('SELECT count(*) FROM sqlite_master').get();
  } catch (_) {
    await base.close();
    rethrow;
  }
  return base;
}

/// Ouvre [fichier] avec une clé de 64 caractères hexadécimaux, hors du fil
/// d'exécution de l'affichage.
QueryExecutor ouvrirFichierChiffre(File fichier, String cleHex) {
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(cleHex)) {
    throw ArgumentError('la clé de la base doit faire 32 octets');
  }
  return NativeDatabase.createInBackground(
    fichier,
    setup: (db) {
      // Seul SQLite3MultipleCiphers répond à ce PRAGMA. Un SQLite ordinaire
      // ignorerait la clé et écrirait en clair, sans prévenir.
      if (db.select('PRAGMA cipher').isEmpty) {
        throw StateError('SQLite sans chiffrement : ouverture refusée');
      }
      // « raw: » : la clé est déjà aléatoire, inutile de la dériver à chaque ouverture.
      db.execute("PRAGMA key = 'raw:$cleHex'");
      db.execute('PRAGMA journal_mode = WAL');
      // FULL : un encaissement validé survit à une batterie qui lâche.
      db.execute('PRAGMA synchronous = FULL');
    },
  );
}
