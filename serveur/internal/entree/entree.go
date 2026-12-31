// Package entree fait entrer un membre dans l'application : QR code du
// responsable, code SMS, « C'est toi ? », consentement, puis session.
package entree

import (
	"context"
	"crypto/rand"
	"crypto/sha256"
	"crypto/subtle"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"math/big"
	"net/http"
	"regexp"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/Buhaha2525/sama_naat/serveur/internal/base/requetes"
	"github.com/Buhaha2525/sama_naat/serveur/internal/sms"
)

const (
	// DureeInvitation : un QR code, et son code de 6 chiffres, durent 10 minutes.
	DureeInvitation = 10 * time.Minute
	// dureeEntree : temps laissé après le scan. Un SMS peut tarder.
	dureeEntree = 10 * time.Minute

	// EssaisMax : cinq codes faux bloquent l'accès.
	EssaisMax = 5
	// Les codes de 6 chiffres faux sont comptés par téléphone, pendant une heure.
	// Un pirate peut mentir sur son téléphone : tousMax limite aussi l'ensemble.
	// Le QR code, lui, marche toujours.
	fenetreTelephone = time.Hour
	fenetreTous      = 10 * time.Minute
	tousMax          = 100

	smsMax      = 3
	entreDeuxSM = 30 * time.Second

	objetConsentement = "photo_prenom_paiements"
)

var formatNumero = regexp.MustCompile(`^\+[1-9][0-9]{7,14}$`)

// Refus est une réponse normale à une demande non permise. Code est stable : le
// téléphone le traduit en image et en voix.
type Refus struct {
	Statut int
	Code   string
	// Reste : essais encore permis après un code faux.
	Reste *int
	// AttendreS : secondes avant de pouvoir recommencer.
	AttendreS int
}

func (r *Refus) Error() string { return "refus : " + r.Code }

func refus(statut int, code string) *Refus { return &Refus{Statut: statut, Code: code} }

func codeFaux(reste int) *Refus {
	return &Refus{Statut: http.StatusUnprocessableEntity, Code: "code_faux", Reste: &reste}
}

func bloque() *Refus       { return refus(http.StatusTooManyRequests, "acces_bloque") }
func expiree() *Refus      { return refus(http.StatusGone, "invitation_expiree") }
func dejaUtilisee() *Refus { return refus(http.StatusConflict, "invitation_utilisee") }

// Service porte les règles d'entrée. Now se remplace dans les tests.
type Service struct {
	pool *pgxpool.Pool
	sms  sms.Envoyeur
	// signature permet à Android de lire le SMS sans permission.
	signature string
	Now       func() time.Time
}

func Nouveau(pool *pgxpool.Pool, envoyeur sms.Envoyeur, signatureAndroid string) *Service {
	return &Service{pool: pool, sms: envoyeur, signature: signatureAndroid, Now: time.Now}
}

// transaction valide aussi quand fn renvoie un Refus : un code faux doit être compté.
func (s *Service) transaction(ctx context.Context, fn func(*requetes.Queries) error) error {
	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(context.WithoutCancel(ctx)) //nolint:errcheck // sans effet après Commit
	errFn := fn(requetes.New(tx))
	var r *Refus
	if errFn != nil && !errors.As(errFn, &r) {
		return errFn
	}
	if err := tx.Commit(ctx); err != nil {
		return err
	}
	return errFn
}

func empreinte(secret string) []byte {
	h := sha256.Sum256([]byte(secret))
	return h[:]
}

// jeton tire 256 bits au hasard.
func jeton() string {
	b := make([]byte, 32)
	rand.Read(b) //nolint:errcheck // ne peut pas échouer (crypto/rand)
	return base64.RawURLEncoding.EncodeToString(b)
}

func chiffres(n int) (string, error) {
	max := new(big.Int).Exp(big.NewInt(10), big.NewInt(int64(n)), nil)
	v, err := rand.Int(rand.Reader, max)
	if err != nil {
		return "", err
	}
	return fmt.Sprintf("%0*d", n, v), nil
}

