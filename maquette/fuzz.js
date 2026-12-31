const fs=require('fs');global.window={};
class DCLogic{constructor(p){this.props=p}setState(x){Object.assign(this.state,x)}}
const C=new Function('DCLogic',fs.readFileSync('main.js','utf8')+';return Component')(DCLogic);
const vus=new Set();let seed=1;const rnd=()=>(seed=(seed*16807)%2147483647)/2147483647;
for(const internet of [true,false])for(let k=0;k<150;k++){const c=new C({internet});if(0){c.state={pile:[],ecran:'responsable',rep:[{q:'Awa',m:50000}],repOK:k%4==1,qui:'Awa'};if(k%4==3){c.state.ecran='doigt';c.state.apres='repartir'}}if(k%3==1){const x=['responsable','relire','c3','remise'][k%4];if(x!=='c3')c.state={pile:[],ecran:x,rep:[{q:'Awa',m:50000}],repOK:x==='remise',qui:'Awa'};else c.state={pile:[],ecran:x}}
if(k%3==2){const q=['Moussa','Awa','Khady','Mariama'][k%4];c.state={pile:[],ecran:['remis','remises','responsable'][k%5%3],awaM:5000,rep:[{q,m:50000},{q:'Moussa',m:20000}].slice(0,q==='Moussa'?1:2),repOK:true,remis:[q],qui:q}}
for(let i=0;i<400;i++){const v=c.renderVals();const e=c.ec();vus.add(e);
if(/undefined|NaN/.test(v.voix+JSON.stringify(v.blocs.map(b=>Object.values(b).filter(Boolean)).filter(x=>!x[0].titre)).replace(/:null/g,'')))throw Error(e+' '+v.voix+JSON.stringify(v.argent));
if(v.grille&&v.grille.length<1)throw Error('grille');
const S=c.S();const rt=S.rep.reduce((a,r)=>a+r.m,0);if(rt>95000+S.awaM+S.extra){if(c.ec()==="valide"&&!c.state.__)global.TR=(global.TR||0)+1}
const a=[];const w=(o)=>{for(const x of Object.values(o||{})){if(typeof x==='function')a.push(x);else if(Array.isArray(x))x.forEach(y=>y&&typeof y==='object'&&w(y));else if(x&&typeof x==='object')w(x)}};
w({...v,parler:null});if(!a.length)throw Error('impasse '+e);a[Math.floor(rnd()*a.length)]()}}
const all=[...fs.readFileSync('main.js','utf8').matchAll(/^([a-z0-9]+):\(\)=>/gm)].map(m=>m[1]);
console.log(vus.size,'écrans vus; jamais atteints:',all.filter(x=>!vus.has(x)));
