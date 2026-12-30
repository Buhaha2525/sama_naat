/// Écrit un montant entier de FCFA comme au Sénégal : « 1 000 000 F ».
///
/// Un montant est toujours un [int], jamais un nombre à virgule. Les espaces
/// sont insécables pour que le montant ne soit jamais coupé en fin de ligne.
String formaterFcfa(int montant) {
  final chiffres = montant.abs().toString();
  final sortie = StringBuffer(montant < 0 ? '-' : '');
  for (var i = 0; i < chiffres.length; i++) {
    if (i > 0 && (chiffres.length - i) % 3 == 0) sortie.write('\u00a0');
    sortie.write(chiffres[i]);
  }
  return '$sortie\u00a0F';
}
