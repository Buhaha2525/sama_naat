package base

import (
	"context"
	"errors"
	"fmt"
	"os"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/Buhaha2525/sama_naat/serveur/internal/base/requetes"
)

// baseDeTest crée une base vide et migrée, supprimée à la fin du test.
func baseDeTest(t *testing.T) *pgxpool.Pool {
	t.Helper()
	url := os.Getenv("TEST_DATABASE_URL")
	if url == "" {
		if os.Getenv("CI") != "" {
			t.Fatal("TEST_DATABASE_URL est obligatoire en intégration continue")
		}
		t.Skip("TEST_DATABASE_URL absent : test de base ignoré")
	}
	ctx := context.Background()
	admin, err := pgx.Connect(ctx, url)
	if err != nil {
		t.Fatal(err)
	}
	nom := "test_" + strings.ReplaceAll(uuid.NewString(), "-", "")
	if _, err := admin.Exec(ctx, "CREATE DATABASE "+nom); err != nil {
		t.Fatal(err)
	}
	cfg := admin.Config().Copy()
	cfg.Database = nom
	pool, err := Ouvrir(ctx, fmt.Sprintf("postgres://%s:%s@%s:%d/%s?sslmode=disable",
		cfg.User, cfg.Password, cfg.Host, cfg.Port, nom))
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() {
		pool.Close()
		if _, err := admin.Exec(ctx, "DROP DATABASE "+nom+" WITH (FORCE)"); err != nil {
			t.Error(err)
		}
		admin.Close(ctx)
	})
	m, err := Migrations(pool)
	if err != nil {
		t.Fatal(err)
	}
	if _, err := m.Up(ctx); err != nil {
		t.Fatal(err)
	}
	return pool
}

type jeu struct {
	user, categorie, inscrit, autreCategorie, autreMembre, tour uuid.UUID
}

// remplir crée deux tontines d'une catégorie, avec un membre chacune.
func remplir(t *testing.T, db *pgxpool.Pool) jeu {
	t.Helper()
	ctx := context.Background()
	id := func(sql string, args ...any) (u uuid.UUID) {
		t.Helper()
		if err := db.QueryRow(ctx, sql+" RETURNING id", args...).Scan(&u); err != nil {
			t.Fatalf("%s : %v", sql, err)
		}
		return u
	}
	var j jeu
	j.user = id(`INSERT INTO users (phone) VALUES ('+221770000001')`)
	creer := func() (cat, membre, inscrit uuid.UUID) {
		tontine := id(`INSERT INTO tontines (created_by, name) VALUES ($1, 'Marché')`, j.user)
		cat = id(`INSERT INTO categories (tontine_id, kind) VALUES ($1, 'turns')`, tontine)
		membre = id(`INSERT INTO members (tontine_id, first_name) VALUES ($1, 'Awa')`, tontine)
		inscrit = id(`INSERT INTO category_members (tontine_id, category_id, member_id) VALUES ($1, $2, $3)`,
			tontine, cat, membre)
		return
	}
	j.categorie, _, j.inscrit = creer()
	j.autreCategorie, j.autreMembre, _ = creer()
	j.tour = id(`INSERT INTO turns (category_id, number, due_on) VALUES ($1, 1, '2027-01-03')`, j.categorie)
	return j
}

func (j jeu) paiement() requetes.InsertPaymentParams {
	return requetes.InsertPaymentParams{
		ID: uuid.New(), IdempotencyKey: uuid.New(), CategoryID: j.categorie, CategoryMemberID: j.inscrit,
		Amount: 5000, Method: "cash", Status: "validated", CollectedBy: j.user,
		CollectedAt: time.Date(2027, 1, 3, 10, 30, 0, 0, time.FixedZone("Paris", 3600)),
	}
}

func refuse(t *testing.T, err error, code string) {
	t.Helper()
	var pg *pgconn.PgError
	if !errors.As(err, &pg) || pg.Code != code {
		t.Fatalf("attendu un refus %s, reçu %v", code, err)
	}
}

const (
	cleEtrangere = "23503"
	doublon      = "23505"
	horsRegle    = "23514"
	ineffacable  = "23001"
)

func TestPaiementRecuDeuxFoisNeCompteQuUneFois(t *testing.T) {
	db := baseDeTest(t)
	q, p := requetes.New(db), remplir(t, db).paiement()
	ctx := context.Background()

	recu, err := q.InsertPayment(ctx, p)
	if err != nil {
		t.Fatal(err)
	}
	if recu.Amount != 5000 || recu.ID != p.ID {
		t.Fatalf("%+v", recu)
	}
	if recu.CollectedAt.Location() != time.UTC || recu.CollectedAt.Hour() != 9 {
		t.Fatalf("date non UTC : %v", recu.CollectedAt)
	}
	p.ID = uuid.New()
	if _, err := q.InsertPayment(ctx, p); !errors.Is(err, pgx.ErrNoRows) {
		t.Fatalf("deuxième envoi : %v", err)
	}
	connu, err := q.GetPaymentByIdempotencyKey(ctx, p.IdempotencyKey)
	if err != nil || connu.ID != recu.ID {
		t.Fatalf("%v %v", connu.ID, err)
	}
}