func auditer(ctx context.Context, q *requetes.Queries, acteur *uuid.UUID, tontine uuid.UUID,
	action, table string, id uuid.UUID, details map[string]any) error {
	if details == nil {
		details = map[string]any{}
	}
	d, err := json.Marshal(details)
	if err != nil {
		return err
	}
	return q.InsertAudit(ctx, requetes.InsertAuditParams{
		ActorUserID: acteur, TontineID: &tontine, Action: action, EntityTable: table, EntityID: &id, Details: d,
	})
}

// ---- Responsable ----

// Invitation est montrée une seule fois : la base n'en garde que l'empreinte.
type Invitation struct {
	Jeton string `json:"jeton"`
	// Code manque si la fiche n'a pas de numéro de téléphone.
	Code     string    `json:"code,omitempty"`
	ExpireLe time.Time `json:"expire_le"`
	// DureeS sert au compte à rebours, même si l'horloge du téléphone est fausse.
	DureeS int `json:"duree_s"`
}

// Inviter crée le QR code d'un membre et annule le précédent. auteur est vide
// pour la commande « api inviter », lancée sur le serveur.
func (s *Service) Inviter(ctx context.Context, auteur *uuid.UUID, membre uuid.UUID) (Invitation, error) {
	var inv Invitation
	err := s.transaction(ctx, func(q *requetes.Queries) error {
		m, err := s.fiche(ctx, q, auteur, membre, "manager", "delegate")
		if err != nil {
			return err
		}
		now := s.Now()
		if err := q.LockCodes(ctx); err != nil {
			return err
		}
		if err := q.RevokeInvitations(ctx, requetes.RevokeInvitationsParams{Now: now, MemberID: membre}); err != nil {
			return err
		}
		inv = Invitation{Jeton: jeton(), ExpireLe: now.Add(DureeInvitation).UTC(), DureeS: int(DureeInvitation.Seconds())}
		p := requetes.InsertInvitationParams{
			MemberID: membre, CreatedBy: auteur, TokenHash: empreinte(inv.Jeton),
			ExpiresAt: inv.ExpireLe, CreatedAt: now,
		}
		for pris := m.Phone != nil || m.AccountPhone != nil; pris; {
			if inv.Code, err = chiffres(6); err != nil {
				return err
			}
			p.CodeHash = empreinte(inv.Code)
			pris, err = q.CodeInUse(ctx, requetes.CodeInUseParams{CodeHash: p.CodeHash, Now: now})
			if err != nil {
				return err
			}
		}
		id, err := q.InsertInvitation(ctx, p)
		if err != nil {
			return err
		}
		return auditer(ctx, q, auteur, m.TontineID, "invitation_creee", "invitations", id, nil)
	})
	if err != nil {
		return Invitation{}, err
	}
	return inv, nil
}

// BloquerMembre ferme les téléphones d'un membre, par exemple après une perte.
// Il revient avec un nouveau QR code et son numéro.
func (s *Service) BloquerMembre(ctx context.Context, auteur, membre uuid.UUID) (int64, error) {
	var n int64
	err := s.transaction(ctx, func(q *requetes.Queries) error {
		m, err := s.fiche(ctx, q, &auteur, membre, "manager")
		if err != nil {
			return err
		}
		now := s.Now()
		if err := q.RevokeInvitations(ctx, requetes.RevokeInvitationsParams{Now: now, MemberID: membre}); err != nil {
			return err
		}
		if m.UserID != nil {
			if n, err = q.BlockDevices(ctx, requetes.BlockDevicesParams{Now: now, UserID: *m.UserID}); err != nil {
				return err
			}
		}
		return auditer(ctx, q, &auteur, m.TontineID, "telephones_bloques", "members", membre, map[string]any{"nombre": n})
	})
	return n, err
}

// MembreVu est une ligne de la liste du gérant.
type MembreVu struct {
	ID     uuid.UUID `json:"id"`
	Prenom string    `json:"prenom"`
	// NumeroFin : 4 derniers chiffres, pour distinguer deux prénoms identiques.
	NumeroFin string `json:"numero_fin,omitempty"`
	Photo     bool   `json:"photo"`
	// Entre : l'application est ouverte sur un téléphone de ce membre.
	Entre bool `json:"entre"`
	Moi   bool `json:"moi"`
}

