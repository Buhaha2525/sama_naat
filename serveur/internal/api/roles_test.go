package api

import (
	"slices"
	"testing"
	"time"

	"github.com/google/uuid"
)

// compteDe rend le compte d'un membre déjà entré.
func (m *monde) compteDe(membre uuid.UUID) (compte uuid.UUID) {
	m.t.Helper()
	if err := m.db.QueryRow(m.t.Context(), `SELECT user_id FROM members WHERE id = $1`, membre).Scan(&compte); err != nil {
		m.t.Fatal(err)
	}
	return compte
}

func (m *monde) donnerRole(compte uuid.UUID, role string, tontine uuid.UUID) {
	m.t.Helper()
	m.id(`INSERT INTO user_roles (user_id, role_code, tontine_id) VALUES ($1, $2, $3)`, compte, role, tontine)
}

func (m *monde) retirerRoles(compte uuid.UUID) {
	m.t.Helper()
	if _, err := m.db.Exec(m.t.Context(), `DELETE FROM user_roles WHERE user_id = $1`, compte); err != nil {
		m.t.Fatal(err)
	}
}

func TestChaqueActionSuitLeRoleDansLaTontine(t *testing.T) {
	m := nouveauMonde(t)
	sira := m.entrer(uuid.New(), m.inviter(m.sira)["jeton"])
	compte := m.compteDe(m.sira)
	actions := []string{"membres", "paiements", "repartitions", "remises"}
	verifier := func(qui, session string, permises ...string) {
		t.Helper()
		for _, a := range actions {
			statut, code := 403, "interdit"
			if slices.Contains(permises, a) {
				statut, code = 501, "pas_encore_disponible"
			}
			t.Log(qui, a)
			m.veut(statut, code, "POST", "/v1/tontines/"+m.tontine.String()+"/"+a, session, corps{})
		}
	}
	verifier("membre", sira)
	verifier("gérant", m.sessionKhady, "membres", "repartitions")
	for role, permises := range map[string][]string{
		"treasurer": {"paiements", "remises"},
		"delegate":  {"membres"},
	} {
		m.retirerRoles(compte)
		m.donnerRole(compte, role, m.tontine)
		verifier(role, sira, permises...)
	}
	// Un rôle retiré ne vaut plus dès la demande suivante.
	m.retirerRoles(compte)
	verifier("ancien gestionnaire", sira)
	for _, a := range actions {
		m.veut(401, "session_inconnue", "POST", "/v1/tontines/"+m.tontine.String()+"/"+a, "", corps{})
	}
}

func TestGerantIciSimpleMembreAilleurs(t *testing.T) {
	m := nouveauMonde(t)
	ndeye := m.id(`INSERT INTO users (phone) VALUES ('+221775550199')`)
	thies, _ := m.nouvelleTontine(ndeye, "Ndèye")
	khadyAThies := m.id(`INSERT INTO members (tontine_id, user_id, first_name) VALUES ($1, $2, 'Khady')`, thies, m.compte)

	for _, a := range []string{"membres", "paiements", "repartitions", "remises"} {
		m.veut(403, "interdit", "POST", "/v1/tontines/"+thies.String()+"/"+a, m.sessionKhady, corps{})
	}
	m.veut(403, "interdit", "GET", "/v1/tontines/"+thies.String()+"/membres", m.sessionKhady, nil)
	m.veut(403, "interdit", "POST", "/v1/membres/"+khadyAThies.String()+"/invitation", m.sessionKhady, nil)

	liste := m.veut(200, "", "GET", "/v1/moi", m.sessionKhady, nil)["tontines"].([]any)
	if len(liste) != 2 {
		t.Fatal(liste)
	}
	ici, ailleurs := liste[0].(corps), liste[1].(corps)
	if len(ici["roles"].([]any)) != 1 || len(ici["droits"].([]any)) != 6 || ici["membres"] != 2.0 {
		t.Fatal(ici)
	}
	if len(ailleurs["roles"].([]any)) != 0 || len(ailleurs["droits"].([]any)) != 0 ||
		ailleurs["gerant"] != "Ndèye" || ailleurs["membre"] != khadyAThies.String() {
		t.Fatal(ailleurs)
	}
}

