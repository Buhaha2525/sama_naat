-- +goose Up
CREATE TABLE voice_messages (
    id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    code       text NOT NULL,
    language   text NOT NULL CHECK (language IN ('wo', 'fr')),
    transcript text NOT NULL,
    media_id   uuid REFERENCES media_assets (id),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (code, language)
);

CREATE TABLE notifications (
    id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id       uuid NOT NULL REFERENCES users (id),
    kind          text NOT NULL,
    payload       jsonb NOT NULL DEFAULT '{}',
    scheduled_for timestamptz NOT NULL DEFAULT now(),
    sent_at       timestamptz,
    -- Début du délai de confirmation : quand le membre reçoit, pas quand le trésorier saisit.
    received_at   timestamptz,
    created_at    timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX notifications_to_send_idx ON notifications (scheduled_for) WHERE sent_at IS NULL;
CREATE INDEX notifications_user_idx ON notifications (user_id, created_at);

-- Opérations faites sans Internet. id est créé sur le téléphone.
CREATE TABLE sync_operations (
    id          uuid PRIMARY KEY,
    device_id   uuid NOT NULL REFERENCES devices (id),
    user_id     uuid NOT NULL REFERENCES users (id),
    kind        text NOT NULL,
    payload     jsonb NOT NULL,
    status      text NOT NULL DEFAULT 'received'
                CHECK (status IN ('received', 'applied', 'rejected', 'conflict')),
    error_code  text,
    created_at  timestamptz NOT NULL,
    received_at timestamptz NOT NULL DEFAULT now(),
    applied_at  timestamptz
);
CREATE INDEX sync_operations_device_idx ON sync_operations (device_id, received_at);

CREATE TABLE consents (
    id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    member_id   uuid NOT NULL REFERENCES members (id),
    purpose     text NOT NULL,
    accepted    boolean NOT NULL,
    language    text NOT NULL CHECK (language IN ('wo', 'fr')),
    recorded_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX consents_member_idx ON consents (member_id, purpose, recorded_at);

-- +goose Down
DROP TABLE consents, sync_operations, notifications, voice_messages;
