import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../voix/messages.dart';
import 'composants.dart';
import 'entree.dart';

/// Caméra qui donne le texte des QR codes. Remplacée dans les tests.
typedef LecteurQr = Widget Function(ValueChanged<String> quandLu);

Widget lecteurQrCamera(ValueChanged<String> quandLu) => MobileScanner(
  onDetect: (capture) {
    final texte = capture.barcodes.firstOrNull?.rawValue;
    if (texte != null) quandLu(texte);
  },
  // Caméra refusée ou absente : le code de 6 chiffres reste possible.
  errorBuilder: (_, _) => const ColoredBox(
    color: bleuClair,
    child: Center(
      child: Icon(
        Icons.no_photography,
        size: 96,
        color: rouge,
        semanticLabel: 'Caméra indisponible',
      ),
    ),
  ),
);

/// Affiche l'étape en cours. Une seule question par écran, et toujours le
/// haut-parleur pour réécouter.
class EcransEntree extends StatelessWidget {
  const EcransEntree({
    super.key,
    required this.entree,
    this.lecteurQr = lecteurQrCamera,
  });

  final Entree entree;
  final LecteurQr lecteurQr;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: entree,
    builder: (context, _) {
      final e = entree;
      final retour = switch (e.etape) {
        Etape.scanner => e.changerDeLangue,
        Etape.codeGerant || Etape.numero || Etape.codeSms => e.revenirAuScanner,
        _ => null,
      };
      return PopScope(
        canPop: retour == null,
        onPopInvokedWithResult: (parti, _) {
          if (!parti) retour?.call();
        },
        child: Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            backgroundColor: bleu,
            foregroundColor: Colors.white,
            toolbarHeight: 64,
            automaticallyImplyLeading: false,
            leading: retour == null
                ? null
                : IconButton(
                    onPressed: retour,
                    icon: const Icon(Icons.arrow_back, size: 32),
                    tooltip: 'Retour',
                  ),
            title: Text(_titre(e.etape)),
            actions: [
              IconButton(
                onPressed: e.ecouter,
                icon: const Icon(Icons.volume_up, size: 36),
                tooltip: 'Écouter',
              ),
              const SizedBox(width: 8),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(4),
              child: e.occupe
                  ? const LinearProgressIndicator(minHeight: 4)
                  : const SizedBox(height: 4),
            ),
          ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, place) => SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: place.maxHeight - 40),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 20,
                    children: [
                      if (e.erreur case final erreur?)
                        _Refus(texte: erreur.texte(e.valeurs)),
                      ..._corps(e),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  static String _titre(Etape etape) => switch (etape) {
    Etape.langue => 'Langue',
    Etape.scanner => 'Scanner le QR code',
    Etape.codeGerant => 'Code du gérant',
    Etape.numero => 'Votre numéro',
    Etape.codeSms => 'Code reçu par SMS',
    Etape.cestToi => 'Votre compte',
    Etape.consentement => 'Votre accord',
    Etape.choisirSecret || Etape.repeterSecret => 'Code secret',
    Etape.ouvrir => 'Ouvrir',
    Etape.accueil => 'Bienvenue',
    Etape.arret => 'Arrêt',
  };

  List<Widget> _corps(Entree e) {
    final libre = !e.occupe;
    return switch (e.etape) {
      Etape.langue => [
        const _Image(Icons.record_voice_over),
        const _Texte('Choisissez votre langue'),
        GrandBouton(
          icone: Icons.volume_up,
          texte: 'Wolof',
          action: () => e.choisirLangue('wo'),
        ),
        GrandBouton(
          icone: Icons.volume_up,
          texte: 'Français',
          couleur: vert,
          action: () => e.choisirLangue('fr'),
        ),
      ],
      Etape.scanner => [
        const _Texte('Placez le code du gérant dans le cadre.'),
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16)),
            foregroundDecoration: BoxDecoration(
              border: Border.all(color: vert, width: 6),
              borderRadius: BorderRadius.circular(16),
            ),
            child: lecteurQr(e.qrLu),
          ),
        ),
        GrandBouton(
          icone: Icons.dialpad,
          texte: 'Taper un code à 6 chiffres',
          secondaire: true,
          action: libre ? e.taperCodeGerant : null,
        ),
      ],
      Etape.codeGerant => [
        const _Texte('Tapez les 6 chiffres donnés par votre gérant.'),
        PaveChiffres(
          key: const ValueKey(Etape.codeGerant),
          longueur: 6,
          actif: libre,
          quandComplet: e.codeGerant,
        ),
      ],
      Etape.numero => [
        const _Texte('Tapez votre numéro de téléphone. +221'),
        PaveChiffres(
          key: const ValueKey(Etape.numero),
          longueur: 9,
          actif: libre,
          quandComplet: e.donnerNumero,
        ),
      ],
      Etape.codeSms => [
        _Texte(
          'Tapez les 4 chiffres reçus par SMS'
          '${e.numeroFin == null ? '' : ' au numéro qui finit par ${e.numeroFin}'}.',
        ),
        if (e.surIphone)
          _CodeSmsIphone(actif: libre, quandComplet: e.codeSms)
        else
          PaveChiffres(
            key: const ValueKey(Etape.codeSms),
            longueur: 4,
            actif: libre,
            quandComplet: e.codeSms,
          ),
        GrandBouton(
          icone: Icons.sms_outlined,
          texte: 'Renvoyer le SMS',
          secondaire: true,
          action: libre ? e.renvoyerSms : null,
        ),
      ],
      Etape.cestToi => [
        Center(child: _Portrait(photo: e.photo)),
        if (e.fiche.prenom case final prenom?) _Texte(prenom, taille: 32),
        if (e.fiche.tontine case final tontine?) _Texte(tontine),
        if (e.fiche.responsable case final gerant?) _Texte('Gérant : $gerant'),
        _OuiNon(
          oui: 'Oui, c’est moi',
          non: 'Non',
          quandOui: libre ? e.cestMoi : null,
          quandNon: libre ? e.pasMoi : null,
        ),
      ],
      Etape.consentement => [
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Icon(Icons.portrait, size: 64, color: bleu),
            Icon(Icons.badge_outlined, size: 64, color: bleu),
            Icon(Icons.payments_outlined, size: 64, color: bleu),
          ],
        ),
        const _Texte(
          'L’application garde votre photo, votre prénom et vos paiements, '
          'pour que tout le monde sache qui a payé.',
        ),
        _OuiNon(
          oui: 'Oui, d’accord',
          non: 'Non',
          quandOui: libre ? () => e.repondreConsentement(accepte: true) : null,
          quandNon: libre ? () => e.repondreConsentement(accepte: false) : null,
        ),
      ],
      Etape.choisirSecret => [
        const _Image(Icons.lock_outline, taille: 64),
        const _Texte('Choisissez un code secret de 4 chiffres.'),
        PaveChiffres(
          key: const ValueKey(Etape.choisirSecret),
          longueur: 4,
          cache: true,
          quandComplet: e.choisirSecret,
        ),
      ],
      Etape.repeterSecret => [
        const _Image(Icons.repeat, taille: 64),
        const _Texte('Tapez encore le même code secret.'),
        PaveChiffres(
          key: const ValueKey(Etape.repeterSecret),
          longueur: 4,
          cache: true,
          actif: libre,
          quandComplet: e.repeterSecret,
        ),
      ],
      Etape.ouvrir => [
        if (e.biometriePossible)
          GrandBouton(
            icone: Icons.fingerprint,
            texte: 'Empreinte ou visage',
            action: libre ? e.ouvrirParBiometrie : null,
          )
        else
          const _Image(Icons.lock_outline, taille: 64),
        const _Texte('Tapez votre code secret.'),
        PaveChiffres(
          key: const ValueKey(Etape.ouvrir),
          longueur: 4,
          cache: true,
          actif: libre,
          quandComplet: e.ouvrirParSecret,
        ),
      ],
      // Provisoire : l'accueil du membre a sa propre carte.
      Etape.accueil => [
        const _Image(Icons.check_circle, couleur: vert),
        _Texte(Message.bienvenue.texte(e.valeurs), taille: 24),
      ],
      Etape.arret => [
        _Image(
          e.motifArret == Message.accesBloque ||
                  e.motifArret == Message.telephoneFerme
              ? Icons.lock
              : Icons.qr_code_2,
          couleur: rouge,
        ),
        _Texte(e.motifArret.texte(), taille: 22),
        GrandBouton(
          icone: Icons.qr_code_scanner,
          texte: 'Scanner un autre code',
          action: e.revenirAuScanner,
        ),
      ],
    };
  }
}

