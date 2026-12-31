package main

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"image"
	"image/color"
	"image/draw"
	"image/png"
	"log/slog"
	"os"
	"path/filepath"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/skip2/go-qrcode"

	"github.com/Buhaha2525/sama_naat/serveur/internal/base"
	"github.com/Buhaha2525/sama_naat/serveur/internal/config"
	"github.com/Buhaha2525/sama_naat/serveur/internal/entree"
	"github.com/Buhaha2525/sama_naat/serveur/internal/sms"
)

// prefixeQR distingue ce QR code de la carte d'un membre ou d'un code Wave.
const prefixeQR = "tontine:entree:"

// inviter affiche le QR code d'un membre, par exemple du premier responsable
// d'une tontine, que personne d'autre ne peut inviter.
func inviter(ctx context.Context, cfg config.Config, args []string) error {
	if len(args) != 1 {
		return errors.New("usage : api inviter IDENTIFIANT_DU_MEMBRE")
	}
	membre, err := uuid.Parse(args[0])
	if err != nil {
		return err
	}
	pool, err := base.Ouvrir(ctx, cfg.DatabaseURL)
	if err != nil {
		return err
	}
	defer pool.Close()
	return montrer(ctx, entree.Nouveau(pool, sms.Absent{}, ""), "Invitation", membre)
}

func montrer(ctx context.Context, s *entree.Service, titre string, membre uuid.UUID) error {
	inv, err := s.Inviter(ctx, nil, membre)
	if err != nil {
		return err
	}
	qr, err := qrcode.New(prefixeQR+inv.Jeton, qrcode.Medium)
	if err != nil {
		return err
	}
	code := inv.Code
	if code == "" {
		code = "aucun, car la fiche n'a pas de numéro de téléphone"
	}
	fmt.Printf("\n%s · membre %s\n%s\nCode à dicter : %s\nValable 10 minutes, une seule fois.\n",
		titre, membre, qr.ToSmallString(false), code)
	return nil
}

// demo crée une tontine d'essai, avec une responsable et une membre à faire entrer.
// Khady y cotise aussi, et elle est simple membre d'une deuxième tontine.
func demo(ctx context.Context, cfg config.Config, journal *slog.Logger) error {
	if cfg.SMSMode != "simule" {
		return errors.New("la démonstration demande SMS_MODE=simule : ses numéros sont inventés")
	}
	pool, err := base.Ouvrir(ctx, cfg.DatabaseURL)
	if err != nil {
		return err
	}
	defer pool.Close()

	cle, taille, err := portraitDEssai(cfg.DossierMedias)
	if err != nil {
		return err
	}
	var khady, sira uuid.UUID
	err = pgx.BeginFunc(ctx, pool, func(tx pgx.Tx) error {
		var compte, tontine, photo uuid.UUID
		if err := tx.QueryRow(ctx, `INSERT INTO users (phone) VALUES ('+221775550107')
			ON CONFLICT (phone) DO UPDATE SET updated_at = now() RETURNING id`).Scan(&compte); err != nil {
			return err
		}
		if err := tx.QueryRow(ctx, `INSERT INTO tontines (created_by, name, status, icon, color)
			VALUES ($1, 'Marché Sandaga', 'active', 'panier', '#1E6B45') RETURNING id`, compte).Scan(&tontine); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `INSERT INTO user_roles (user_id, role_code, tontine_id)
			VALUES ($1, 'manager', $2)`, compte, tontine); err != nil {
			return err
		}
		if err := tx.QueryRow(ctx, `INSERT INTO media_assets (kind, storage_key, mime_type, size_bytes)
			VALUES ('photo', $1, 'image/png', $2) RETURNING id`, cle, taille).Scan(&photo); err != nil {
			return err
		}
		if err := tx.QueryRow(ctx, `INSERT INTO members (tontine_id, user_id, first_name, phone)
			VALUES ($1, $2, 'Khady', '+221775550107') RETURNING id`, tontine, compte).Scan(&khady); err != nil {
			return err
		}
		if err := tx.QueryRow(ctx, `INSERT INTO members (tontine_id, first_name, phone, photo_id)
			VALUES ($1, 'Sira', '+221775550177', $2) RETURNING id`, tontine, photo).Scan(&sira); err != nil {
			return err
		}
		return argentDEssai(ctx, tx, compte, tontine, khady)
	})
	if err != nil {
		return err
	}
	s := entree.Nouveau(pool, sms.Simule{Journal: journal}, "")
	if err := montrer(ctx, s, "Khady, responsable", khady); err != nil {
		return err
	}
	return montrer(ctx, s, "Sira, membre", sira)
}

