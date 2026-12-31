# Fabrique essai.html (version d'essai pour téléphone, MQ-07) depuis la maquette : python3 genessai.py DOSSIER_MAQUETTE
import re,sys,pathlib
P=pathlib.Path(sys.argv[1]); ici=pathlib.Path(__file__).parent
s=(ici/'essai.src.html').read_text()
def rem(a,b,t):
    assert t.count(a)==1,(a,t.count(a)); return t.replace(a,b)
t=(P/'main.html').read_text()
t=rem('width: 390px; height: 844px; box-sizing','width: 100%; height: 100%; box-sizing',t)
# caméra simulée : le cadre est vide, la personne doit viser la carte imprimée
t=rem('<rect x="-1.500" y="-1.500" width="28" height="28" rx="1" fill="#FFFFFF"></rect><path d="{{qrd}}" fill="#0E2440"></path>','',t)
part={'MAIN_T':t,'MAIN_J':(P/'main.js').read_text()}
for n in ('Icone','Visage','Billet'):
    x=(P/'project'/f'{n}.dc.html').read_text()
    part[n.upper()+'_T']=re.search(r'</helmet>(.*?)</x-dc>',x,re.S)[1]
    part[n.upper()+'_J']=re.search(r'<script type="text/x-dc"[^>]*>(.*?)</script>',x,re.S)[1]
for k,v in part.items():
    assert '</script' not in v; s=rem('@@'+k+'@@',v,s)
(ici/'essai.html').write_text(s); print(len(s))