// Membres liste les membres d'une tontine, pour son responsable ou son gestionnaire.
func (s *Service) Membres(ctx context.Context, auteur, tontine uuid.UUID) ([]MembreVu, error) {
	q := requetes.New(s.pool)
	ok, err := q.HasRole(ctx, requetes.HasRoleParams{
		UserID: auteur, Roles: []string{"manager", "delegate", "admin"}, TontineID: tontine,
	})
	if err != nil {
		return nil, err
	}
	if !ok {
		return nil, refus(http.StatusForbidden, "interdit")
	}
	lignes, err := q.ListTontineMembers(ctx, requetes.ListTontineMembersParams{Viewer: auteur, TontineID: tontine})
	if err != nil {
		return nil, err
	}
	liste := make([]MembreVu, 0, len(lignes))
	for _, l := range lignes {
		v := MembreVu{ID: l.ID, Prenom: texte(l.FirstName), Photo: l.HasPhoto, Entre: l.HasDevice, Moi: l.IsMe}
		if n := texte(l.Phone); len(n) > 4 {
			v.NumeroFin = n[len(n)-4:]
		}
		liste = append(liste, v)
	}
	return liste, nil
}

// PhotoDuMembre rend la photo d'un membre au responsable ou au gestionnaire.
func (s *Service) PhotoDuMembre(ctx context.Context, auteur, membre uuid.UUID) (Media, error) {
	q := requetes.New(s.pool)
	m, err := s.fiche(ctx, q, &auteur, membre, "manager", "delegate")
	if err != nil {
		return Media{}, err
	}
	if m.PhotoID == nil {
		return Media{}, refus(http.StatusNotFound, "introuvable")
	}
	a, err := q.GetMedia(ctx, *m.PhotoID)
	return Media{Cle: a.StorageKey, Type: a.MimeType}, err
}

// États d'une invitation, vus par celui qui montre le QR code.
const (
	EnAttente = "attente" // personne n'a encore scanné
	Scannee   = "scannee" // le membre est en train d'entrer
	Entree    = "entree"  // le membre est entré
	Perimee   = "perimee" // expirée, annulée ou refusée : il faut un nouveau code
)

// EtatInvitation dit où en est la dernière invitation d'un membre.
func (s *Service) EtatInvitation(ctx context.Context, auteur, membre uuid.UUID) (string, error) {
	q := requetes.New(s.pool)
	if _, err := s.fiche(ctx, q, &auteur, membre, "manager", "delegate"); err != nil {
		return "", err
	}
	inv, err := q.GetLatestInvitation(ctx, membre)
	switch {
	case errors.Is(err, pgx.ErrNoRows):
		return Perimee, nil
	case err != nil:
		return "", err
	case inv.Outcome != nil && *inv.Outcome == "entered":
		return Entree, nil
	case inv.ClosedAt != nil || inv.RevokedAt != nil || !s.Now().Before(inv.ExpiresAt):
		return Perimee, nil
	case inv.ClaimedAt != nil:
		return Scannee, nil
	}
	return EnAttente, nil
}

// fiche lit un membre et vérifie que l'auteur a l'un des rôles dans sa tontine.
func (s *Service) fiche(ctx context.Context, q *requetes.Queries, auteur *uuid.UUID, membre uuid.UUID,
	roles ...string) (requetes.GetMemberForEntryRow, error) {
	m, err := q.GetMemberForEntry(ctx, membre)
	if errors.Is(err, pgx.ErrNoRows) || (err == nil && m.LeftAt != nil) {
		return m, refus(http.StatusNotFound, "introuvable")
	}
	if err != nil || auteur == nil {
		return m, err
	}
	ok, err := q.HasRole(ctx, requetes.HasRoleParams{
		UserID: *auteur, Roles: append(roles, "admin"), TontineID: m.TontineID,
	})
	if err == nil && !ok {
		err = refus(http.StatusForbidden, "interdit")
	}
	return m, err
}

// ---- Membre ----

type Ouverture struct {
	// Entree autorise les étapes suivantes, pour ce téléphone seulement.
	Entree string `json:"entree"`
	// NumeroFin : 4 derniers chiffres du numéro de la fiche. Vide : il faut le demander.
	NumeroFin string `json:"numero_fin,omitempty"`
}

