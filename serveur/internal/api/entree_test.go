package api

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"regexp"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/Buhaha2525/sama_naat/serveur/internal/base/basetest"
	"github.com/Buhaha2525/sama_naat/serveur/internal/entree"
)

type smsRecu struct{ numero, code string }

type faussePoste struct {
	recus []smsRecu
	panne error
}

func (p *faussePoste) Envoyer(_ context.Context, numero, texte string) error {
	if p.panne != nil {
		return p.panne
	}
	p.recus = append(p.recus, smsRecu{numero, regexp.MustCompile(`[0-9]{4}`).FindString(texte)})
	return nil
}

func (p *faussePoste) dernier() smsRecu { return p.recus[len(p.recus)-1] }

// monde est une tontine avec Khady, responsable déjà entrée, et Sira, à inviter.
type monde struct {
	t               *testing.T
	db              *pgxpool.Pool
	http            http.Handler
	poste           *faussePoste
	service         *entree.Service
	maintenant      time.Time
	khady, sira     uuid.UUID
	sessionKhady    string
	tontine, compte uuid.UUID
	medias          string
}

const numeroSira = "+221775550177"

func nouveauMonde(t *testing.T) *monde {
	t.Helper()
	t.Parallel()
	m := &monde{t: t, db: basetest.Nouvelle(t), poste: &faussePoste{}, maintenant: time.Now(), medias: t.TempDir()}
	medias := m.medias
	if err := os.WriteFile(filepath.Join(medias, "sira.png"), []byte("image"), 0o600); err != nil {
		t.Fatal(err)
	}
	m.service = entree.Nouveau(m.db, m.poste, "")
	m.service.Now = func() time.Time { return m.maintenant }
	m.http = Nouvelle(m.db, m.service, medias, "test", slog.New(slog.DiscardHandler))

	m.compte = m.id(`INSERT INTO users (phone) VALUES ('+221775550107')`)
	m.tontine, m.khady = m.nouvelleTontine(m.compte, "Khady")
	photo := m.id(`INSERT INTO media_assets (kind, storage_key, mime_type, size_bytes) VALUES ('photo', 'sira.png', 'image/png', 5)`)
	m.sira = m.id(`INSERT INTO members (tontine_id, first_name, phone, photo_id) VALUES ($1, 'Sira', $2, $3)`,
		m.tontine, numeroSira, photo)
	inv, err := m.service.Inviter(t.Context(), nil, m.khady)
	if err != nil {
		t.Fatal(err)
	}
	m.sessionKhady = m.entrer(uuid.New(), inv.Jeton)
	return m
}

func (m *monde) nouvelleTontine(responsable uuid.UUID, prenom string) (tontine, membre uuid.UUID) {
	tontine = m.id(`INSERT INTO tontines (created_by, name, status) VALUES ($1, 'Marché', 'active')`, responsable)
	m.id(`INSERT INTO user_roles (user_id, role_code, tontine_id) VALUES ($1, 'manager', $2)`, responsable, tontine)
	membre = m.id(`INSERT INTO members (tontine_id, user_id, first_name) VALUES ($1, $2, $3)`, tontine, responsable, prenom)
	return
}

func (m *monde) id(sql string, args ...any) (id uuid.UUID) {
	m.t.Helper()
	if err := m.db.QueryRow(m.t.Context(), sql+" RETURNING id", args...).Scan(&id); err != nil {
		m.t.Fatalf("%s : %v", sql, err)
	}
	return id
}

func (m *monde) compter(sql string, args ...any) (n int) {
	m.t.Helper()
	if err := m.db.QueryRow(m.t.Context(), sql, args...).Scan(&n); err != nil {
		m.t.Fatal(err)
	}
	return n
}

type corps = map[string]any

