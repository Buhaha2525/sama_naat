import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sama_naat/reseau/api.dart';

Api apiQuiRepond(int statut, String corps) => Api(
  client: MockClient((r) async {
    expect(r.url.toString(), 'https://exemple.test/v1/etat');
    return http.Response(corps, statut);
  }),
  adresse: 'https://exemple.test',
);

void main() {
  test("lit l'état du serveur", () async {
    final etat = await apiQuiRepond(
      200,
      '{"version":"1","heure_utc":"2027-01-03T10:00:00.123456789Z"}',
    ).etat();
    expect(etat.version, '1');
    expect(etat.heureUtc.isUtc, isTrue);
    expect(etat.heureUtc.hour, 10);
  });

  test(
    "garde le code d'erreur du serveur",
    () => expectLater(
      apiQuiRepond(503, '{"code":"base_injoignable"}').etat(),
      throwsA(
        isA<ErreurApi>().having((e) => e.code, 'code', 'base_injoignable'),
      ),
    ),
  );

  test(
    "une page de portail Wi-Fi n'est pas une réponse",
    () => expectLater(
      apiQuiRepond(200, '<html>Connectez-vous</html>').etat(),
      throwsA(
        isA<ErreurApi>().having((e) => e.code, 'code', 'reponse_illisible'),
      ),
    ),
  );
}
