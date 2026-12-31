const fs=require('fs'),assert=require('assert');class D{constructor(p){this.props=p}setState(x){Object.assign(this.state,x)}}
const C=new Function('DCLogic',fs.readFileSync('main.js','utf8')+';return Component')(D);
let c;const v=()=>c.renderVals(),act=l=>{const a=(v().actions||[]).find(a=>a.l===l);assert(a,l+' / '+c.ec());a.go()};
const lig=l=>{for(const b of v().blocs)for(const r of b.lignes||[])if(r.l.startsWith(l))return r.go();throw Error(l+' / '+c.ec())};
const has=l=>JSON.stringify(v().blocs).includes(l),est=e=>assert.equal(c.ec(),e),OUI='Oui, j’ai reçu';
const debut=(q,p={})=>{c=new C(p);c.setState({awaM:5000,rep:[{q,m:60000},{q:'Coumba',m:40000}],repOK:true});c.racine('remises')};
const donner=q=>{c.racine('remises');lig(q);est('remise');act('C’est remis');act('Valider');est('remis')};
for(const q of ['Mariama','Awa','Khady']){
 debut(q);donner(q);assert(has('À confirmer'));
 if(q==='Khady'){c.racine('responsable');lig('Avez-vous reçu');assert.equal(v().bande.l,'Gérante · Marché Sandaga')}else{v().demo.go();assert.equal(v().bande.l,'Membre · Marché Sandaga')}
 assert.equal(v().titre,'Argent reçu ?');act('Non');est('recuNon');
 c.racine('remises');assert(has('Non reçu'));lig(q);assert(has('deux fois'));
 c.racine('tresorier');lig('Argent non reçu');est('remis');
 c.racine('responsable');lig('Argent non reçu');est(q==='Khady'?'recuNon':'nonRecu');
 c.setState({qui:q});c.racine('recuNon');act('J’ai reçu maintenant');est('recuOui');act('Terminé');
 c.racine('responsable');assert(!has('Argent non reçu'));
 donner('Coumba');c.racine('tours');assert(has('À confirmer'));c.setState({qui:'Coumba'});c.racine('argentRecu');act(OUI);
 c.racine('tours');assert(!has('À confirmer'));c.racine('remises');assert(/terminé/.test(v().voix));console.log('ok',q)}
for(const rep of [OUI,'Non']){debut('Moussa');donner('Moussa');act('Plus tard');lig('Moussa');act('Scanner sa carte');v().blocs.find(b=>b.qr).qr();est('place');
 assert.equal(v().bande.l,'Trésorière · Marché Sandaga');act(rep);est('placeOK');act('Continuer');assert(has(rep==='Non'?'Non reçu':'"Reçu"'));
 c.racine('valide');assert(has('Réponse chez Fatou'));if(rep==='Non'){c.racine('responsable');lig('Argent non reçu');assert(has('avec sa carte'));c.racine('remises');lig('Moussa');act('Scanner sa carte');v().blocs.find(b=>b.qr).qr();act(OUI);act('Continuer');assert(has('"Reçu"'))}console.log('ok Moussa',rep)}
