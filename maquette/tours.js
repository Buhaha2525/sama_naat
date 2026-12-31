const fs=require('fs'),assert=require('assert');class D{constructor(p){this.props=p}setState(x){Object.assign(this.state,x)}}
const C=new Function('DCLogic',fs.readFileSync('main.js','utf8')+';return Component')(D);
let c;const v=()=>c.renderVals(),b=k=>v().blocs.find(x=>x[k])?.[k],est=e=>assert.equal(c.ec(),e);
const lig=l=>{for(const x of v().blocs)for(const r of x.lignes||[])if(r.l.startsWith(l))return r.go();throw Error(l)};
const D8=['','29 novembre','6 décembre','13 décembre','20 décembre','27 décembre','3 janvier'];
const vu={};
for(const r of ['membre','responsable']){c=new C({});c.racine(r);r==='membre'?lig('Qui a payé'):b('tuiles').find(x=>x.l==='Qui a payé ?').go();est('suivi');vu[r]=[];
 assert.equal(b('tourN').l,'Tour 6');assert(b('tourN').ap.off);b('tourN').ap.go();assert.equal(b('tourN').l,'Tour 6');assert.equal(b('tourN').qui,'Pas encore choisi');
 b('filtres')[2].go();assert.equal(b('lignes').length,1);
 for(let t=5;t>=1;t--){const k=c.cle();b('tourN').av.go();assert.notEqual(c.cle(),k);const x=b('tourN');assert.equal(x.l,'Tour '+t);assert.equal(x.d,'Dimanche '+D8[t]);assert(!x.vide&&x.q.length);assert(/100.000/.test(x.s));assert.deepEqual(b('filtres').map(f=>f.t),['Tous 20','Payé 20','Pas encore 0']);assert(!v().actions);assert(!/francs/.test(v().voix));vu[r].push([x.l,x.d,x.qui,x.s,v().voix])}
 assert(b('tourN').av.off);b('tourN').av.go();assert.equal(b('tourN').l,'Tour 1');
 for(let i=0;i<5;i++)b('tourN').ap.go();assert.equal(b('tourN').l,'Tour 6');assert(b('tourN').ap.off);assert.equal(!!v().actions,r==='responsable')}
assert.deepEqual(vu.membre,vu.responsable);console.log(vu.membre);
// rouvrir depuis l'accueil revient au tour en cours ; la fiche ramène au tour consulté
b('tourN').av.go();lig('Mariama');est('fiche');v().retour();est('suivi');assert.equal(b('tourN').l,'Tour 5');c.racine('responsable');b('tuiles').find(x=>x.l==='Qui a payé ?').go();assert.equal(b('tourN').l,'Tour 6');
// accès par le calendrier des tours
for(const r of ['tour','tours']){c.racine(r);lig('Tour 5');assert.equal(b('tourN').l,'Tour 5')}
// tour 6 réparti, puis reçu ; Khady bénéficiaire
const rep=[{q:'Mariama',m:50000},{q:'Khady',m:30000},{q:'Moussa',m:20000}];c=new C({});c.state={pile:[],ecran:'suivi',gerant:1,awaM:5000,rep,repOK:true};assert.equal(b('tourN').qui,'Vous, Mariama et Moussa');assert.equal(b('tourN').badge.t,'À remettre');
c.state.remis=rep.map(x=>x.q);c.state.recus={Mariama:'oui',Khady:'oui',Moussa:'oui'};assert.equal(b('tourN').badge.t,'Reçu');
c.state.rep=[...rep,{q:'Coumba',m:0}];assert(/et 2 autres/.test(b('tourN').qui));
// les 7 anciens bénéficiaires sont signalés au moment de choisir
c=new C({});c.racine('choisir');let n=0;for(let i=0;i<4;i++){n+=b('lignes').filter(x=>/A reçu au tour/.test(x.s)).length;b('pages').ap()}assert.equal(n,8);
console.log('ok tours');
