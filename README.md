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

## Entrer dans l'application (US-02)

Le responsable montre un QR code. Le membre le scanne, reçoit un SMS, reconnaît sa fiche, donne son accord à la voix et choisit un code secret. Ensuite, l'application s'ouvre avec l'empreinte, le visage ou ce code, même sans Internet.

Essayer sur l'ordinateur, sans fournisseur de SMS :

```bash
echo "SMS_MODE=simule" >> .env        # une seule fois
docker compose up -d --build
docker compose exec api api demo      # tontine d'essai : affiche les QR codes de Khady (responsable) et de Sira
docker compose logs -f api            # le code du SMS s'affiche ici
```

Khady entrée, l'écran d'accueil lui montre « Les membres » : elle affiche le QR code de Sira, ou bloque son téléphone perdu. La personne qui essaie a besoin de deux téléphones, un pour chacune.

Khady est aussi simple membre des « Couturières de Thiès » : en touchant sa photo, elle passe d'une tontine à l'autre et voit son rôle changer.

`api inviter IDENTIFIANT_DU_MEMBRE` refait un QR code, par exemple pour le premier responsable d'une tontine.

| Adresse | Qui | Rôle |
|---|---|---|
| `GET /v1/tontines/{id}/membres`, `/v1/membres/{id}/photo` | Responsable, gestionnaire, trésorier, administrateur ; chacun pour sa propre photo | Liste des membres, avec ceux qui ont déjà l'application |
| `GET /v1/membres/{id}/invitation` | Responsable, gestionnaire | `attente`, `scannee`, `entree` ou `perimee` |
| `POST /v1/membres/{id}/invitation` | Responsable, gestionnaire | Crée le QR code et annule le précédent |
| `POST /v1/membres/{id}/blocage` | Responsable, administrateur | Téléphone perdu : ferme les téléphones du membre |
| `POST /v1/entree` | Tous | Échange le QR code, ou les 6 chiffres, contre une entrée |
| `POST /v1/entree/sms`, `/v1/entree/code` | Entrée en cours | Envoie puis vérifie le code SMS |
| `GET /v1/entree/photo`, `/v1/entree/prenom` | Après le code SMS | Photo et prénom enregistré de la fiche |
| `POST /v1/entree/fin` | Après le code SMS | `accepte`, `refuse` ou `pas_moi` ; donne la session |
| `GET /v1/moi`, `POST /v1/moi/blocage` | Session | Vérifie la session, ou la ferme après cinq codes secrets faux |

Règles :

- **QR code** : 10 minutes pour le scanner, puis 10 minutes pour entrer. Il sert une fois, et le premier téléphone qui le scanne le garde.
- **Code de 6 chiffres** : même durée. Il n'existe que si la fiche a un numéro, car le SMS part toujours à ce numéro.
- **Cinq codes faux** : à 6 chiffres, ce téléphone attend une heure, mais le QR code marche toujours. Par SMS, il faut un nouveau QR code. Code secret, la session se ferme et il faut un nouveau QR code.
- **SMS** : trois par QR code, à 30 secondes d'écart.
- **Un compte, un téléphone** : entrer sur un nouveau téléphone ferme l'ancien. Un compte retrouvé garde son historique.
- **Code secret** : il ne quitte jamais le téléphone. Les colonnes `users.pin_hash` et `pin_failed_attempts` restent donc vides.
- **Consentement** : chaque réponse est gardée dans `consents`, avec la langue et la version du texte entendu. Si ce texte change, changez `versionConsentement` dans `mobile/lib/entree/entree.dart`.

### Ce qu'il manque pour de vrais membres

- **Fournisseur de SMS** : sans `SMS_MODE`, aucun SMS ne part. Un fournisseur s'ajoute dans `serveur/internal/sms`.
- **Lecture automatique du SMS sur Android** : `SMS_SIGNATURE_ANDROID` dépend de la clé qui signe l'application. En mode debug, l'application l'écrit dans son journal à l'écran du code SMS.
- **Voix** : les phrases à enregistrer sont dans `mobile/assets/voix/A_ENREGISTRER.txt`. Un fichier déposé dans `wo/` ou `fr/` est joué sans changer le code. En attendant, la voix française du téléphone lit le texte, même en wolof.
- **Photos** : le serveur les lit dans `DOSSIER_MEDIAS`. L'envoi d'une photo viendra avec l'ajout des membres. Ce dossier n'est **pas encore** dans les sauvegardes.

