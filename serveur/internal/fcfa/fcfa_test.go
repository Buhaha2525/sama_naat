package fcfa

import (
	"encoding/json"
	"testing"
)

func TestString(t *testing.T) {
	for m, attendu := range map[Montant]string{
		0: "0\u00a0F", 5: "5\u00a0F", 500: "500\u00a0F", 5000: "5\u00a0000\u00a0F",
		1000000: "1\u00a0000\u00a0000\u00a0F", -25000: "-25\u00a0000\u00a0F",
	} {
		if got := m.String(); got != attendu {
			t.Errorf("%d : %q, attendu %q", int64(m), got, attendu)
		}
	}
}

func TestJSONRefuseLesCentimes(t *testing.T) {
	var m Montant
	if err := json.Unmarshal([]byte(`5000.5`), &m); err == nil {
		t.Fatal("5000.5 accepté")
	}
	if err := json.Unmarshal([]byte(`5000`), &m); err != nil || m != 5000 {
		t.Fatalf("5000 : %v, %v", m, err)
	}
}
