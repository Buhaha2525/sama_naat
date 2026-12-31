package entree

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/json"
	"errors"
	"net/http"
	"regexp"
	"slices"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgtype"

	"github.com/Buhaha2525/sama_naat/serveur/internal/base/requetes"
	"github.com/Buhaha2525/sama_naat/serveur/internal/droits"
	"github.com/Buhaha2525/sama_naat/serveur/internal/fcfa"
)

// États d'une tontine.
const (
	Brouillon = "draft"
	Active    = "active"
	Suspendue = "suspended"
	Terminee  = "finished"
)

// Limites d'une nouvelle tontine. Le téléphone a les mêmes.
const (
	categoriesMax   = 5
	membresMax      = 500
	nomMax          = 60
	regleMax        = 500
	montantMax      = fcfa.Montant(10_000_000)
	intervalleMax   = 365
	sonMax          = 400 << 10
	debutAuPlusTard = 366 * 24 * time.Hour
	// membresPourDemarrer : une tontine à une seule personne reste en brouillon.
	membresPourDemarrer = 2
	typeSon             = "audio/mp4"
)

var (
	formatImage   = regexp.MustCompile(`^[a-z]{1,20}$`)
	formatCouleur = regexp.MustCompile(`^#[0-9A-F]{6}$`)
	frequences    = []string{"daily", "weekly", "biweekly", "monthly", "custom"}
	durees        = []int16{3, 6, 12}
)

// NouvelleTontine est la demande du téléphone. ID est créé par lui : la même
// demande envoyée deux fois ne crée qu'une tontine.
type NouvelleTontine struct {
	ID      uuid.UUID `json:"id"`
	Nom     string    `json:"nom"`
	NomSon  []byte    `json:"nom_son"`
	Image   string    `json:"image"`
	Couleur string    `json:"couleur"`
	// Demarrer rend la tontine active ; sinon elle reste en brouillon.
	Demarrer   bool                `json:"demarrer"`
	Categories []NouvelleCategorie `json:"categories"`
}

// NouvelleCategorie a ses propres membres, son montant, son calendrier et sa caisse.
type NouvelleCategorie struct {
	// Genre : turns, savings, event, aid ou custom.
	Genre  string `json:"genre"`
	Nom    string `json:"nom"`
	NomSon []byte `json:"nom_son"`
	// DureeMois : temps où l'argent est gardé, pour savings et event seulement.
	DureeMois *int16 `json:"duree_mois"`
	// Regle et RegleSon : pour custom seulement, l'un des deux au moins.
	Regle          string       `json:"regle"`
	RegleSon       []byte       `json:"regle_son"`
	Montant        fcfa.Montant `json:"montant"`
	Frequence      string       `json:"frequence"`
	IntervalleJour *int16       `json:"intervalle_jours"`
	// Debut est un jour de Dakar, AAAA-MM-JJ.
	Debut string `json:"debut"`
	// Moi : le gérant cotise aussi dans cette catégorie.
	Moi bool `json:"moi"`
	// Personnes : identifiants donnés par Connaissances.
	Personnes []uuid.UUID `json:"personnes"`

	debut time.Time
}

func invalide() *Refus { return refus(http.StatusBadRequest, "demande_invalide") }

func sonValide(son []byte) bool {
	// Un fichier MP4 porte « ftyp » après la taille de son premier bloc.
	return len(son) == 0 || (len(son) <= sonMax && len(son) > 8 && bytes.Equal(son[4:8], []byte("ftyp")))
}

func texteValide(s string, max int) bool {
	return utf8.RuneCountInString(s) <= max && !strings.ContainsRune(s, 0)
}

