const fs=require('fs'),assert=require('assert');class D{constructor(p){this.props=p}setState(x){Object.assign(this.state,x)}}
const C=new Function('DCLogic',fs.readFileSync('main.js','utf8')+';return Component')(D);
let c;const v=()=>c.renderVals(),act=l=>{const a=(v().actions||[]).find(a=>a.l===l);assert(a,l+' / '+c.ec());a.go()};
const lig=l=>{for(const b of v().blocs)for(const r of b.lignes||[])if(r.l.startsWith(l))return r.go();throw Error(l+' / '+c.ec())};
const has=l=>JSON.stringify(v().blocs).includes(l),solde=()=>v().blocs.find(b=>b.solde).solde.m.replace(/\D/g,'');
function conteste(moyen,rep){c=new C({});c.racine('membre');c.setState({moyen});c.go('attente');v().demo.go();
 if(rep)c.setState({rep:[{q:'Mariama',m:60000},{q:'Moussa',m:40000}],repOK:true,remis:rep===2?['Mariama']:[]});
 act('Non');assert.equal(c.ec(),'conteste');v().demo.go();assert(has('Paiement contesté'))}
for(const moyen of ['main','wave'])for(const [choix,mot] of [['Garder le paiement','Preuve'],['Annuler le paiement','Argent non']]){
 conteste(moyen);assert.equal(solde(),'95000');c.go('partage');assert(has('bloqués'));assert.equal(v().blocs[0].stats[0].m.replace(/\D/g,''),'95000');c.racine('responsable');
 lig('Paiement contesté');act(choix);assert(!v().actions,'motif obligatoire');lig(mot);act('Valider la décision');act('Valider');assert.equal(c.ec(),'litOK');
 const g=choix[0]==='G';act('Terminé');assert.equal(solde(),g?'100000':'95000');assert(!has('Paiement contesté'));
 c.racine('membre');assert(v().titre==='Décision de la gérante');act('J’ai compris');assert.equal(solde(),g?'0':'5000');c.go('histo');assert.equal(has('Annulé'),!g);
 c.racine('tresorier');assert.equal(solde(),moyen==='main'&&g?'100000':'95000');lig('Décision');act('J’ai compris');assert(!has('Décision'));console.log('ok',moyen,choix)}
for(const rep of [1,2]){conteste('main',rep);c.racine('remises');assert(has('pause'));lig('Moussa');assert.equal(c.ec(),'remises');
 c.racine('responsable');lig('Paiement contesté');act('Annuler le paiement');lig('Erreur');act('Valider la décision');act('Valider');act('Refaire la répartition');assert.equal(c.S().remis.length,rep-1);assert.equal(has('Déjà remis'),rep===2);console.log('ok R5 après répartition',rep)}
c=new C({internet:false});c.setState({conteste:5000});c.racine('litige');act('Garder le paiement');lig('Preuve');act('Valider la décision');act('Valider');assert.equal(c.ec(),'horsligne');console.log('ok hors ligne');
