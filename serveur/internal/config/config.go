// Package config lit la configuration du serveur dans l'environnement.
package config

import (
	"errors"
	"os"
)

type Config struct {
	Adresse     string
	DatabaseURL string
}

func Lire() (Config, error) {
	c := Config{Adresse: os.Getenv("ADRESSE"), DatabaseURL: os.Getenv("DATABASE_URL")}
	if c.Adresse == "" {
		c.Adresse = ":8080"
	}
	if c.DatabaseURL == "" {
		return Config{}, errors.New("DATABASE_URL est obligatoire")
	}
	return c, nil
}
