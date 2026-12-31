package droits

import (
	"slices"
	"testing"
)

func TestChaqueRoleASesActions(t *testing.T) {
	for _, c := range []struct {
		roles   []string
		actions []Action
	}{
		{nil, []Action{}},
		{[]string{Membre}, []Action{}},
		{[]string{Tresorier}, []Action{VoirMembres, Encaisser, Remettre}},
		{[]string{Gerant}, []Action{VoirMembres, AjouterMembre, Inviter, BloquerTelephone, Repartir, ChangerEtat}},
		{[]string{Gestionnaire}, []Action{VoirMembres, AjouterMembre, Inviter}},
		{[]string{Admin}, []Action{VoirMembres, BloquerTelephone}},
		{[]string{Gerant, Tresorier}, []Action{VoirMembres, AjouterMembre, Inviter, BloquerTelephone, Encaisser, Remettre, Repartir, ChangerEtat}},
	} {
		if p := Pour(c.roles); !slices.Equal(p, c.actions) {
			t.Errorf("%v : %v, attendu %v", c.roles, p, c.actions)
		}
	}
	if r := Roles("inconnue"); len(r) != 0 {
		t.Errorf("action inconnue permise à %v", r)
	}
}
