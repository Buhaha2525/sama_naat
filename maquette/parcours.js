const fs=require('fs');global.window={};
class DCLogic{constructor(p){this.props=p}setState(x){Object.assign(this.state,x)}}
const C=new Function('DCLogic',fs.readFileSync('main.js','utf8')+';return Component')(DCLogic);
const c=new C({});const v=()=>c.renderVals();const est=e=>{if(c.ec()!==e)throw Error('attendu '+e+' obtenu '+c.ec());console.log(e,'|',v().voix)};
const act=l=>{const a=(v().actions||[]).find(a=>a.l===l);if(!a)throw Error('pas de '+l+' sur '+c.ec());a.go()};
const lig=l=>{for(const b of v().blocs)for(const r of b.lignes||[])if(r.l.startsWith(l))return r.go();throw Error('ligne '+l+' '+c.ec())};
const tu=l=>v().blocs.find(b=>b.tuiles).tuiles.find(t=>t.l===l).go();const pu=l=>v().blocs.find(b=>b.regle).regle.puces.find(t=>t.l===l).go();
lig('Français');act('Recevoir le code');for(const k of '1234')v().blocs[1].pave.find(p=>p.t===k).go();act('Oui, c’est moi');est('membre');
tu('Payer');act('Continuer');est('attente');c.racine('tresorier');tu('Encaisser');lig('Awa');est('saisie');act('Vérifier');act('Valider');act('Valider');est('note');v().demo.go();est('confirmer');act('Oui, exact');est('recu');act('Terminé');est('membre');
c.racine('responsable');tu('Répartir');for(const [q,m] of [['Mariama','50 000'],['Moussa','20 000'],['Coumba','Le reste']]){lig('Ajouter');lig(q);est('part');pu(m);act('Enregistrer')}est('partage');act('Vérifier');est('relire');act('Valider');act('Valider');est('valide');
v().demo.go();for(const q of ['Mariama','Moussa','Coumba']){lig(q);est('remise');act('C’est remis');act('Valider');est('remis');if(q==='Moussa'){act('Scanner sa carte');v().blocs.find(b=>b.qr).qr();est('place');act('Oui, j’ai reçu');est('placeOK')}act('Continuer')}est('remises');act('Retour à l’accueil');est('tresorier');tu('Ma caisse');act('Comparer');est('compte');
c.racine('tontines');act('Créer une tontine');est('c0');lig('Épargne');act('Continuer');act('Continuer');act('Continuer');est('cd');lig('6 mois');act('Continuer');lig('Awa');lig('Moussa');act('Continuer');est('c4');act('Créer');est('creee');