// Ouvrir échange un QR code, ou un code de 6 chiffres, contre une entrée.
func (s *Service) Ouvrir(ctx context.Context, installation uuid.UUID, jetonQR, code string) (Ouverture, error) {
	var o Ouverture
	err := s.transaction(ctx, func(q *requetes.Queries) error {
		now := s.Now()
		var inv requetes.Invitation
		var err error
		if jetonQR != "" {
			inv, err = q.LockInvitationByToken(ctx, empreinte(jetonQR))
			if errors.Is(err, pgx.ErrNoRows) {
				return refus(http.StatusNotFound, "invitation_inconnue")
			}
		} else {
			inv, err = s.parCode(ctx, q, installation, code, now)
		}
		if err != nil {
			return err
		}
		switch {
		case inv.ClosedAt != nil, inv.InstallationID != nil && *inv.InstallationID != installation:
			return dejaUtilisee()
		case inv.RevokedAt != nil, !now.Before(inv.ExpiresAt):
			return expiree()
		}
		m, err := s.fiche(ctx, q, nil, inv.MemberID)
		if err != nil {
			return err
		}
		if inv.ClaimedAt == nil {
			inv.ClaimedAt, inv.ExpiresAt = &now, now.Add(dureeEntree)
		}
		o.Entree = jeton()
		if n := numeroConnu(m); n != nil {
			o.NumeroFin = (*n)[len(*n)-4:]
		}
		return q.ClaimInvitation(ctx, requetes.ClaimInvitationParams{
			ID: inv.ID, ClaimedAt: inv.ClaimedAt, InstallationID: &installation,
			EntryHash: empreinte(o.Entree), ExpiresAt: inv.ExpiresAt,
		})
	})
	if err != nil {
		return Ouverture{}, err
	}
	return o, nil
}

func (s *Service) parCode(ctx context.Context, q *requetes.Queries, installation uuid.UUID, code string,
	now time.Time) (requetes.Invitation, error) {
	var rien requetes.Invitation
	// Le verrou empêche d'envoyer cent essais en même temps pour échapper au compte.
	if err := q.LockCodes(ctx); err != nil {
		return rien, err
	}
	n, err := q.CountEntryFailures(ctx, requetes.CountEntryFailuresParams{
		InstallationID: installation, HourAgo: now.Add(-fenetreTelephone), Recently: now.Add(-fenetreTous),
	})
	if err != nil {
		return rien, err
	}
	if n.Mine >= EssaisMax || n.Everyone >= tousMax {
		return rien, bloque()
	}
	inv, err := q.LockInvitationByCode(ctx, requetes.LockInvitationByCodeParams{
		CodeHash: empreinte(code), Since: now.Add(-time.Hour),
	})
	if !errors.Is(err, pgx.ErrNoRows) {
		return inv, err
	}
	if err := q.DeleteOldEntryFailures(ctx, now.Add(-24*time.Hour)); err != nil {
		return rien, err
	}
	if err := q.InsertEntryFailure(ctx, requetes.InsertEntryFailureParams{InstallationID: installation, FailedAt: now}); err != nil {
		return rien, err
	}
	if reste := EssaisMax - int(n.Mine) - 1; reste > 0 {
		return rien, codeFaux(reste)
	}
	return rien, bloque()
}

func numeroConnu(m requetes.GetMemberForEntryRow) *string {
	if m.AccountPhone != nil {
		return m.AccountPhone
	}
	return m.Phone
}

// enCours retrouve une entrée ouverte et la verrouille.
func (s *Service) enCours(ctx context.Context, q *requetes.Queries, entree string) (requetes.Invitation, error) {
	inv, err := q.LockInvitationByEntry(ctx, empreinte(entree))
	switch {
	case errors.Is(err, pgx.ErrNoRows):
		return inv, refus(http.StatusUnauthorized, "entree_inconnue")
	case err != nil:
		return inv, err
	case inv.RevokedAt != nil, !s.Now().Before(inv.ExpiresAt):
		return inv, expiree()
	case inv.Outcome != nil && *inv.Outcome == "blocked":
		return inv, bloque()
	case inv.ClosedAt != nil:
		return inv, dejaUtilisee()
	}
	return inv, nil
}