func (m *monde) appel(methode, chemin, porteur string, envoi any) (int, corps) {
	m.t.Helper()
	b, err := json.Marshal(envoi)
	if err != nil {
		m.t.Fatal(err)
	}
	r := httptest.NewRequest(methode, chemin, bytes.NewReader(b))
	r.Header.Set("Authorization", "Bearer "+porteur)
	rec := httptest.NewRecorder()
	m.http.ServeHTTP(rec, r)
	c := corps{}
	_ = json.Unmarshal(rec.Body.Bytes(), &c)
	return rec.Code, c
}

// veut appelle et vérifie le statut, et le code d'erreur s'il est donné.
func (m *monde) veut(statut int, code, methode, chemin, porteur string, envoi any) corps {
	m.t.Helper()
	s, c := m.appel(methode, chemin, porteur, envoi)
	if s != statut || (code != "" && c["code"] != code) {
		m.t.Fatalf("%s %s : attendu %d %s, reçu %d %v", methode, chemin, statut, code, s, c)
	}
	return c
}

func (m *monde) inviter(membre uuid.UUID) corps {
	m.t.Helper()
	return m.veut(201, "", "POST", "/v1/membres/"+membre.String()+"/invitation", m.sessionKhady, nil)
}

func scan(installation uuid.UUID, jeton any) corps {
	return corps{"installation": installation, "jeton": jeton}
}

func fin(reponse string) corps {
	return corps{"reponse": reponse, "langue": "wo", "plateforme": "android", "texte_version": "v1"}
}

func autreCode(code string) string {
	if code == "0000" {
		return "1111"
	}
	return "0000"
}

// verifier scanne et donne le bon code SMS.
func (m *monde) verifier(installation uuid.UUID, jeton any) (entree string) {
	m.t.Helper()
	entree = m.veut(200, "", "POST", "/v1/entree", "", scan(installation, jeton))["entree"].(string)
	m.veut(200, "", "POST", "/v1/entree/sms", entree, corps{})
	m.veut(200, "", "POST", "/v1/entree/code", entree, corps{"code": m.poste.dernier().code})
	return entree
}

func (m *monde) entrer(installation uuid.UUID, jeton any) (session string) {
	m.t.Helper()
	return m.veut(200, "", "POST", "/v1/entree/fin", m.verifier(installation, jeton), fin("accepte"))["session"].(string)
}

func TestUnMembreEntreEtRetrouveSaFiche(t *testing.T) {
	m := nouveauMonde(t)
	inv := m.inviter(m.sira)
	tel := uuid.New()

	o := m.veut(200, "", "POST", "/v1/entree", "", scan(tel, inv["jeton"]))
	if o["numero_fin"] != "0177" || len(o) != 2 {
		t.Fatalf("avant le SMS, rien de plus que la fin du numéro : %v", o)
	}
	e := o["entree"].(string)
	m.veut(404, "introuvable", "GET", "/v1/entree/photo", e, nil)
	m.veut(409, "sms_pas_verifie", "POST", "/v1/entree/fin", e, fin("accepte"))
	m.veut(409, "sms_pas_demande", "POST", "/v1/entree/code", e, corps{"code": "0000"})

	// Un numéro envoyé par le téléphone ne remplace pas celui de la fiche.
	m.veut(200, "", "POST", "/v1/entree/sms", e, corps{"numero": "+221770000000"})
	if m.poste.dernier().numero != numeroSira {
		t.Fatal(m.poste.dernier())
	}
	f := m.veut(200, "", "POST", "/v1/entree/code", e, corps{"code": m.poste.dernier().code})
	if f["prenom"] != "Sira" || f["photo"] != true || f["tontine"] != "Marché" || f["responsable"] != "Khady" {
		t.Fatal(f)
	}
	if s, _ := m.appel("GET", "/v1/entree/photo", e, nil); s != 200 {
		t.Fatal("photo", s)
	}

	session := m.veut(200, "", "POST", "/v1/entree/fin", e, fin("accepte"))["session"].(string)
	moi := m.veut(200, "", "GET", "/v1/moi", session, nil)
	if l := moi["tontines"].([]any); moi["langue"] != "wo" || len(l) != 1 || l[0].(corps)["membre"] != m.sira.String() {
		t.Fatal(moi)
	}
	if m.compter(`SELECT count(*) FROM consents WHERE member_id = $1 AND accepted AND language = 'wo' AND text_version = 'v1'`, m.sira) != 1 {
		t.Fatal("consentement non conservé")
	}

	// Réponse perdue en route : la même demande redonne une session, sans second compte.
	encore := m.veut(200, "", "POST", "/v1/entree/fin", e, fin("accepte"))["session"].(string)
	m.veut(200, "", "GET", "/v1/moi", encore, nil)
	if m.compter(`SELECT count(*) FROM devices d JOIN members m USING (user_id) WHERE m.id = $1`, m.sira) != 1 {
		t.Fatal("deux téléphones pour une seule entrée")
	}
}

