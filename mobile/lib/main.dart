import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'acces/acces.dart';
import 'acces/biometrie.dart';
import 'base/base_locale.dart';
import 'base/cle_base.dart';
import 'entree/composants.dart';
import 'entree/ecrans_entree.dart';
import 'entree/entree.dart';
import 'entree/lecteur_sms.dart';
import 'reseau/api.dart';
import 'voix/micro.dart';
import 'voix/voix.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    Application(
      preparer: () async => Entree(
        base: await ouvrirBaseLocale(),
        api: Api(),
        acces: const Acces(CoffreDuTelephone()),
        voix: VoixDuTelephone(),
        micro: MicroDuTelephone(),
        biometrie: BiometrieDuTelephone(),
        lecteurSms: LecteurSmsDuTelephone(),
      ),
    ),
  );
}

class Application extends StatelessWidget {
  const Application({
    super.key,
    required this.preparer,
    this.lecteurQr = lecteurQrCamera,
  });

  final Future<Entree> Function() preparer;
  final LecteurQr lecteurQr;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: bleu)),
    home: _Demarrage(preparer: preparer, lecteurQr: lecteurQr),
  );
}

/// Ouvre la base chiffrée, puis montre le parcours d'entrée.
class _Demarrage extends StatefulWidget {
  const _Demarrage({required this.preparer, required this.lecteurQr});

  final Future<Entree> Function() preparer;
  final LecteurQr lecteurQr;

  @override
  State<_Demarrage> createState() => _DemarrageState();
}

class _DemarrageState extends State<_Demarrage> with WidgetsBindingObserver {
  /// Un appel ou un SMS pendant une minute ne redemande pas le code secret.
  static const _absencePermise = Duration(minutes: 1);

  Entree? _entree;
  var _echec = false;
  DateTime? _partiLe;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ouvrir();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final entree = _entree;
    entree?.dispose();
    unawaited(entree?.base.close());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _partiLe = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final parti = _partiLe;
      _partiLe = null;
      if (parti != null &&
          DateTime.now().difference(parti) >= _absencePermise &&
          (_entree?.deverrouillee ?? false)) {
        unawaited(_entree!.verrouiller());
      }
    }
  }

  Future<void> _ouvrir() async {
    try {
      final entree = await widget.preparer();
      if (!mounted) {
        entree.dispose();
        await entree.base.close();
        return;
      }
      await entree.demarrer();
      if (mounted) setState(() => _entree = entree);
    } catch (e, pile) {
      debugPrint('démarrage : $e\n$pile');
      if (mounted) setState(() => _echec = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_entree case final entree?) {
      return EcransEntree(entree: entree, lecteurQr: widget.lecteurQr);
    }
    return Scaffold(
      body: Center(
        child: _echec
            ? Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 24,
                children: [
                  const Icon(Icons.lock_open, size: 96, color: rouge),
                  GrandBouton(
                    icone: Icons.refresh,
                    texte: 'Réessayer',
                    action: () {
                      setState(() => _echec = false);
                      _ouvrir();
                    },
                  ),
                ],
              )
            : const CircularProgressIndicator(),
      ),
    );
  }
}