// EnvoyerSMS envoie, ou renvoie, le code. numero ne sert que si la fiche n'en a pas.
func (s *Service) EnvoyerSMS(ctx context.Context, entree, numero string) (numeroFin string, err error) {
	var inv requetes.Invitation
	var code string
	err = s.transaction(ctx, func(q *requetes.Queries) error {
		var err error
		if inv, err = s.enCours(ctx, q, entree); err != nil {
			return err
		}
		m, err := s.fiche(ctx, q, nil, inv.MemberID)
		if err != nil {
			return err
		}
		if n := numeroConnu(m); n != nil {
			numero = *n
		} else if !formatNumero.MatchString(numero) {
			return refus(http.StatusUnprocessableEntity, "numero_invalide")
		}
		now := s.Now()
		if inv.SmsSentAt != nil {
			if reste := inv.SmsSentAt.Add(entreDeuxSM).Sub(now); reste > 0 {
				return &Refus{Statut: http.StatusTooManyRequests, Code: "sms_trop_tot", AttendreS: int(reste/time.Second) + 1}
			}
		}
		if inv.SmsSent >= smsMax {
			return refus(http.StatusTooManyRequests, "sms_trop_nombreux")
		}
		if code, err = chiffres(4); err != nil {
			return err
		}
		return q.SetInvitationSMS(ctx, requetes.SetInvitationSMSParams{
			ID: inv.ID, Phone: &numero, SmsHash: empreinte(code), SmsSent: inv.SmsSent + 1, SmsSentAt: &now,
		})
	})
	if err != nil {
		return "", err
	}
	texte := "Tontine : votre code est " + code + ". Ne le donnez à personne."
	if s.signature != "" {
		texte += "\n\n" + s.signature
	}
	if err := s.sms.Envoyer(ctx, numero, texte); err != nil {
		// Rien n'est parti : la personne peut réessayer tout de suite.
		errAnnule := requetes.New(s.pool).SetInvitationSMS(context.WithoutCancel(ctx), requetes.SetInvitationSMSParams{
			ID: inv.ID, Phone: inv.Phone, SmsHash: inv.SmsHash, SmsSent: inv.SmsSent, SmsSentAt: inv.SmsSentAt,
		})
		return "", errors.Join(refus(http.StatusBadGateway, "sms_non_envoye"), err, errAnnule)
	}
	return numero[len(numero)-4:], nil
}

// Fiche est ce que montre l'écran « C'est toi ? ».
type Fiche struct {
	Prenom      string `json:"prenom,omitempty"`
	PhotoDispo  bool   `json:"photo"`
	PrenomAudio bool   `json:"prenom_audio"`
	Tontine     string `json:"tontine,omitempty"`
	Responsable string `json:"responsable,omitempty"`
}

// VerifierSMS compare le code. Au cinquième code faux, l'entrée est fermée.
func (s *Service) VerifierSMS(ctx context.Context, entree, code string) (Fiche, error) {
	var f Fiche
	err := s.transaction(ctx, func(q *requetes.Queries) error {
		inv, err := s.enCours(ctx, q, entree)
		if err != nil {
			return err
		}
		if inv.SmsHash == nil {
			return refus(http.StatusConflict, "sms_pas_demande")
		}
		m, err := s.fiche(ctx, q, nil, inv.MemberID)
		if err != nil {
			return err
		}
		now := s.Now()
		if subtle.ConstantTimeCompare(empreinte(code), inv.SmsHash) != 1 {
			if err := q.CountSMSFailure(ctx, inv.ID); err != nil {
				return err
			}
			if reste := EssaisMax - int(inv.SmsFailures) - 1; reste > 0 {
				return codeFaux(reste)
			}
			if err := fermer(ctx, q, inv.ID, now, "blocked", nil); err != nil {
				return err
			}
			if err := auditer(ctx, q, nil, m.TontineID, "entree_bloquee", "members", m.ID, nil); err != nil {
				return err
			}
			return bloque()
		}
		if err := q.VerifyInvitation(ctx, requetes.VerifyInvitationParams{ID: inv.ID, VerifiedAt: &now}); err != nil {
			return err
		}
		f = Fiche{
			Prenom: texte(m.FirstName), PhotoDispo: m.PhotoID != nil,
			PrenomAudio: m.FirstNameAudioID != nil, Tontine: texte(m.TontineName),
		}
		responsable, err := q.GetManagerName(ctx, m.TontineID)
		if err != nil && !errors.Is(err, pgx.ErrNoRows) {
			return err
		}
		f.Responsable = texte(responsable)
		return nil
	})
	if err != nil {
		return Fiche{}, err
	}
	return f, nil
}