func TestQRCodeExpireOuDejaUtilise(t *testing.T) {
	m := nouveauMonde(t)
	m.veut(404, "invitation_inconnue", "POST", "/v1/entree", "", scan(uuid.New(), "faux"))

	// Valable jusqu'à la dernière seconde, puis refusé.
	expire := m.inviter(m.sira)
	m.maintenant = m.maintenant.Add(entree.DureeInvitation)
	m.veut(410, "invitation_expiree", "POST", "/v1/entree", "", scan(uuid.New(), expire["jeton"]))
	m.veut(410, "invitation_expiree", "POST", "/v1/entree", "", corps{"installation": uuid.New(), "code": expire["code"]})

	// Un nouveau QR code annule le précédent.
	remplace := m.inviter(m.sira)
	inv := m.inviter(m.sira)
	m.veut(410, "invitation_expiree", "POST", "/v1/entree", "", scan(uuid.New(), remplace["jeton"]))

	m.maintenant = m.maintenant.Add(entree.DureeInvitation - time.Second)
	tel := uuid.New()
	m.veut(200, "", "POST", "/v1/entree", "", scan(tel, inv["jeton"]))
	// Un autre téléphone ne peut pas prendre une entrée commencée.
	m.veut(409, "invitation_utilisee", "POST", "/v1/entree", "", scan(uuid.New(), inv["jeton"]))
	// Le même peut rescanner, puis entre une seule fois.
	m.entrer(tel, inv["jeton"])
	m.veut(409, "invitation_utilisee", "POST", "/v1/entree", "", scan(tel, inv["jeton"]))
	m.veut(409, "invitation_utilisee", "POST", "/v1/entree", "", corps{"installation": tel, "code": inv["code"]})
}

func TestUneEntreeCommenceeFinitParExpirer(t *testing.T) {
	m := nouveauMonde(t)
	e := m.verifier(uuid.New(), m.inviter(m.sira)["jeton"])
	m.maintenant = m.maintenant.Add(10 * time.Minute)
	m.veut(410, "invitation_expiree", "POST", "/v1/entree/fin", e, fin("accepte"))
}

func TestCinqCodesDuResponsableFauxBloquentCeTelephone(t *testing.T) {
	m := nouveauMonde(t)
	inv := m.inviter(m.sira)
	bon, tel := inv["code"].(string), uuid.New()
	faux := "000000"
	if bon == faux {
		faux = "111111"
	}
	essai := func(code string) corps { return corps{"installation": tel, "code": code} }
	for reste := 4; reste > 0; reste-- {
		if c := m.veut(422, "code_faux", "POST", "/v1/entree", "", essai(faux)); c["reste"] != float64(reste) {
			t.Fatal(c)
		}
	}
	m.veut(429, "acces_bloque", "POST", "/v1/entree", "", essai(faux))
	m.veut(429, "acces_bloque", "POST", "/v1/entree", "", essai(bon))

	// Un autre téléphone n'est pas touché, et le QR code marche toujours.
	m.veut(422, "code_faux", "POST", "/v1/entree", "", corps{"installation": uuid.New(), "code": faux})
	m.veut(200, "", "POST", "/v1/entree", "", scan(tel, inv["jeton"]))

	// Après une heure, le téléphone peut réessayer.
	m.maintenant = m.maintenant.Add(time.Hour)
	m.veut(422, "code_faux", "POST", "/v1/entree", "", essai(faux))
}

