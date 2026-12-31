package api

import (
	"maps"
	"os"
	"slices"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"
)

// sonDEssai a l'en-tête d'un fichier MP4, comme un enregistrement du téléphone.
var sonDEssai = []byte("\x00\x00\x00\x18ftypM4A bonjour")

func (m *monde) jour(dans int) string {
	return m.maintenant.UTC().AddDate(0, 0, dans).Format(time.DateOnly)
}

func (m *monde) categorie(plus corps) corps {
	c := corps{
		"genre": "turns", "montant": 5000, "frequence": "weekly", "debut": m.jour(3),
		"moi": true, "personnes": []uuid.UUID{m.sira},
	}
	maps.Copy(c, plus)
	return c
}

func demande(categories ...corps) corps {
	return corps{
		"id": uuid.New(), "nom": "Marché Sandaga", "image": "panier", "couleur": "#1E6B45",
		"demarrer": true, "categories": categories,
	}
}

func (m *monde) regles(tontine any, session string) corps {
	m.t.Helper()
	return m.veut(200, "", "GET", "/v1/tontines/"+chemin(tontine)+"/regles", session, nil)
}

func chemin(id any) string {
	if u, ok := id.(uuid.UUID); ok {
		return u.String()
	}
	return id.(string)
}

func TestDeuxCategoriesSeparees(t *testing.T) {
	m := nouveauMonde(t)
	m.maintenant = time.Date(2026, 8, 31, 12, 0, 0, 0, time.UTC)
	fatou := m.id(`INSERT INTO members (tontine_id, first_name) VALUES ($1, 'Fatou')`, m.tontine)
	d := demande(
		m.categorie(corps{"nom": "Semaine", "debut": "2026-08-31"}),
		m.categorie(corps{
			"nom": "Tabaski", "genre": "savings", "duree_mois": 6, "montant": 10000, "frequence": "monthly",
			"debut": "2026-08-31", "moi": false, "personnes": []uuid.UUID{m.sira, fatou},
		}),
	)
	if r := m.veut(201, "", "POST", "/v1/tontines", m.sessionKhady, d); r["etat"] != "active" {
		t.Fatal(r)
	}
	r := m.regles(d["id"], m.sessionKhady)
	categories := r["categories"].([]any)
	if len(categories) != 2 || r["nom"] != "Marché Sandaga" || r["image"] != "panier" {
		t.Fatal(r)
	}
	semaine, tabaski := categories[0].(corps), categories[1].(corps)
	if semaine["caisse"] == nil || tabaski["caisse"] == nil || semaine["caisse"] == tabaski["caisse"] {
		t.Fatal("caisses non séparées", categories)
	}
	for _, c := range []corps{semaine, tabaski} {
		if c["choisi_par"] != "Khady" || !strings.HasPrefix(c["choisi_le"].(string), "2026-08-31") {
			t.Fatal("auteur ou date du choix", c)
		}
	}
	if semaine["genre"] != "turns" || semaine["montant"] != 5000.0 || semaine["frequence"] != "weekly" ||
		semaine["fin"] != nil || semaine["membres"] != 2.0 {
		t.Fatal(semaine)
	}
	// Six mois après le 31 août : le dernier jour de février.
	if tabaski["genre"] != "savings" || tabaski["montant"] != 10000.0 || tabaski["duree_mois"] != 6.0 ||
		tabaski["fin"] != "2027-02-28" || tabaski["membres"] != 2.0 {
		t.Fatal(tabaski)
	}

	// Un paiement dans une catégorie ne se voit pas dans l'autre.
	inscrite := func(categorie any) (id uuid.UUID) {
		if err := m.db.QueryRow(t.Context(), `SELECT cm.id FROM category_members cm JOIN members x ON x.id = cm.member_id
			WHERE cm.category_id = $1 AND x.first_name = 'Sira'`, categorie).Scan(&id); err != nil {
			t.Fatal(err)
		}
		return id
	}
	m.id(`INSERT INTO payments (idempotency_key, category_id, category_member_id, amount, method, status, collected_by, collected_at)
		VALUES (gen_random_uuid(), $1, $2, 10000, 'cash', 'validated', $3, now())`, tabaski["id"], inscrite(tabaski["id"]), m.compte)
	// Sira a été inscrite sans compte : son téléphone ouvre la nouvelle tontine.
	var fiche uuid.UUID
	if err := m.db.QueryRow(t.Context(), `SELECT id FROM members WHERE tontine_id = $1 AND first_name = 'Sira'`, d["id"]).Scan(&fiche); err != nil {
		t.Fatal(err)
	}
	sira := m.entrer(uuid.New(), m.inviter(fiche)["jeton"])
	totaux := map[string]float64{}
	for _, c := range m.veut(200, "", "GET", "/v1/tontines/"+chemin(d["id"])+"/participation", sira, nil)["categories"].([]any) {
		totaux[c.(corps)["nom"].(string)] = c.(corps)["total_paye"].(float64)
	}
	if !maps.Equal(totaux, map[string]float64{"Semaine": 0, "Tabaski": 10000}) {
		t.Fatal(totaux)
	}
	// Un simple membre voit les règles et leur auteur, sans pouvoir changer l'état.
	if r := m.regles(d["id"], sira); r["categories"].([]any)[1].(corps)["choisi_par"] != "Khady" {
		t.Fatal(r)
	}
	m.veut(403, "interdit", "POST", "/v1/tontines/"+chemin(d["id"])+"/etat", sira, corps{"etat": "finished"})
	// Khady ne cotise que dans « Semaine ».
	if c := m.veut(200, "", "GET", "/v1/tontines/"+chemin(d["id"])+"/participation", m.sessionKhady, nil)["categories"].([]any); len(c) != 1 {
		t.Fatal(c)
	}
	if n := m.compter(`SELECT count(*) FROM audit_logs WHERE tontine_id = $1 AND action = 'tontine_creee'`, d["id"]); n != 1 {
		t.Fatal(n)
	}
}

