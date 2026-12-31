-- +goose Up
-- Création d'une tontine pas à pas (US-04).

-- icon : code d'une image de l'application. image_id reste pour une vraie photo.
-- creation_hash : empreinte de la demande. Le téléphone qui renvoie la même
-- demande, faute d'avoir reçu la réponse, ne crée pas une deuxième tontine.
ALTER TABLE tontines
    ADD COLUMN icon text CHECK (icon ~ '^[a-z]{1,20}$'),
    ADD COLUMN creation_hash bytea,
    ADD CONSTRAINT tontines_color_check CHECK (color ~ '^#[0-9A-F]{6}$');

-- custom : règle dite à la voix, ou écrite, par le gérant.
ALTER TABLE categories DROP CONSTRAINT categories_kind_check;
ALTER TABLE categories ADD CONSTRAINT categories_kind_check
    CHECK (kind IN ('turns', 'savings', 'event', 'aid', 'custom'));

-- Règles choisies pour une catégorie : une ligne par choix, jamais modifiée. La
-- plus récente est en vigueur, les autres racontent l'histoire.
CREATE TABLE category_rules (
    id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    category_id     uuid NOT NULL REFERENCES categories (id),
    kind            text NOT NULL CHECK (kind IN ('turns', 'savings', 'event', 'aid', 'custom')),
    -- Temps pendant lequel l'argent est gardé.
    duration_months smallint CHECK (duration_months > 0),
    rule_text       text,
    rule_audio_id   uuid REFERENCES media_assets (id),
    chosen_by       uuid NOT NULL REFERENCES users (id),
    chosen_at       timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX category_rules_category_idx ON category_rules (category_id, chosen_at);

INSERT INTO category_rules (category_id, kind, chosen_by, chosen_at)
SELECT c.id, c.kind, t.created_by, c.created_at FROM categories c JOIN tontines t ON t.id = c.tontine_id;

CREATE TRIGGER category_rules_no_delete BEFORE DELETE OR TRUNCATE ON category_rules
    FOR EACH STATEMENT EXECUTE FUNCTION refuse_change();
CREATE TRIGGER category_rules_no_update BEFORE UPDATE ON category_rules
    FOR EACH STATEMENT EXECUTE FUNCTION refuse_change();

-- +goose Down
DROP TABLE category_rules;
ALTER TABLE categories DROP CONSTRAINT categories_kind_check;
ALTER TABLE categories ADD CONSTRAINT categories_kind_check
    CHECK (kind IN ('turns', 'savings', 'event', 'aid'));
ALTER TABLE tontines DROP CONSTRAINT tontines_color_check, DROP COLUMN creation_hash, DROP COLUMN icon;
