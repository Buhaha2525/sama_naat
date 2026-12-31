package api

import (
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

type fausseBase struct{ err error }

func (b fausseBase) Ping(context.Context) error { return b.err }

func appeler(t *testing.T, base Base, methode, chemin string) (*http.Response, map[string]any) {
	t.Helper()
	rec := httptest.NewRecorder()
	Nouvelle(base, nil, "", "test", slog.New(slog.DiscardHandler)).
		ServeHTTP(rec, httptest.NewRequest(methode, chemin, nil))
	var corps map[string]any
	if strings.HasPrefix(rec.Header().Get("Content-Type"), "application/json") {
		if err := json.Unmarshal(rec.Body.Bytes(), &corps); err != nil {
			t.Fatal(err)
		}
	}
	return rec.Result(), corps
}

func TestEtatDonneLHeureUTC(t *testing.T) {
	rep, corps := appeler(t, fausseBase{}, "GET", "/v1/etat")
	if rep.StatusCode != 200 || corps["devise"] != "XOF" || corps["fuseau"] != "Africa/Dakar" {
		t.Fatalf("%d %v", rep.StatusCode, corps)
	}
	h, err := time.Parse(time.RFC3339, corps["heure_utc"].(string))
	if err != nil || !strings.HasSuffix(corps["heure_utc"].(string), "Z") || time.Since(h).Abs() > time.Minute {
		t.Fatalf("heure_utc = %v (%v)", corps["heure_utc"], err)
	}
}

func TestPretSuitLaBase(t *testing.T) {
	if rep, _ := appeler(t, fausseBase{}, "GET", "/pret"); rep.StatusCode != 200 {
		t.Fatal(rep.StatusCode)
	}
	panne := fausseBase{errors.New("mot de passe secret")}
	rep, corps := appeler(t, panne, "GET", "/pret")
	if rep.StatusCode != 503 || corps["code"] != "base_injoignable" || len(corps) != 2 {
		t.Fatalf("%d %v", rep.StatusCode, corps)
	}
	if rep, _ := appeler(t, panne, "GET", "/vivant"); rep.StatusCode != 200 {
		t.Fatal("/vivant ne doit pas dépendre de la base")
	}
}

func TestCheminInconnuRepondEnJSON(t *testing.T) {
	rep, corps := appeler(t, fausseBase{}, "GET", "/v1/rien")
	if rep.StatusCode != 404 || corps["code"] != "introuvable" || corps["demande"] != rep.Header.Get("X-Request-Id") {
		t.Fatalf("%d %v", rep.StatusCode, corps)
	}
}

func TestUnePanneNeFaitPasTomberLeServeur(t *testing.T) {
	s := &serveur{journal: slog.New(slog.DiscardHandler)}
	rec := httptest.NewRecorder()
	s.proteger(http.HandlerFunc(func(http.ResponseWriter, *http.Request) { panic("aïe") })).
		ServeHTTP(rec, httptest.NewRequest("GET", "/", nil))
	if rec.Code != 500 || strings.Contains(rec.Body.String(), "aïe") {
		t.Fatalf("%d %s", rec.Code, rec.Body)
	}
}