func TestLeGerantEstDansLaListeDesMembres(t *testing.T) {
	m := nouveauMonde(t)
	liste := m.veut(200, "", "GET", "/v1/tontines/"+m.tontine.String()+"/membres", m.sessionKhady, nil)["membres"].([]any)
	khady, sira := liste[0].(corps), liste[1].(corps)
	if khady["prenom"] != "Khady" || khady["moi"] != true || khady["roles"].([]any)[0] != "manager" || len(sira["roles"].([]any)) != 0 {
		t.Fatal(liste)
	}
}

func TestUnTresorierQuiNeCotisePasVoitLaTontine(t *testing.T) {
	m := nouveauMonde(t)
	fatou := m.id(`INSERT INTO users (phone) VALUES ('+221775550118')`)
	autre, membre := m.nouvelleTontine(fatou, "Fatou")
	inv, err := m.service.Inviter(t.Context(), nil, membre)
	if err != nil {
		t.Fatal(err)
	}
	session := m.entrer(uuid.New(), inv.Jeton)
	m.donnerRole(fatou, "treasurer", m.tontine)

	liste := m.veut(200, "", "GET", "/v1/moi", session, nil)["tontines"].([]any)
	if len(liste) != 2 || liste[0].(corps)["tontine"] != m.tontine.String() || liste[0].(corps)["membre"] != nil {
		t.Fatal(liste)
	}
	m.veut(200, "", "GET", "/v1/tontines/"+m.tontine.String()+"/membres", session, nil)
	m.veut(403, "interdit", "GET", "/v1/tontines/"+m.tontine.String()+"/participation", session, nil)
	if c := m.veut(200, "", "GET", "/v1/tontines/"+autre.String()+"/participation", session, nil); len(c["categories"].([]any)) != 0 {
		t.Fatal(c)
	}
}

func TestLAdministrateurConsulteEtBloqueSeulement(t *testing.T) {
	m := nouveauMonde(t)
	session := m.entrer(uuid.New(), m.inviter(m.sira)["jeton"])
	m.id(`INSERT INTO user_roles (user_id, role_code) VALUES ($1, 'admin')`, m.compteDe(m.sira))
	m.veut(200, "", "GET", "/v1/tontines/"+m.tontine.String()+"/membres", session, nil)
	m.veut(403, "interdit", "POST", "/v1/membres/"+m.khady.String()+"/invitation", session, nil)
	m.veut(403, "interdit", "POST", "/v1/tontines/"+m.tontine.String()+"/paiements", session, corps{})
	m.veut(200, "", "POST", "/v1/membres/"+m.khady.String()+"/blocage", session, nil)
	m.veut(401, "session_bloquee", "GET", "/v1/moi", m.sessionKhady, nil)
}

func TestSaPhotoMaisPasCelleDesAutres(t *testing.T) {
	m := nouveauMonde(t)
	sira := m.entrer(uuid.New(), m.inviter(m.sira)["jeton"])
	m.veut(200, "", "GET", "/v1/membres/"+m.sira.String()+"/photo", sira, nil)
	m.veut(403, "interdit", "GET", "/v1/membres/"+m.khady.String()+"/photo", sira, nil)
}

