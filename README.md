# sama_naat

Registre de tontine pour des personnes qui ne lisent pas, en wolof et en français, utilisable sans Internet. L'application note qui a donné et qui a reçu ; elle ne détient pas l'argent.

Le nom définitif de l'application n'est pas encore choisi : `sama_naat` est le nom du dépôt.

| Dossier | Contenu |
|---|---|
| `serveur/` | API REST / JSON en Go, migrations PostgreSQL, requêtes SQLC |
| `mobile/` | Application Flutter (Android et iOS), base locale chiffrée avec Drift |
| `deploiement/sauvegardes/` | Sauvegarde chiffrée quotidienne et restauration |
| `compose.yaml` | PostgreSQL, migrations, API, HTTPS et sauvegardes |
| `.github/workflows/ci.yml` | Tests lancés à chaque envoi sur `main` et à chaque pull request |

## Démarrer

Il faut Docker.

```bash
cp .env.example .env    # puis remplir POSTGRES_PASSWORD
docker compose up --build
curl http://localhost:8080/v1/etat
```

| Adresse | Rôle |
|---|---|
| `GET /vivant` | Le programme tourne |
| `GET /pret` | Le programme tourne et la base répond (503 sinon) |
| `GET /v1/etat` | Version, heure UTC du serveur, fuseau et devise |

Une erreur a toujours la forme `{"code": "introuvable", "demande": "…"}`. Le `code` est stable : le téléphone le traduit en image et en voix. `demande` retrouve la ligne correspondante dans le journal.

Aucune route n'écrit encore dans la base : elles arriveront avec la connexion et les droits.

## Tests du serveur

Les tests de base créent puis suppriment leurs propres bases. Sans `TEST_DATABASE_URL`, ils sont ignorés.

```bash
docker compose up -d postgres
cd serveur
TEST_DATABASE_URL="postgres://tontine:MOT_DE_PASSE@127.0.0.1:5433/tontine?sslmode=disable" go test -race ./...
```

Après une modification des migrations ou de `internal/base/requetes/*.sql` :

```bash
cd serveur && go run github.com/sqlc-dev/sqlc/cmd/sqlc@v1.32.0 generate
```

## Application mobile

Il faut Flutter 3.50.4, et Xcode pour iOS.

```bash
cd mobile
flutter pub get
flutter test
flutter run        # l'émulateur Android joint l'API du Mac sur http://10.0.2.2:8080
```

- **Autre serveur** : `--dart-define=API_URL=https://votre-domaine`, obligatoire pour une version à distribuer.
- **Après un changement de table** dans `lib/base/base_locale.dart` : augmenter `schemaVersion`, ajouter une étape `onUpgrade`, puis lancer `dart run build_runner build`.
- **Chiffrement** : la base utilise SQLite3MultipleCiphers. Sa clé de 256 bits est créée au premier lancement et reste dans le coffre du téléphone (Keystore ou trousseau). Elle n'est jamais copiée : perdre le téléphone, c'est perdre ce qui n'était pas encore envoyé.

Cibles proposées par l'US-01, au 30 décembre 2026 :

| Cible | État |
|---|---|
| Moins de 40 Mo | 15,5 Mo (32 bits) et 18 Mo (64 bits), sans les voix. Contrôlé à chaque envoi |
| Android 8 | Version minimale réglée sur Android 8, pas encore essayée sur un tel téléphone |
| 2 Go de mémoire | S'ouvre dans un émulateur Android 16 de 2 Go |
| Ouverture en moins de 3 secondes | Pas encore mesurée : à faire sur un vrai téléphone |

Provisoires tant que le nom n'est pas choisi : le nom affiché « Tontine » et l'identifiant `com.buhaha2525.sama_naat`, qui ne pourra plus changer après la première publication. La version `release` est signée avec la clé de développement : il faudra une vraie clé avant Google Play.

## Règles du modèle de données

- **Identifiants** : UUID, que le téléphone peut créer sans Internet. Seule exception, la liste fermée `roles`.
- **Argent** : FCFA entiers, `NUMERIC(14,0)` en base et `fcfa.Montant` en Go. Jamais de nombre à virgule.
- **Dates** : instants en UTC (`timestamptz`), affichés à l'heure de Dakar. Un jour d'échéance est une `date`, sans heure.
- **Doublons** : toute opération d'argent porte une `idempotency_key` unique, créée sur le téléphone.
- **Historique** : la base refuse de supprimer une opération d'argent ou d'en changer le montant. Une erreur se corrige par une ligne dans `corrections`, avec un motif et un auteur.
- **Migrations** : on n'édite jamais une migration déjà déployée, on en ajoute une.

### Décisions encore ouvertes

Le modèle ne les fige pas :

- **Ordre des tours** (choix du responsable ou tirage au sort) : `categories.turn_order_rule` est un texte libre, vide pour l'instant.
- **Fin de l'épargne** (chacun reprend ce qu'il a versé, ou parts égales) : `categories.savings_end_rule`, de même.
- **Délai de 48 heures, paiement contesté, départ d'un membre** (règles R4, R5 et R16) : aucun calcul n'est écrit en base.

## Production

Sur le serveur, avec un nom de domaine qui pointe vers lui :

1. Sur **votre ordinateur**, pas sur le serveur, créez la clé des sauvegardes avec [age](https://github.com/FiloSottile/age) : `age-keygen -o sauvegardes.key`. Gardez ce fichier en lieu sûr, en deux exemplaires. Sans lui, aucune sauvegarde ne peut être relue.
2. Dans `.env`, remplissez `POSTGRES_PASSWORD`, `DOMAINE` et `CLE_PUBLIQUE_SAUVEGARDES` (la ligne `age1…`).
3. Lancez `docker compose --profile production up -d --build`.

Une sauvegarde chiffrée est faite chaque jour dans `DOSSIER_SAUVEGARDES` et gardée 30 jours. **Copiez ce dossier vers une autre machine** : une sauvegarde qui reste sur le serveur disparaît avec lui.

Vérifier que les sauvegardes se relisent (clé jetable, base d'essai supprimée à la fin) :

```bash
docker compose --profile production run --rm sauvegardes essai.sh
```

Restaurer une vraie sauvegarde dans une base neuve, sans toucher à celle en service :

```bash
docker compose --profile production run --rm -v "$PWD/sauvegardes.key:/cle:ro" \
  sauvegardes restaurer.sh /sauvegardes/tontine-AAAAMMJJTHHMMSSZ.dump.age /cle tontine_restauree
```
