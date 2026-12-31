-- +goose Up
-- Entrée d'un membre dans l'application (US-02).

-- Une ligne par QR code montré. Aucun secret n'est gardé en clair : la base ne
-- contient que des empreintes SHA-256.
CREATE TABLE invitations (
    id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    member_id       uuid NOT NULL REFERENCES members (id),
    -- Vide quand l'invitation vient de la commande « api inviter ».
    created_by      uuid REFERENCES users (id),
    token_hash      bytea NOT NULL UNIQUE,
    -- Code de 6 chiffres. Vide si la fiche n'a pas de numéro : le SMS part
    -- toujours au numéro de la fiche, donc deviner un code ne sert à rien.
    code_hash       bytea,
    -- Fin de validité du QR code, puis, une fois scanné, fin du temps pour entrer.
    expires_at      timestamptz NOT NULL,
    revoked_at      timestamptz,
    -- Le premier téléphone qui scanne garde l'invitation pour lui.
    claimed_at      timestamptz,
    installation_id uuid,
    entry_hash      bytea UNIQUE,
    phone           text CHECK (phone ~ '^\+[1-9][0-9]{7,14}$'),
    sms_hash        bytea,
    sms_sent        smallint NOT NULL DEFAULT 0,
    sms_sent_at     timestamptz,
    sms_failures    smallint NOT NULL DEFAULT 0,
    verified_at     timestamptz,
    closed_at       timestamptz,
    outcome         text CHECK (outcome IN ('entered', 'refused', 'not_me', 'blocked')),
    device_id       uuid REFERENCES devices (id),
    created_at      timestamptz NOT NULL DEFAULT now(),
    CHECK ((closed_at IS NULL) = (outcome IS NULL)),
    CHECK ((claimed_at IS NULL) = (installation_id IS NULL))
);
CREATE INDEX invitations_member_idx ON invitations (member_id);
CREATE INDEX invitations_code_idx ON invitations (code_hash, created_at);

-- Codes de 6 chiffres faux, gardés un jour.
CREATE TABLE entry_failures (
    id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    installation_id uuid NOT NULL,
    failed_at       timestamptz NOT NULL
);
CREATE INDEX entry_failures_time_idx ON entry_failures (failed_at);

ALTER TABLE devices ADD COLUMN session_hash bytea UNIQUE;
-- Ce que la personne a entendu avant de répondre.
ALTER TABLE consents ADD COLUMN text_version text;

-- +goose Down
ALTER TABLE consents DROP COLUMN text_version;
ALTER TABLE devices DROP COLUMN session_hash;
DROP TABLE entry_failures, invitations;