// verifier contrôle toute la demande avant d'écrire quoi que ce soit.
func (n *NouvelleTontine) verifier(aujourdhui time.Time) error {
	n.Nom = strings.TrimSpace(n.Nom)
	if n.ID == uuid.Nil || (n.Nom == "" && len(n.NomSon) == 0) || !texteValide(n.Nom, nomMax) ||
		!sonValide(n.NomSon) || !formatImage.MatchString(n.Image) || !formatCouleur.MatchString(n.Couleur) ||
		len(n.Categories) == 0 || len(n.Categories) > categoriesMax {
		return invalide()
	}
	for i := range n.Categories {
		c := &n.Categories[i]
		c.Nom, c.Regle = strings.TrimSpace(c.Nom), strings.TrimSpace(c.Regle)
		// Deux catégories sans nom ne se distinguent pas.
		if len(n.Categories) > 1 && c.Nom == "" && len(c.NomSon) == 0 {
			return invalide()
		}
		garde := c.Genre == "savings" || c.Genre == "event"
		libre := c.Genre == "custom"
		if !(garde || libre || c.Genre == "turns" || c.Genre == "aid") ||
			garde != (c.DureeMois != nil) || (garde && !slices.Contains(durees, *c.DureeMois)) ||
			libre != (c.Regle != "" || len(c.RegleSon) > 0) ||
			!texteValide(c.Nom, nomMax) || !texteValide(c.Regle, regleMax) ||
			!sonValide(c.NomSon) || !sonValide(c.RegleSon) {
			return invalide()
		}
		if c.Montant <= 0 || c.Montant > montantMax || !slices.Contains(frequences, c.Frequence) ||
			(c.Frequence == "custom") != (c.IntervalleJour != nil) ||
			(c.IntervalleJour != nil && (*c.IntervalleJour < 1 || *c.IntervalleJour > intervalleMax)) {
			return invalide()
		}
		var err error
		if c.debut, err = time.Parse(time.DateOnly, c.Debut); err != nil || c.debut.Sub(aujourdhui) > debutAuPlusTard {
			return invalide()
		}
		// Un brouillon gardé longtemps sur le téléphone : la date est à choisir de nouveau.
		if c.debut.Before(aujourdhui) {
			return refus(http.StatusConflict, "date_passee")
		}
		if len(c.Personnes) > membresMax {
			return invalide()
		}
		vues := map[uuid.UUID]bool{}
		for _, p := range c.Personnes {
			if vues[p] {
				return invalide()
			}
			vues[p] = true
		}
		if n.Demarrer && c.nombre() < membresPourDemarrer {
			return refus(http.StatusConflict, "pas_assez_de_membres")
		}
	}
	return nil
}

func (c *NouvelleCategorie) nombre() int {
	if c.Moi {
		return len(c.Personnes) + 1
	}
	return len(c.Personnes)
}

// finDeDuree ajoute des mois sans déborder : le 31 août plus six mois donne le
// dernier jour de février.
func finDeDuree(debut time.Time, mois int) time.Time {
	premier := time.Date(debut.Year(), debut.Month()+time.Month(mois), 1, 0, 0, 0, 0, time.UTC)
	dernier := premier.AddDate(0, 1, -1).Day()
	return premier.AddDate(0, 0, min(debut.Day(), dernier)-1)
}

func jourSQL(t time.Time) pgtype.Date { return pgtype.Date{Time: t, Valid: true} }

func vide(s string) *string {
	if s == "" {
		return nil
	}
	return &s
}

// aujourdhui : Dakar est à l'heure UTC toute l'année.
func (s *Service) aujourdhui() time.Time { return s.Now().UTC().Truncate(24 * time.Hour) }

// Personne est quelqu'un que le gérant connaît déjà par une de ses tontines.
type Personne struct {
	// ID est celui de sa fiche : la photo se demande par /v1/membres/{id}/photo.
	ID        uuid.UUID `json:"id"`
	Prenom    string    `json:"prenom"`
	NumeroFin string    `json:"numero_fin,omitempty"`
	Photo     bool      `json:"photo"`
}

// Connaissances liste les personnes à proposer dans une nouvelle tontine.
func (s *Service) Connaissances(ctx context.Context, ses Session) ([]Personne, error) {
	lignes, err := requetes.New(s.pool).ListKnownPeople(ctx, requetes.ListKnownPeopleParams{
		UserID: ses.Utilisateur, Roles: droits.Roles(droits.AjouterMembre),
	})
	if err != nil {
		return nil, err
	}
	liste := make([]Personne, 0, len(lignes))
	for _, l := range lignes {
		p := Personne{ID: l.ID, Prenom: texte(l.FirstName), Photo: l.HasPhoto}
		if n := texte(l.Phone); len(n) > 4 {
			p.NumeroFin = n[len(n)-4:]
		}
		liste = append(liste, p)
	}
	return liste, nil
}

