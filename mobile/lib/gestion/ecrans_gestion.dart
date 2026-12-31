import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

import '../entree/composants.dart';
import '../reseau/api.dart';
import '../tontines/ma_tontine.dart';
import '../voix/messages.dart';
import 'gestion.dart';

class EcransGestion extends StatelessWidget {
  const EcransGestion({super.key, required this.gestion});

  final Gestion gestion;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: gestion,
    builder: (context, _) {
      final g = gestion;
      return PageVocale(
        titre: switch (g.etape) {
          EtapeGestion.membres => 'Les membres',
          EtapeGestion.fiche || EtapeGestion.entre => 'Membre',
          EtapeGestion.code => 'QR code',
          EtapeGestion.confirmerBlocage ||
          EtapeGestion.bloque => 'Téléphone perdu',
        },
        tontine: g.tontine,
        retour: g.revenir,
        ecouter: g.ecouter,
        occupe: g.occupe,
        refus: g.erreur?.texte(g.valeurs),
        enfants: _corps(g),
      );
    },
  );

  List<Widget> _corps(Gestion g) {
    final libre = !g.occupe;
    return switch (g.etape) {
      EtapeGestion.membres => [
        if (g.membres case final membres?) ...[
          if (g.vide) ...[
            const GrandeImage(Icons.groups),
            Texte(Message.aucunMembre.texte()),
          ] else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                for (final m in membres)
                  _LigneMembre(
                    membre: m,
                    photo: g.photos[m.id],
                    peutInviter: g.tontine.peutInviter,
                    action: libre ? () => g.choisir(m) : null,
                  ),
              ],
            ),
        ] else if (libre)
          GrandBouton(
            icone: Icons.refresh,
            texte: 'Réessayer',
            action: g.charger,
          )
        else
          const Center(child: CircularProgressIndicator()),
      ],
      EtapeGestion.fiche => [
        Center(child: Portrait(photo: g.photos[g.choisi!.id])),
        Texte(g.choisi!.prenom, taille: 32),
        _Statut(entre: g.choisi!.entre),
        if (g.tontine.peutInviter)
          GrandBouton(
            icone: Icons.qr_code_2,
            texte: 'Montrer son QR code',
            action: libre ? g.inviter : null,
          ),
        if (g.peutBloquer)
          GrandBouton(
            icone: Icons.phonelink_lock,
            texte: 'Téléphone perdu',
            couleur: rouge,
            secondaire: true,
            action: libre ? g.demanderBlocage : null,
          ),
      ],
      EtapeGestion.code when g.perime => [
        const GrandeImage(Icons.timer_off, couleur: rouge),
        Texte(Message.codePerime.texte(), taille: 22),
        GrandBouton(
          icone: Icons.refresh,
          texte: 'Nouveau code',
          action: libre ? g.inviter : null,
        ),
      ],
      EtapeGestion.code when g.scanne => [
        const GrandeImage(Icons.hourglass_top),
        Texte(Message.codeScanne.texte(g.valeurs), taille: 22),
      ],
      EtapeGestion.code => [
        Texte(Message.montrerCode.texte(g.valeurs)),
        Center(child: QrAffiche(texte: g.texteQr)),
        if (g.invitation!.code case final code?)
          Column(
            children: [
              const Texte('Ou dictez ces chiffres :', taille: 16),
              Text(
                '${code.substring(0, 3)} ${code.substring(3)}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 40,
                  letterSpacing: 4,
                  fontWeight: FontWeight.bold,
                  color: bleu,
                ),
              ),
            ],
          ),
        Texte(
          'Encore ${g.resteS ~/ 60} min '
          '${(g.resteS % 60).toString().padLeft(2, '0')} s',
          taille: 16,
        ),
      ],
      EtapeGestion.entre => [
        const GrandeImage(Icons.check_circle, couleur: vert),
        Texte(Message.membreEntre.texte(g.valeurs), taille: 22),
        GrandBouton(
          icone: Icons.groups,
          texte: 'Les membres',
          action: libre ? g.revenir : null,
        ),
      ],
      EtapeGestion.confirmerBlocage => [
        Center(child: Portrait(photo: g.photos[g.choisi!.id])),
        Texte('Bloquer le téléphone de ${g.choisi!.prenom} ?', taille: 22),
        OuiNon(
          oui: 'Oui',
          non: 'Non',
          quandOui: libre ? g.bloquer : null,
          quandNon: libre ? g.revenir : null,
        ),
      ],
      EtapeGestion.bloque => [
        const GrandeImage(Icons.phonelink_lock, couleur: vert),
        Texte(Message.membreBloque.texte(), taille: 22),
        GrandBouton(
          icone: Icons.qr_code_2,
          texte: 'Montrer un nouveau code',
          action: libre ? g.inviter : null,
        ),
      ],
    };
  }
}

