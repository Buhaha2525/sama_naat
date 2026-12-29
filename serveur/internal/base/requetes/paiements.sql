-- name: InsertPayment :one
-- Ne renvoie aucune ligne si la clé d'idempotence est déjà connue.
INSERT INTO payments (id, idempotency_key, category_id, category_member_id, amount, method,
                      status, collected_by, device_id, collected_at)
VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
ON CONFLICT (idempotency_key) DO NOTHING
RETURNING *;

-- name: GetPaymentByIdempotencyKey :one
SELECT * FROM payments WHERE idempotency_key = $1;
