import json,pathlib
P=pathlib.Path('/mnt/project-files/maquette/project')
for f in P.glob('Ecran-*'): f.unlink()
HEAD='''<!doctype html>
<html lang="fr">
<head>
<meta charset="utf-8">
<title>%s</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Figtree:wght@400;500;600;700&display=swap">
<style>
body{margin:0}
</style>
</helmet>
'''
def w(name,title,body,js,props): 
    (P/name).write_text(HEAD%title+body+"\n</x-dc>\n<script type=\"text/x-dc\" data-dc-script data-props='"+json.dumps(props,ensure_ascii=False).replace("'","&#39;")+"'>\n"+js+"\n</script>\n</body>\n</html>\n")

# ---- Icone
w('Icone.dc.html','Icône','''<svg aria-hidden="true" viewBox="0 0 24 24" width="{{s}}" height="{{s}}" style="display: block; flex: none"><path d="{{p}}" fill="none" stroke="{{c}}" stroke-width="{{e}}" stroke-linecap="round" stroke-linejoin="round"></path></svg>''','''const I={
cle:'M8 11.500a4.500 4.500 0 1 0 0 9a4.500 4.500 0 1 0 0-9M11.300 12.700L20 4M15.500 8.500l3 3M18 6l2.500 2.500',
retour:'M15 5l-7 7 7 7',suite:'M9 5l7 7-7 7',ok:'M5 12.5l4.5 4.5L19 7.5',non:'M6 6l12 12M18 6L6 18',plus:'M12 5v14M5 12h14',moins:'M5 12h14',
son:'M4 9v6h4l5 4V5L8 9zM16 9a4 4 0 0 1 0 6M18.500 6.500a8 8 0 0 1 0 11',
billet:'M2.500 6h19v12h-19zM12 9.300a2.700 2.700 0 1 0 0 5.400a2.700 2.700 0 1 0 0-5.400M6 12h.01M18 12h.01',
entree:'M12 3v11M7.500 9.500L12 14l4.500-4.500M4 15v5h16v-5',sortie:'M12 14V3M7.500 7.500L12 3l4.500 4.500M4 15v5h16v-5',dl:'M12 4v11M7.500 10.500L12 15l4.500-4.500M5 20h14',
cal:'M4 5h16v15H4zM4 10h16M8 3v4M16 3v4M8 14h.01M12 14h.01M16 14h.01',
gens:'M9 4a3.500 3.500 0 1 0 0 7a3.500 3.500 0 1 0 0-7M2.500 20c0-8 13-8 13 0M16 4.500a3.500 3.500 0 0 1 0 6.200M18 14.500c2.200.600 3.500 2.600 3.500 5.500',
personne:'M12 4a4 4 0 1 0 0 8a4 4 0 1 0 0-8M4.500 21c0-9 15-9 15 0',
benef:'M9 4a3.500 3.500 0 1 0 0 7a3.500 3.500 0 1 0 0-7M2.500 20c0-8 13-8 13 0M15.500 10l2.200 2.200L22 8',
partage2:'M12 3v6M12 9L5 15M12 9l7 6M12 9v6M5 15v4M19 15v4M12 15v4M3 20h4M10 20h4M17 20h4',
coffre:'M3 5h18v13H3zM6 18v2.500M18 18v2.500M12 8.500a3 3 0 1 0 0 6a3 3 0 1 0 0-6M12 11.500h.01',
recu:'M6 3h12v18l-3-2-3 2-3-2-3 2zM9 8h6M9 12h6',maison:'M4 11l8-7 8 7v9h-5v-6H9v6H4z',heure:'M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18M12 7v5l3 2',
tel:'M5 4h4l1.500 4.500L8.500 10a11 11 0 0 0 5.500 5.500l1.500-2L20 15v4a1.500 1.500 0 0 1-1.500 1.500A15.500 15.500 0 0 1 3.500 5.500A1.500 1.500 0 0 1 5 4z',
mobile:'M7 2.500h10v19H7zM11 18.500h2',qr:'M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h2v2h-2zM20 14v2M14 20h2M20 20h.01',
panier:'M3.500 9h17l-2 11h-13zM8 9l3-5M16 9l-3-5M9.500 13v3.500M14.500 13v3.500',graph:'M4 4v16h16M8.500 16v-4M12.500 16V8M16.500 16v-6',
nuage:'M7 18a4.500 4.500 0 0 1 0-9a5.500 5.500 0 0 1 10.500 1a4 4 0 0 1-.500 8z',nuageoff:'M7 18a4.500 4.500 0 0 1 0-9a5.500 5.500 0 0 1 10.500 1a4 4 0 0 1-.500 8zM4 4l16 17',
micro:'M12 3a3 3 0 0 1 3 3v5a3 3 0 0 1-6 0V6a3 3 0 0 1 3-3M5.500 11a6.500 6.500 0 0 0 13 0M12 17.500V21',photo:'M4 8h3.500L9 5h6l1.500 3H20v11H4zM12 10a3.500 3.500 0 1 0 0 7a3.500 3.500 0 1 0 0-7',
doigt:'M6 17v-6a6 6 0 0 1 12 0v3M9 20v-9a3 3 0 0 1 6 0v7M12 11v10',alerte:'M12 4l9 16H3zM12 10v4M12 17h.01',info:'M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18M12 11v5M12 8h.01',
edit:'M4 20h4L19 9l-4-4L4 16z',globe:'M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18M3 12h18M12 3c5 5 5 13 0 18M12 3c-5 5-5 13 0 18',
cycle:'M4 12a8 8 0 0 1 14-5l2 2M20 4v5h-5M20 12a8 8 0 0 1-14 5l-2-2M4 20v-5h5',cadenas:'M6 11h12v9H6zM8.500 11V8a3.500 3.500 0 0 1 7 0v3',
partage:'M12 15V4M8 7.500L12 4l4 3.500M6 11H5v9h14v-9h-1'};
class Component extends DCLogic{renderVals(){const s=Number(this.props.s??48);return {s,p:I[this.props.n]||I.info,c:this.props.c??'#16365C',e:s<20?2.6:s>38?1.6:2}}}''',{"n":{"editor":"text","default":"billet"},"$preview":{"width":48,"height":48}})

