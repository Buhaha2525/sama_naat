import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sama_naat/base/base_locale.dart';
import 'package:sama_naat/main.dart';
import 'package:sama_naat/reseau/api.dart';

void main() {
  testWidgets('sans réseau, le téléphone marche et on peut réessayer', (
    t,
  ) async {
    var reseau = false;
    await t.pumpWidget(
      Application(
        ouvrirBase: () async => BaseLocale(NativeDatabase.memory()),
        api: Api(
          client: MockClient((_) async {
            if (!reseau) throw http.ClientException('pas de réseau');
            return http.Response(
              '{"version":"1","heure_utc":"2027-01-03T10:00:00Z"}',
              200,
            );
          }),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.lock), findsOneWidget);
    expect(find.byIcon(Icons.cloud_off), findsOneWidget);
    expect(
      t.getSize(find.byType(FilledButton)).height,
      greaterThanOrEqualTo(72),
    );

    reseau = true;
    await t.tap(find.byIcon(Icons.refresh));
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.cloud_done), findsOneWidget);
    expect(find.byIcon(Icons.refresh), findsNothing);
  });
}
