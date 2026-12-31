package api

import (
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"os"
	"regexp"
	"strings"

	"github.com/google/uuid"

	"github.com/Buhaha2525/sama_naat/serveur/internal/entree"
)

var (
	sixChiffres    = regexp.MustCompile(`^[0-9]{6}$`)
	quatreChiffres = regexp.MustCompile(`^[0-9]{4}$`)
)

func (s *serveur) routesEntree(mux *http.ServeMux) {
	mux.HandleFunc("POST /v1/entree", s.ouvrirEntree)
	mux.HandleFunc("POST /v1/entree/sms", s.envoyerSMS)
	mux.HandleFunc("POST /v1/entree/code", s.verifierSMS)
	mux.HandleFunc("GET /v1/entree/photo", s.mediaDeLaFiche("photo"))
	mux.HandleFunc("GET /v1/entree/prenom", s.mediaDeLaFiche("prenom"))
	mux.HandleFunc("POST /v1/entree/fin", s.terminerEntree)

	mux.HandleFunc("GET /v1/moi", s.avecSession(s.moi))
	mux.HandleFunc("POST /v1/moi/blocage", s.avecSession(s.bloquerCeTelephone))
	mux.HandleFunc("GET /v1/tontines/{id}/membres", s.avecSession(s.avecID(s.membres)))
	mux.HandleFunc("GET /v1/membres/{id}/photo", s.avecSession(s.avecID(s.photoDuMembre)))
	mux.HandleFunc("GET /v1/membres/{id}/invitation", s.avecSession(s.avecID(s.etatInvitation)))
	mux.HandleFunc("POST /v1/membres/{id}/invitation", s.avecSession(s.avecID(s.inviter)))
	mux.HandleFunc("POST /v1/membres/{id}/blocage", s.avecSession(s.avecID(s.bloquerMembre)))
}

// echec répond à un refus prévu, ou cache une panne derrière erreur_interne.
func (s *serveur) echec(w http.ResponseWriter, r *http.Request, err error) {
	var refus *entree.Refus
	if !errors.As(err, &refus) {
		s.journal.Error("échec", "demande", w.Header().Get("X-Request-Id"), "erreur", err)
		s.erreur(w, r, http.StatusInternalServerError, "erreur_interne")
		return
	}
	if refus.Statut >= 500 {
		s.journal.Error("échec", "demande", w.Header().Get("X-Request-Id"), "erreur", err)
	}
	s.json(w, refus.Statut, reponseErreur{
		Code: refus.Code, Demande: w.Header().Get("X-Request-Id"), Reste: refus.Reste, AttendreS: refus.AttendreS,
	})
}

// lire décode le corps ; répond elle-même si la demande est mal formée.
func (s *serveur) lire(w http.ResponseWriter, r *http.Request, v any) bool {
	if err := json.NewDecoder(r.Body).Decode(v); err != nil {
		s.erreur(w, r, http.StatusBadRequest, "demande_invalide")
		return false
	}
	return true
}

func porteur(r *http.Request) string {
	jeton, ok := strings.CutPrefix(r.Header.Get("Authorization"), "Bearer ")
	if !ok {
		return ""
	}
	return jeton
}

func (s *serveur) ouvrirEntree(w http.ResponseWriter, r *http.Request) {
	var d struct {
		Installation uuid.UUID `json:"installation"`
		Jeton        string    `json:"jeton"`
		Code         string    `json:"code"`
	}
	if !s.lire(w, r, &d) {
		return
	}
	// Un QR code ou un code de 6 chiffres, pas les deux.
	if d.Installation == uuid.Nil || (d.Jeton == "") == (d.Code == "") ||
		(d.Code != "" && !sixChiffres.MatchString(d.Code)) {
		s.erreur(w, r, http.StatusBadRequest, "demande_invalide")
		return
	}
	o, err := s.entree.Ouvrir(r.Context(), d.Installation, d.Jeton, d.Code)
	if err != nil {
		s.echec(w, r, err)
		return
	}
	s.json(w, http.StatusOK, o)
}

func (s *serveur) envoyerSMS(w http.ResponseWriter, r *http.Request) {
	var d struct {
		Numero string `json:"numero"`
	}
	if !s.lire(w, r, &d) {
		return
	}
	fin, err := s.entree.EnvoyerSMS(r.Context(), porteur(r), d.Numero)
	if err != nil {
		s.echec(w, r, err)
		return
	}
	s.json(w, http.StatusOK, map[string]string{"numero_fin": fin})
}

func (s *serveur) verifierSMS(w http.ResponseWriter, r *http.Request) {
	var d struct {
		Code string `json:"code"`
	}
	if !s.lire(w, r, &d) {
		return
	}
	if !quatreChiffres.MatchString(d.Code) {
		s.erreur(w, r, http.StatusBadRequest, "demande_invalide")
		return
	}
	f, err := s.entree.VerifierSMS(r.Context(), porteur(r), d.Code)
	if err != nil {
		s.echec(w, r, err)
		return
	}
	s.json(w, http.StatusOK, f)
}

func (s *serveur) mediaDeLaFiche(lequel string) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		m, err := s.entree.MediaDeLaFiche(r.Context(), porteur(r), lequel)
		if err != nil {
			s.echec(w, r, err)
			return
		}
		s.envoyerMedia(w, r, m)
	}
}