## Rôles (US-03)

Un rôle vaut pour une seule tontine : on peut être gérant ici et simple membre là. La liste des droits est à un seul endroit, `serveur/internal/droits`. Le serveur la vérifie à chaque demande ; le téléphone reçoit les droits de la personne et ne montre que les boutons permis.

| Action | Gérant | Gestionnaire | Trésorier | Membre | Administrateur |
|---|---|---|---|---|---|
| Voir les membres | oui | oui | oui | | oui |
| Ajouter, inviter un membre | oui | oui | | | |
| Bloquer un téléphone perdu | oui | | | | oui |
| Démarrer, mettre en pause, terminer la tontine | oui | | | | |
| Répartir l'argent | oui | | | | |
| Encaisser, remettre l'argent | | | oui | | |

- **Ma participation** : ouverte à toute personne membre de la tontine, gérant compris.
- **Gérant et trésorier** : une personne qui fait les deux reçoit les deux rôles. L'application montre alors le bandeau du gérant.
- `GET /v1/moi` : tontines de la personne, avec `roles` et `droits` dans chacune.
- `GET /v1/tontines/{id}/participation` : sa cotisation, son tour et ses paiements, jamais ceux d'un autre.
- `POST /v1/tontines/{id}/membres`, `/paiements`, `/repartitions`, `/remises` : le droit est déjà vérifié (403 `interdit`), mais l'action répond 501 `pas_encore_disponible` jusqu'à sa carte (US-05, US-09, US-13, US-14).

## Créer une tontine (US-04)

« Nouvelle tontine », dans « Mes tontines », pose une question par écran. La personne qui crée la tontine en devient le gérant. Le résumé est lu à voix haute, et rien ne part au serveur avant « Créer la tontine » : le brouillon reste sur le téléphone, même sans Internet ou si l'application se ferme.

Une tontine a de une à cinq catégories. Chacune a son type, ses membres, son montant, son calendrier et sa caisse.

| Type | Durée demandée |
|---|---|
| Chacun son tour | non |
| Épargne et partage, fête ou événement | 3, 6 ou 12 mois |
| Caisse d'entraide | non |
| Autre règle, dite à la voix ou écrite | non |

| Adresse | Qui | Rôle |
|---|---|---|
| `POST /v1/tontines` | Session | Crée la tontine et ses catégories en une fois. L'identifiant vient du téléphone : renvoyer la même demande ne crée rien de plus |
| `GET /v1/connaissances` | Session | Personnes que l'on peut ajouter : celles des tontines dont on est gérant ou gestionnaire |
| `GET /v1/tontines/{id}/regles`, `/sons/{son}` | Toute personne de la tontine | Page « Règles de la tontine » et ses voix |
| `POST /v1/tontines/{id}/etat` | Gérant | `active`, `suspended` ou `finished` |

Règles :

- **États** : brouillon, active, en pause, terminée. Une tontine terminée ne repart pas. Une tontine dont une catégorie a moins de deux membres reste en brouillon, et les simples membres ne la voient pas.
- **Règles** : le type, la durée, la personne qui les a choisis et la date sont dans `category_rules`. La base refuse de les modifier ou de les effacer.
- **Membres** : la fiche est copiée dans la nouvelle tontine, sans le consentement. Les nouvelles personnes viendront avec l'US-05.
- **Voix enregistrées** : le nom et la règle dits au micro sont gardés dans `DOSSIER_MEDIAS`, qui n'est **pas encore** dans les sauvegardes.

Pas encore fait : modifier un brouillon déjà envoyé, calculer les cotisations (US-08), les tours (US-12) et le partage de l'épargne (US-20).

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