func texte(s *string) string {
	if s == nil {
		return ""
	}
	return *s
}

func fermer(ctx context.Context, q *requetes.Queries, id uuid.UUID, now time.Time, issue string, appareil *uuid.UUID) error {
	return q.CloseInvitation(ctx, requetes.CloseInvitationParams{ID: id, ClosedAt: &now, Outcome: &issue, DeviceID: appareil})
}

// Media est un fichier du stockage privé.
type Media struct{ Cle, Type string }

// MediaDeLaFiche rend la photo ou le prénom enregistré, après le code SMS seulement.
func (s *Service) MediaDeLaFiche(ctx context.Context, entree, lequel string) (Media, error) {
	var media Media
	err := s.transaction(ctx, func(q *requetes.Queries) error {
		inv, err := s.enCours(ctx, q, entree)
		if err != nil {
			return err
		}
		m, err := s.fiche(ctx, q, nil, inv.MemberID)
		if err != nil {
			return err
		}
		id := m.PhotoID
		if lequel == "prenom" {
			id = m.FirstNameAudioID
		}
		if inv.VerifiedAt == nil || id == nil {
			return refus(http.StatusNotFound, "introuvable")
		}
		a, err := q.GetMedia(ctx, *id)
		media = Media{Cle: a.StorageKey, Type: a.MimeType}
		return err
	})
	return media, err
}

// Reponses à « C'est toi ? » puis au consentement.
const (
	Accepte = "accepte" // c'est moi, et j'accepte
	Refuse  = "refuse"  // c'est moi, mais je refuse que l'on garde mes données
	PasMoi  = "pas_moi" // ce n'est pas ma fiche
)

type Fin struct {
	Reponse, Langue, Plateforme string
	// TexteVersion dit quelle explication la personne a entendue.
	TexteVersion string
}

// Terminer enregistre la réponse. Avec Accepte, renvoie la session du téléphone ;
// sinon l'entrée se ferme et la session est vide. Si la réponse s'est perdue en
// route, le même appel redonne une session.
func (s *Service) Terminer(ctx context.Context, entree string, fin Fin) (session string, err error) {
	err = s.transaction(ctx, func(q *requetes.Queries) error {
		inv, errEntree := s.enCours(ctx, q, entree)
		if inv.Outcome != nil && *inv.Outcome == "entered" && inv.DeviceID != nil &&
			fin.Reponse == Accepte && s.Now().Before(inv.ExpiresAt) {
			nouvelle := jeton()
			n, err := q.SetDeviceSession(ctx, requetes.SetDeviceSessionParams{ID: *inv.DeviceID, SessionHash: empreinte(nouvelle)})
			if err != nil {
				return err
			}
			if n == 1 {
				session = nouvelle
				return nil
			}
		}
		if errEntree != nil {
			return errEntree
		}
		if inv.VerifiedAt == nil || inv.Phone == nil {
			return refus(http.StatusConflict, "sms_pas_verifie")
		}
		m, err := s.fiche(ctx, q, nil, inv.MemberID)
		if err != nil {
			return err
		}
		now := s.Now()

		if fin.Reponse == PasMoi {
			if err := fermer(ctx, q, inv.ID, now, "not_me", nil); err != nil {
				return err
			}
			return auditer(ctx, q, nil, m.TontineID, "entree_mauvaise_fiche", "members", m.ID, nil)
		}
		if err := q.InsertConsent(ctx, requetes.InsertConsentParams{
			MemberID: m.ID, Purpose: objetConsentement, Accepted: fin.Reponse == Accepte,
			Language: fin.Langue, TextVersion: &fin.TexteVersion,
		}); err != nil {
			return err
		}
		if fin.Reponse == Refuse {
			if err := fermer(ctx, q, inv.ID, now, "refused", nil); err != nil {
				return err
			}
			return auditer(ctx, q, m.UserID, m.TontineID, "consentement_refuse", "members", m.ID, nil)
		}

		compte, err := q.UpsertUserByPhone(ctx, requetes.UpsertUserByPhoneParams{Phone: inv.Phone, Language: fin.Langue})
		if err != nil {
			return err
		}
		if compte.BlockedAt != nil {
			return refus(http.StatusForbidden, "compte_bloque")
		}
		inscrits, err := q.ListMemberships(ctx, &compte.ID)
		if err != nil {
			return err
		}
		for _, i := range inscrits {
			if i.TontineID == m.TontineID && i.MemberID != m.ID {
				return refus(http.StatusConflict, "deja_membre")
			}
		}
		if err := q.LinkMember(ctx, requetes.LinkMemberParams{
			ID: m.ID, UserID: &compte.ID, Phone: inv.Phone, Language: fin.Langue,
		}); err != nil {
			return err
		}
		// Un compte, un téléphone : l'ancien, perdu ou changé, est fermé.
		anciens, err := q.BlockDevices(ctx, requetes.BlockDevicesParams{Now: now, UserID: compte.ID})
		if err != nil {
			return err
		}
		nouvelle := jeton()
		appareil, err := q.InsertDevice(ctx, requetes.InsertDeviceParams{
			UserID: compte.ID, Platform: fin.Plateforme, SessionHash: empreinte(nouvelle), LastSeenAt: &now,
		})
		if err != nil {
			return err
		}
		if err := fermer(ctx, q, inv.ID, now, "entered", &appareil); err != nil {
			return err
		}
		if err := auditer(ctx, q, &compte.ID, m.TontineID, "membre_entre", "members", m.ID,
			map[string]any{"appareil": appareil, "anciens_telephones_fermes": anciens}); err != nil {
			return err
		}
		session = nouvelle
		return nil
	})
	if err != nil {
		return "", err
	}
	return session, nil
}

