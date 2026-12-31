const fs=require('fs');class DCLogic{constructor(p){this.props=p}setState(x){Object.assign(this.state,x)}}
const C=new Function('DCLogic',fs.readFileSync('admin.js','utf8')+';return Component')(DCLogic);
let s=1;const rnd=()=>(s=s*16807%2147483647)/2147483647,vus=new Set();
for(let k=0;k<200;k++){const c=new C({});for(let i=0;i<150;i++){const v=c.renderVals();vus.add(c.vue());if(/undefined|NaN/.test(JSON.stringify(v)))throw Error(c.vue());const a=[];const w=o=>{for(const [k,x] of Object.entries(o||{}))if(typeof x==='function')a.push(k==='taper'?()=>x({target:{value:['a','77 555 01 70','kha'][i%3]}}):x);else if(x&&typeof x==='object')w(x)};w(v);a[Math.floor(rnd()*a.length)]()}}
console.log([...vus].join(' '));const d=new C({}).renderVals();console.log(JSON.stringify(d.bord.chiffres));