# ---- Visage
w('Visage.dc.html','Visage','''<svg role="img" aria-label="{{q}}" viewBox="0 0 100 100" width="{{s}}" height="{{s}}" style="display: block; flex: none; border-radius: 50%">
<rect width="100" height="100" fill="{{fond}}"></rect>
<path d="M8 104c2-26 20-32 42-32s40 6 42 32z" fill="{{tissu}}"></path>
<path d="M36 74c4 12 24 12 28 0l-4-4H40z" fill="{{peau2}}"></path>
<path d="M41 58h18v18c-4 6-14 6-18 0z" fill="{{peau2}}"></path>
<ellipse cx="50" cy="46" rx="21" ry="25" fill="{{peau}}"></ellipse>
<ellipse cx="28.500" cy="48" rx="4" ry="6" fill="{{peau}}"></ellipse><ellipse cx="71.500" cy="48" rx="4" ry="6" fill="{{peau}}"></ellipse>
<path d="{{coiffe}}" fill="{{tete}}"></path>
<path d="{{pli}}" fill="none" stroke="{{fond}}" stroke-width="2.500" stroke-linecap="round"></path>
</svg>''','''const N='Awa,Mariama,Moussa,Coumba,Ibrahima,Aminata,Ousmane,Rokhaya,Sokhna,Cheikh,Bineta,Modou,Astou,Ndeye,Pape,Adama,Dieynaba,Seynabou,Lamine,Yacine,Fatou,Khady,Sira,Marième'.split(',');
const H='Moussa,Ibrahima,Ousmane,Cheikh,Modou,Pape,Adama,Lamine'.split(',');
const F=['#D5DDE6','#DCE3DE','#E2DDD8','#D8DBE6','#DFE3E6'], T=['#6E3B4C','#16365C','#2F5D62','#8A5A3C','#4A4668','#1E6B45'], P=[['#8A5232','#6E3E24'],['#6B3D26','#522C1A'],['#A3673F','#83502F'],['#54301F','#3F2215']];
const K={Fatou:['#DCE3DE','#1E6B45','#1E6B45'],Khady:['#E2DDD8','#4A4668','#4A4668'],Awa:['#D5DDE6','#6E3B4C','#6E3B4C']};
class Component extends DCLogic{
renderVals(){
const q=this.props.q??'Awa', i=Math.max(0,N.indexOf(q)), h=H.includes(q), k=K[q]||[F[i%5],T[(i*5+1)%6],T[(i*5+1)%6]], p=P[(i*3)%4];
return {q,s:this.props.s??100,fond:k[0],tissu:k[1],tete:h?(i%2?'#22130D':'#FFFFFF'):k[2],peau:p[0],peau2:p[1],
coiffe:h?(i%2?'M28 44c-3-30 47-30 44 0-3-10-9-13-22-13s-19 3-22 13z':'M29 34c0-6 1-17 5-18q16-5 32 0c4 1 5 12 5 18q-21-6-42 0z'):'M27 45C14 8 58 4 66 14c10-14 28-2 14 10-3 3-6 4-7 6 1 5 1 10 0 15-7-12-39-12-46 0z',
pli:h?'M0 0':'M34 28q14-12 32-12M40 32q14-6 28-4', };
}}''',{"q":{"editor":"text","default":"Awa"},"$preview":{"width":100,"height":100}})

