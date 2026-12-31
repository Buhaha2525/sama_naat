import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../creation/ecrans_creation.dart';
import '../gestion/ecrans_gestion.dart';
import '../participation/ecran_participation.dart';
import '../regles/ecran_regles.dart';
import '../tontines/ecrans_tontines.dart';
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
      if (e.gestion case final gestion?) return EcransGestion(gestion: gestion);
      if (e.participation case final participation?) {
        return EcranParticipation(participation: participation);
      }
      if (e.creation case final creation?) {
        return EcransCreation(creation: creation);
      }
      if (e.regles case final regles?) return EcranRegles(regles: regles);
      if (e.etape == Etape.mesTontines) return EcranMesTontines(entree: e);
      if (e.tontine case final tontine? when e.etape == Etape.accueil) {
        return AccueilTontine(entree: e, tontine: tontine);
      }
      final retour = switch (e.etape) {
        Etape.scanner => e.changerDeLangue,
        Etape.codeGerant || Etape.numero || Etape.codeSms => e.revenirAuScanner,
        _ => null,
      };
      return PageVocale(
        titre: _titre(e.etape),
        retour: retour,
        ecouter: e.ecouter,
        occupe: e.occupe,
        refus: e.erreur?.texte(e.valeurs),
        enfants: _corps(e),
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
    Etape.accueil ||
    Etape.mesTontines ||
    Etape.gestion ||
    Etape.creation ||
    Etape.regles ||
    Etape.participation => 'Bienvenue',
    Etape.arret => 'Arrêt',
  };

  List<Widget> _corps(Entree e) {
    final libre = !e.occupe;
    return switch (e.etape) {
      Etape.langue => [
        const GrandeImage(Icons.record_voice_over),
        const Texte('Choisissez votre langue'),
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
        const Texte('Placez le code du gérant dans le cadre.'),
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
        const Texte('Tapez les 6 chiffres donnés par votre gérant.'),
        PaveChiffres(
          key: const ValueKey(Etape.codeGerant),
          longueur: 6,
          actif: libre,
          quandComplet: e.codeGerant,
        ),
      ],
      Etape.numero => [
        const Texte('Tapez votre numéro de téléphone. +221'),
        PaveChiffres(
          key: const ValueKey(Etape.numero),
          longueur: 9,
          actif: libre,
          quandComplet: e.donnerNumero,
        ),
      ],
      Etape.codeSms => [
        Texte(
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
        Center(child: Portrait(photo: e.photo)),
        if (e.fiche.prenom case final prenom?) Texte(prenom, taille: 32),
        if (e.fiche.tontine case final tontine?) Texte(tontine),
        if (e.fiche.responsable case final gerant?) Texte('Gérant : $gerant'),
        OuiNon(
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
        const Texte(
          'L’application garde votre photo, votre prénom et vos paiements, '
          'pour que tout le monde sache qui a payé.',
        ),
        OuiNon(
          oui: 'Oui, d’accord',
          non: 'Non',
          quandOui: libre ? () => e.repondreConsentement(accepte: true) : null,
          quandNon: libre ? () => e.repondreConsentement(accepte: false) : null,
        ),
      ],
      Etape.choisirSecret => [
        const GrandeImage(Icons.lock_outline, taille: 64),
        const Texte('Choisissez un code secret de 4 chiffres.'),
        PaveChiffres(
          key: const ValueKey(Etape.choisirSecret),
          longueur: 4,
          cache: true,
          quandComplet: e.choisirSecret,
        ),
      ],
      Etape.repeterSecret => [
        const GrandeImage(Icons.repeat, taille: 64),
        const Texte('Tapez encore le même code secret.'),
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
          const GrandeImage(Icons.lock_outline, taille: 64),
        const Texte('Tapez votre code secret.'),
        PaveChiffres(
          key: const ValueKey(Etape.ouvrir),
          longueur: 4,
          cache: true,
          actif: libre,
          quandComplet: e.ouvrirParSecret,
        ),
      ],
      // Juste après l'entrée, tant que la liste des tontines n'est pas arrivée.
      // Les autres étapes ont leur propre écran.
      Etape.accueil ||
      Etape.mesTontines ||
      Etape.gestion ||
      Etape.creation ||
      Etape.regles ||
      Etape.participation => [
        const GrandeImage(Icons.check_circle, couleur: vert),
        Texte(Message.bienvenue.texte(e.valeurs), taille: 24),
      ],
      Etape.arret => [
        GrandeImage(
          e.motifArret == Message.accesBloque ||
                  e.motifArret == Message.telephoneFerme
              ? Icons.lock
              : Icons.qr_code_2,
          couleur: rouge,
        ),
        Texte(e.motifArret.texte(), taille: 22),
        GrandBouton(
          icone: Icons.qr_code_scanner,
          texte: 'Scanner un autre code',
          action: e.revenirAuScanner,
        ),
      ],
    };
  }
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
