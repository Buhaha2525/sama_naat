-- +goose Up
-- R13 : rien ne s'efface. La base le garantit elle-même, même si le code se trompe.

-- +goose StatementBegin
CREATE FUNCTION refuse_change() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'historique ineffaçable : % interdit sur %', TG_OP, TG_TABLE_NAME
        USING ERRCODE = 'restrict_violation';
END;
$$;
-- +goose StatementEnd

-- Un paiement change d'état, jamais de montant, de membre ni de moyen.
-- +goose StatementBegin
CREATE FUNCTION keep_payment_facts() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF (to_jsonb(NEW) - 'status') IS DISTINCT FROM (to_jsonb(OLD) - 'status') THEN
        RAISE EXCEPTION 'historique ineffaçable : seul l''état d''un paiement peut changer'
            USING ERRCODE = 'restrict_violation';
    END IF;
    RETURN NEW;
END;
$$;
-- +goose StatementEnd

-- Une part validée ne change plus : elle s'annule avec un motif, puis se remplace (R10).
-- +goose StatementBegin
CREATE FUNCTION keep_distribution_facts() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF OLD.status = 'cancelled'
       OR (OLD.status = 'validated'
           AND (NEW.status <> 'cancelled'
                OR (to_jsonb(NEW) - 'status' - 'cancel_reason')
                   IS DISTINCT FROM (to_jsonb(OLD) - 'status' - 'cancel_reason'))) THEN
        RAISE EXCEPTION 'historique ineffaçable : une part validée ne peut qu''être annulée, avec un motif'
            USING ERRCODE = 'restrict_violation';
    END IF;
    RETURN NEW;
END;
$$;
-- +goose StatementEnd

CREATE TRIGGER payments_facts BEFORE UPDATE ON payments
    FOR EACH ROW EXECUTE FUNCTION keep_payment_facts();
CREATE TRIGGER distributions_facts BEFORE UPDATE ON distributions
    FOR EACH ROW EXECUTE FUNCTION keep_distribution_facts();

-- +goose StatementBegin
DO $$
DECLARE t text;
BEGIN
    -- Ni suppression, ni vidage.
    FOREACH t IN ARRAY ARRAY['contributions', 'payments', 'payment_allocations',
        'payment_transactions', 'distributions', 'distribution_payments', 'confirmations',
        'disputes', 'corrections', 'cash_counts', 'audit_logs', 'consents'] LOOP
        EXECUTE format('CREATE TRIGGER %I BEFORE DELETE OR TRUNCATE ON %I
            FOR EACH STATEMENT EXECUTE FUNCTION refuse_change()', t || '_no_delete', t);
    END LOOP;
    -- Ni modification.
    FOREACH t IN ARRAY ARRAY['payment_allocations', 'distribution_payments', 'confirmations',
        'corrections', 'cash_counts', 'audit_logs', 'consents'] LOOP
        EXECUTE format('CREATE TRIGGER %I BEFORE UPDATE ON %I
            FOR EACH STATEMENT EXECUTE FUNCTION refuse_change()', t || '_no_update', t);
    END LOOP;
END;
$$;
-- +goose StatementEnd

-- +goose Down
DROP FUNCTION keep_distribution_facts, keep_payment_facts, refuse_change CASCADE;
