-- name: ListKnownPeople :many
-- Personnes que le gérant connaît déjà, dans les tontines où il peut ajouter un
-- membre. La même personne dans deux tontines n'apparaît qu'une fois.
SELECT id, first_name, phone, has_photo FROM (
    SELECT DISTINCT ON (coalesce(u.phone, m.phone, m.user_id::text, m.id::text))
           m.id, m.first_name, coalesce(u.phone, m.phone) AS phone,
           (m.photo_id IS NOT NULL)::boolean AS has_photo
    FROM members m
    LEFT JOIN users u ON u.id = m.user_id
    WHERE m.left_at IS NULL AND m.user_id IS DISTINCT FROM @user_id::uuid
      AND EXISTS (SELECT 1 FROM user_roles r WHERE r.user_id = @user_id::uuid
                  AND r.tontine_id = m.tontine_id AND r.role_code = ANY (@roles::text[]))
    ORDER BY coalesce(u.phone, m.phone, m.user_id::text, m.id::text), m.photo_id NULLS LAST, m.created_at, m.id) p
ORDER BY first_name NULLS LAST, id;

-- name: GetKnownPeople :many
SELECT m.id, m.user_id, m.first_name, m.first_name_audio_id, m.photo_id,
       coalesce(u.phone, m.phone) AS phone, m.language
FROM members m
LEFT JOIN users u ON u.id = m.user_id
WHERE m.id = ANY (@ids::uuid[]) AND m.left_at IS NULL AND m.user_id IS DISTINCT FROM @user_id::uuid
  AND EXISTS (SELECT 1 FROM user_roles r WHERE r.user_id = @user_id::uuid
              AND r.tontine_id = m.tontine_id AND r.role_code = ANY (@roles::text[]));

-- name: GetMyProfile :one
SELECT first_name, first_name_audio_id, photo_id, phone, language FROM members
WHERE user_id = @user_id::uuid
ORDER BY left_at IS NOT NULL, created_at DESC LIMIT 1;

-- name: InsertTontine :execrows
-- Aucune ligne si le téléphone a déjà envoyé cette tontine.
INSERT INTO tontines (id, created_by, name, name_audio_id, icon, color, status, creation_hash)
VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
ON CONFLICT (id) DO NOTHING;

-- name: GetTontineCreation :one
SELECT created_by, creation_hash, status FROM tontines WHERE id = $1;

-- name: InsertRole :exec
INSERT INTO user_roles (user_id, role_code, tontine_id) VALUES ($1, $2, $3);

-- name: InsertMember :one
INSERT INTO members (tontine_id, user_id, first_name, first_name_audio_id, photo_id, phone, language)
VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING id;

-- name: InsertMedia :one
INSERT INTO media_assets (kind, storage_key, mime_type, size_bytes, created_by)
VALUES ($1, $2, $3, $4, $5) RETURNING id;

-- name: InsertCategory :one
-- created_at suit l'heure réelle : les catégories gardent l'ordre du gérant.
INSERT INTO categories (tontine_id, kind, name, name_audio_id, created_at)
VALUES ($1, $2, $3, $4, clock_timestamp()) RETURNING id;

-- name: InsertCategoryRule :exec
INSERT INTO category_rules (category_id, kind, duration_months, rule_text, rule_audio_id, chosen_by, chosen_at)
VALUES ($1, $2, $3, $4, $5, $6, $7);

-- name: InsertSchedule :exec
INSERT INTO contribution_schedules (category_id, amount, frequency, interval_days, starts_on, ends_on, created_by)
VALUES ($1, $2, $3, $4, $5, $6, $7);

-- name: InsertCashRegister :exec
INSERT INTO cash_registers (category_id) VALUES ($1);

-- name: InsertCategoryMember :exec
INSERT INTO category_members (tontine_id, category_id, member_id) VALUES ($1, $2, $3);

-- name: LockTontine :one
SELECT status FROM tontines WHERE id = $1 FOR UPDATE;

-- name: SetTontineStatus :exec
UPDATE tontines SET status = $2, updated_at = now() WHERE id = $1;

-- name: SmallestCategory :one
-- Nombre de membres de la catégorie la moins remplie ; 0 sans catégorie.
SELECT coalesce(min(n), 0)::bigint FROM (
    SELECT (SELECT count(*) FROM category_members x WHERE x.category_id = c.id AND x.left_at IS NULL) AS n
    FROM categories c WHERE c.tontine_id = $1) t;

-- name: GetTontineRules :one
SELECT t.name, t.name_audio_id, t.icon, t.color, t.status, t.created_at,
       EXISTS (SELECT 1 FROM user_roles r WHERE r.user_id = @user_id::uuid
               AND (r.tontine_id = t.id OR r.role_code = 'admin')) AS has_role,
       EXISTS (SELECT 1 FROM members m WHERE m.user_id = @user_id::uuid
               AND m.tontine_id = t.id AND m.left_at IS NULL) AS is_member
FROM tontines t WHERE t.id = @tontine_id;

-- name: ListCategoryRules :many
-- Règle la plus récente, et calendrier en vigueur aujourd'hui, sinon le prochain.
SELECT c.id, c.name, c.name_audio_id, c.kind, k.id AS cash_register_id,
       r.duration_months, r.rule_text, r.rule_audio_id, r.chosen_at,
       coalesce((SELECT m.first_name FROM members m
                 WHERE m.tontine_id = c.tontine_id AND m.user_id = r.chosen_by), '')::text AS chosen_by,
       s.amount, s.frequency, s.interval_days, s.starts_on, s.ends_on,
       (SELECT count(*) FROM category_members x WHERE x.category_id = c.id AND x.left_at IS NULL) AS member_count
FROM categories c
LEFT JOIN cash_registers k ON k.category_id = c.id
LEFT JOIN category_rules r ON r.id = (
    SELECT id FROM category_rules WHERE category_id = c.id ORDER BY chosen_at DESC, id LIMIT 1)
LEFT JOIN contribution_schedules s ON s.id = (
    SELECT id FROM contribution_schedules WHERE category_id = c.id
    ORDER BY starts_on > @today::date, abs(starts_on - @today::date) LIMIT 1)
WHERE c.tontine_id = @tontine_id
ORDER BY c.created_at, c.id;

-- name: GetTontineSound :one
-- Un son ne se demande que par une tontine qui l'utilise.
SELECT a.storage_key, a.mime_type FROM media_assets a
WHERE a.id = @media_id AND a.kind = 'audio' AND (
    EXISTS (SELECT 1 FROM tontines t WHERE t.id = @tontine_id AND t.name_audio_id = a.id)
    OR EXISTS (SELECT 1 FROM categories c WHERE c.tontine_id = @tontine_id AND c.name_audio_id = a.id)
    OR EXISTS (SELECT 1 FROM category_rules r JOIN categories c ON c.id = r.category_id
               WHERE c.tontine_id = @tontine_id AND r.rule_audio_id = a.id));
