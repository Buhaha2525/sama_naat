// Commande api : le serveur de l'application.
//
//	api servir    répond aux téléphones (par défaut)
//	api migrer    met la base à jour, puis s'arrête
//	api sante     vérifie le serveur local, pour Docker
//	api inviter   affiche le QR code d'entrée d'un membre
//	api demo      crée une tontine d'essai et ses QR codes
package main

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"net"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/Buhaha2525/sama_naat/serveur/internal/api"
	"github.com/Buhaha2525/sama_naat/serveur/internal/base"
	"github.com/Buhaha2525/sama_naat/serveur/internal/config"
	"github.com/Buhaha2525/sama_naat/serveur/internal/entree"
	"github.com/Buhaha2525/sama_naat/serveur/internal/sms"
)

// version est remplacée à la compilation.
var version = "dev"

func main() {
	journal := slog.New(slog.NewJSONHandler(os.Stdout, nil))
	ctx, arreter := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer arreter()

	commande := "servir"
	if len(os.Args) > 1 {
		commande = os.Args[1]
	}
	if err := executer(ctx, commande, journal); err != nil {
		journal.Error("arrêt", "commande", commande, "erreur", err)
		os.Exit(1)
	}
}

func executer(ctx context.Context, commande string, journal *slog.Logger) error {
	cfg, err := config.Lire()
	if err != nil {
		return err
	}
	switch commande {
	case "servir":
		return servir(ctx, cfg, journal)
	case "migrer":
		return migrer(ctx, cfg, journal)
	case "sante":
		return sante(ctx, cfg)
	case "inviter":
		return inviter(ctx, cfg, os.Args[2:])
	case "demo":
		return demo(ctx, cfg, journal)
	default:
		return fmt.Errorf("commande inconnue : %s (servir, migrer, sante, inviter ou demo)", commande)
	}
}

func servir(ctx context.Context, cfg config.Config, journal *slog.Logger) error {
	envoyeur, err := sms.Choisir(cfg.SMSMode, journal)
	if err != nil {
		return err
	}
	pool, err := base.Ouvrir(ctx, cfg.DatabaseURL)
	if err != nil {
		return err
	}
	defer pool.Close()

	srv := &http.Server{
		Addr:              cfg.Adresse,
		Handler:           api.Nouvelle(pool, entree.Nouveau(pool, envoyeur, cfg.SMSSignatureAndroid), cfg.DossierMedias, version, journal),
		ReadHeaderTimeout: 5 * time.Second,
		// Larges : un téléphone sur un réseau lent doit pouvoir finir.
		ReadTimeout:  60 * time.Second,
		WriteTimeout: 60 * time.Second,
		IdleTimeout:  2 * time.Minute,
	}
	fini := make(chan error, 1)
	go func() { fini <- srv.ListenAndServe() }()
	journal.Info("serveur démarré", "adresse", cfg.Adresse, "version", version)

	select {
	case err := <-fini:
		return err
	case <-ctx.Done():
	}
	journal.Info("arrêt demandé, fin des demandes en cours")
	delai, annuler := context.WithTimeout(context.Background(), 20*time.Second)
	defer annuler()
	if err := srv.Shutdown(delai); err != nil {
		return err
	}
	if err := <-fini; !errors.Is(err, http.ErrServerClosed) {
		return err
	}
	return nil
}

func migrer(ctx context.Context, cfg config.Config, journal *slog.Logger) error {
	pool, err := base.Ouvrir(ctx, cfg.DatabaseURL)
	if err != nil {
		return err
	}
	defer pool.Close()
	m, err := base.Migrations(pool)
	if err != nil {
		return err
	}
	faites, err := m.Up(ctx)
	if err != nil {
		return err
	}
	for _, r := range faites {
		journal.Info("migration appliquée", "fichier", r.Source.Path)
	}
	journal.Info("base à jour", "nouvelles", len(faites))
	return nil
}

func sante(ctx context.Context, cfg config.Config) error {
	_, port, err := net.SplitHostPort(cfg.Adresse)
	if err != nil {
		return err
	}
	ctx, annuler := context.WithTimeout(ctx, 3*time.Second)
	defer annuler()
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, "http://127.0.0.1:"+port+"/pret", nil)
	if err != nil {
		return err
	}
	rep, err := http.DefaultClient.Do(req)
	if err != nil {
		return err
	}
	defer rep.Body.Close()
	if rep.StatusCode != http.StatusOK {
		return fmt.Errorf("le serveur répond %d", rep.StatusCode)
	}
	return nil
}
