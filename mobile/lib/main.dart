import 'package:material_ui/material_ui.dart';

import 'base/base_locale.dart';
import 'ecran_socle.dart';
import 'reseau/api.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(Application(ouvrirBase: ouvrirBaseLocale, api: Api()));
}

class Application extends StatelessWidget {
  const Application({super.key, required this.ouvrirBase, required this.api});

  final Future<BaseLocale> Function() ouvrirBase;
  final Api api;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      // Bleu de la maquette.
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF16365C)),
    ),
    home: EcranSocle(ouvrirBase: ouvrirBase, api: api),
  );
}
