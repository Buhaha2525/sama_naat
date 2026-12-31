// chaque message en wolof correspond à un vrai texte de la maquette ; la lecture marche avec des sons d'essai
const fs=require('fs'),assert=require('assert'),cp=require('child_process');
const IDS=JSON.parse(cp.execSync('python3 -c "import json,voix_messages as v;print(json.dumps(v.IDS))"'));
class D{constructor(p){this.props=p}setState(x){Object.assign(this.state,x);this.componentDidUpdate&&this.componentDidUpdate()}}
const src=fs.readFileSync('main.js','utf8');global.window={};
const charge=(url)=>new Function('DCLogic',src.replace("const SONS_URL='"+(src.match(/SONS_URL='([^']*)'/)[1])+"'","const SONS_URL='"+url+"'")+';return {C:Component,woDe,SCENES,mSon}')(D);
const {C,woDe,SCENES,mSon}=charge('');
assert.deepEqual(mSon('95 000'),['J19']);assert.deepEqual(mSon('6 000'),['J01','AK','K1']);assert.deepEqual(mSon('3000'),['K3']);assert.equal(mSon('2500'),null);
// marche au hasard : quels numéros sont utilisés
const vus=new Map(),sans=new Set();const note=c=>{c.renderVals();const k=woDe(c.voix);if(!k)return sans.add(c.ec());for(const x of k){assert(IDS.includes(x),x);if(!vus.has(x))vus.set(x,c.voix)}};
const ecrans=[...src.matchAll(/^([A-Za-z0-9]+):\(\)=>/gm)].map(m=>m[1]);
const alias={ficheI:'fiche',inviteX:'invite',identiteS:'identite',responsableL:'responsable',litMotifA:'litMotif',epargneG:'epargne',suiviG:'suivi',suivi1:'suivi',suivi5:'suivi',suiviG5:'suivi'};
for(const internet of [true,false])for(const e of ecrans.concat(Object.keys(SCENES))){const c=new C({internet,ecran:alias[e]||e,scene:e});note(c)}
{const c=new C({ecran:'partage'});c.state={pile:[],awaM:5000,rep:SCENES.relire.rep};note(c)}
let seed=7;const rnd=()=>(seed=(seed*16807)%2147483647)/2147483647;
for(let k=0;k<200;k++){const c=new C({internet:k%5>0});if(k%2)c.state={pile:[],ecran:['responsable','membre','remises'][k%3],awaM:5000,rep:k%3==2?[{q:'Mariama',m:50000}]:[],repOK:k%3==2};for(let i=0;i<150;i++){note(c);const v=c.renderVals(),a=[];const w=o=>{for(const x of Object.values(o||{})){if(typeof x==='function')a.push(x);else if(x&&typeof x==='object')w(x)}};w({...v,parler:null});a[Math.floor(rnd()*a.length)]()}}
const P=IDS.filter(x=>/^[PT]/.test(x)),non=P.filter(x=>!vus.has(x));console.log('jamais dits :',non,'| écrans encore en français :',[...sans].join(' '));assert.deepEqual(non,[]);
if(process.argv[2])for(const x of P)console.log(x,'|',vus.get(x));
// lecture
(async()=>{const attendre=()=>new Promise(r=>setTimeout(r,20));let joues=[],fr=[],manque=null,ok=true;
 global.window={speechSynthesis:{cancel(){},speak(u){fr.push(u.t)}},AudioContext:class{constructor(){this.currentTime=0}resume(){}decodeAudioData(b){return Promise.resolve({duration:1,k:Buffer.from(b).toString()})}createBufferSource(){return {connect(){},stop(){},start(t){joues.push(this.buffer.k)}}}}};global.SpeechSynthesisUtterance=function(t){this.t=t};
 global.fetch=async()=>({ok,json:async()=>Object.fromEntries(IDS.filter(k=>k!==manque).map(k=>[k,Buffer.from(k).toString('base64')]))});
 let {C:B}=charge('/x');let c=new B({});c.racine('membre');c.renderVals();c.dire();await attendre();assert.deepEqual(joues,['P09','J01']);assert(!fr.length);
 joues=[];c.setState({lang:'fr'});c.renderVals();c.dire();await attendre();assert(!joues.length&&fr.length===1);
 fr=[];manque='J01';({C:B}=charge('/x'));c=new B({});c.racine('membre');c.renderVals();c.dire();await attendre();assert(!joues.length&&fr.length===1);
 fr=[];ok=false;({C:B}=charge('/x'));c=new B({});c.racine('membre');c.renderVals();c.dire();await attendre();assert.equal(fr.length,1);
 fr=[];({C:B}=charge(''));c=new B({});c.racine('membre');c.renderVals();c.dire();assert.equal(fr.length,1);console.log('ok voix')})().catch(e=>{console.error(e);process.exit(1)});
