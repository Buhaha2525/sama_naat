// Package sms envoie les codes par SMS.
//
// Aucun fournisseur n'est choisi : en développement, le SMS est écrit dans le
// journal. Un vrai fournisseur sera un autre Envoyeur.
package sms

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
)

// Envoyeur envoie un texte à un numéro au format international.
type Envoyeur interface {
	Envoyer(ctx context.Context, numero, texte string) error
}

// Simule écrit le SMS dans le journal au lieu de l'envoyer. Jamais en production :
// le journal contiendrait les codes et les numéros.
type Simule struct{ Journal *slog.Logger }

func (s Simule) Envoyer(_ context.Context, numero, texte string) error {
	s.Journal.Warn("SMS SIMULÉ, non envoyé", "numero", numero, "texte", texte)
	return nil
}

// Absent refuse tout envoi, tant qu'aucun fournisseur n'est réglé.
type Absent struct{}

func (Absent) Envoyer(context.Context, string, string) error {
	return errors.New("aucun fournisseur de SMS : voir SMS_MODE")
}

// Choisir lit SMS_MODE.
func Choisir(mode string, journal *slog.Logger) (Envoyeur, error) {
	switch mode {
	case "":
		return Absent{}, nil
	case "simule":
		return Simule{journal}, nil
	default:
		return nil, fmt.Errorf("SMS_MODE inconnu : %q (vide ou simule)", mode)
	}
}
