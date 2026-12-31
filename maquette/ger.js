const fs=require('fs');class DCLogic{constructor(p){this.props=p}setState(x){Object.assign(this.state,x)}}
const C=new Function('DCLogic',fs.readFileSync('main.js','utf8')+';return Component')(DCLogic);const c=new C({});const v=()=>c.renderVals();
const say=()=>console.log(c.ec(),'|',v().voix,'|',v().blocs.flatMap(b=>(b.filtres||[]).map(x=>x.t).concat((b.lignes||[]).map(x=>x.l+' '+(x.badge||{}).t+' <'+x.s+'>'))).join(' ; '),'|',(v().actions||[]).map(a=>a.l).join());
c.racine('membre');c.go('suivi');say();v().blocs.find(b=>b.filtres).filtres[2].go();say();c.racine('responsable');say();c.go('suivi',{filtre:'tous'});say();v().actions[0].go();say();c.go('maPart');say();
c.setState({awaM:5000});c.racine('membre');c.go('suivi',{filtre:'non'});say();