func TestLesMontantsGardentTousLeursChiffres(t *testing.T) {
	db := baseDeTest(t)
	p := remplir(t, db).paiement()
	p.Amount = 99_999_999_999_999
	recu, err := requetes.New(db).InsertPayment(context.Background(), p)
	if err != nil || recu.Amount != p.Amount {
		t.Fatalf("%d %v", recu.Amount, err)
	}
}

func TestLaBaseRefuseLesIncoherences(t *testing.T) {
	db := baseDeTest(t)
	j, q, ctx := remplir(t, db), requetes.New(db), context.Background()

	p := j.paiement()
	p.Amount = 0
	_, err := q.InsertPayment(ctx, p)
	refuse(t, err, horsRegle)

	p = j.paiement()
	p.CategoryID = j.autreCategorie
	_, err = q.InsertPayment(ctx, p)
	refuse(t, err, cleEtrangere)

	// Un membre d'une tontine ne peut pas entrer dans la catégorie d'une autre.
	_, err = db.Exec(ctx, `INSERT INTO category_members (tontine_id, category_id, member_id)
		SELECT tontine_id, id, $2 FROM categories WHERE id = $1`, j.categorie, j.autreMembre)
	refuse(t, err, cleEtrangere)

	// Ni être inscrit deux fois dans la même.
	_, err = db.Exec(ctx, `INSERT INTO category_members (tontine_id, category_id, member_id)
		SELECT tontine_id, category_id, member_id FROM category_members WHERE id = $1`, j.inscrit)
	refuse(t, err, doublon)
}

func TestRienNeSEfface(t *testing.T) {
	db := baseDeTest(t)
	j, ctx := remplir(t, db), context.Background()
	if _, err := requetes.New(db).InsertPayment(ctx, j.paiement()); err != nil {
		t.Fatal(err)
	}
	for _, sql := range []string{
		`DELETE FROM payments`,
		`TRUNCATE payments CASCADE`,
		`UPDATE payments SET amount = 1`,
		`DELETE FROM audit_logs`,
		`UPDATE corrections SET reason = 'autre'`,
	} {
		_, err := db.Exec(ctx, sql)
		refuse(t, err, ineffacable)
	}
	if _, err := db.Exec(ctx, `UPDATE payments SET status = 'confirmed'`); err != nil {
		t.Fatalf("l'état doit pouvoir changer : %v", err)
	}
}

func TestUneRemiseNeSeFaitQuUneFois(t *testing.T) {
	db := baseDeTest(t)
	j, ctx := remplir(t, db), context.Background()
	attribuer := `INSERT INTO distributions
		(category_id, turn_id, category_member_id, amount, status, created_by, validated_by, validated_at)
		VALUES ($1, $2, $3, 50000, 'validated', $4, $4, now()) RETURNING id`
	var part uuid.UUID
	if err := db.QueryRow(ctx, attribuer, j.categorie, j.tour, j.inscrit, j.user).Scan(&part); err != nil {
		t.Fatal(err)
	}
	_, err := db.Exec(ctx, attribuer, j.categorie, j.tour, j.inscrit, j.user)
	refuse(t, err, doublon)

	remettre := `INSERT INTO distribution_payments (idempotency_key, distribution_id, amount, method, paid_by, paid_at)
		VALUES (gen_random_uuid(), $1, 50000, 'cash', $2, now())`
	if _, err := db.Exec(ctx, remettre, part, j.user); err != nil {
		t.Fatal(err)
	}
	_, err = db.Exec(ctx, remettre, part, j.user)
	refuse(t, err, doublon)

	_, err = db.Exec(ctx, `UPDATE distributions SET amount = 60000`)
	refuse(t, err, ineffacable)
	_, err = db.Exec(ctx, `UPDATE distributions SET status = 'cancelled'`)
	refuse(t, err, horsRegle)
	if _, err := db.Exec(ctx, `UPDATE distributions SET status = 'cancelled', cancel_reason = 'erreur'`); err != nil {
		t.Fatal(err)
	}
}

func TestLesMigrationsSeDefont(t *testing.T) {
	db := baseDeTest(t)
	ctx := context.Background()
	m, err := Migrations(db)
	if err != nil {
		t.Fatal(err)
	}
	if _, err := m.DownTo(ctx, 0); err != nil {
		t.Fatal(err)
	}
	var restes int
	if err := db.QueryRow(ctx, `SELECT count(*) FROM pg_tables
		WHERE schemaname = 'public' AND tablename <> 'goose_db_version'`).Scan(&restes); err != nil || restes != 0 {
		t.Fatalf("%d tables restantes, %v", restes, err)
	}
	if _, err := m.Up(ctx); err != nil {
		t.Fatal(err)
	}
}