/// Entré ou non : une forme et un mot, pas seulement une couleur.
class _Statut extends StatelessWidget {
  const _Statut({required this.entre});

  final bool entre;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: 8,
    children: [
      Icon(
        entre ? Icons.check_circle : Icons.radio_button_unchecked,
        size: 28,
        color: entre ? vert : bleu,
      ),
      Flexible(
        child: Texte(
          entre ? 'Déjà dans l’application' : 'Pas encore dans l’application',
          taille: 18,
        ),
      ),
    ],
  );
}

class _LigneMembre extends StatelessWidget {
  const _LigneMembre({
    required this.membre,
    required this.photo,
    required this.peutInviter,
    required this.action,
  });

  final Membre membre;
  final Uint8List? photo;
  final bool peutInviter;
  final VoidCallback? action;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: action,
    style: OutlinedButton.styleFrom(
      foregroundColor: bleu,
      minimumSize: const Size.fromHeight(80),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      side: const BorderSide(color: trait, width: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    child: Row(
      spacing: 12,
      children: [
        Portrait(photo: photo, taille: 60),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                membre.moi ? '${membre.prenom} (vous)' : membre.prenom,
                style: const TextStyle(fontSize: 20),
              ),
              if (membre.role != Role.membre)
                Row(
                  spacing: 6,
                  children: [
                    Icon(membre.role.icone, size: 22),
                    Flexible(
                      child: Text(
                        membre.role.nom,
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                  ],
                ),
              if (membre.numeroFin case final fin?)
                Text('•• $fin', style: const TextStyle(fontSize: 15)),
            ],
          ),
        ),
        Icon(
          membre.entre
              ? Icons.check_circle
              : peutInviter
              ? Icons.qr_code_2
              : Icons.radio_button_unchecked,
          size: 36,
          color: membre.entre ? vert : bleu,
          semanticLabel: membre.entre
              ? 'Déjà dans l’application'
              : 'Pas encore dans l’application',
        ),
      ],
    ),
  );
}

/// QR code noir sur blanc, avec la marge blanche que les caméras attendent.
class QrAffiche extends StatelessWidget {
  const QrAffiche({super.key, required this.texte, this.taille = 260});

  final String texte;
  final double taille;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'QR code',
    child: CustomPaint(size: Size.square(taille), painter: _PeintreQr(texte)),
  );
}

class _PeintreQr extends CustomPainter {
  _PeintreQr(this.texte);

  static const _marge = 4;

  final String texte;
  late final _image = QrImage(
    QrCode(
      payload: QrPayload.fromString(texte),
      errorCorrectLevel: QrErrorCorrectLevel.medium,
    ),
  );

  @override
  void paint(Canvas canvas, Size taille) {
    canvas.drawRect(Offset.zero & taille, Paint()..color = Colors.white);
    final n = _image.moduleCount;
    final cote = taille.width / (n + 2 * _marge);
    // Un seul tracé : pas de fil blanc entre deux carrés voisins.
    final carres = Path();
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (_image.isDark(y, x)) {
          carres.addRect(
            Rect.fromLTWH((x + _marge) * cote, (y + _marge) * cote, cote, cote),
          );
        }
      }
    }
    canvas.drawPath(
      carres,
      Paint()
        ..color = Colors.black
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(_PeintreQr ancien) => ancien.texte != texte;
}
