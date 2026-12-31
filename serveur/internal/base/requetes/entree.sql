-- name: LockCodes :exec
-- Un seul code de 6 chiffres est tiré à la fois : deux invitations en cours
-- n'ont donc jamais le même.
SELECT pg_advisory_xact_lock(20200202);

-- name: CodeInUse :one
SELECT EXISTS (SELECT 1 FROM invitations
               WHERE code_hash = @code_hash AND closed_at IS NULL AND revoked_at IS NULL
                 AND expires_at > @now::timestamptz);

-- name: GetMemberForEntry :one
-- account_phone passe avant le numéro de la fiche : un responsable ne peut pas
-- envoyer ailleurs le SMS d'un compte qui existe déjà.
SELECT m.id, m.tontine_id, m.user_id, m.first_name, m.phone, m.photo_id, m.first_name_audio_id,
       m.left_at, u.phone AS account_phone, t.name AS tontine_name
FROM members m
JOIN tontines t ON t.id = m.tontine_id
LEFT JOIN users u ON u.id = m.user_id
WHERE m.id = $1;

-- name: GetManagerName :one
SELECT m.first_name
FROM user_roles r
JOIN members m ON m.user_id = r.user_id AND m.tontine_id = r.tontine_id
WHERE r.tontine_id = @tontine_id::uuid AND r.role_code = 'manager'
ORDER BY r.created_at
LIMIT 1;

-- name: RevokeInvitations :exec
UPDATE invitations SET revoked_at = @now::timestamptz
WHERE member_id = @member_id AND closed_at IS NULL AND revoked_at IS NULL;

-- name: InsertInvitation :one
INSERT INTO invitations (member_id, created_by, token_hash, code_hash, expires_at, created_at)
VALUES ($1, $2, $3, $4, $5, $6)
RETURNING id;

-- name: LockInvitationByToken :one
SELECT * FROM invitations WHERE token_hash = $1 FOR UPDATE;

-- name: LockInvitationByCode :one
-- Un code expiré depuis peu est encore reconnu, pour dire « expiré » et non « faux ».
SELECT * FROM invitations
WHERE code_hash = @code_hash AND created_at > @since::timestamptz
ORDER BY created_at DESC LIMIT 1
FOR UPDATE;

-- name: LockInvitationByEntry :one
SELECT * FROM invitations WHERE entry_hash = $1 FOR UPDATE;

-- name: ClaimInvitation :exec
UPDATE invitations
SET claimed_at = @claimed_at, installation_id = @installation_id, entry_hash = @entry_hash,
    expires_at = @expires_at
WHERE id = @id;

-- name: CountEntryFailures :one
SELECT count(*) FILTER (WHERE installation_id = @installation_id AND failed_at > @hour_ago::timestamptz) AS mine,
       count(*) FILTER (WHERE failed_at > @recently::timestamptz) AS everyone
FROM entry_failures;

-- name: InsertEntryFailure :exec
INSERT INTO entry_failures (installation_id, failed_at) VALUES ($1, $2);

-- name: DeleteOldEntryFailures :exec
DELETE FROM entry_failures WHERE failed_at < $1;

-- name: SetInvitationSMS :exec
UPDATE invitations SET phone = $2, sms_hash = $3, sms_sent = $4, sms_sent_at = $5 WHERE id = $1;

-- name: CountSMSFailure :exec
UPDATE invitations SET sms_failures = sms_failures + 1 WHERE id = $1;

-- name: VerifyInvitation :exec
UPDATE invitations SET verified_at = $2 WHERE id = $1;

-- name: CloseInvitation :exec
UPDATE invitations SET closed_at = $2, outcome = $3, device_id = $4 WHERE id = $1;

-- name: UpsertUserByPhone :one
-- La langue est celle que la personne vient de choisir à l'oreille.
INSERT INTO users (phone, language) VALUES ($1, $2)
ON CONFLICT (phone) DO UPDATE SET language = excluded.language, updated_at = now()
RETURNING id, blocked_at;

-- name: LinkMember :exec
UPDATE members SET user_id = $2, phone = coalesce(phone, $3), language = $4, updated_at = now()
WHERE id = $1;

-- name: InsertConsent :exec
INSERT INTO consents (member_id, purpose, accepted, language, text_version)
VALUES ($1, $2, $3, $4, $5);

-- name: BlockDevices :execrows
UPDATE devices SET blocked_at = @now::timestamptz WHERE user_id = @user_id AND blocked_at IS NULL;

-- name: InsertDevice :one
INSERT INTO devices (user_id, platform, session_hash, last_seen_at) VALUES ($1, $2, $3, $4)
RETURNING id;

-- name: SetDeviceSession :execrows
UPDATE devices SET session_hash = $2 WHERE id = $1 AND blocked_at IS NULL;

-- name: GetSession :one
SELECT d.id AS device_id, d.user_id, u.language,
       (d.blocked_at IS NOT NULL OR u.blocked_at IS NOT NULL)::boolean AS blocked
FROM devices d JOIN users u ON u.id = d.user_id
WHERE d.session_hash = $1;

-- name: TouchDevice :exec
UPDATE devices SET last_seen_at = $2 WHERE id = $1;

-- name: BlockDevice :exec
UPDATE devices SET blocked_at = $2 WHERE id = $1 AND blocked_at IS NULL;

-- name: ListMemberships :many
SELECT m.id AS member_id, m.first_name, t.id AS tontine_id, t.name AS tontine_name,
       coalesce((SELECT array_agg(r.role_code ORDER BY r.role_code) FROM user_roles r
                 WHERE r.user_id = m.user_id AND r.tontine_id = m.tontine_id), '{}')::text[] AS roles
FROM members m JOIN tontines t ON t.id = m.tontine_id
WHERE m.user_id = $1 AND m.left_at IS NULL
ORDER BY t.created_at, t.id;

-- name: ListTontineMembers :many
SELECT m.id, m.first_name, (m.photo_id IS NOT NULL)::boolean AS has_photo,
       coalesce(u.phone, m.phone) AS phone,
       coalesce(m.user_id = @viewer::uuid, false)::boolean AS is_me,
       EXISTS (SELECT 1 FROM devices d
               WHERE d.user_id = m.user_id AND d.blocked_at IS NULL AND d.session_hash IS NOT NULL) AS has_device
FROM members m
LEFT JOIN users u ON u.id = m.user_id
WHERE m.tontine_id = @tontine_id AND m.left_at IS NULL
ORDER BY m.first_name NULLS LAST, m.created_at, m.id;

-- name: GetLatestInvitation :one
SELECT expires_at, claimed_at, revoked_at, closed_at, outcome FROM invitations
WHERE member_id = $1 ORDER BY created_at DESC LIMIT 1;

-- name: HasRole :one
SELECT EXISTS (SELECT 1 FROM user_roles
               WHERE user_id = @user_id AND role_code = ANY (@roles::text[])
                 AND (tontine_id = @tontine_id::uuid OR role_code = 'admin'));

-- name: GetMedia :one
SELECT storage_key, mime_type FROM media_assets WHERE id = $1;

-- name: InsertAudit :exec
INSERT INTO audit_logs (actor_user_id, tontine_id, action, entity_table, entity_id, details)
VALUES ($1, $2, $3, $4, $5, $6);
