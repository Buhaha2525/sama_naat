-- +goose Up
-- Réponse ✔ ou ✖ d'un membre, à un paiement ou à une remise.
CREATE TABLE confirmations (
    id                      uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    payment_id              uuid REFERENCES payments (id),
    distribution_payment_id uuid REFERENCES distribution_payments (id),
    member_id               uuid NOT NULL REFERENCES members (id),
    accepted                boolean NOT NULL,
    -- Membre sans smartphone : il répond sur l'appareil du trésorier.
    on_treasurer_device     boolean NOT NULL DEFAULT false,
    device_id               uuid REFERENCES devices (id),
    answered_at             timestamptz NOT NULL,
    recorded_at             timestamptz NOT NULL DEFAULT now(),
    CHECK (num_nonnulls(payment_id, distribution_payment_id) = 1)
);
CREATE INDEX confirmations_payment_idx ON confirmations (payment_id);
CREATE INDEX confirmations_distribution_payment_idx ON confirmations (distribution_payment_id);

CREATE TABLE disputes (
    id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    confirmation_id uuid NOT NULL UNIQUE REFERENCES confirmations (id),
    status          text NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'resolved')),
    resolution      text,
    resolved_by     uuid REFERENCES users (id),
    resolved_at     timestamptz,
    opened_at       timestamptz NOT NULL DEFAULT now(),
    CHECK (status = 'open'
           OR (resolution IS NOT NULL AND resolved_by IS NOT NULL AND resolved_at IS NOT NULL))
);

-- Opération inverse (R13) : amount est ce qui est retiré de l'opération d'origine.
CREATE TABLE corrections (
    id                      uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    idempotency_key         uuid NOT NULL UNIQUE,
    payment_id              uuid REFERENCES payments (id),
    distribution_payment_id uuid REFERENCES distribution_payments (id),
    amount                  numeric(14, 0) NOT NULL CHECK (amount > 0),
    reason                  text NOT NULL CHECK (reason <> ''),
    created_by              uuid NOT NULL REFERENCES users (id),
    created_at              timestamptz NOT NULL DEFAULT now(),
    CHECK (num_nonnulls(payment_id, distribution_payment_id) = 1)
);
CREATE INDEX corrections_payment_idx ON corrections (payment_id);
CREATE INDEX corrections_distribution_payment_idx ON corrections (distribution_payment_id);

CREATE TABLE cash_registers (
    id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    category_id  uuid NOT NULL UNIQUE REFERENCES categories (id),
    treasurer_id uuid REFERENCES users (id),
    created_at   timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE cash_counts (
    id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    cash_register_id uuid NOT NULL REFERENCES cash_registers (id),
    counted_amount   numeric(14, 0) NOT NULL CHECK (counted_amount >= 0),
    expected_amount  numeric(14, 0) NOT NULL,
    -- Écart : négatif s'il manque de l'argent dans la caisse.
    gap              numeric(14, 0) GENERATED ALWAYS AS (counted_amount - expected_amount) STORED,
    -- Billets et pièces touchés, par exemple {"5000": 3, "500": 2}.
    denominations    jsonb NOT NULL DEFAULT '{}',
    counted_by       uuid NOT NULL REFERENCES users (id),
    counted_at       timestamptz NOT NULL,
    recorded_at      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX cash_counts_register_idx ON cash_counts (cash_register_id, counted_at);

CREATE TABLE audit_logs (
    id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    actor_user_id uuid REFERENCES users (id),
    tontine_id    uuid REFERENCES tontines (id),
    action        text NOT NULL,
    entity_table  text NOT NULL,
    entity_id     uuid,
    details       jsonb NOT NULL DEFAULT '{}',
    occurred_at   timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX audit_logs_tontine_idx ON audit_logs (tontine_id, occurred_at);
CREATE INDEX audit_logs_entity_idx ON audit_logs (entity_table, entity_id);

-- +goose Down
DROP TABLE audit_logs, cash_counts, cash_registers, corrections, disputes, confirmations;
