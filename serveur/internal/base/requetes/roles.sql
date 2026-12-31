-- name: ListMyTontines :many
-- Une personne peut avoir un rôle sans cotiser : la tontine apparaît quand même.
-- Un brouillon ne se montre qu'à ceux qui le préparent.
SELECT t.id AS tontine_id, t.name AS tontine_name, t.status, t.icon, t.color, m.id AS member_id, m.first_name,
       coalesce(m.photo_id IS NOT NULL, false)::boolean AS has_photo,
       coalesce((SELECT array_agg(r.role_code ORDER BY r.role_code) FROM user_roles r
                 WHERE r.user_id = @user_id::uuid AND r.tontine_id = t.id), '{}')::text[] AS roles,
       (SELECT count(*) FROM members x WHERE x.tontine_id = t.id AND x.left_at IS NULL) AS member_count,
       coalesce((SELECT g.first_name FROM user_roles r
                 JOIN members g ON g.user_id = r.user_id AND g.tontine_id = r.tontine_id
                 WHERE r.tontine_id = t.id AND r.role_code = 'manager'
                 ORDER BY r.created_at LIMIT 1), '')::text AS manager_name
FROM tontines t
LEFT JOIN members m ON m.tontine_id = t.id AND m.user_id = @user_id::uuid AND m.left_at IS NULL
WHERE (m.id IS NOT NULL AND t.status <> 'draft')
   OR EXISTS (SELECT 1 FROM user_roles r WHERE r.user_id = @user_id::uuid AND r.tontine_id = t.id)
ORDER BY t.created_at, t.id;

-- name: IsActiveMember :one
SELECT EXISTS (SELECT 1 FROM members
               WHERE tontine_id = @tontine_id AND user_id = @user_id::uuid AND left_at IS NULL);

-- name: ListMyCategories :many
SELECT cm.id AS category_member_id, c.id AS category_id, c.kind, c.name
FROM members m
JOIN category_members cm ON cm.member_id = m.id AND cm.left_at IS NULL
JOIN categories c ON c.id = cm.category_id
WHERE m.tontine_id = @tontine_id AND m.user_id = @user_id::uuid AND m.left_at IS NULL
ORDER BY c.created_at, c.id;

-- name: ListMyContributions :many
-- Un paiement en attente ou contesté ne règle rien. Ce qui a été retiré par une
-- correction non plus.
SELECT c.amount_due, c.due_on, t.number AS turn_number,
       coalesce((SELECT sum(least(a.amount, p.amount - coalesce(
                            (SELECT sum(k.amount) FROM corrections k WHERE k.payment_id = p.id), 0)))
                 FROM payment_allocations a JOIN payments p ON p.id = a.payment_id
                 WHERE a.contribution_id = c.id
                   AND p.status IN ('validated', 'confirmed', 'unconfirmed')), 0)::numeric AS paid
FROM contributions c
LEFT JOIN turns t ON t.id = c.turn_id
WHERE c.category_member_id = $1
ORDER BY c.due_on;

-- name: GetMyTurn :one
-- La prochaine part à recevoir, sinon la dernière reçue. Une répartition que le
-- gérant n'a pas encore validée ne se montre pas.
SELECT number, due_on, amount, received FROM (
    SELECT t.number, t.due_on, d.amount,
           EXISTS (SELECT 1 FROM distribution_payments x WHERE x.distribution_id = d.id) AS received
    FROM distributions d JOIN turns t ON t.id = d.turn_id
    WHERE d.category_member_id = $1 AND d.status = 'validated') part
ORDER BY received, CASE WHEN received THEN -number ELSE number END
LIMIT 1;

-- name: ListMyPayments :many
SELECT p.id, p.amount, p.method, p.status, p.collected_at,
       coalesce((SELECT sum(k.amount) FROM corrections k WHERE k.payment_id = p.id), 0)::numeric AS removed,
       coalesce((SELECT m.first_name FROM members m
                 JOIN categories c ON c.tontine_id = m.tontine_id
                 WHERE c.id = p.category_id AND m.user_id = p.collected_by), '')::text AS collector
FROM payments p
WHERE p.category_member_id = $1
ORDER BY p.collected_at DESC, p.id;