// CreerTontine enregistre toute la tontine d'un coup, ou rien. Celui qui la crée
// en devient le gérant. garder écrit un son dans le stockage et rend sa clé.
func (s *Service) CreerTontine(ctx context.Context, ses Session, n NouvelleTontine,
	garder func([]byte) (string, error)) (etat string, err error) {
	demande, err := json.Marshal(n)
	if err != nil {
		return "", err
	}
	empreinteDemande := sha256.Sum256(demande)
	moi := ses.Utilisateur
	err = s.transaction(ctx, func(q *requetes.Queries) error {
		// Avant tout contrôle : une demande déjà reçue réussit encore le lendemain.
		if deja, err := q.GetTontineCreation(ctx, n.ID); err == nil {
			if deja.CreatedBy != moi || !bytes.Equal(deja.CreationHash, empreinteDemande[:]) {
				return refus(http.StatusConflict, "deja_creee")
			}
			etat = deja.Status
			return nil
		} else if !errors.Is(err, pgx.ErrNoRows) {
			return err
		}
		if err := n.verifier(s.aujourdhui()); err != nil {
			return err
		}
		personnes, err := s.personnes(ctx, q, moi, n)
		if err != nil {
			return err
		}
		son := func(contenu []byte) (*uuid.UUID, error) {
			if len(contenu) == 0 {
				return nil, nil
			}
			cle, err := garder(contenu)
			if err != nil {
				return nil, err
			}
			id, err := q.InsertMedia(ctx, requetes.InsertMediaParams{
				Kind: "audio", StorageKey: cle, MimeType: typeSon, SizeBytes: int32(len(contenu)), CreatedBy: &moi,
			})
			return &id, err
		}
		etat = Brouillon
		if n.Demarrer {
			etat = Active
		}
		nomSon, err := son(n.NomSon)
		if err != nil {
			return err
		}
		lignes, err := q.InsertTontine(ctx, requetes.InsertTontineParams{
			ID: n.ID, CreatedBy: moi, Name: vide(n.Nom), NameAudioID: nomSon, Icon: &n.Image, Color: &n.Couleur,
			Status: etat, CreationHash: empreinteDemande[:],
		})
		if err != nil {
			return err
		}
		if lignes == 0 {
			// Le même envoi est arrivé deux fois en même temps : tout annuler ici,
			// le téléphone recommence et trouve l'autre.
			return errors.New("tontine créée en même temps par une autre demande")
		}
		if err := q.InsertRole(ctx, requetes.InsertRoleParams{UserID: moi, RoleCode: droits.Gerant, TontineID: &n.ID}); err != nil {
			return err
		}
		profil, err := q.GetMyProfile(ctx, moi)
		if err != nil {
			return err
		}
		// Le gérant a toujours une fiche, même s'il ne cotise pas : son prénom
		// paraît dans les règles.
		maFiche, err := q.InsertMember(ctx, requetes.InsertMemberParams{
			TontineID: n.ID, UserID: &moi, FirstName: profil.FirstName, FirstNameAudioID: profil.FirstNameAudioID,
			PhotoID: profil.PhotoID, Phone: profil.Phone, Language: profil.Language,
		})
		if err != nil {
			return err
		}
		fiches := make(map[uuid.UUID]uuid.UUID, len(personnes))
		for _, p := range personnes {
			if fiches[p.ID], err = q.InsertMember(ctx, requetes.InsertMemberParams{
				TontineID: n.ID, UserID: p.UserID, FirstName: p.FirstName, FirstNameAudioID: p.FirstNameAudioID,
				PhotoID: p.PhotoID, Phone: p.Phone, Language: p.Language,
			}); err != nil {
				return err
			}
		}
		genres := make([]string, 0, len(n.Categories))
		for _, c := range n.Categories {
			genres = append(genres, c.Genre)
			nomSon, err := son(c.NomSon)
			if err != nil {
				return err
			}
			regleSon, err := son(c.RegleSon)
			if err != nil {
				return err
			}
			id, err := q.InsertCategory(ctx, requetes.InsertCategoryParams{
				TontineID: n.ID, Kind: c.Genre, Name: vide(c.Nom), NameAudioID: nomSon,
			})
			if err != nil {
				return err
			}
			if err := q.InsertCategoryRule(ctx, requetes.InsertCategoryRuleParams{
				CategoryID: id, Kind: c.Genre, DurationMonths: c.DureeMois, RuleText: vide(c.Regle),
				RuleAudioID: regleSon, ChosenBy: moi, ChosenAt: s.Now(),
			}); err != nil {
				return err
			}
			calendrier := requetes.InsertScheduleParams{
				CategoryID: id, Amount: c.Montant, Frequency: c.Frequence, IntervalDays: c.IntervalleJour,
				StartsOn: jourSQL(c.debut), CreatedBy: moi,
			}
			if c.DureeMois != nil {
				calendrier.EndsOn = jourSQL(finDeDuree(c.debut, int(*c.DureeMois)))
			}
			if err := q.InsertSchedule(ctx, calendrier); err != nil {
				return err
			}
			if err := q.InsertCashRegister(ctx, id); err != nil {
				return err
			}
			inscrits := make([]uuid.UUID, 0, c.nombre())
			if c.Moi {
				inscrits = append(inscrits, maFiche)
			}
			for _, p := range c.Personnes {
				inscrits = append(inscrits, fiches[p])
			}
			for _, m := range inscrits {
				if err := q.InsertCategoryMember(ctx, requetes.InsertCategoryMemberParams{
					TontineID: n.ID, CategoryID: id, MemberID: m,
				}); err != nil {
					return err
				}
			}
		}
		return auditer(ctx, q, &moi, n.ID, "tontine_creee", "tontines", n.ID,
			map[string]any{"etat": etat, "genres": genres, "membres": len(personnes) + 1})
	})
	if err != nil {
		return "", err
	}
	return etat, nil
}

