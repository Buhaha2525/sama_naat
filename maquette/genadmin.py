import json,re
src=open('/tmp/g2/gen.py').read()
exec(src[:src.index('# ---- Icone')].replace("for f in P.glob('Ecran-*'): f.unlink()",""))
CSS='''.t{border-collapse:separate;border-spacing:0;overflow:clip;background:#fff;border:1px solid #DCE3EB;border-radius:14px}
.t th,.t td{padding:9px 16px;text-align:left;font-weight:400;border-bottom:1px solid #E6EBF1;font-variant-numeric:tabular-nums}
.t tbody th{font-weight:600}.t thead th{font-size:14px;font-weight:600;color:#55647A;background:#F8FAFC;padding-block:12px}
.t tbody tr:last-child th,.t tbody tr:last-child td{border-bottom:0}
button:focus-visible,input:focus-visible{outline:3px solid #7FA6D1;outline-offset:2px}
'''
HEAD=HEAD.replace('body{margin:0}\n','body{margin:0}\n'+CSS)
w('Admin.dc.html','Administration',open('admin.html').read(),open('admin.js').read(),{"nom":{"editor":"text","default":"Ma Tontine"},"vue":{"editor":None},"$preview":{"width":1280,"height":900}})
f=P/'Icone.dc.html';s=f.read_text()
if 'loupe:' not in s:
    s=s.replace("const I={","const I={\nloupe:'M11 4a7 7 0 1 0 0 14a7 7 0 1 0 0-14M16 16l4.5 4.5',message:'M4 5h16v11h-8l-5 4v-4H4zM8 9h8M8 12h5',liste:'M9 6h11M9 12h11M9 18h11M4.5 6h.01M4.5 12h.01M4.5 18h.01',reglages:'M4 7h9M17 7h3M4 17h3M11 17h9M15 5v4M9 15v4',",1);f.write_text(s)
c=json.loads((P/'canvas.json').read_text())
if not any(p['id']=='admin' for p in c['pages']): c['pages'].insert(1,{"id":"admin","name":"Administration web"})
c['boards']['Admin.dc.html']={"x":0,"y":0,"w":1280,"h":900,"title":"Administration (cliquable)","page":"admin","is_interactive":True,"expand":"fill"}
L=[('Admin.dc.html',)]
if 'Admin.dc.html' not in c['order']: c['order'].append('Admin.dc.html')
for i,(v,t) in enumerate([('resp','Gérants'),('fiche','Fiche d’un gérant'),('tont','Tontines'),('recl','Réclamations'),('journal','Journal des opérations'),('regl','Paramètres'),('form','Nouveau gérant')]):
    n=f'Admin-{v}.dc.html'
    w(n,t,f'<div style="min-height: 900px"><dc-import name="Admin" vue="{v}" hint-size="100%,900px"></dc-import></div>','class Component extends DCLogic { renderVals() { return {}; } }',{"$preview":{"width":1280,"height":900}})
    j=i+1
    c['boards'][n]={"x":(j%3)*1360,"y":(j//3)*1020,"w":1280,"h":900,"title":t,"page":"admin","expand":"fill"}
    if n not in c['order']: c['order'].append(n)
c['notes']['mode']['text']=c['notes']['mode']['text'].replace('en haut à droite','en haut à gauche de l’accueil')
(P/'canvas.json').write_text(json.dumps(c,ensure_ascii=False,indent=1))
