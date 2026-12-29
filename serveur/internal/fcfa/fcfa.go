// Package fcfa représente l'argent : des francs CFA entiers, sans centimes.
package fcfa

import "strconv"

// Montant est un nombre entier de FCFA. En base, c'est un NUMERIC(14,0) ; en
// JSON, un nombre entier. Un montant à virgule est refusé à la lecture.
type Montant int64

// String écrit le montant comme on le lit au Sénégal : « 1 000 000 F ».
// Les espaces sont insécables pour qu'un montant ne soit jamais coupé.
func (m Montant) String() string {
	s := strconv.FormatInt(int64(m), 10)
	signe := ""
	if s[0] == '-' {
		signe, s = "-", s[1:]
	}
	for i := len(s) - 3; i > 0; i -= 3 {
		s = s[:i] + "\u00a0" + s[i:]
	}
	return signe + s + "\u00a0F"
}