class _Texte extends StatelessWidget {
  const _Texte(this.texte, {this.taille = 20});

  final String texte;
  final double taille;

  @override
  Widget build(BuildContext context) => Text(
    texte,
    textAlign: TextAlign.center,
    style: TextStyle(fontSize: taille, color: bleu),
  );
}

class _Image extends StatelessWidget {
  const _Image(this.icone, {this.couleur = bleu, this.taille = 112});

  final IconData icone;
  final Color couleur;
  final double taille;

  @override
  Widget build(BuildContext context) =>
      Icon(icone, size: taille, color: couleur);
}

/// Un refus se voit par sa forme autant que par sa couleur (règle S12).
class _Refus extends StatelessWidget {
  const _Refus({required this.texte});

  final String texte;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: rougeClair,
      border: Border.all(color: rouge, width: 2),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      spacing: 12,
      children: [
        const Icon(Icons.warning_amber, size: 40, color: rouge),
        Expanded(
          child: Text(
            texte,
            style: const TextStyle(fontSize: 18, color: rouge),
          ),
        ),
      ],
    ),
  );
}

class _Portrait extends StatelessWidget {
  const _Portrait({required this.photo});

  final Uint8List? photo;

  static const _vide = Icon(Icons.person, size: 140, color: bleu);

  @override
  Widget build(BuildContext context) => Container(
    width: 180,
    height: 180,
    clipBehavior: Clip.antiAlias,
    alignment: Alignment.center,
    decoration: const BoxDecoration(color: bleuClair, shape: BoxShape.circle),
    child: photo == null
        ? _vide
        : Image.memory(
            photo!,
            width: 180,
            height: 180,
            fit: BoxFit.cover,
            semanticLabel: 'Photo',
            errorBuilder: (_, _, _) => _vide,
          ),
  );
}

