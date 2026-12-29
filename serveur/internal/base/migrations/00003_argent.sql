-- +goose Up
-- L'application tient un registre : ces tables notent qui a donné et qui a
-- reçu. Elles ne représentent aucun argent détenu par l'application.

CREATE TABLE contributions (
    id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    category_id        uuid NOT NULL,
    category_member_id uuid NOT NULL,
    turn_id            uuid,
    amount_due         numeric(14, 0) NOT NULL CHECK (amount_due > 0),
    due_on             date NOT NULL,
    created_at         timestamptz NOT NULL DEFAULT now(),
    FOREIGN KEY (category_member_id, category_id) REFERENCES category_members (id, category_id),
    FOREIGN KEY (turn_id, category_id) REFERENCES turns (id, category_id),
    UNIQUE (category_member_id, due_on),
    UNIQUE (id, category_member_id)
);
CREATE INDEX contributions_turn_idx ON contributions (turn_id);

CREATE TABLE payments (
    id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    -- Créée sur le téléphone : le même envoi reçu deux fois ne compte qu'une fois.
    idempotency_key    uuid NOT NULL UNIQUE,
    category_id        uuid NOT NULL,
    category_member_id uuid NOT NULL,
    amount             numeric(14, 0) NOT NULL CHECK (amount > 0),
    method             text NOT NULL CHECK (method IN ('cash', 'wave', 'orange_money')),
    status             text NOT NULL
                       CHECK (status IN ('pending', 'validated', 'confirmed', 'unconfirmed', 'disputed')),
    collected_by       uuid NOT NULL REFERENCES users (id),
    device_id          uuid REFERENCES devices (id),
    -- Heure du téléphone, qui peut être fausse, puis heure du serveur.
    collected_at       timestamptz NOT NULL,
    recorded_at        timestamptz NOT NULL DEFAULT now(),
    FOREIGN KEY (category_member_id, category_id) REFERENCES category_members (id, category_id),
    UNIQUE (id, category_member_id)
);
CREATE INDEX payments_member_idx ON payments (category_member_id, collected_at);
CREATE INDEX payments_category_idx ON payments (category_id, status);

-- Un paiement règle une ou plusieurs cotisations du même membre (partiel, avance).
CREATE TABLE payment_allocations (
    id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    category_member_id uuid NOT NULL,
    payment_id         uuid NOT NULL,
    contribution_id    uuid NOT NULL,
    amount             numeric(14, 0) NOT NULL CHECK (amount > 0),
    created_at         timestamptz NOT NULL DEFAULT now(),
    FOREIGN KEY (payment_id, category_member_id) REFERENCES payments (id, category_member_id),
    FOREIGN KEY (contribution_id, category_member_id) REFERENCES contributions (id, category_member_id),
    UNIQUE (payment_id, contribution_id)
);
CREATE INDEX payment_allocations_contribution_idx ON payment_allocations (contribution_id);

-- Échanges avec Wave ou Orange Money. Vide en version 1.
CREATE TABLE payment_transactions (
    id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    payment_id   uuid NOT NULL REFERENCES payments (id),
    provider     text NOT NULL CHECK (provider IN ('wave', 'orange_money')),
    provider_ref text NOT NULL,
    status       text NOT NULL,
    payload      jsonb NOT NULL DEFAULT '{}',
    created_at   timestamptz NOT NULL DEFAULT now(),
    UNIQUE (provider, provider_ref)
);
CREATE INDEX payment_transactions_payment_idx ON payment_transactions (payment_id);

-- Montant attribué à un bénéficiaire pour un tour.
CREATE TABLE distributions (
    id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    category_id        uuid NOT NULL,
    turn_id            uuid NOT NULL,
    category_member_id uuid NOT NULL,
    amount             numeric(14, 0) NOT NULL CHECK (amount > 0),
    status             text NOT NULL DEFAULT 'draft'
                       CHECK (status IN ('draft', 'validated', 'cancelled')),
    cancel_reason      text,
    created_by         uuid NOT NULL REFERENCES users (id),
    validated_by       uuid REFERENCES users (id),
    validated_at       timestamptz,
    created_at         timestamptz NOT NULL DEFAULT now(),
    FOREIGN KEY (turn_id, category_id) REFERENCES turns (id, category_id),
    FOREIGN KEY (category_member_id, category_id) REFERENCES category_members (id, category_id),
    CHECK (status <> 'validated' OR (validated_by IS NOT NULL AND validated_at IS NOT NULL)),
    CHECK (status <> 'cancelled' OR cancel_reason IS NOT NULL)
);
-- Un bénéficiaire n'a qu'une part en cours par tour ; une part annulée peut être remplacée.
CREATE UNIQUE INDEX distributions_active_idx ON distributions (turn_id, category_member_id)
    WHERE status <> 'cancelled';

-- Remise réelle. L'unicité de distribution_id interdit de remettre deux fois (R11).
CREATE TABLE distribution_payments (
    id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    idempotency_key uuid NOT NULL UNIQUE,
    distribution_id uuid NOT NULL UNIQUE REFERENCES distributions (id),
    amount          numeric(14, 0) NOT NULL CHECK (amount > 0),
    method          text NOT NULL CHECK (method IN ('cash', 'wave', 'orange_money')),
    paid_by         uuid NOT NULL REFERENCES users (id),
    paid_at         timestamptz NOT NULL,
    recorded_at     timestamptz NOT NULL DEFAULT now()
);

-- +goose Down
DROP TABLE distribution_payments, distributions, payment_transactions, payment_allocations, payments, contributions;
