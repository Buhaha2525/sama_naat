const fs=require('fs');class DCLogic{constructor(p){this.props=p}setState(x){Object.assign(this.state,x)}}
const C=new Function('DCLogic',fs.readFileSync('main.js','utf8')+';return Component')(DCLogic);const c=new C({});const v=()=>c.renderVals();
const lig=l=>{for(const b of v().blocs)for(const r of b.lignes||[])if(r.l.startsWith(l))return r.go();throw l};
const say=()=>{const x=v();console.log(c.ec(),'|',(x.ruban||x.bande||{}).l,'|',x.voix,'|',(x.actions||[]).map(a=>a.l).join())};
c.racine('profils');lig('Khady');say();lig('Couturi');say();lig('Règles');say();c.retour();v().ruban.change();lig('Marché Sandaga · Tab');say();v().demo.go();say();v().actions[0].go();say();v().actions[0].go();say();
c.racine('membre');say();v().ruban.change();say();lig('Catégorie Tab');say();v().demo.go();say();c.racine('tresorier');say();c.racine('responsable');say();c.go('membres');say();
