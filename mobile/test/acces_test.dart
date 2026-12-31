import 'package:flutter_test/flutter_test.dart';
import 'package:sama_naat/acces/acces.dart';

import 'faux.dart';

void main() {
  late FauxCoffre coffre;
  late Acces acces;

  setUp(() async {
    coffre = FauxCoffre();
    acces = Acces(coffre);
    await acces.ouvrirSession('jeton');
    await acces.definirSecret('4821');
  });

  test('cinq codes secrets faux ferment la session', () async {
    for (final reste in [4, 3, 2, 1, 0]) {
      expect(await acces.essayerSecret('0000'), reste);
    }
    expect(await acces.session(), isNull);
    expect(await acces.aUnSecret(), isFalse);
    expect(await acces.sessionAFermer(), 'jeton');
    expect(await acces.essayerSecret('4821'), 0, reason: 'le bon code aussi');
  });

  test('un bon code remet le compte à zéro', () async {
    for (var i = 0; i < 4; i++) {
      await acces.essayerSecret('0000');
    }
    expect(await acces.essayerSecret('4821'), isNull);
    expect(await acces.essayerSecret('0000'), 4);
  });

  test("relancer l'application ne rend pas les essais", () async {
    await acces.essayerSecret('0000');
    expect(await Acces(coffre).essayerSecret('0000'), 3);
  });

  test("le code secret n'est jamais écrit en clair", () {
    expect(coffre.valeurs.values, everyElement(isNot(contains('4821'))));
  });

  test("l'identifiant d'installation ne change pas", () async {
    expect(await acces.installation(), await Acces(coffre).installation());
  });
}
