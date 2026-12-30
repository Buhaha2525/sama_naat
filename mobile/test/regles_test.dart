import 'package:flutter_test/flutter_test.dart';
import 'package:sama_naat/argent/fcfa.dart';
import 'package:sama_naat/temps/dakar.dart';

void main() {
  test('un montant se lit par groupes de trois chiffres', () {
    String f(int m) => formaterFcfa(m).replaceAll('\u00a0', ' ');
    expect(f(0), '0 F');
    expect(f(500), '500 F');
    expect(f(5000), '5 000 F');
    expect(f(1000000), '1 000 000 F');
    expect(f(-25000), '-25 000 F');
  });

  test("l'heure affichée est celle de Dakar, pas celle du téléphone", () {
    final paris = DateTime.parse('2027-01-04T00:30:00+01:00');
    expect(heureDeDakar(paris).hour, 23);
    expect(jourDeDakar(paris), '2027-01-03');
  });
}
