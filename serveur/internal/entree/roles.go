package entree

import (
	"context"
	"net/http"

	"github.com/google/uuid"

	"github.com/Buhaha2525/sama_naat/serveur/internal/base/requetes"
	"github.com/Buhaha2525/sama_naat/serveur/internal/droits"
)

// autoriser refuse si la personne n'a pas, dans cette tontine, un rôle qui permet
// l'action. Être gérant d'une autre tontine ne donne rien ici.
func autoriser(ctx context.Context, q *requetes.Queries, personne, tontine uuid.UUID, action droits.Action) error {
	ok, err := q.HasRole(ctx, requetes.HasRoleParams{
		UserID: personne, Roles: droits.Roles(action), TontineID: tontine,
	})
	if err == nil && !ok {
		err = refus(http.StatusForbidden, "interdit")
	}
	return err
}

// Autoriser vérifie un droit avant une action de l'API.
func (s *Service) Autoriser(ctx context.Context, personne, tontine uuid.UUID, action droits.Action) error {
	return autoriser(ctx, requetes.New(s.pool), personne, tontine, action)
}

// Tontine est une ligne de « Mes tontines ».
type Tontine struct {
	Tontine uuid.UUID `json:"tontine"`
	Nom     string    `json:"nom,omitempty"`
	// Etat : draft, active, suspended ou finished.
	Etat    string `json:"etat"`
	Image   string `json:"image,omitempty"`
	Couleur string `json:"couleur,omitempty"`
	// Membre manque si la personne a un rôle sans cotiser elle-même.
	Membre *uuid.UUID `json:"membre,omitempty"`
	Prenom string     `json:"prenom,omitempty"`
	Photo  bool       `json:"photo"`
	// Roles : vide pour un simple membre.
	Roles   []string        `json:"roles"`
	Droits  []droits.Action `json:"droits"`
	Gerant  string          `json:"gerant,omitempty"`
	Membres int64           `json:"membres"`
}

// Tontines liste les tontines de la personne, avec ses rôles et ses droits dans chacune.
func (s *Service) Tontines(ctx context.Context, ses Session) ([]Tontine, error) {
	q, now := requetes.New(s.pool), s.Now()
	if err := q.TouchDevice(ctx, requetes.TouchDeviceParams{ID: ses.Appareil, LastSeenAt: &now}); err != nil {
		return nil, err
	}
	lignes, err := q.ListMyTontines(ctx, ses.Utilisateur)
	if err != nil {
		return nil, err
	}
	liste := make([]Tontine, 0, len(lignes))
	for _, l := range lignes {
		liste = append(liste, Tontine{
			Tontine: l.TontineID, Nom: texte(l.TontineName), Etat: l.Status,
			Image: texte(l.Icon), Couleur: texte(l.Color), Membre: l.MemberID, Prenom: texte(l.FirstName),
			Photo: l.HasPhoto, Roles: l.Roles, Droits: droits.Pour(l.Roles), Gerant: l.ManagerName, Membres: l.MemberCount,
		})
	}
	return liste, nil
}