# ---- Billet
w('Billet.dc.html','Billet','''<svg role="img" aria-label="{{v}} francs" viewBox="{{vb}}" width="{{s}}" height="{{h}}" style="display: block; flex: none">
<sc-if value="{{billet}}" hint-placeholder-val="{{ true }}"><g>
<rect x="1" y="1" width="118" height="62" rx="5" fill="{{f}}" stroke="#FFFFFF" stroke-width="2"></rect>
<rect x="7" y="7" width="106" height="50" rx="2" fill="{{clair}}"></rect>
<circle cx="97" cy="32" r="11" fill="none" stroke="{{f}}" stroke-width="2.500"></circle><circle cx="97" cy="32" r="5" fill="{{f}}"></circle>
<text x="12" y="39" font-family="Figtree, sans-serif" font-weight="700" font-size="{{fs}}" fill="{{f}}">{{t}}</text>
</g></sc-if>
<sc-if value="{{piece}}" hint-placeholder-val="{{ false }}"><g>
<circle cx="32" cy="32" r="30" fill="#8F969E"></circle><circle cx="32" cy="32" r="21" fill="#E3B23C"></circle>
<text x="32" y="39" text-anchor="middle" font-family="Figtree, sans-serif" font-weight="700" font-size="19" fill="#3A2A05">{{t}}</text>
</g></sc-if>
</svg>''','''const C={10000:['#5B2A86','#EADDF5'],5000:['#1F7A3D','#D8F0DE'],2000:['#2458A6','#D8E6FA'],1000:['#B3372B','#FBDDD6']};
class Component extends DCLogic{
renderVals(){
const v=Number(this.props.v??5000), s=Number(this.props.s??120), c=C[v], b=!!c, t=v>=1000?(v/1000)+' 000':String(v);
return {v,t,billet:b,piece:!b,s:b?s:Math.round(s*64/120),h:Math.round(s*64/120),vb:b?'0 0 120 64':'0 0 64 64',f:c?c[0]:'#000',clair:c?c[1]:'#fff',fs:v===10000?21:24};
}}''',{"v":{"editor":"int","default":5000},"$preview":{"width":120,"height":64}})

# ---- Main
BODY=open('/tmp/g2/main.html').read(); JS=open('/tmp/g2/main.js').read()
w('Main.dc.html','Maquette cliquable',BODY,JS,{"nom":{"editor":"text","default":"Ma Tontine"},"internet":{"editor":"boolean","default":True},"ecran":{"editor":None},"scene":{"editor":None},"$preview":{"width":390,"height":844}})