func TestMaParticipation(t *testing.T) {
	m := nouveauMonde(t)
	m.maintenant = time.Date(2027, 1, 3, 12, 0, 0, 0, time.UTC)
	categorie := m.id(`INSERT INTO categories (tontine_id, kind, name) VALUES ($1, 'turns', 'Semaine')`, m.tontine)
	inscrire := func(membre uuid.UUID) uuid.UUID {
		return m.id(`INSERT INTO category_members (tontine_id, category_id, member_id) VALUES ($1, $2, $3)`, m.tontine, categorie, membre)
	}
	khady, sira := inscrire(m.khady), inscrire(m.sira)
	tour := func(numero int, le string) uuid.UUID {
		return m.id(`INSERT INTO turns (category_id, number, due_on) VALUES ($1, $2, $3::text::date)`, categorie, numero, le)
	}
	due := func(inscrit, tour uuid.UUID) uuid.UUID {
		return m.id(`INSERT INTO contributions (category_id, category_member_id, turn_id, amount_due, due_on)
			SELECT category_id, $1, id, 5000, due_on FROM turns WHERE id = $2`, inscrit, tour)
	}
	payer := func(inscrit, cotisation uuid.UUID, montant int, statut, le string) uuid.UUID {
		p := m.id(`INSERT INTO payments (idempotency_key, category_id, category_member_id, amount, method, status, collected_by, collected_at)
			VALUES (gen_random_uuid(), $1, $2, $3, 'cash', $4, $5, $6::text::timestamptz)`, categorie, inscrit, montant, statut, m.compte, le)
		m.id(`INSERT INTO payment_allocations (category_member_id, payment_id, contribution_id, amount) VALUES ($1, $2, $3, $4)`,
			inscrit, p, cotisation, montant)
		return p
	}
	lire := func() corps {
		t.Helper()
		c := m.veut(200, "", "GET", "/v1/tontines/"+m.tontine.String()+"/participation", m.sessionKhady, nil)["categories"].([]any)
		if len(c) != 1 {
			t.Fatal(c)
		}
		return c[0].(corps)
	}
	cotisation := func(p corps, tour, paye float64, etat string) {
		t.Helper()
		if c := p["cotisation"].(corps); c["tour"] != tour || c["paye"] != paye || c["etat"] != etat || c["montant"] != 5000.0 {
			t.Fatalf("attendu tour %v, payé %v, %s : %v", tour, paye, etat, c)
		}
	}
	if p := lire(); p["cotisation"] != nil || p["tour"] != nil || len(p["paiements"].([]any)) != 0 {
		t.Fatal(p)
	}

	t5, t6, t7 := tour(5, "2026-12-27"), tour(6, "2027-01-03"), tour(7, "2027-01-10")
	c5, c6 := due(khady, t5), due(khady, t6)
	due(khady, t7)
	payer(sira, due(sira, t6), 5000, "validated", "2027-01-03T08:00:00Z") // ne doit pas se voir chez Khady

	// Le plus ancien retard d'abord. Un paiement partiel, ou contesté, ne règle pas tout.
	payer(khady, c5, 2000, "validated", "2026-12-27T10:00:00Z")
	payer(khady, c5, 3000, "disputed", "2026-12-27T11:00:00Z")
	cotisation(lire(), 5, 2000, "a_payer")
	payer(khady, c5, 3000, "confirmed", "2026-12-28T10:00:00Z")
	cotisation(lire(), 6, 0, "a_payer")
	dernier := payer(khady, c6, 5000, "unconfirmed", "2027-01-03T10:00:00Z")
	p := lire()
	cotisation(p, 6, 5000, "paye")
	paiements := p["paiements"].([]any)
	if p["total_paye"] != 10000.0 || len(paiements) != 4 || p["nom"] != "Semaine" || p["genre"] != "turns" {
		t.Fatal(p)
	}
	if a := paiements[0].(corps); a["etat"] != "paye" || a["par"] != "Khady" || a["moyen"] != "cash" {
		t.Fatal(a)
	}
	if a := paiements[2].(corps); a["etat"] != "conteste" {
		t.Fatal(a)
	}

	// Une correction retire le paiement du total, sans l'effacer de l'historique.
	m.id(`INSERT INTO corrections (idempotency_key, payment_id, amount, reason, created_by) VALUES (gen_random_uuid(), $1, 5000, 'erreur', $2)`, dernier, m.compte)
	p = lire()
	cotisation(p, 6, 0, "a_payer")
	if a := p["paiements"].([]any)[0].(corps); a["etat"] != "annule" || a["montant"] != 5000.0 || p["total_paye"] != 5000.0 {
		t.Fatal(p)
	}

	// Le tour ne se montre qu'une fois la répartition validée.
	part := m.id(`INSERT INTO distributions (category_id, turn_id, category_member_id, amount, created_by) VALUES ($1, $2, $3, 50000, $4)`,
		categorie, t7, khady, m.compte)
	if p := lire(); p["tour"] != nil {
		t.Fatal(p["tour"])
	}
	m.id(`UPDATE distributions SET status = 'validated', validated_by = $2, validated_at = now() WHERE id = $1`, part, m.compte)
	if v := lire()["tour"].(corps); v["numero"] != 7.0 || v["le"] != "2027-01-10" || v["montant"] != 50000.0 || v["recu"] != false {
		t.Fatal(v)
	}
}