func (s *serveur) envoyerMedia(w http.ResponseWriter, r *http.Request, m entree.Media) {
	// OpenInRoot empêche une clé comme « ../../etc/passwd » de sortir du dossier.
	f, err := os.OpenInRoot(s.dossierMedias, m.Cle)
	if err != nil {
		s.journal.Error("fichier absent", "cle", m.Cle, "erreur", err)
		s.erreur(w, r, http.StatusNotFound, "introuvable")
		return
	}
	defer f.Close()
	w.Header().Set("Content-Type", m.Type)
	w.WriteHeader(http.StatusOK)
	if _, err := io.Copy(w, f); err != nil {
		s.journal.Warn("fichier non envoyé", "erreur", err)
	}
}

func (s *serveur) terminerEntree(w http.ResponseWriter, r *http.Request) {
	var d struct {
		Reponse      string `json:"reponse"`
		Langue       string `json:"langue"`
		Plateforme   string `json:"plateforme"`
		TexteVersion string `json:"texte_version"`
	}
	if !s.lire(w, r, &d) {
		return
	}
	reponse := d.Reponse == entree.Accepte || d.Reponse == entree.Refuse || d.Reponse == entree.PasMoi
	langue := d.Langue == "wo" || d.Langue == "fr"
	plateforme := d.Plateforme == "android" || d.Plateforme == "ios"
	if !reponse || !langue || !plateforme || d.TexteVersion == "" || len(d.TexteVersion) > 40 {
		s.erreur(w, r, http.StatusBadRequest, "demande_invalide")
		return
	}
	session, err := s.entree.Terminer(r.Context(), porteur(r), entree.Fin{
		Reponse: d.Reponse, Langue: d.Langue, Plateforme: d.Plateforme, TexteVersion: d.TexteVersion,
	})
	if err != nil {
		s.echec(w, r, err)
		return
	}
	s.json(w, http.StatusOK, map[string]string{"session": session})
}

func (s *serveur) avecSession(suite func(http.ResponseWriter, *http.Request, entree.Session)) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		ses, err := s.entree.Reconnaitre(r.Context(), porteur(r))
		if err != nil {
			s.echec(w, r, err)
			return
		}
		suite(w, r, ses)
	}
}

func (s *serveur) moi(w http.ResponseWriter, r *http.Request, ses entree.Session) {
	liste, err := s.entree.Tontines(r.Context(), ses)
	if err != nil {
		s.echec(w, r, err)
		return
	}
	s.json(w, http.StatusOK, map[string]any{"utilisateur": ses.Utilisateur, "langue": ses.Langue, "tontines": liste})
}

func (s *serveur) bloquerCeTelephone(w http.ResponseWriter, r *http.Request, ses entree.Session) {
	if err := s.entree.BloquerCeTelephone(r.Context(), ses); err != nil {
		s.echec(w, r, err)
		return
	}
	s.json(w, http.StatusOK, map[string]string{"statut": "ok"})
}

// avecID lit l'identifiant du chemin. Un identifiant mal formé n'existe pas.
func (s *serveur) avecID(suite func(http.ResponseWriter, *http.Request, entree.Session, uuid.UUID)) func(http.ResponseWriter, *http.Request, entree.Session) {
	return func(w http.ResponseWriter, r *http.Request, ses entree.Session) {
		id, err := uuid.Parse(r.PathValue("id"))
		if err != nil {
			s.erreur(w, r, http.StatusNotFound, "introuvable")
			return
		}
		suite(w, r, ses, id)
	}
}

func (s *serveur) membres(w http.ResponseWriter, r *http.Request, ses entree.Session, tontine uuid.UUID) {
	liste, err := s.entree.Membres(r.Context(), ses.Utilisateur, tontine)
	if err != nil {
		s.echec(w, r, err)
		return
	}
	s.json(w, http.StatusOK, map[string]any{"membres": liste})
}

func (s *serveur) photoDuMembre(w http.ResponseWriter, r *http.Request, ses entree.Session, membre uuid.UUID) {
	m, err := s.entree.PhotoDuMembre(r.Context(), ses.Utilisateur, membre)
	if err != nil {
		s.echec(w, r, err)
		return
	}
	s.envoyerMedia(w, r, m)
}

func (s *serveur) etatInvitation(w http.ResponseWriter, r *http.Request, ses entree.Session, membre uuid.UUID) {
	etat, err := s.entree.EtatInvitation(r.Context(), ses.Utilisateur, membre)
	if err != nil {
		s.echec(w, r, err)
		return
	}
	s.json(w, http.StatusOK, map[string]string{"etat": etat})
}

func (s *serveur) inviter(w http.ResponseWriter, r *http.Request, ses entree.Session, membre uuid.UUID) {
	inv, err := s.entree.Inviter(r.Context(), &ses.Utilisateur, membre)
	if err != nil {
		s.echec(w, r, err)
		return
	}
	s.json(w, http.StatusCreated, inv)
}

func (s *serveur) bloquerMembre(w http.ResponseWriter, r *http.Request, ses entree.Session, membre uuid.UUID) {
	n, err := s.entree.BloquerMembre(r.Context(), ses.Utilisateur, membre)
	if err != nil {
		s.echec(w, r, err)
		return
	}
	s.json(w, http.StatusOK, map[string]int64{"telephones_bloques": n})
}