func TestLesReglesChoisiesNeChangentPas(t *testing.T) {
	m := nouveauMonde(t)
	m.veut(201, "", "POST", "/v1/tontines", m.sessionKhady, demande(m.categorie(nil)))
	for _, sql := range []string{`UPDATE category_rules SET kind = 'aid'`, `DELETE FROM category_rules`} {
		if _, err := m.db.Exec(t.Context(), sql); err == nil {
			t.Error("accepté : " + sql)
		}
	}
}

func TestLaMemeDemandeNeCreeQuUneTontine(t *testing.T) {
	m := nouveauMonde(t)
	d := demande(m.categorie(nil))
	m.veut(201, "", "POST", "/v1/tontines", m.sessionKhady, d)
	m.maintenant = m.maintenant.AddDate(0, 0, 10) // la réponse s'était perdue, la date est passée
	m.veut(201, "", "POST", "/v1/tontines", m.sessionKhady, d)
	if n := m.compter(`SELECT count(*) FROM categories WHERE tontine_id = $1`, d["id"]); n != 1 {
		t.Fatal(n)
	}
	d["nom"] = "Autre"
	m.veut(409, "deja_creee", "POST", "/v1/tontines", m.sessionKhady, d)
	sira := m.entrer(uuid.New(), m.inviter(m.sira)["jeton"])
	m.veut(409, "deja_creee", "POST", "/v1/tontines", sira, d)
}