// ---- Session ----

type Session struct {
	Appareil, Utilisateur uuid.UUID
	Langue                string
}

// Reconnaitre retrouve la session d'un téléphone. Elle n'expire pas : on ne
// redemande pas de SMS à chaque ouverture. Elle se ferme par un blocage.
func (s *Service) Reconnaitre(ctx context.Context, session string) (Session, error) {
	d, err := requetes.New(s.pool).GetSession(ctx, empreinte(session))
	switch {
	case errors.Is(err, pgx.ErrNoRows):
		return Session{}, refus(http.StatusUnauthorized, "session_inconnue")
	case err != nil:
		return Session{}, err
	case d.Blocked:
		return Session{}, refus(http.StatusUnauthorized, "session_bloquee")
	}
	return Session{Appareil: d.DeviceID, Utilisateur: d.UserID, Langue: d.Language}, nil
}

type Tontine struct {
	Membre  uuid.UUID `json:"membre"`
	Prenom  string    `json:"prenom,omitempty"`
	Tontine uuid.UUID `json:"tontine"`
	Nom     string    `json:"nom,omitempty"`
	Roles   []string  `json:"roles"`
}

// Tontines liste les tontines de la personne et ses rôles dans chacune.
func (s *Service) Tontines(ctx context.Context, ses Session) ([]Tontine, error) {
	q, now := requetes.New(s.pool), s.Now()
	if err := q.TouchDevice(ctx, requetes.TouchDeviceParams{ID: ses.Appareil, LastSeenAt: &now}); err != nil {
		return nil, err
	}
	lignes, err := q.ListMemberships(ctx, &ses.Utilisateur)
	if err != nil {
		return nil, err
	}
	liste := make([]Tontine, 0, len(lignes))
	for _, l := range lignes {
		liste = append(liste, Tontine{
			Membre: l.MemberID, Prenom: texte(l.FirstName), Tontine: l.TontineID, Nom: texte(l.TontineName), Roles: l.Roles,
		})
	}
	return liste, nil
}

// BloquerCeTelephone ferme la session après cinq codes secrets faux.
func (s *Service) BloquerCeTelephone(ctx context.Context, ses Session) error {
	return s.transaction(ctx, func(q *requetes.Queries) error {
		now := s.Now()
		if err := q.BlockDevice(ctx, requetes.BlockDeviceParams{ID: ses.Appareil, BlockedAt: &now}); err != nil {
			return err
		}
		return q.InsertAudit(ctx, requetes.InsertAuditParams{
			ActorUserID: &ses.Utilisateur, Action: "telephone_bloque_codes_faux",
			EntityTable: "devices", EntityID: &ses.Appareil, Details: []byte("{}"),
		})
	})
}