// personnes relit chaque personne choisie. Le gérant ne peut inscrire que des
// personnes de ses propres tontines.
func (s *Service) personnes(ctx context.Context, q *requetes.Queries, gerant uuid.UUID,
	n NouvelleTontine) ([]requetes.GetKnownPeopleRow, error) {
	vues := map[uuid.UUID]bool{}
	ids := []uuid.UUID{}
	for _, c := range n.Categories {
		for _, p := range c.Personnes {
			if !vues[p] {
				vues[p] = true
				ids = append(ids, p)
			}
		}
	}
	lignes, err := q.GetKnownPeople(ctx, requetes.GetKnownPeopleParams{
		Ids: ids, UserID: gerant, Roles: droits.Roles(droits.AjouterMembre),
	})
	if err != nil {
		return nil, err
	}
	if len(lignes) != len(ids) {
		return nil, refus(http.StatusConflict, "membre_introuvable")
	}
	// La même personne sous deux fiches cotiserait deux fois sans le savoir.
	numeros, comptes := map[string]bool{}, map[uuid.UUID]bool{}
	for _, l := range lignes {
		if (l.Phone != nil && numeros[*l.Phone]) || (l.UserID != nil && comptes[*l.UserID]) {
			return nil, invalide()
		}
		if l.Phone != nil {
			numeros[*l.Phone] = true
		}
		if l.UserID != nil {
			comptes[*l.UserID] = true
		}
	}
	return lignes, nil
}

// suites dit quels états peuvent venir après un autre. Une tontine terminée ne
// recommence pas : on en crée une nouvelle.
var suites = map[string][]string{
	Brouillon: {Active, Terminee},
	Active:    {Suspendue, Terminee},
	Suspendue: {Active, Terminee},
}

// ChangerEtat démarre, met en pause, reprend ou termine une tontine.
func (s *Service) ChangerEtat(ctx context.Context, ses Session, tontine uuid.UUID, nouvel string) error {
	return s.transaction(ctx, func(q *requetes.Queries) error {
		if err := autoriser(ctx, q, ses.Utilisateur, tontine, droits.ChangerEtat); err != nil {
			return err
		}
		ancien, err := q.LockTontine(ctx, tontine)
		if err != nil {
			return err
		}
		if ancien == nouvel {
			return nil // déjà fait : la réponse s'était perdue
		}
		if !slices.Contains(suites[ancien], nouvel) {
			return refus(http.StatusConflict, "etat_impossible")
		}
		if ancien == Brouillon && nouvel == Active {
			n, err := q.SmallestCategory(ctx, tontine)
			if err != nil {
				return err
			}
			if n < membresPourDemarrer {
				return refus(http.StatusConflict, "pas_assez_de_membres")
			}
		}
		if err := q.SetTontineStatus(ctx, requetes.SetTontineStatusParams{ID: tontine, Status: nouvel}); err != nil {
			return err
		}
		return auditer(ctx, q, &ses.Utilisateur, tontine, "etat_change", "tontines", tontine,
			map[string]any{"avant": ancien, "apres": nouvel})
	})
}

// Regles est la page « Règles de la tontine ».
type Regles struct {
	Nom string `json:"nom,omitempty"`
	// NomSon : à demander par /v1/tontines/{id}/sons/{son}.
	NomSon     *uuid.UUID        `json:"nom_son,omitempty"`
	Image      string            `json:"image,omitempty"`
	Couleur    string            `json:"couleur,omitempty"`
	Etat       string            `json:"etat"`
	CreeeLe    time.Time         `json:"creee_le"`
	Categories []ReglesCategorie `json:"categories"`
}