func TestBrouillonPuisActivePuisTerminee(t *testing.T) {
	m := nouveauMonde(t)
	seule := demande(m.categorie(corps{"personnes": []uuid.UUID{}}))
	m.veut(409, "pas_assez_de_membres", "POST", "/v1/tontines", m.sessionKhady, seule)
	seule["demarrer"] = false
	if r := m.veut(201, "", "POST", "/v1/tontines", m.sessionKhady, seule); r["etat"] != "draft" {
		t.Fatal(r)
	}
	etat := func(statut int, code string, tontine any, nouvel string) {
		t.Helper()
		m.veut(statut, code, "POST", "/v1/tontines/"+chemin(tontine)+"/etat", m.sessionKhady, corps{"etat": nouvel})
	}
	etat(409, "pas_assez_de_membres", seule["id"], "active")

	d := demande(m.categorie(nil))
	d["demarrer"] = false
	m.veut(201, "", "POST", "/v1/tontines", m.sessionKhady, d)
	// Sira n'apprend l'existence de la tontine que quand elle démarre.
	sira := m.entrer(uuid.New(), m.inviter(m.sira)["jeton"])
	if _, err := m.db.Exec(t.Context(), `UPDATE members SET user_id = $1 WHERE tontine_id = $2 AND first_name = 'Sira'`,
		m.compteDe(m.sira), d["id"]); err != nil {
		t.Fatal(err)
	}
	visibles := func() int {
		return len(m.veut(200, "", "GET", "/v1/moi", sira, nil)["tontines"].([]any))
	}
	m.veut(403, "interdit", "GET", "/v1/tontines/"+chemin(d["id"])+"/regles", sira, nil)
	if visibles() != 1 {
		t.Fatal("brouillon visible")
	}
	etat(409, "etat_impossible", d["id"], "suspended")
	etat(409, "etat_impossible", d["id"], "n'importe quoi")
	for _, e := range []string{"active", "active", "suspended", "active", "finished"} {
		etat(200, "", d["id"], e)
		if r := m.regles(d["id"], sira); r["etat"] != e {
			t.Fatal(r)
		}
	}
	if visibles() != 2 {
		t.Fatal("tontine invisible")
	}
	etat(409, "etat_impossible", d["id"], "active")
	if n := m.compter(`SELECT count(*) FROM audit_logs WHERE action = 'etat_change' AND tontine_id = $1`, d["id"]); n != 4 {
		t.Fatal(n)
	}
}

func TestDemandesRefusees(t *testing.T) {
	m := nouveauMonde(t)
	for nom, change := range map[string]corps{
		"genre":             {"genre": "loterie"},
		"montant nul":       {"montant": 0},
		"montant énorme":    {"montant": 10_000_001},
		"montant à virgule": {"montant": 12.5},
		"fréquence":         {"frequence": "yearly"},
		"sans intervalle":   {"frequence": "custom"},
		"intervalle seul":   {"intervalle_jours": 3},
		"date":              {"debut": "2026-02-31"},
		"date lointaine":    {"debut": m.jour(400)},
		"durée en trop":     {"duree_mois": 6},
		"épargne sans fin":  {"genre": "savings"},
		"durée inconnue":    {"genre": "savings", "duree_mois": 5},
		"règle absente":     {"genre": "custom"},
		"règle en trop":     {"regle": "la moitié"},
		"faux son":          {"nom_son": []byte("#!/bin/sh rm")},
		"nom trop long":     {"nom": strings.Repeat("é", 61)},
		"en double":         {"personnes": []uuid.UUID{m.sira, m.sira}},
	} {
		t.Log(nom)
		m.veut(400, "demande_invalide", "POST", "/v1/tontines", m.sessionKhady, demande(m.categorie(change)))
	}
	for cle, valeur := range map[string]any{"nom": " ", "image": "../x", "couleur": "rouge", "categories": []corps{}, "id": uuid.Nil} {
		d := demande(m.categorie(nil))
		d[cle] = valeur
		m.veut(400, "demande_invalide", "POST", "/v1/tontines", m.sessionKhady, d)
	}
	m.veut(400, "demande_invalide", "POST", "/v1/tontines", m.sessionKhady, demande(m.categorie(nil), m.categorie(nil)))
	m.veut(409, "date_passee", "POST", "/v1/tontines", m.sessionKhady, demande(m.categorie(corps{"debut": m.jour(-1)})))
	m.veut(401, "session_inconnue", "POST", "/v1/tontines", "", demande(m.categorie(nil)))
	if n := m.compter(`SELECT count(*) FROM tontines`); n != 1 {
		t.Fatal(n)
	}
}