rows=[("Entrer dans l’application",[("langue","Bienvenue et langue"),("tel","Connexion"),("otp","Code de vérification"),("qr","QR code du gérant"),("identite","Vérifier son identité")]),
("Membre",[("membre","Accueil membre"),("suivi","Qui a payé ?"),("payer","Payer"),("attente","Remettre le paiement"),("confirmer","Confirmer le paiement"),("recu","Reçu"),("conteste","Paiement contesté"),("tour","Mon tour"),("benef","Bénéficiaires"),("histo","Cotisations et paiements"),("participations","Mes tontines"),("contact","Contact")]),
("Trésorière",[("tresorier","Accueil trésorière"),("encaisser","Encaisser"),("saisie","Nouveau paiement"),("verif","Vérifier le paiement"),("doigt","Empreinte"),("note","Paiement enregistré"),("remises","Remettre l’argent"),("remise","Remise d’argent"),("caisse","Compter la caisse"),("sync","Opérations et envoi")]),
("Gérante de la tontine",[("responsable","Accueil gérante"),("maPart","Ma participation"),("suiviG","Qui a payé ? (gérante)"),("membres","Membres"),("fiche","Fiche membre"),("ajout","Nouveau membre"),("tours","Tours"),("partage","Répartition"),("part","Montant à attribuer"),("relire","Vérifier la répartition"),("valide","Répartition validée"),("rapports","Rapports")]),
("Régler un paiement contesté",[("responsableL","Alerte sur l’accueil"),("litige","Écouter et décider"),("litMotif","Garder, avec un motif"),("litMotifA","Annuler, avec un motif"),("litOK","Décision enregistrée"),("avisM","Message au membre"),("avisT","Message à la trésorière")]),
("Confirmer l’argent reçu",[("argentRecu","Avez-vous reçu l’argent ?"),("recuOui","Réponse Oui"),("recuNon","Réponse Non"),("nonRecu","Alerte chez la gérante"),("remis","Sans smartphone : remise"),("carte","Sans smartphone : sa carte"),("place","Sans smartphone : sa réponse"),("placeOK","Sans smartphone : réponse notée")]),
("Inviter un nouveau membre",[("ficheI","Fiche : bouton Inviter"),("invite","QR code à montrer"),("inviteCode","Code à dicter"),("inviteX","Code expiré"),("code6","Nouveau membre : taper le code"),("identiteS","Nouveau membre : est-ce vous ?"),("bienvenue","Nouveau membre : bienvenue"),("codeKO","Nouveau membre : code expiré")]),
("Revoir les anciens tours",[("suivi5","Tour précédent (membre)"),("suivi1","Premier tour"),("suiviG5","Tour précédent (gérante)")]),
("Un rôle par tontine, et l’épargne partagée",[("tontines","Choisir sa tontine et son rôle"),("autre","Simple membre ailleurs"),("epargne","Épargne (membre)"),("epargneG","Épargne (gérante)"),("partageFin","Jour du partage"),("regles","Règles et historique")]),
("Créer une tontine",[("c0","Type de tontine"),("c1","Nom et image"),("c2","Cotisation"),("cd","Durée de l’épargne"),("c3","Membres"),("c4","Résumé")])]
boards={"Main.dc.html":{"x":0,"y":0,"w":390,"h":844,"title":"Maquette cliquable","is_interactive":True,"page":"ecrans"}}
order=["Main.dc.html"]; notes={"mode":{"x":470,"y":0,"w":420,"size":"m","fill":"yellow","page":"ecrans","text":"Commencer ici : lancer « Maquette cliquable ».\n\nLa photo en haut à droite change de téléphone : Awa (membre), Fatou (trésorière), Khady (gérante ici, simple membre à Thiès).\n\nBandeau bleu avec une clé : gérante. Bandeau vert avec une personne : simple membre.\n\nLes noms et les montants sont des exemples."},
"reg":{"x":930,"y":0,"w":420,"size":"m","fill":"blue","page":"ecrans","text":"Réglages (Tweaks) de la maquette :\n• internet : couper le réseau pour voir l’application hors ligne\n• nom : changer le nom de l’application\n\nLes portraits dessinés seront remplacés par les vraies photos des membres."}}
y=1300
for r,(t,scr) in enumerate(rows):
    notes[f"t{r}"]={"x":0,"y":y-240,"text":t,"kind":"title1","maxW":1840,"page":"ecrans"}
    for i,(e,ti) in enumerate(scr):
        f=f"Ecran-{e}.dc.html"
        w(f,ti,f'<div style="width: 390px; height: 844px; overflow: hidden"><dc-import name="Main" ecran="{'fiche' if e=='ficheI' else 'invite' if e=='inviteX' else 'identite' if e=='identiteS' else 'suivi' if e.startswith('suivi') else 'epargne' if e=='epargneG' else 'responsable' if e=='responsableL' else 'litMotif' if e=='litMotifA' else e}" scene="{e}" hint-size="390px,844px"></dc-import></div>',"class Component extends DCLogic { renderVals() { return {}; } }",{"$preview":{"width":390,"height":844}})
        boards[f]={"x":i*470,"y":y,"w":390,"h":844,"title":ti,"page":"ecrans"}; order.append(f)
    y+=844+400
for i,(n,a,b) in enumerate([("Icone",48,48),("Visage",100,100),("Billet",120,64)]):
    boards[n+".dc.html"]={"x":i*220,"y":0,"w":a,"h":b,"title":n,"page":"elements"}; order.append(n+".dc.html")
(P/'canvas.json').write_text(json.dumps({"v":3,"createdOnFiles":{"v":1,"at":"2026-12-28T21:15:00Z"},"title":"Maquette application tontine","launch":{"view":"canvas","page":"ecrans"},"pages":[{"id":"ecrans","name":"Écrans"},{"id":"elements","name":"Éléments"}],"boards":boards,"order":order,"notes":notes,"designSystems":[]},ensure_ascii=False,indent=1))
print(len(boards))
