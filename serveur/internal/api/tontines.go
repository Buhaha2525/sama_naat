package api

import (
	"net/http"
	"os"
	"path/filepath"

	"github.com/google/uuid"

	"github.com/Buhaha2525/sama_naat/serveur/internal/droits"
	"github.com/Buhaha2525/sama_naat/serveur/internal/entree"
)

const cheminCreation = "/v1/tontines"

func (s *serveur) routesTontines(mux *http.ServeMux) {
	// Toute personne entrée dans l'application peut créer une tontine : elle en
	// devient le gérant. L'US-07 ajoutera la validation des gérants.
	mux.HandleFunc("POST "+cheminCreation, s.avecSession(s.creerTontine))
	mux.HandleFunc("GET /v1/connaissances", s.avecSession(s.connaissances))
	mux.HandleFunc("GET /v1/tontines/{id}/regles", s.avecSession(s.avecID(s.regles)))
	mux.HandleFunc("GET /v1/tontines/{id}/sons/{son}", s.avecSession(s.avecID(s.son)))
	mux.HandleFunc("POST /v1/tontines/{id}/etat", s.avecDroit(droits.ChangerEtat, s.changerEtat))
}

func (s *serveur) creerTontine(w http.ResponseWriter, r *http.Request, ses entree.Session) {
	var n entree.NouvelleTontine
	if !s.lire(w, r, &n) {
		return
	}
	ecrits := []string{}
	etat, err := s.entree.CreerTontine(r.Context(), ses, n, func(son []byte) (string, error) {
		cle := "voix-" + uuid.NewString() + ".m4a"
		chemin := filepath.Join(s.dossierMedias, cle)
		ecrits = append(ecrits, chemin)
		return cle, os.WriteFile(chemin, son, 0o600)
	})
	if err != nil {
		// Rien n'est en base : ces sons ne serviraient à personne.
		for _, chemin := range ecrits {
			if err := os.Remove(chemin); err != nil && !os.IsNotExist(err) {
				s.journal.Warn("son non effacé", "erreur", err)
			}
		}
		s.echec(w, r, err)
		return
	}
	s.json(w, http.StatusCreated, map[string]any{"tontine": n.ID, "etat": etat})
}

func (s *serveur) connaissances(w http.ResponseWriter, r *http.Request, ses entree.Session) {
	liste, err := s.entree.Connaissances(r.Context(), ses)
	if err != nil {
		s.echec(w, r, err)
		return
	}
	s.json(w, http.StatusOK, map[string]any{"personnes": liste})
}

func (s *serveur) regles(w http.ResponseWriter, r *http.Request, ses entree.Session, tontine uuid.UUID) {
	regles, err := s.entree.Regles(r.Context(), ses.Utilisateur, tontine)
	if err != nil {
		s.echec(w, r, err)
		return
	}
	s.json(w, http.StatusOK, regles)
}

func (s *serveur) son(w http.ResponseWriter, r *http.Request, ses entree.Session, tontine uuid.UUID) {
	id, err := uuid.Parse(r.PathValue("son"))
	if err != nil {
		s.erreur(w, r, http.StatusNotFound, "introuvable")
		return
	}
	m, err := s.entree.SonDeLaTontine(r.Context(), ses.Utilisateur, tontine, id)
	if err != nil {
		s.echec(w, r, err)
		return
	}
	s.envoyerMedia(w, r, m)
}

func (s *serveur) changerEtat(w http.ResponseWriter, r *http.Request, ses entree.Session, tontine uuid.UUID) {
	var d struct {
		Etat string `json:"etat"`
	}
	if !s.lire(w, r, &d) {
		return
	}
	if err := s.entree.ChangerEtat(r.Context(), ses, tontine, d.Etat); err != nil {
		s.echec(w, r, err)
		return
	}
	s.json(w, http.StatusOK, map[string]string{"etat": d.Etat})
}
