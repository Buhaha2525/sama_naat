package entree

import (
	"context"
	"errors"
	"net/http"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/Buhaha2525/sama_naat/serveur/internal/base/requetes"
	"github.com/Buhaha2525/sama_naat/serveur/internal/fcfa"
)

// paiementsMontres limite l'historique de « Ma participation ».
const paiementsMontres = 20

// États d'une cotisation et d'un paiement, vus par le membre.
const (
	APayer          = "a_payer"
	Paye            = "paye"
	PasEncoreValide = "en_attente"
	Conteste        = "conteste"
	Annule          = "annule"
)

// Cotisation est celle du moment, pour une catégorie.
type Cotisation struct {
	Montant fcfa.Montant `json:"montant"`
	Paye    fcfa.Montant `json:"paye"`
	// Le est un jour de Dakar, AAAA-MM-JJ.
	Le   string `json:"le"`
	Tour *int32 `json:"tour,omitempty"`
	Etat string `json:"etat"`
}

// MonTour est la part que la personne reçoit. Il manque tant que le gérant n'a
// pas validé de répartition pour elle.
type MonTour struct {
	Numero  int32        `json:"numero"`
	Le      string       `json:"le"`
	Montant fcfa.Montant `json:"montant"`
	Recu    bool         `json:"recu"`
}

type Paiement struct {
	ID      uuid.UUID    `json:"id"`
	Montant fcfa.Montant `json:"montant"`
	Moyen   string       `json:"moyen"`
	Etat    string       `json:"etat"`
	Le      time.Time    `json:"le"`
	// Par : prénom de celui qui a reçu l'argent.
	Par string `json:"par,omitempty"`
}

// Participation est ce que la personne donne et reçoit dans une catégorie.
type Participation struct {
	Categorie uuid.UUID `json:"categorie"`
	// Genre : turns, savings, event ou aid.
	Genre      string       `json:"genre"`
	Nom        string       `json:"nom,omitempty"`
	Cotisation *Cotisation  `json:"cotisation,omitempty"`
	Tour       *MonTour     `json:"tour,omitempty"`
	TotalPaye  fcfa.Montant `json:"total_paye"`
	Paiements  []Paiement   `json:"paiements"`
}

// Participations rend « Ma participation ». Le gérant y a droit comme les autres,
// et personne n'y voit celle d'un autre.
func (s *Service) Participations(ctx context.Context, personne, tontine uuid.UUID) ([]Participation, error) {
	q := requetes.New(s.pool)
	membre, err := q.IsActiveMember(ctx, requetes.IsActiveMemberParams{TontineID: tontine, UserID: personne})
	if err != nil {
		return nil, err
	}
	if !membre {
		return nil, refus(http.StatusForbidden, "interdit")
	}
	categories, err := q.ListMyCategories(ctx, requetes.ListMyCategoriesParams{TontineID: tontine, UserID: personne})
	if err != nil {
		return nil, err
	}
	liste := make([]Participation, 0, len(categories))
	for _, c := range categories {
		p := Participation{Categorie: c.CategoryID, Genre: c.Kind, Nom: texte(c.Name), Paiements: []Paiement{}}
		cotisations, err := q.ListMyContributions(ctx, c.CategoryMemberID)
		if err != nil {
			return nil, err
		}
		p.Cotisation = duMoment(cotisations, s.Now())

		tour, err := q.GetMyTurn(ctx, c.CategoryMemberID)
		if err == nil {
			p.Tour = &MonTour{
				Numero: tour.Number, Le: tour.DueOn.Time.Format(time.DateOnly), Montant: tour.Amount, Recu: tour.Received,
			}
		} else if !errors.Is(err, pgx.ErrNoRows) {
			return nil, err
		}

		paiements, err := q.ListMyPayments(ctx, c.CategoryMemberID)
		if err != nil {
			return nil, err
		}
		for _, l := range paiements {
			v := Paiement{ID: l.ID, Montant: l.Amount - l.Removed, Moyen: l.Method, Etat: Paye, Le: l.CollectedAt.UTC(), Par: l.Collector}
			switch {
			case v.Montant <= 0:
				v.Montant, v.Etat = l.Amount, Annule
			case l.Status == "pending":
				v.Etat = PasEncoreValide
			case l.Status == "disputed":
				v.Etat = Conteste
			default:
				p.TotalPaye += v.Montant
			}
			if len(p.Paiements) < paiementsMontres {
				p.Paiements = append(p.Paiements, v)
			}
		}
		liste = append(liste, p)
	}
	return liste, nil
}

// duMoment choisit la cotisation à montrer : la plus ancienne échue et non réglée,
// sinon la prochaine, sinon la dernière. Les lignes sont dans l'ordre des dates.
func duMoment(lignes []requetes.ListMyContributionsRow, now time.Time) *Cotisation {
	// Dakar est à l'heure UTC toute l'année.
	aujourdhui := now.UTC().Truncate(24 * time.Hour)
	var choisie *requetes.ListMyContributionsRow
	for i := range lignes {
		l := &lignes[i]
		choisie = l
		if !l.DueOn.Time.Before(aujourdhui) || l.Paid < l.AmountDue {
			break
		}
	}
	if choisie == nil {
		return nil
	}
	c := &Cotisation{
		Montant: choisie.AmountDue, Paye: choisie.Paid, Le: choisie.DueOn.Time.Format(time.DateOnly),
		Tour: choisie.TurnNumber, Etat: APayer,
	}
	if choisie.Paid >= choisie.AmountDue {
		c.Etat = Paye
	}
	return c
}
