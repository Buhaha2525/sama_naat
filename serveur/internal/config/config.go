// Package config lit la configuration du serveur dans l'environnement.
package config

import (
	"errors"
	"os"
)

type Config struct {
	Adresse     string
	DatabaseURL string
	// SMSMode : vide (aucun envoi) ou « simule » (écrit dans le journal).
	SMSMode string
	// SMSSignatureAndroid : 11 caractères qui permettent à Android de lire le SMS.
	SMSSignatureAndroid string
	// DossierMedias : photos et voix des membres, jamais servi directement.
	DossierMedias string
}

func Lire() (Config, error) {
	c := Config{
		Adresse: os.Getenv("ADRESSE"), DatabaseURL: os.Getenv("DATABASE_URL"),
		SMSMode: os.Getenv("SMS_MODE"), SMSSignatureAndroid: os.Getenv("SMS_SIGNATURE_ANDROID"),
		DossierMedias: os.Getenv("DOSSIER_MEDIAS"),
	}
	if c.Adresse == "" {
		c.Adresse = ":8080"
	}
	if c.DossierMedias == "" {
		c.DossierMedias = "medias"
	}
	if c.DatabaseURL == "" {
		return Config{}, errors.New("DATABASE_URL est obligatoire")
	}
	return c, nil
}
