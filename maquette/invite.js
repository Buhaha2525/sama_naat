const fs=require('fs'),assert=require('assert');class D{constructor(p){this.props=p}setState(x){Object.assign(this.state,x)}}
const C=new Function('DCLogic',fs.readFileSync('main.js','utf8')+';return Component')(D);
let c,t=1e12;Date.now=()=>t;const v=()=>c.renderVals(),act=l=>{const a=(v().actions||[]).find(a=>a.l===l);assert(a,l+' / '+c.ec());a.go()};
const lig=l=>{for(const b of v().blocs)for(const r of b.lignes||[])if(r.l.startsWith(l))return r.go();throw Error(l+' / '+c.ec())};
const has=l=>JSON.stringify(v().blocs).includes(l),est=e=>assert.equal(c.ec(),e),bloc=k=>v().blocs.find(b=>b[k]);
const code=()=>{const d=bloc('dicter').dicter;return d.a+d.b},taper=k=>{for(const x of k)bloc('pave').pave.find(p=>p.t===x).go()};
const ouvrir=(p={})=>{c=new C(p);c.racine('responsable');v().blocs.find(b=>b.tuiles).tuiles.find(x=>x.l==='Membres').go();lig('Sira');est('fiche');act('Inviter');est('invite')};
// QR : entrée, puis usage unique
ouvrir();assert(has('Encore 10 min 00 s'));v().demo.go();est('qr');assert(!v().bande);bloc('qr').qr();est('identite');act('Oui, c’est moi');est('bienvenue');
c.racine('qr');bloc('qr').qr();est('codeKO');assert.equal(v().titre,'Code déjà utilisé');v().demo.go();assert(has('Sira est entrée'));act('Voir sa fiche');assert(!(v().actions.some(a=>a.l==='Inviter')));c.racine('membres');assert(/21 inscrits/.test(v().sous));console.log('ok QR, une seule fois');
// code dicté, faux code, même durée que le QR
ouvrir();t+=60000;act('Dicter un code');assert(has('Encore 9 min 00 s'));const k=code();v().demo.go();act('Taper un code à 6 chiffres');taper('000000');est('code6');assert(has('Code faux'));taper(k);est('identite');act('Oui, c’est moi');est('bienvenue');act('Voir les règles');assert(/^Membre/.test(v().bande.l));console.log('ok code dicté');
// expiration réelle à 10 minutes, ancien code refusé, nouveau code différent
ouvrir();act('Dicter un code');const a=code();t+=599000;assert(has('Encore 1 s'));t+=1000;assert.equal(v().titre,'Code expiré');act('Créer un autre code');est('inviteCode');const b=code();assert.notEqual(a,b);assert(has('Encore 10 min'));
v().demo.go();act('Taper un code à 6 chiffres');taper(a);assert(has('Code faux'));taper(b);est('identite');t+=600000;act('Oui, c’est moi');est('codeKO');assert.equal(v().titre,'Code expiré');console.log('ok expiré, autre code');
// revenir à la fiche ne crée pas un autre code tant que le premier est valable
ouvrir();act('Dicter un code');const d=code();c.racine('membres');lig('Sira');act('Inviter');act('Dicter un code');assert.equal(code(),d);v().demo2.go();assert.equal(v().titre,'Code expiré');console.log('ok même code');
// membre ajouté puis invité ; hors ligne
c.racine('ajout');act('Enregistrer');act('Inviter par QR code');assert(/Marième/.test(v().titre));c=new C({internet:false});c.racine('membres');lig('Sira');act('Inviter');assert(has('Pas d’Internet'));console.log('ok ajout, hors ligne');
// parcours d'Awa inchangé
c=new C({});c.racine('tel');act('Scanner un QR code');bloc('qr').qr();assert(has('Awa'));act('Oui, c’est moi');est('membre');console.log('ok Awa');