func TestMentirSurSonTelephoneNeDonnePasDEssaisSansFin(t *testing.T) {
	m := nouveauMonde(t)
	for range 100 {
		m.id(`INSERT INTO entry_failures (installation_id, failed_at) VALUES (gen_random_uuid(), $1)`, m.maintenant)
	}
	m.veut(429, "acces_bloque", "POST", "/v1/entree", "", corps{"installation": uuid.New(), "code": "123456"})
}

func TestCinqCodesSMSFauxBloquentLEntree(t *testing.T) {
	m := nouveauMonde(t)
	inv, tel := m.inviter(m.sira), uuid.New()
	e := m.veut(200, "", "POST", "/v1/entree", "", scan(tel, inv["jeton"]))["entree"].(string)
	m.veut(200, "", "POST", "/v1/entree/sms", e, corps{})
	bon := m.poste.dernier().code
	for range 4 {
		m.veut(422, "code_faux", "POST", "/v1/entree/code", e, corps{"code": autreCode(bon)})
	}
	m.veut(429, "acces_bloque", "POST", "/v1/entree/code", e, corps{"code": autreCode(bon)})
	m.veut(429, "acces_bloque", "POST", "/v1/entree/code", e, corps{"code": bon})
	m.veut(429, "acces_bloque", "POST", "/v1/entree/fin", e, fin("accepte"))
	m.veut(409, "invitation_utilisee", "POST", "/v1/entree", "", scan(tel, inv["jeton"]))
	// Le responsable rétablit l'accès.
	m.entrer(tel, m.inviter(m.sira)["jeton"])
}

func TestLesSMSSontLimites(t *testing.T) {
	m := nouveauMonde(t)
	e := m.veut(200, "", "POST", "/v1/entree", "", scan(uuid.New(), m.inviter(m.sira)["jeton"]))["entree"].(string)

	m.poste.panne = errors.New("réseau de l'opérateur coupé")
	m.veut(502, "sms_non_envoye", "POST", "/v1/entree/sms", e, corps{})
	m.poste.panne = nil
	for range 3 {
		m.veut(200, "", "POST", "/v1/entree/sms", e, corps{})
		if c := m.veut(429, "", "POST", "/v1/entree/sms", e, corps{}); c["code"] != "sms_trop_tot" || c["attendre_s"] == nil {
			t.Fatal(c)
		}
		m.maintenant = m.maintenant.Add(time.Minute)
	}
	m.veut(429, "sms_trop_nombreux", "POST", "/v1/entree/sms", e, corps{})
}

func TestFicheSansNumero(t *testing.T) {
	m := nouveauMonde(t)
	awa := m.id(`INSERT INTO members (tontine_id, first_name) VALUES ($1, 'Awa')`, m.tontine)
	inv := m.inviter(awa)
	if _, code := inv["code"]; code {
		t.Fatal("sans numéro, un code deviné permettrait d'entrer à la place du membre")
	}
	o := m.veut(200, "", "POST", "/v1/entree", "", scan(uuid.New(), inv["jeton"]))
	e := o["entree"].(string)
	m.veut(422, "numero_invalide", "POST", "/v1/entree/sms", e, corps{})
	m.veut(422, "numero_invalide", "POST", "/v1/entree/sms", e, corps{"numero": "775550142"})
	// Le numéro d'un autre membre de la tontine ne donne pas une deuxième fiche.
	m.veut(200, "", "POST", "/v1/entree/sms", e, corps{"numero": "+221775550107"})
	m.veut(200, "", "POST", "/v1/entree/code", e, corps{"code": m.poste.dernier().code})
	m.veut(409, "deja_membre", "POST", "/v1/entree/fin", e, fin("accepte"))
}