// argentDEssai donne à Khady une trésorière, deux cotisations dont une payée, un
// tour à venir, et une place de simple membre chez les Couturières de Thiès.
func argentDEssai(ctx context.Context, tx pgx.Tx, khady, tontine, membre uuid.UUID) error {
	_, err := tx.Exec(ctx, `
		WITH fatou AS (
			INSERT INTO users (phone) VALUES ('+221775550118')
			ON CONFLICT (phone) DO UPDATE SET updated_at = now() RETURNING id
		), role AS (
			INSERT INTO user_roles (user_id, role_code, tontine_id) SELECT id, 'treasurer', @tontine::uuid FROM fatou
		), fiche AS (
			INSERT INTO members (tontine_id, user_id, first_name, phone) SELECT @tontine, id, 'Fatou', '+221775550118' FROM fatou
		), categorie AS (
			INSERT INTO categories (tontine_id, kind, name) VALUES (@tontine, 'turns', 'Semaine') RETURNING id
		), regle AS (
			INSERT INTO category_rules (category_id, kind, chosen_by) SELECT id, 'turns', @khady::uuid FROM categorie
		), calendrier AS (
			INSERT INTO contribution_schedules (category_id, amount, frequency, starts_on, created_by)
			SELECT id, 5000, 'weekly', current_date - 4, @khady FROM categorie
		), caisse AS (
			INSERT INTO cash_registers (category_id) SELECT id FROM categorie
		), inscrite AS (
			INSERT INTO category_members (tontine_id, category_id, member_id)
			SELECT @tontine, id, @membre::uuid FROM categorie RETURNING id, category_id
		), tour AS (
			INSERT INTO turns (category_id, number, due_on)
			SELECT id, n, current_date + 7 * (n - 1) - 4 FROM categorie, generate_series(1, 3) n RETURNING id, category_id, number, due_on
		), due AS (
			INSERT INTO contributions (category_id, category_member_id, turn_id, amount_due, due_on)
			SELECT t.category_id, i.id, t.id, 5000, t.due_on FROM tour t, inscrite i WHERE t.number < 3 RETURNING id, category_member_id, due_on
		), paiement AS (
			INSERT INTO payments (idempotency_key, category_id, category_member_id, amount, method, status, collected_by, collected_at)
			SELECT gen_random_uuid(), i.category_id, i.id, 5000, 'cash', 'validated', f.id, now() - interval '4 days'
			FROM inscrite i, fatou f RETURNING id, category_member_id
		), part AS (
			INSERT INTO distributions (category_id, turn_id, category_member_id, amount, status, created_by, validated_by, validated_at)
			SELECT t.category_id, t.id, i.id, 50000, 'validated', @khady, @khady, now() FROM tour t, inscrite i WHERE t.number = 3
		)
		INSERT INTO payment_allocations (category_member_id, payment_id, contribution_id, amount)
		SELECT p.category_member_id, p.id, d.id, 5000 FROM paiement p, due d WHERE d.due_on < current_date`,
		pgx.NamedArgs{"tontine": tontine, "membre": membre, "khady": khady})
	if err != nil {
		return err
	}
	_, err = tx.Exec(ctx, `
		WITH ndeye AS (
			INSERT INTO users (phone) VALUES ('+221775550199')
			ON CONFLICT (phone) DO UPDATE SET updated_at = now() RETURNING id
		), thies AS (
			INSERT INTO tontines (created_by, name, status, icon, color)
			SELECT id, 'Couturières de Thiès', 'active', 'couture', '#7A2E6E' FROM ndeye RETURNING id
		), role AS (
			INSERT INTO user_roles (user_id, role_code, tontine_id) SELECT ndeye.id, 'manager', thies.id FROM ndeye, thies
		)
		INSERT INTO members (tontine_id, user_id, first_name)
		SELECT thies.id, ndeye.id, 'Ndèye' FROM ndeye, thies UNION ALL SELECT id, @khady::uuid, 'Khady' FROM thies`,
		pgx.NamedArgs{"khady": khady})
	return err
}

// portraitDEssai dessine une silhouette : aucune vraie personne dans la démonstration.
func portraitDEssai(dossier string) (cle string, taille int, err error) {
	const n = 240
	img := image.NewRGBA(image.Rect(0, 0, n, n))
	draw.Draw(img, img.Bounds(), image.NewUniform(color.RGBA{0xFC, 0xEF, 0xD9, 0xFF}), image.Point{}, draw.Src)
	rond := func(cx, cy, r int, c color.Color) {
		for y := range n {
			for x := range n {
				if (x-cx)*(x-cx)+(y-cy)*(y-cy) <= r*r {
					img.Set(x, y, c)
				}
			}
		}
	}
	rond(120, 250, 90, color.RGBA{0x1E, 0x6B, 0x45, 0xFF})
	rond(120, 100, 48, color.RGBA{0x6B, 0x42, 0x2A, 0xFF})
	var b bytes.Buffer
	if err := png.Encode(&b, img); err != nil {
		return "", 0, err
	}
	cle = "demo-" + uuid.NewString() + ".png"
	return cle, b.Len(), os.WriteFile(filepath.Join(dossier, cle), b.Bytes(), 0o600)
}
