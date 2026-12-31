// Package api expose le serveur en REST / JSON.
package api

import (
	"context"
	"encoding/json"
	"log/slog"
	"net/http"
	"runtime/debug"
	"time"

	"github.com/google/uuid"

	"github.com/Buhaha2525/sama_naat/serveur/internal/entree"
)

// tailleMaxCorps limite une requête JSON. Les photos passeront par le stockage de fichiers.
const tailleMaxCorps = 1 << 20

// tailleMaxCreation : une nouvelle tontine arrive avec ses noms et ses règles dits
// à la voix.
const tailleMaxCreation = 4 << 20

// Base est ce dont l'API a besoin pour savoir si PostgreSQL répond.
type Base interface {
	Ping(ctx context.Context) error
}

type serveur struct {
	base          Base
	entree        *entree.Service
	dossierMedias string
	version       string
	journal       *slog.Logger
	now           func() time.Time
}

// Nouvelle construit l'API complète, protections comprises.
func Nouvelle(base Base, entree *entree.Service, dossierMedias, version string, journal *slog.Logger) http.Handler {
	s := &serveur{
		base: base, entree: entree, dossierMedias: dossierMedias,
		version: version, journal: journal, now: time.Now,
	}
	mux := http.NewServeMux()
	mux.HandleFunc("GET /vivant", s.vivant)
	mux.HandleFunc("GET /pret", s.pret)
	mux.HandleFunc("GET /v1/etat", s.etat)
	s.routesEntree(mux)
	s.routesRoles(mux)
	s.routesTontines(mux)
	mux.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		s.erreur(w, r, http.StatusNotFound, "introuvable")
	})
	return s.proteger(mux)
}

// vivant : le programme tourne, même si la base est en panne.
func (s *serveur) vivant(w http.ResponseWriter, _ *http.Request) {
	s.json(w, http.StatusOK, map[string]string{"statut": "ok"})
}

// pret : le serveur peut recevoir des demandes.
func (s *serveur) pret(w http.ResponseWriter, r *http.Request) {
	ctx, annuler := context.WithTimeout(r.Context(), 2*time.Second)
	defer annuler()
	if err := s.base.Ping(ctx); err != nil {
		s.journal.Error("base injoignable", "erreur", err)
		s.erreur(w, r, http.StatusServiceUnavailable, "base_injoignable")
		return
	}
	s.json(w, http.StatusOK, map[string]string{"statut": "ok"})
}

type etat struct {
	Version string `json:"version"`
	// HeureUTC permet au téléphone de repérer une horloge mal réglée.
	HeureUTC time.Time `json:"heure_utc"`
	Fuseau   string    `json:"fuseau"`
	Devise   string    `json:"devise"`
}

func (s *serveur) etat(w http.ResponseWriter, _ *http.Request) {
	s.json(w, http.StatusOK, etat{
		Version: s.version, HeureUTC: s.now().UTC(), Fuseau: "Africa/Dakar", Devise: "XOF",
	})
}

// reponseErreur porte un code stable : le téléphone le traduit en image et en voix.
type reponseErreur struct {
	Code    string `json:"code"`
	Demande string `json:"demande"`
	// Reste : essais encore permis après un code faux.
	Reste *int `json:"reste,omitempty"`
	// AttendreS : secondes avant de pouvoir recommencer.
	AttendreS int `json:"attendre_s,omitempty"`
}

func (s *serveur) erreur(w http.ResponseWriter, _ *http.Request, statut int, code string) {
	s.json(w, statut, reponseErreur{Code: code, Demande: w.Header().Get("X-Request-Id")})
}

func (s *serveur) json(w http.ResponseWriter, statut int, v any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(statut)
	if err := json.NewEncoder(w).Encode(v); err != nil {
		s.journal.Warn("réponse non envoyée", "erreur", err)
	}
}

type suiviStatut struct {
	http.ResponseWriter
	statut int
}

func (w *suiviStatut) WriteHeader(statut int) {
	if w.statut == 0 {
		w.statut = statut
	}
	w.ResponseWriter.WriteHeader(statut)
}

// proteger numérote et journalise chaque demande, limite sa taille et rattrape
// les pannes. Le journal ne contient ni corps, ni paramètres, ni adresse IP.
func (s *serveur) proteger(suite http.Handler) http.Handler {
	return http.HandlerFunc(func(rw http.ResponseWriter, r *http.Request) {
		debut := time.Now()
		w := &suiviStatut{ResponseWriter: rw}
		id := uuid.NewString()
		w.Header().Set("X-Request-Id", id)
		w.Header().Set("X-Content-Type-Options", "nosniff")
		w.Header().Set("Cache-Control", "no-store")
		limite := int64(tailleMaxCorps)
		if r.URL.Path == cheminCreation {
			limite = tailleMaxCreation
		}
		r.Body = http.MaxBytesReader(w, r.Body, limite)
		defer func() {
			if p := recover(); p != nil {
				s.journal.Error("panne", "demande", id, "cause", p, "pile", string(debug.Stack()))
				if w.statut == 0 {
					s.erreur(w, r, http.StatusInternalServerError, "erreur_interne")
				}
			}
			s.journal.Info("demande", "demande", id, "methode", r.Method, "chemin", r.URL.Path,
				"statut", w.statut, "duree_ms", time.Since(debut).Milliseconds())
		}()
		suite.ServeHTTP(w, r)
	})
}