type ReglesCategorie struct {
	ID     uuid.UUID  `json:"id"`
	Nom    string     `json:"nom,omitempty"`
	NomSon *uuid.UUID `json:"nom_son,omitempty"`
	Genre  string     `json:"genre"`
	// Caisse : chaque catégorie a la sienne.
	Caisse    *uuid.UUID `json:"caisse,omitempty"`
	DureeMois *int16     `json:"duree_mois,omitempty"`
	Regle     string     `json:"regle,omitempty"`
	RegleSon  *uuid.UUID `json:"regle_son,omitempty"`
	// ChoisiPar et ChoisiLe : qui a choisi le type, et quand.
	ChoisiPar      string        `json:"choisi_par,omitempty"`
	ChoisiLe       *time.Time    `json:"choisi_le,omitempty"`
	Montant        *fcfa.Montant `json:"montant,omitempty"`
	Frequence      string        `json:"frequence,omitempty"`
	IntervalleJour *int16        `json:"intervalle_jours,omitempty"`
	Debut          string        `json:"debut,omitempty"`
	Fin            string        `json:"fin,omitempty"`
	Membres        int64         `json:"membres"`
}

// voirRegles : tous les membres voient les règles ; un brouillon ne se montre qu'à
// ceux qui le préparent.
func voirRegles(ctx context.Context, q *requetes.Queries, personne, tontine uuid.UUID) (requetes.GetTontineRulesRow, error) {
	t, err := q.GetTontineRules(ctx, requetes.GetTontineRulesParams{UserID: personne, TontineID: tontine})
	if errors.Is(err, pgx.ErrNoRows) || (err == nil && !t.HasRole && (!t.IsMember || t.Status == Brouillon)) {
		return t, refus(http.StatusForbidden, "interdit")
	}
	return t, err
}

func (s *Service) Regles(ctx context.Context, personne, tontine uuid.UUID) (Regles, error) {
	q := requetes.New(s.pool)
	t, err := voirRegles(ctx, q, personne, tontine)
	if err != nil {
		return Regles{}, err
	}
	lignes, err := q.ListCategoryRules(ctx, requetes.ListCategoryRulesParams{TontineID: tontine, Today: jourSQL(s.aujourdhui())})
	if err != nil {
		return Regles{}, err
	}
	r := Regles{
		Nom: texte(t.Name), NomSon: t.NameAudioID, Image: texte(t.Icon), Couleur: texte(t.Color),
		Etat: t.Status, CreeeLe: t.CreatedAt.UTC(), Categories: make([]ReglesCategorie, 0, len(lignes)),
	}
	for _, l := range lignes {
		c := ReglesCategorie{
			ID: l.ID, Nom: texte(l.Name), NomSon: l.NameAudioID, Genre: l.Kind, Caisse: l.CashRegisterID,
			DureeMois: l.DurationMonths, Regle: texte(l.RuleText), RegleSon: l.RuleAudioID,
			ChoisiPar: l.ChosenBy, ChoisiLe: l.ChosenAt, Montant: l.Amount, Frequence: texte(l.Frequency),
			IntervalleJour: l.IntervalDays, Membres: l.MemberCount,
		}
		if l.StartsOn.Valid {
			c.Debut = l.StartsOn.Time.Format(time.DateOnly)
		}
		if l.EndsOn.Valid {
			c.Fin = l.EndsOn.Time.Format(time.DateOnly)
		}
		r.Categories = append(r.Categories, c)
	}
	return r, nil
}

// SonDeLaTontine rend un nom ou une règle dits à la voix, à ceux qui voient les règles.
func (s *Service) SonDeLaTontine(ctx context.Context, personne, tontine, son uuid.UUID) (Media, error) {
	q := requetes.New(s.pool)
	if _, err := voirRegles(ctx, q, personne, tontine); err != nil {
		return Media{}, err
	}
	a, err := q.GetTontineSound(ctx, requetes.GetTontineSoundParams{MediaID: son, TontineID: tontine})
	if errors.Is(err, pgx.ErrNoRows) {
		return Media{}, refus(http.StatusNotFound, "introuvable")
	}
	return Media{Cle: a.StorageKey, Type: a.MimeType}, err
}