/// ✖ rouge à gauche, ✔ vert à droite, toujours à la même place.
class _OuiNon extends StatelessWidget {
  const _OuiNon({
    required this.oui,
    required this.non,
    required this.quandOui,
    required this.quandNon,
  });

  final String oui;
  final String non;
  final VoidCallback? quandOui;
  final VoidCallback? quandNon;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 16,
    children: [
      Expanded(
        child: GrandBouton(
          icone: Icons.close,
          texte: non,
          couleur: rouge,
          action: quandNon,
        ),
      ),
      Expanded(
        child: GrandBouton(
          icone: Icons.check,
          texte: oui,
          couleur: vert,
          action: quandOui,
        ),
      ),
    ],
  );
}

/// Sur iPhone, seul un vrai champ de texte fait apparaître le code du SMS
/// au-dessus du clavier.
class _CodeSmsIphone extends StatefulWidget {
  const _CodeSmsIphone({required this.actif, required this.quandComplet});

  final bool actif;
  final ValueChanged<String> quandComplet;

  @override
  State<_CodeSmsIphone> createState() => _CodeSmsIphoneState();
}

class _CodeSmsIphoneState extends State<_CodeSmsIphone> {
  final _saisie = TextEditingController();

  @override
  void dispose() {
    _saisie.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _saisie,
    autofocus: true,
    readOnly: !widget.actif,
    keyboardType: TextInputType.number,
    autofillHints: const [AutofillHints.oneTimeCode],
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(4),
    ],
    textAlign: TextAlign.center,
    style: const TextStyle(fontSize: 36, letterSpacing: 16, color: bleu),
    decoration: const InputDecoration(border: OutlineInputBorder()),
    onChanged: (code) {
      if (code.length < 4) return;
      _saisie.clear();
      widget.quandComplet(code);
    },
  );
}
