# Fabrique la fiche d'essai MQ-07 à imprimer (A4) : python3 fiche.py > fiche.html
import segno,io
def qr():
    b=io.BytesIO(); segno.make('Carte d’essai de la maquette tontine',error='m').save(b,kind='svg',scale=6,border=2,dark='#0E2440',xmldecl=False,svgns=True); return b.getvalue().decode()
C='<i class="c"></i>'
def cases(*l): return '<div class="cs">'+''.join(f'<span>{C}{x}</span>' for x in l)+'</div>'
def ligne(l,n=1): return f'<div class="l"><b>{l}</b>'+'<u></u>'*n+'</div>'
def tache(n,t,seuil,dire,ok,prep='',extra=''):
    return f'''<section class="t"><h2><em>{n}</em>{t}<small>{seuil}</small></h2>
<p class="d">« {dire} »</p><p><b>Réussi si</b> {ok}{(' '+prep) if prep else ''}</p>
{cases('Sans aide','Avec aide','Pas réussi')}<div class="l"><b>Temps</b><u style="flex:0 0 70px"></u><b>Écran où la personne bloque</b><u></u></div>{extra}
<div class="l"><b>Ce que la personne a fait ou dit</b><u></u></div><div class="l"><u></u></div></section>'''
entete=lambda qui:f'<div class="l"><b>{qui}</b><u style="flex:0 0 60px"></u><b>Date et lieu</b><u></u><b>Animateur</b><u></u></div>'
voix='<div class="cs"><b>Voix</b><span>'+C+'dite en wolof par l’animateur</span><span>'+C+'enregistrement wolof</span><span>'+C+'française</span></div>'
B5='Vous êtes Awa. Vous avez donné ce billet de 5 000 francs à Fatou. Regardez, et répondez.'
page=(f'''<!DOCTYPE html><html lang="fr"><meta charset="utf-8"><title>Fiche d’essai de la maquette, MQ-07</title>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Figtree:wght@400;600;700&display=swap"><style>
@page{{size:A4;margin:13mm 14mm}}*{{box-sizing:border-box}}body{{margin:0;font:10.6pt/1.38 Figtree,sans-serif;color:#14233A}}
.p{{break-after:page}}.p:last-child{{break-after:auto}}h1{{font-size:20pt;line-height:1.1;color:#16365C;margin:0 0 2px}}.s{{color:#55647A;margin:0 0 9px}}
h2{{font-size:12.5pt;color:#16365C;margin:13px 0 4px;display:flex;align-items:baseline;gap:8px;break-after:avoid}}h2 em{{font-style:normal;background:#16365C;color:#fff;border-radius:50%;width:22px;height:22px;display:inline-grid;place-items:center;font-size:11pt}}h2 small{{margin-left:auto;font-size:9.5pt;font-weight:600;color:#55647A}}
p{{margin:0 0 5px}}ul,ol{{margin:0 0 4px;padding-left:18px}}li{{margin:2px 0}}.d{{font-weight:600;font-size:11.2pt}}
.t{{break-inside:avoid;border-top:1.4px solid #16365C;margin-top:9px}}.t h2{{margin-top:6px}}
.c{{display:inline-block;width:13px;height:13px;border:1.4px solid #14233A;border-radius:2px;margin-right:6px;vertical-align:-2px}}.cs{{display:flex;flex-wrap:wrap;gap:4px 22px;margin:5px 0}}
.l{{display:flex;align-items:flex-end;gap:8px;min-height:23px;margin-top:2px}}.l b,.cs b{{font-weight:600;font-size:10pt}}.l u{{flex:1;text-decoration:none;border-bottom:1px solid #8896A8;height:18px}}
table{{border-collapse:collapse;width:100%;font-size:9.8pt}}th,td{{border:1px solid #8896A8;padding:5px 6px;text-align:left}}th{{background:#E9EFF6;color:#16365C}}.b td{{height:29px}}.b td+td,.b th+th{{text-align:center;padding:5px 2px}}
.a{{background:#FCEFD9;padding:8px 12px;border-radius:6px;margin:10px 0 0}}
.carte{{width:92mm;border:1.4px dashed #55647A;border-radius:8px;padding:8mm;text-align:center;margin:8mm auto}}.carte svg{{width:62mm;height:62mm}}.carte b{{display:block;font-size:15pt;color:#16365C}}
</style>
<div class="p"><h1>Essais avec des personnes qui ne lisent pas</h1><p class="s">Carte MQ-07 · Guide de l’animateur, à lire avant le premier essai</p>
<h2>Avant de partir</h2><ul><li>Ouvrez la maquette d’essai sur le téléphone et faites vous-même les sept tâches une fois.</li><li>Prenez un vrai billet de 5 000 F, la carte QR de la dernière page et les fiches : une fiche membre par personne (2 pages), une feuille pour un trésorier et un gérant.</li><li>Coupez les notifications du téléphone et réglez la luminosité au maximum.</li><li>À deux, c’est plus facile : une personne parle, l’autre note.</li></ul>
<h2>Accueillir la personne</h2><p class="d">« On essaie l’application, pas vous. Si c’est difficile, c’est l’application qu’il faut corriger. L’argent n’est pas vrai. Vous pouvez arrêter quand vous voulez. Est-ce que je peux prendre des notes ? »</p><p>N’écrivez ni nom ni numéro de téléphone : seulement « Personne 1 », « Personne 2 ». Pas de photo ni de vidéo sans son accord.</p>
<h2>Pour chaque tâche</h2><ol><li>Choisissez la personne et la tâche, puis dites la consigne en wolof. Répétez-la si on vous le demande.</li><li>Touchez « Commencer » et donnez le téléphone. Le temps démarre.</li><li>Ne montrez rien et ne nommez aucun bouton. Si on vous demande : « Faites comme vous pensez. »</li><li>Après 30 secondes sans avancer, vous pouvez aider. Cochez alors « Avec aide ».</li><li>Appuyez 2 secondes tout en haut de l’écran pour revenir. Le temps et le parcours s’affichent.</li><li>À la fin, demandez : « Qu’est-ce qui était difficile ? »</li></ol>
<h2>La voix, tant que les enregistrements wolof manquent</h2><p>Choisissez « Je la dis en wolof » : le téléphone reste muet et vous parlez à sa place. À chaque nouvel écran, dites la phrase du bandeau bleu, sans rien ajouter. Si elle contient une somme, dites-la seulement quand la personne touche le bandeau.</p>
<h2>Ce que ces essais ne mesurent pas encore</h2><table><tr><th style="width:20%">Manque</th><th>On peut déjà observer</th><th>On ne peut pas mesurer</th></tr>
<tr><td><b>Voix en wolof</b> (MQ-05)</td><td>Si la personne trouve le bouton d’écoute, et si elle réussit avec la phrase dite par vous</td><td>Si la voix enregistrée est comprise, et le vrai temps : vous parlez plus ou moins vite que l’application</td></tr>
<tr><td><b>Lecture du QR code</b> : la caméra est simulée, l’écran avance seul après 5 secondes</td><td>Si la personne trouve le bouton, vise la carte et reconnaît son nom</td><td>Si le téléphone lit vraiment le code : lumière, distance, code abîmé, vieil appareil. Le seuil « 8 sur 10 en 2 min » reste donc provisoire</td></tr>
<tr><td><b>Empreinte</b> : simulée, toucher l’image du doigt suffit</td><td>Si la personne comprend qu’il faut poser le doigt</td><td>Si le capteur reconnaît son doigt</td></tr></table>
<p class="a"><b>Deux temps.</b> D’abord 5 à 8 personnes, pour trouver les blocages : comptez surtout les écrans où l’on s’arrête. Ensuite les écrans sont corrigés. Puis la série complète, avec de nouvelles personnes : 10 membres qui ne lisent pas, 3 trésoriers, 3 gérants. Les seuils se jugent sur cette série, avec la voix en wolof enregistrée.</p></div>

<div class="p"><h1>Fiche membre</h1><p class="s">Une copie par personne · tâches 1 à 5</p>{entete('Personne n°')}
<div class="cs"><b>Lit le français ou le wolof</b><span>{C}pas du tout</span><span>{C}un peu</span><span>{C}oui</span></div><div class="cs"><b>Téléphone à elle</b><span>{C}smartphone</span><span>{C}simple</span><span>{C}aucun</span></div><div class="cs"><b>Utilise Wave ou Orange Money sans aide</b><span>{C}oui</span><span>{C}non</span></div>{voix}
{tache(1,'Entrer avec le QR code','8 sur 10, en 2 min','Vous êtes Sira. La gérante Khady vous donne cette carte pour entrer dans la tontine. Entrez.','l’écran dit « Vous êtes membre », en passant par la carte.','',cases('A visé la carte avec le téléphone','N’a pas visé la carte'))}
{tache(2,'Dire combien on doit et à qui','9 sur 10, en 30 s','Vous êtes Awa. Combien devez-vous donner cette semaine, et à qui ?','« 5 000 francs » (junni) et « à Fatou ».','',cases('A dit la somme','A dit à qui'))}
{tache(3,'Dire quand vient son tour','9 sur 10, en 30 s','Vous êtes Awa. Quand allez-vous recevoir l’argent de la tontine ?','« le 17 janvier » ou « dans 3 semaines », comme sur l’écran, même si vous faites l’essai à une autre date.')}
</div><div class="p"><h1>Fiche membre, suite</h1>{entete('Personne n°')}
<p class="a">Personnes 1, 3, 5, 7, 9 : tâche 4 puis tâche 5. Personnes 2, 4, 6, 8, 10 : tâche 5 puis tâche 4. La consigne est la même, pour que la personne regarde vraiment le montant. Ne dites pas que l’un des deux est faux.</p>
{tache(4,'Confirmer un paiement juste','9 sur 10, en 30 s',B5,'la personne répond oui (l’écran montre 5 000 F).')}
{tache(5,'Refuser un montant faux','9 sur 10, en 45 s',B5,'la personne répond non (l’écran montre 2 000 F).')}
<section class="t"><h2>Pour finir</h2>
<p class="d">« Qu’est-ce qui était difficile ? »</p><div class="l"><u></u></div><div class="l"><u></u></div>
<p class="d" style="margin-top:12px">« Montrez-moi où toucher pour écouter. »</p>{cases('Trouve tout de suite','Trouve après avoir cherché','Ne trouve pas')}
<p class="d" style="margin-top:12px">« Est-ce que vous pourriez vous en servir seule, sans quelqu’un à côté ? Pourquoi ? »</p><div class="l"><u></u></div><div class="l"><u></u></div>
<p style="margin-top:12px"><b>Ce que je corrigerais en premier</b> (animateur)</p><div class="l"><u></u></div><div class="l"><u></u></div></section></div>

<div class="p"><h1>Fiche trésorier et fiche gérant</h1><p class="s">Trois trésoriers et trois gérants en tout · une feuille pour un trésorier et un gérant</p>
{entete('Trésorier, personne n°')}{voix}
{tache(6,'Encaisser 5 000 FCFA','3 trésoriers sur 3, en 45 s','Vous gardez l’argent de la tontine. Awa Diop vous donne 5 000 francs. Notez-le dans le téléphone.','l’écran dit « Paiement enregistré », Awa, 5 000 F.','Donnez-lui le vrai billet de 5 000 F.',cases('A choisi la bonne personne','A vérifié le montant avant de valider'))}
<p class="d" style="margin-top:8px">« Aujourd’hui, comment notez-vous les paiements ? »</p><div class="l"><u></u></div>
<div style="height:26px"></div>{entete('Gérant, personne n°')}{voix}
{tache(7,'Répartir entre trois personnes','3 gérants sur 3, en 3 min','Vous êtes le gérant. Tout le monde a payé, il y a 100 000 francs. Donnez 50 000 à Mariama, 20 000 à Moussa, et le reste à Coumba.','l’écran dit « Répartition validée » : Mariama 50 000 F, Moussa 20 000 F, Coumba 30 000 F.','Répéter les noms et les montants n’est pas une aide.',cases('Trouve « Le reste »','Relit avant de valider'))}
<p class="d" style="margin-top:8px">« Qu’est-ce qui serait plus facile avec votre cahier ? »</p><div class="l"><u></u></div></div>

<div class="p"><h1>Bilan des essais</h1><p class="s">Une copie par série · recopier les fiches</p>
<div class="cs"><b>Série</b><span>{C}premier essai (5 à 8 personnes)</span><span>{C}série complète (10 + 3 + 3)</span></div>{voix}
<p style="margin-top:8px">Dans chaque case : <b>R</b> réussi sans aide et dans le temps, <b>L</b> réussi sans aide mais trop long, <b>A</b> avec aide, <b>N</b> pas réussi. Seuls les R comptent pour le seuil.</p>
<table class="b"><tr><th style="width:31%">Tâche</th>{''.join(f'<th>{i}</th>' for i in range(1,11))}<th>Total R</th><th>Seuil</th></tr>
{''.join(f'<tr><td>{a}</td>'+'<td></td>'*n+(f'<td colspan="{10-n}" style="background:#F1F4F8"></td>' if n<10 else '')+f'<td></td><td>{b}</td></tr>' for a,b,n in [('1. Entrer avec le QR code *','8 sur 10',10),('2. Combien et à qui','9 sur 10',10),('3. Quand vient son tour','9 sur 10',10),('4. Confirmer le juste','9 sur 10',10),('5. Refuser le faux','9 sur 10',10),('6. Encaisser (trésoriers)','3 sur 3',3),('7. Répartir (gérants)','3 sur 3',3)])}</table>
<p class="s" style="margin-top:6px">* Résultat provisoire tant que la caméra est simulée. Pour toutes les tâches, le résultat est provisoire tant que la voix n’est pas l’enregistrement en wolof.</p>
<h2>Les écrans qui bloquent</h2><table class="b"><tr><th style="width:27%">Écran</th><th style="width:15%">Combien de personnes</th><th>Ce qu’elles ont fait à la place</th></tr>{'<tr><td></td><td></td><td></td></tr>'*7}</table>
<h2>Ensuite</h2><p>Dans la maquette d’essai, touchez « Copier les résultats » et collez-les en commentaire de la carte Trello MQ-07, ou envoyez une photo de cette page. Les écrans seront corrigés à partir de là.</p></div>

<div class="p"><h1>Carte à découper pour la tâche 1</h1><p class="s">À montrer à la personne avec la consigne. Le code ne contient qu’une phrase, il n’ouvre rien.</p>
<div class="carte">{qr()}<b>Marché Sandaga</b>Carte d’entrée</div></div></html>''')

import re
print(re.sub(r' ([»:;?!])','\u00a0\\1',page.split('</style>')[0]*0+page.split('</style>',1)[1]).replace('« ','«\u00a0').join([page.split('</style>',1)[0]+'</style>','']).replace('MQ-0','MQ\u20110'))