func TestPasMoiOuRefusNeCreentAucunCompte(t *testing.T) {
	m := nouveauMonde(t)
	for reponse, consentements := range map[string]int{"pas_moi": 0, "refuse": 1} {
		avant := m.compter(`SELECT count(*) FROM consents WHERE NOT accepted`)
		inv := m.inviter(m.sira)
		e := m.verifier(uuid.New(), inv["jeton"])
		if c := m.veut(200, "", "POST", "/v1/entree/fin", e, fin(reponse)); c["session"] != "" {
			t.Fatal(c)
		}
		m.veut(409, "invitation_utilisee", "POST", "/v1/entree/fin", e, fin("accepte"))
		if n := m.compter(`SELECT count(*) FROM consents WHERE NOT accepted`) - avant; n != consentements {
			t.Fatalf("%s : %d consentements", reponse, n)
		}
	}
	if m.compter(`SELECT count(*) FROM users WHERE phone = $1`, numeroSira) != 0 {
		t.Fatal("compte créé")
	}
}

func TestTelephonePerduPuisRetrouve(t *testing.T) {
	m := nouveauMonde(t)
	perdu := m.entrer(uuid.New(), m.inviter(m.sira)["jeton"])
	blocage := "/v1/membres/" + m.sira.String() + "/blocage"

	m.veut(403, "interdit", "POST", blocage, perdu, nil) // un simple membre ne bloque personne
	if c := m.veut(200, "", "POST", blocage, m.sessionKhady, nil); c["telephones_bloques"] != 1.0 {
		t.Fatal(c)
	}
	m.veut(401, "session_bloquee", "GET", "/v1/moi", perdu, nil)

	// Même si la fiche est changée, le SMS part au numéro du compte.
	if _, err := m.db.Exec(t.Context(), `UPDATE members SET phone = '+221770000009' WHERE id = $1`, m.sira); err != nil {
		t.Fatal(err)
	}
	nouveau := m.entrer(uuid.New(), m.inviter(m.sira)["jeton"])
	if m.poste.dernier().numero != numeroSira {
		t.Fatal(m.poste.dernier())
	}
	m.veut(200, "", "GET", "/v1/moi", nouveau, nil)
	if m.compter(`SELECT count(*) FROM users WHERE phone = $1`, numeroSira) != 1 {
		t.Fatal("le compte doit être le même")
	}

	// Changer de téléphone sans blocage ferme aussi l'ancien.
	encore := m.entrer(uuid.New(), m.inviter(m.sira)["jeton"])
	m.veut(401, "session_bloquee", "GET", "/v1/moi", nouveau, nil)
	m.veut(200, "", "GET", "/v1/moi", encore, nil)
}

func TestCinqCodesSecretsFauxFermentLeTelephone(t *testing.T) {
	m := nouveauMonde(t)
	session := m.entrer(uuid.New(), m.inviter(m.sira)["jeton"])
	m.veut(200, "", "POST", "/v1/moi/blocage", session, nil)
	m.veut(401, "session_bloquee", "GET", "/v1/moi", session, nil)
}

func TestSeulLeResponsableDeLaTontineInvite(t *testing.T) {
	m := nouveauMonde(t)
	chemin := "/v1/membres/" + m.sira.String() + "/invitation"
	m.veut(401, "session_inconnue", "POST", chemin, "", nil)
	m.veut(404, "introuvable", "POST", "/v1/membres/"+uuid.NewString()+"/invitation", m.sessionKhady, nil)

	autre := m.id(`INSERT INTO users (phone) VALUES ('+221775550199')`)
	_, gerant := m.nouvelleTontine(autre, "Ndèye")
	inv, err := m.service.Inviter(t.Context(), nil, gerant)
	if err != nil {
		t.Fatal(err)
	}
	m.veut(403, "interdit", "POST", chemin, m.entrer(uuid.New(), inv.Jeton), nil)
}

