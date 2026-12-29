-- +goose Up
-- Conventions de toute la base :
--   * identifiants UUID, créés par le téléphone ou par le serveur ;
--   * montants en FCFA entiers, NUMERIC(14,0), jamais négatifs ;
--   * instants en TIMESTAMPTZ (UTC), affichés à l'heure de Dakar par l'application ;
--   * DATE pour un jour du calendrier de la tontine, qui est toujours un jour de Dakar.

CREATE TABLE organizations (
    id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name       text NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE users (
    id                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    phone               text UNIQUE CHECK (phone ~ '^\+[1-9][0-9]{7,14}$'),
    language            text NOT NULL DEFAULT 'wo' CHECK (language IN ('wo', 'fr')),
    pin_hash            text,
    pin_failed_attempts smallint NOT NULL DEFAULT 0 CHECK (pin_failed_attempts >= 0),
    blocked_at          timestamptz,
    created_at          timestamptz NOT NULL DEFAULT now(),
    updated_at          timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE devices (
    id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id      uuid NOT NULL REFERENCES users (id),
    platform     text NOT NULL CHECK (platform IN ('android', 'ios')),
    push_token   text,
    last_seen_at timestamptz,
    blocked_at   timestamptz,
    created_at   timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX devices_user_idx ON devices (user_id);

-- Liste fermée de codes : c'est la seule table sans UUID.
CREATE TABLE roles (
    code text PRIMARY KEY
);
INSERT INTO roles (code) VALUES
    ('member'),    -- membre
    ('treasurer'), -- trésorier
    ('manager'),   -- responsable
    ('delegate'),  -- gestionnaire, qui agit pour le responsable
    ('admin');     -- administrateur général

-- Photos, prénoms dits à la voix, images de tontine. Le fichier est dans un
-- stockage privé ; la base n'en garde que la clé.
CREATE TABLE media_assets (
    id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    kind        text NOT NULL CHECK (kind IN ('photo', 'audio', 'image')),
    storage_key text NOT NULL UNIQUE,
    mime_type   text NOT NULL,
    size_bytes  integer NOT NULL CHECK (size_bytes > 0),
    created_by  uuid REFERENCES users (id),
    created_at  timestamptz NOT NULL DEFAULT now()
);

-- +goose Down
DROP TABLE media_assets, roles, devices, users, organizations;
