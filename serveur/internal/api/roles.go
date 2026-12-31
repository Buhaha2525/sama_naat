package api

import (
	"net/http"

	"github.com/google/uuid"

	"github.com/Buhaha2525/sama_naat/serveur/internal/droits"
	"github.com/Buhaha2525/sama_naat/serveur/internal/entree"
)

func (s *serveur) routesRoles(mux *http.ServeMux) {
	mux.HandleFunc("GET /v1/tontines/{id}/participation", s.avecSession(s.avecID(s.participation)))

	// Le droit est déjà vérifié ; l'action viendra avec sa carte.
	mux.HandleFunc("POST /v1/tontines/{id}/membres", s.reservee(droits.AjouterMembre)) // US-05
	mux.HandleFunc("POST /v1/tontines/{id}/paiements", s.reservee(droits.Encaisser))   // US-09
	mux.HandleFunc("POST /v1/tontines/{id}/repartitions", s.reservee(droits.Repartir)) // US-13
	mux.HandleFunc("POST /v1/tontines/{id}/remises", s.reservee(droits.Remettre))      // US-14
}

// avecDroit refuse avant toute lecture du corps si la personne n'a pas le droit
// d'agir dans la tontine du chemin.
func (s *serveur) avecDroit(action droits.Action,
	suite func(http.ResponseWriter, *http.Request, entree.Session, uuid.UUID)) http.HandlerFunc {
	return s.avecSession(s.avecID(func(w http.ResponseWriter, r *http.Request, ses entree.Session, tontine uuid.UUID) {
		if err := s.entree.Autoriser(r.Context(), ses.Utilisateur, tontine, action); err != nil {
			s.echec(w, r, err)
			return
		}
		suite(w, r, ses, tontine)
	}))
}

func (s *serveur) reservee(action droits.Action) http.HandlerFunc {
	return s.avecDroit(action, func(w http.ResponseWriter, r *http.Request, _ entree.Session, _ uuid.UUID) {
		s.erreur(w, r, http.StatusNotImplemented, "pas_encore_disponible")
	})
}

func (s *serveur) participation(w http.ResponseWriter, r *http.Request, ses entree.Session, tontine uuid.UUID) {
	liste, err := s.entree.Participations(r.Context(), ses.Utilisateur, tontine)
	if err != nil {
		s.echec(w, r, err)
		return
	}
	s.json(w, http.StatusOK, map[string]any{"categories": liste})
}