func TestLeGerantSuitUneInvitation(t *testing.T) {
	m := nouveauMonde(t)
	chemin := "/v1/membres/" + m.sira.String() + "/invitation"
	etat := func(veut string) {
		t.Helper()
		if e := m.veut(200, "", "GET", chemin, m.sessionKhady, nil)["etat"]; e != veut {
			t.Fatalf("état %v, attendu %s", e, veut)
		}
	}
	entre := func(veut bool) {
		t.Helper()
		liste := m.veut(200, "", "GET", "/v1/tontines/"+m.tontine.String()+"/membres", m.sessionKhady, nil)["membres"].([]any)
		if len(liste) != 2 {
			t.Fatalf("membres : %v", liste)
		}
		khady, sira := liste[0].(corps), liste[1].(corps)
		if khady["moi"] != true || sira["moi"] != false || sira["prenom"] != "Sira" ||
			sira["numero_fin"] != "0177" || sira["photo"] != true || sira["entre"] != veut {
			t.Fatalf("membres : %v", liste)
		}
	}
	etat("perimee") // jamais invitée
	entre(false)

	inv := m.inviter(m.sira)
	if inv["duree_s"] != 600.0 {
		t.Fatalf("durée : %v", inv["duree_s"])
	}
	etat("attente")
	e := m.verifier(uuid.New(), inv["jeton"])
	etat("scannee")
	m.veut(200, "", "POST", "/v1/entree/fin", e, fin("accepte"))
	etat("entree")
	entre(true)

	m.veut(200, "", "POST", "/v1/membres/"+m.sira.String()+"/blocage", m.sessionKhady, nil)
	entre(false)
	m.maintenant = m.maintenant.Add(time.Second)
	m.inviter(m.sira)
	etat("attente")
	m.maintenant = m.maintenant.Add(entree.DureeInvitation)
	etat("perimee")
}

func TestUnSimpleMembreNeGerePersonne(t *testing.T) {
	m := nouveauMonde(t)
	sira := m.entrer(uuid.New(), m.inviter(m.sira)["jeton"])
	m.veut(200, "", "GET", "/v1/membres/"+m.sira.String()+"/photo", m.sessionKhady, nil)
	m.veut(404, "introuvable", "GET", "/v1/membres/"+m.khady.String()+"/photo", m.sessionKhady, nil)
	for _, c := range [][2]string{
		{"GET", "/v1/tontines/" + m.tontine.String() + "/membres"},
		{"GET", "/v1/membres/" + m.khady.String() + "/photo"},
		{"GET", "/v1/membres/" + m.khady.String() + "/invitation"},
		{"POST", "/v1/membres/" + m.khady.String() + "/invitation"},
		{"POST", "/v1/membres/" + m.khady.String() + "/blocage"},
	} {
		m.veut(403, "interdit", c[0], c[1], sira, nil)
		m.veut(401, "session_inconnue", c[0], c[1], "", nil)
	}
	// Un gestionnaire invite, mais ne bloque pas.
	compte := m.id(`UPDATE members SET updated_at = now() WHERE id = $1`, m.sira)
	m.id(`INSERT INTO user_roles (user_id, role_code, tontine_id) SELECT user_id, 'delegate', tontine_id FROM members WHERE id = $1`, compte)
	m.veut(201, "", "POST", "/v1/membres/"+m.khady.String()+"/invitation", sira, nil)
	m.veut(403, "interdit", "POST", "/v1/membres/"+m.khady.String()+"/blocage", sira, nil)
}

func TestDemandesMalFormees(t *testing.T) {
	m := nouveauMonde(t)
	for _, c := range []corps{
		{}, scan(uuid.Nil, "x"), {"installation": uuid.New()},
		{"installation": uuid.New(), "code": "12"}, {"installation": uuid.New(), "code": "123456", "jeton": "x"},
	} {
		m.veut(400, "demande_invalide", "POST", "/v1/entree", "", c)
	}
	m.veut(401, "entree_inconnue", "POST", "/v1/entree/sms", "faux", corps{})
	m.veut(400, "demande_invalide", "POST", "/v1/entree/fin", "faux", corps{"reponse": "oui"})
}