func TestOnNInscritQueLesPersonnesDeSesTontines(t *testing.T) {
	m := nouveauMonde(t)
	ndeye := m.id(`INSERT INTO users (phone) VALUES ('+221775550199')`)
	thies, ndeyeAThies := m.nouvelleTontine(ndeye, "Ndèye")
	// Khady est simple membre à Thiès : elle ne peut pas y prendre des personnes.
	m.id(`INSERT INTO members (tontine_id, user_id, first_name) VALUES ($1, $2, 'Khady')`, thies, m.compte)
	noms := func() (liste []string) {
		for _, p := range m.veut(200, "", "GET", "/v1/connaissances", m.sessionKhady, nil)["personnes"].([]any) {
			liste = append(liste, p.(corps)["prenom"].(string))
		}
		return
	}
	if n := noms(); !slices.Equal(n, []string{"Sira"}) {
		t.Fatal(n)
	}
	for _, p := range []uuid.UUID{ndeyeAThies, uuid.New(), m.khady} {
		m.veut(409, "membre_introuvable", "POST", "/v1/tontines", m.sessionKhady, demande(m.categorie(corps{"personnes": []uuid.UUID{p}})))
	}
	// Dans la nouvelle tontine aussi, Sira ne paraît qu'une fois.
	d := demande(m.categorie(nil))
	m.veut(201, "", "POST", "/v1/tontines", m.sessionKhady, d)
	if n := noms(); !slices.Equal(n, []string{"Sira"}) {
		t.Fatal(n)
	}
	var autre uuid.UUID
	if err := m.db.QueryRow(t.Context(), `SELECT id FROM members WHERE tontine_id = $1 AND first_name = 'Sira'`, d["id"]).Scan(&autre); err != nil {
		t.Fatal(err)
	}
	m.veut(400, "demande_invalide", "POST", "/v1/tontines", m.sessionKhady,
		demande(m.categorie(corps{"personnes": []uuid.UUID{m.sira, autre}})))
}

func TestNomEtRegleDitsALaVoix(t *testing.T) {
	m := nouveauMonde(t)
	d := demande(m.categorie(corps{"genre": "custom", "regle_son": sonDEssai}))
	d["nom"], d["nom_son"] = "", sonDEssai
	m.veut(201, "", "POST", "/v1/tontines", m.sessionKhady, d)
	r := m.regles(d["id"], m.sessionKhady)
	regle := r["categories"].([]any)[0].(corps)
	if r["nom"] != nil || regle["genre"] != "custom" {
		t.Fatal(r)
	}
	for _, son := range []any{r["nom_son"], regle["regle_son"]} {
		m.veut(200, "", "GET", "/v1/tontines/"+chemin(d["id"])+"/sons/"+son.(string), m.sessionKhady, nil)
		// Ni par une autre tontine, ni par quelqu'un d'extérieur.
		m.veut(404, "introuvable", "GET", "/v1/tontines/"+m.tontine.String()+"/sons/"+son.(string), m.sessionKhady, nil)
	}
	sira := m.entrer(uuid.New(), m.inviter(m.sira)["jeton"])
	m.veut(403, "interdit", "GET", "/v1/tontines/"+chemin(d["id"])+"/sons/"+r["nom_son"].(string), sira, nil)

	// Une création refusée ne laisse aucun son derrière elle.
	avant := m.sons()
	d = demande(m.categorie(corps{"nom_son": sonDEssai, "personnes": []uuid.UUID{uuid.New()}}))
	m.veut(409, "membre_introuvable", "POST", "/v1/tontines", m.sessionKhady, d)
	if n := m.sons(); n != avant || n != 2 {
		t.Fatal(n)
	}
}

func (m *monde) sons() (n int) {
	m.t.Helper()
	fichiers, err := os.ReadDir(m.medias)
	if err != nil {
		m.t.Fatal(err)
	}
	for _, f := range fichiers {
		if strings.HasPrefix(f.Name(), "voix-") {
			n++
		}
	}
	return n
}
