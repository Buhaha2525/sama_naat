// Package droits dit qui peut faire quoi dans une tontine. C'est le seul endroit
// où cette liste existe : le serveur la vérifie à chaque demande, et le téléphone
// reçoit les droits de la personne pour ne montrer que les boutons utiles.
package droits

import "slices"

// Codes de la table roles. Un rôle vaut pour une seule tontine, sauf Admin.
const (
	Membre       = "member"
	Tresorier    = "treasurer"
	Gerant       = "manager"
	Gestionnaire = "delegate"
	Admin        = "admin"
)

// Action est un code stable, compris par le téléphone.
type Action string

const (
	VoirMembres      Action = "voir_membres"
	AjouterMembre    Action = "ajouter_membre"
	Inviter          Action = "inviter"
	BloquerTelephone Action = "bloquer_telephone"
	Encaisser        Action = "encaisser"
	Remettre         Action = "remettre"
	Repartir         Action = "repartir"
	// ChangerEtat : démarrer, mettre en pause ou terminer la tontine.
	ChangerEtat Action = "changer_etat"
)

type regle struct {
	action Action
	roles  []string
}

// Le gérant n'encaisse pas : celui qui décide n'est pas celui qui tient la caisse.
// S'il fait les deux, il reçoit aussi le rôle de trésorier. L'administrateur
// consulte et bloque un téléphone perdu, sans agir à la place du gérant.
var regles = []regle{
	{VoirMembres, []string{Gerant, Gestionnaire, Tresorier, Admin}},
	{AjouterMembre, []string{Gerant, Gestionnaire}},
	{Inviter, []string{Gerant, Gestionnaire}},
	{BloquerTelephone, []string{Gerant, Admin}},
	{Encaisser, []string{Tresorier}},
	{Remettre, []string{Tresorier}},
	{Repartir, []string{Gerant}},
	{ChangerEtat, []string{Gerant}},
}

// Roles rend les rôles qui permettent une action. Une action inconnue n'est
// permise à personne.
func Roles(a Action) []string {
	for _, r := range regles {
		if r.action == a {
			return slices.Clone(r.roles)
		}
	}
	return []string{}
}

// Pour rend les actions permises avec ces rôles. Un simple membre n'en a aucune :
// il voit seulement ce qui le concerne.
func Pour(roles []string) []Action {
	permises := []Action{}
	for _, r := range regles {
		if slices.ContainsFunc(r.roles, func(role string) bool { return slices.Contains(roles, role) }) {
			permises = append(permises, r.action)
		}
	}
	return permises
}
