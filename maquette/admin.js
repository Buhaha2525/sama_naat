const RESP=[['khady','Khady Mbodj','77 555 01 07','Dakar','Actif'],['ndeye','Ndèye Gaye','77 555 01 21','Thiès','Actif'],['mamadou','Mamadou Lo','77 555 01 33','Saint-Louis','Suspendu'],['aissatou','Aïssatou Dème','77 555 01 46','Kaolack','Actif'],['ibou','Ibou Sané','77 555 01 58','Ziguinchor','À valider'],['marieme','Marième Kébé','77 555 01 64','Rufisque','Actif']].map(([id,nom,tel,ville,etat])=>({id,nom,tel,ville,etat}));
const TONT=[['Marché Sandaga','khady',24,'5 000 F par semaine','Active'],['Quartier Médina','khady',15,'2 000 F par semaine','Brouillon'],['Couturières de Thiès','ndeye',25,'10 000 F par mois','Active'],['Marché central','ndeye',20,'2 000 F par jour','Active'],['Femmes de Randoulène','ndeye',16,'5 000 F par semaine','Active'],['Pêcheurs de Guet Ndar','mamadou',18,'5 000 F par semaine','Suspendue'],['Marché de Kaolack','aissatou',20,'5 000 F par semaine','Active'],['Voisines de Médina Baye','aissatou',15,'2 000 F par semaine','Active'],['Transporteurs','ibou',22,'10 000 F par mois','Brouillon'],['Mareyeuses de Rufisque','marieme',25,'5 000 F par semaine','Active'],['Famille Kébé','marieme',15,'10 000 F par mois','Terminée']].map(([nom,r,nm,cot,etat])=>({nom,r,nm,cot:cot.replace(/(\d) (\d|F)/g,'$1\u00a0$2').replace(/(\d) F/,'$1\u00a0F'),etat,type:/Voisines|Kébé/.test(nom)?'Épargne et partage':'Chacun son tour'}));
const RECL=[{id:'R-014',objet:'Paiement contesté',qui:'Awa Diop',date:'29 décembre',etat:'Nouvelle',texte:'Awa Diop répond « Non » à un paiement de 5\u00a0000 F enregistré par la trésorière. Le montant est bloqué. La décision revient à la gérante.',infos:[['Tontine','Marché Sandaga'],['Gérant','Khady Mbodj'],['Montant bloqué','5\u00a0000 F']]},
{id:'R-013',objet:'Téléphone perdu',qui:'Cheikh Mbaye',date:'28 décembre',etat:'Nouvelle',tel:1,texte:'Cheikh Mbaye a perdu son téléphone et demande de bloquer l’accès à son compte.',infos:[['Tontine','Marché Sandaga'],['Gérant','Khady Mbodj'],['Téléphone','77 555 01 51']]},
{id:'R-012',objet:'Compte bloqué',qui:'Sokhna Diallo',date:'27 décembre',etat:'En cours',texte:'Cinq erreurs de code secret. La gérante doit vérifier l’identité avant de rétablir l’accès.',infos:[['Tontine','Marché Sandaga'],['Gérant','Khady Mbodj'],['Téléphone','77 555 01 50']]},
{id:'R-011',objet:'Remise non reçue',qui:'Rokhaya Faye',date:'27 décembre',etat:'Résolue',texte:'La remise du tour 5 n’était pas confirmée. Rokhaya Faye a depuis confirmé avoir reçu l’argent.',infos:[['Tontine','Marché Sandaga'],['Gérant','Khady Mbodj'],['Montant','60\u00a0000 F']]}];
const JOUR=[['29 déc. · 16:42','Awa Diop','Paiement contesté','5\u00a0000 F, Marché Sandaga'],['29 déc. · 15:10','Fatou Sène','Paiement enregistré','5\u00a0000 F, Awa Diop, espèces'],['29 déc. · 11:05','Ibou Sané','Demande de compte','Gérant, Ziguinchor'],['28 déc. · 18:20','Cheikh Mbaye','Réclamation envoyée','Téléphone perdu'],['27 déc. · 19:31','Rokhaya Faye','Réception confirmée','60\u00a0000 F, tour 5'],['27 déc. · 18:54','Fatou Sène','Remise enregistrée','60\u00a0000 F, Rokhaya Faye'],['27 déc. · 17:15','Khady Mbodj','Répartition validée','Tour 5, 100\u00a0000 F'],['22 déc. · 09:40','Administrateur','Compte suspendu','Mamadou Lo, activité à vérifier']].map(([d,a,x,t])=>({d,a,x,t}));
const TON={ok:{f:'#E1F0E8',c:'#17553A'},att:{f:'#FCEFD9',c:'#7A4200'},non:{f:'#FAE5E2',c:'#A32A1C'},info:{f:'#E9EFF6',c:'#16365C'}};
const B={Actif:TON.ok,Active:TON.ok,'Résolue':TON.ok,'À valider':TON.att,Nouvelle:TON.att,Brouillon:TON.info,'En cours':TON.info,'Terminée':TON.info,Suspendu:TON.non,Suspendue:TON.non};
const MOTIFS=['Activité à vérifier','Demande du gérant','Réclamations répétées'];
const sans=t=>t.normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase();
class Component extends DCLogic{
constructor(p){super(p);this.state={q:'',f:'Tous',resp:RESP,tont:TONT,recl:RECL,jour:JOUR,motif:0,sel:'R-014',qui:'khady',msg:null,form:{nom:'',tel:'',ville:''},err:null,regl:{delai:48,err:5,qr:10}}}
vue(){return this.state.vue??this.props.vue??'bord'}
go(vue,x={}){this.setState({q:'',f:'Tous',msg:null,err:null,motif:0,...x,vue})}
note(x,t){const d=new Date(),z=n=>String(n).padStart(2,'0');return [{d:`29 déc. · ${z(d.getHours())}:${z(d.getMinutes())}`,a:'Administrateur',x,t},...this.state.jour]}
renderVals(){
const S=this.state,v=this.vue(),go=(x,p)=>()=>this.go(x,p);
const nomR=id=>(S.resp.find(r=>r.id===id)||{}).nom, act=e=>S.tont.filter(t=>t.etat===e).length;
const membres=l=>l.reduce((a,t)=>a+t.nm,0), ouv=S.recl.filter(r=>r.etat!=='Résolue');
const aVal=S.resp.filter(r=>r.etat==='À valider');
const badge=o=>({...o,b:B[o.etat]});
const puces=l=>l.map(x=>({l:x==='Tous'&&v==='tont'?'Toutes':x,go:()=>this.setState({f:x}),f:S.f===x?'#16365C':'#FFFFFF',c:S.f===x?'#FFFFFF':'#16365C',b:S.f===x?'#16365C':'#C5D2E0'}));
const ok=(o,t)=>(S.f==='Tous'||S.f==='Toutes'||o.etat===S.f)&&sans(t).includes(sans(S.q.trim()));
const out={bord:null,resp:null,tont:null,fiche:null,form:null,recl:null,journal:null,regl:null,filtre:null,vide:null,retour:null,ajouter:null,message:S.msg,sous:'',nom:this.props.nom??'Ma Tontine'};
const M=[['bord','maison','Tableau de bord'],['resp','gens','Gérants'],['tont','panier','Tontines'],['recl','message','Réclamations'],['journal','liste','Journal'],['regl','reglages','Paramètres']];
const cour={fiche:'resp',form:'resp'}[v]||v;
out.menu=M.map(([id,n,l])=>({n,l,nb:id==='recl'&&ouv.length?ouv.length:null,f:id===cour?'#FFFFFF':'transparent',c:id===cour?'#16365C':'#FFFFFF',go:go(id)}));
const filtre=(aide,l)=>({aide,q:S.q,taper:e=>this.setState({q:e.target.value}),puces:puces(l)});
if(v==='bord'){
 out.titre='Tableau de bord';out.sous='Mardi 29 décembre 2026';
 const sem=[['30 nov.',610],['7 déc.',645],['14 déc.',660],['21 déc.',705],['28 déc.',285]];
 out.bord={chiffres:[{l:'Gérants actifs',v:S.resp.filter(r=>r.etat==='Actif').length,s:`sur ${S.resp.length} comptes`,c:'#16365C',go:go('resp')},{l:'Tontines actives',v:act('Active'),s:`sur ${S.tont.length} créées`,c:'#16365C',go:go('tont')},{l:'Membres inscrits',v:membres(S.tont),s:'toutes tontines',c:'#16365C',go:go('tont')},{l:'Réclamations ouvertes',v:ouv.length,s:`${S.recl.length-ouv.length} résolue${S.recl.length-ouv.length>1?'s':''}`,c:ouv.length?'#8A4B00':'#1E6B45',go:go('recl')}],
 semaines:sem.map(([l,n],i)=>({l,v:n,h:Math.round(n/705*165),c:i===4?'#1E6B45':'#16365C'})),
 taches:[...aVal.map(r=>({n:'personne',l:'Compte à valider',s:`${r.nom}, ${r.ville}`,go:go('fiche',{qui:r.id})})),...ouv.map(r=>({n:'message',l:r.objet,s:`${r.qui} · ${r.date}`,go:go('recl',{sel:r.id})}))].slice(0,4),
 rien:!aVal.length&&!ouv.length?1:null,
 etats:['Active','Brouillon','Suspendue','Terminée'].map(e=>({l:e==='Active'?'Actives':e==='Brouillon'?'Brouillons':e+'s',v:act(e),p:act(e)/S.tont.length*100,c:{Active:'#1E6B45',Brouillon:'#5E7899',Suspendue:'#A32A1C'}[e]||'#8896A8'}))};
}else if(v==='resp'){
 out.titre='Gérants';out.sous='Comptes qui créent et gèrent les tontines';out.ajouter=go('form',{form:{nom:'',tel:'',ville:''}});
 out.filtre=filtre('Nom, ville ou téléphone',['Tous','Actif','À valider','Suspendu']);
 const l=S.resp.filter(r=>ok(r,r.nom+' '+r.ville+' '+r.tel)).map(r=>{const t=S.tont.filter(t=>t.r===r.id);return badge({...r,nt:t.length,nm:membres(t),voir:'Ouvrir la fiche de '+r.nom,go:go('fiche',{qui:r.id})})});
 l.length?out.resp=l:out.vide=1;
}else if(v==='tont'){
 out.titre='Tontines';out.sous='Consultation seule : chaque tontine est gérée par son gérant';
 out.filtre=filtre('Tontine, gérant ou type',['Tous','Active','Brouillon','Suspendue','Terminée']);
 const l=S.tont.filter(t=>ok(t,t.nom+' '+nomR(t.r)+' '+t.type)).map(t=>badge({...t,resp:nomR(t.r)}));l.length?out.tont=l:out.vide=1;
}else if(v==='fiche'){
 const r=S.resp.find(r=>r.id===S.qui),ts=S.tont.filter(t=>t.r===r.id);
 out.titre=r.nom;out.sous='Fiche du gérant';out.retour=go('resp');
 const change=(etat,x,msg,mot)=>()=>this.setState({resp:S.resp.map(o=>o.id===r.id?{...o,etat}:o),tont:etat==='À valider'?S.tont:S.tont.map(t=>t.r!==r.id?t:etat==='Suspendu'&&t.etat==='Active'?{...t,etat:'Suspendue'}:etat==='Actif'&&t.etat==='Suspendue'?{...t,etat:'Active'}:t),jour:this.note(x,r.nom+(mot?', '+mot.toLowerCase():'')),msg,motif:0});
 out.fiche={infos:[['État du compte',r.etat],['Téléphone','+221 '+r.tel],['Ville',r.ville],['Tontines',String(ts.length)],['Membres',String(membres(ts))],...(r.id==='khady'?[['Simple membre dans','Couturières de Thiès']]:r.id==='marieme'?[['Simple membre dans','Marché de Kaolack']]:[])].map(([l,v])=>({l,v})),tontines:ts.map(badge),motifs:r.etat==='Actif'?MOTIFS.map((l,i)=>({l,on:i===S.motif,b:i===S.motif?'#16365C':'#C5D2E0',go:()=>this.setState({motif:i})})):[],
 action:r.etat==='Actif'?{t:'Suspendre le compte',s:'Ses tontines actives sont mises en pause. Aucune donnée n’est effacée. Choisissez un motif.',l:'Suspendre',f:'#A32A1C',go:change('Suspendu','Compte suspendu',`Le compte de ${r.nom} est suspendu.`,MOTIFS[S.motif])}:r.etat==='Suspendu'?{t:'Rétablir le compte',s:'Le gérant retrouve son accès et ses tontines reprennent.',l:'Rétablir l’accès',f:'#1E6B45',go:change('Actif','Compte rétabli',`Le compte de ${r.nom} est rétabli.`)}:{t:'Valider le compte',s:'Vérifiez le numéro et l’identité avant de donner l’accès.',l:'Valider le compte',f:'#1E6B45',go:change('Actif','Compte validé',`Le compte de ${r.nom} est validé.`)}};
}else if(v==='form'){
 out.titre='Nouveau gérant';out.sous='Création d’un compte';out.retour=go('resp');
 const ch=k=>e=>this.setState({form:{...S.form,[k]:e.target.value},err:null});
 out.form={champs:[{id:'nom',l:'Nom et prénom',v:S.form.nom,p:'Exemple : Astou Kane',taper:ch('nom')},{id:'tel',l:'Téléphone',v:S.form.tel,p:'77 555 01 70',taper:ch('tel')},{id:'ville',l:'Ville',v:S.form.ville,p:'Exemple : Mbour',taper:ch('ville')}],erreur:S.err,
 go:()=>{const f=S.form;if(!f.nom.trim()||!f.ville.trim()||f.tel.replace(/\D/g,'').length<9)return this.setState({err:'Remplissez le nom, la ville et un téléphone à 9 chiffres.'});this.setState({resp:[...S.resp,{id:'n'+S.resp.length,nom:f.nom.trim(),tel:f.tel.trim(),ville:f.ville.trim(),etat:'À valider'}],jour:this.note('Compte créé',f.nom.trim()+', gérant'),vue:'resp',q:'',f:'Tous',msg:`Le compte de ${f.nom.trim()} est créé. Il reste à valider.`})}};
}else if(v==='recl'){
 out.titre='Réclamations';out.sous=`${ouv.length} ouverte${ouv.length>1?'s':''} sur ${S.recl.length}`;
 const d=S.recl.find(r=>r.id===S.sel);
 const maj=(etat,x,msg)=>()=>this.setState({recl:S.recl.map(r=>r.id===d.id?{...r,etat}:r),jour:this.note(x,`${d.id}, ${d.qui}`),msg});
 const P={f:'#1E6B45',c:'#FFFFFF',b:'#1E6B45'},Q={f:'#FFFFFF',c:'#16365C',b:'#C5D2E0'},N={f:'#A32A1C',c:'#FFFFFF',b:'#A32A1C'};
 out.recl={liste:S.recl.map(r=>badge({...r,on:r.id===d.id,f:r.id===d.id?'#E9EFF6':'#FFFFFF',go:()=>this.setState({sel:r.id,msg:null})})),d:{...d,infos:d.infos.map(([l,v])=>({l,v})),actions:d.etat==='Résolue'?null:[...(d.etat==='Nouvelle'?[d.tel?{l:'Bloquer le téléphone',...N,go:maj('En cours','Téléphone bloqué',`L’accès de ${d.qui} est bloqué.`)}:{l:'Transmettre à la gérante',...Q,go:maj('En cours','Réclamation transmise','La réclamation est transmise à Khady Mbodj.')}]:[]),{l:'Marquer comme résolue',...P,go:maj('Résolue','Réclamation résolue',`La réclamation ${d.id} est résolue.`)}]}};
}else if(v==='journal'){
 out.titre='Journal des opérations';out.sous='Rien ne s’efface : chaque action garde son auteur et sa date';
 out.journal=S.jour;
}else{
 out.titre='Paramètres';out.sous='Règles communes à toutes les tontines';
 const r=(k,l,s,u,pas,min,max)=>{const set=n=>()=>{if(n>=min&&n<=max)this.setState({regl:{...S.regl,[k]:n},jour:this.note('Paramètre modifié',`${l} : ${n} ${u}`)})};return {l,s,v:`${S.regl[k]} ${u}`,moins:set(S.regl[k]-pas),plus:set(S.regl[k]+pas)}};
 out.regl=[r('delai','Délai de confirmation','Temps laissé au membre pour confirmer un paiement','heures',12,12,96),r('err','Erreurs de code permises','Nombre d’erreurs avant le blocage du compte','erreurs',1,3,10),r('qr','Durée du QR code','Temps avant l’expiration du code d’entrée','minutes',5,5,60)];
}
return out;
}}
