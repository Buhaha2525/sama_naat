-- +goose Up
CREATE TABLE tontines (
    id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id uuid REFERENCES organizations (id),
    created_by      uuid NOT NULL REFERENCES users (id),
    name            text,
    name_audio_id   uuid REFERENCES media_assets (id),
    color           text,
    image_id        uuid REFERENCES media_assets (id),
    status          text NOT NULL DEFAULT 'draft'
                    CHECK (status IN ('draft', 'active', 'suspended', 'finished')),
    created_at      timestamptz NOT NULL DEFAULT now(),
    updated_at      timestamptz NOT NULL DEFAULT now(),
    -- Un nom est écrit ou dit à la voix (règle S3).
    CHECK (name IS NOT NULL OR name_audio_id IS NOT NULL)
);

-- Un rôle vaut pour une tontine ; seul l'administrateur général n'en a pas.
CREATE TABLE user_roles (
    id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id    uuid NOT NULL REFERENCES users (id),
    role_code  text NOT NULL REFERENCES roles (code),
    tontine_id uuid REFERENCES tontines (id),
    created_at timestamptz NOT NULL DEFAULT now(),
    CHECK ((role_code = 'admin') = (tontine_id IS NULL)),
    UNIQUE NULLS NOT DISTINCT (user_id, role_code, tontine_id)
);
CREATE INDEX user_roles_tontine_idx ON user_roles (tontine_id);

CREATE TABLE categories (
    id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tontine_id       uuid NOT NULL REFERENCES tontines (id),
    kind             text NOT NULL CHECK (kind IN ('turns', 'savings', 'event', 'aid')),
    name             text,
    name_audio_id    uuid REFERENCES media_assets (id),
    color            text,
    image_id         uuid REFERENCES media_assets (id),
    turn_order_rule  text,
    savings_end_rule text,
    created_at       timestamptz NOT NULL DEFAULT now(),
    updated_at       timestamptz NOT NULL DEFAULT now(),
    UNIQUE (id, tontine_id)
);
COMMENT ON COLUMN categories.turn_order_rule IS
    'DÉCISION OUVERTE : choix du responsable ou tirage au sort. Sans liste de valeurs tant que ce n''est pas tranché.';
COMMENT ON COLUMN categories.savings_end_rule IS
    'DÉCISION OUVERTE : chacun reprend ce qu''il a versé, ou parts égales. Sans liste de valeurs tant que ce n''est pas tranché.';
CREATE INDEX categories_tontine_idx ON categories (tontine_id);

-- Un membre existe sans compte ; user_id se remplit plus tard, sans perdre l'historique.
CREATE TABLE members (
    id                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tontine_id          uuid NOT NULL REFERENCES tontines (id),
    user_id             uuid REFERENCES users (id),
    first_name          text,
    first_name_audio_id uuid REFERENCES media_assets (id),
    photo_id            uuid REFERENCES media_assets (id),
    phone               text CHECK (phone ~ '^\+[1-9][0-9]{7,14}$'),
    language            text NOT NULL DEFAULT 'wo' CHECK (language IN ('wo', 'fr')),
    -- Contenu du QR code de la carte : retrouve la fiche, n'autorise rien.
    card_code           uuid NOT NULL UNIQUE DEFAULT gen_random_uuid(),
    left_at             timestamptz,
    created_at          timestamptz NOT NULL DEFAULT now(),
    updated_at          timestamptz NOT NULL DEFAULT now(),
    UNIQUE (id, tontine_id),
    UNIQUE (tontine_id, user_id)
);
CREATE INDEX members_user_idx ON members (user_id);

-- tontine_id est répété pour que la base refuse d'inscrire un membre dans la
-- catégorie d'une autre tontine.
CREATE TABLE category_members (
    id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tontine_id  uuid NOT NULL,
    category_id uuid NOT NULL,
    member_id   uuid NOT NULL,
    joined_at   timestamptz NOT NULL DEFAULT now(),
    left_at     timestamptz,
    FOREIGN KEY (category_id, tontine_id) REFERENCES categories (id, tontine_id),
    FOREIGN KEY (member_id, tontine_id) REFERENCES members (id, tontine_id),
    UNIQUE (category_id, member_id),
    UNIQUE (id, category_id)
);
CREATE INDEX category_members_member_idx ON category_members (member_id);

-- Changer le montant ou la fréquence crée une nouvelle ligne : le passé ne bouge pas (R17).
CREATE TABLE contribution_schedules (
    id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    category_id   uuid NOT NULL REFERENCES categories (id),
    amount        numeric(14, 0) NOT NULL CHECK (amount > 0),
    frequency     text NOT NULL
                  CHECK (frequency IN ('daily', 'weekly', 'biweekly', 'monthly', 'custom')),
    interval_days smallint CHECK (interval_days > 0),
    starts_on     date NOT NULL,
    ends_on       date CHECK (ends_on >= starts_on),
    created_by    uuid NOT NULL REFERENCES users (id),
    created_at    timestamptz NOT NULL DEFAULT now(),
    CHECK ((frequency = 'custom') = (interval_days IS NOT NULL)),
    UNIQUE (category_id, starts_on)
);

-- Le tour ne porte pas de bénéficiaire : distributions en relie un ou plusieurs (R8).
CREATE TABLE turns (
    id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    category_id uuid NOT NULL REFERENCES categories (id),
    number      integer NOT NULL CHECK (number > 0),
    due_on      date NOT NULL,
    status      text NOT NULL DEFAULT 'upcoming'
                CHECK (status IN ('upcoming', 'collecting', 'ready', 'partially_distributed',
                                  'distributed', 'closed')),
    created_at  timestamptz NOT NULL DEFAULT now(),
    updated_at  timestamptz NOT NULL DEFAULT now(),
    UNIQUE (category_id, number),
    UNIQUE (id, category_id)
);

-- +goose Down
DROP TABLE turns, contribution_schedules, category_members, members, categories, user_roles, tontines;
