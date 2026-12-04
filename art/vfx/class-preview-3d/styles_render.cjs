// node styles_render.cjs <class> <ids comma|all> <picked style> <out dir> [looks=0,1,2]
// Renders each picked move in the 3 looks (0 now / 1 classic Roblox / 2 anime) as silent 640x400 30 fps mp4 + a poster jpg.
// Same move code, camera and timing in every look (engine.setLook). Sound is added after by styles_mix.py.
const {chromium}=require('playwright');const serve=require('./serve.cjs');const fs=require('fs');const {execFileSync}=require('child_process');
const LN=['now','classic','anime'];
(async()=>{const [cls,which,st,out,lk]=process.argv.slice(2);fs.mkdirSync(out,{recursive:true});const FPS=30;const looks=(lk||'0,1,2').split(',').map(Number);
const b=await chromium.launch({args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']});const p=await b.newPage({viewport:{width:960,height:600}});
p.on('pageerror',e=>console.log('E:',e.message));
await serve(p,__dirname);await p.goto('http://t.local/dev.html?c='+cls+'&armour=1'+(cls==='archer'?'&bow=C&arrow=B':cls==='assassin'?'&dagger=C':''));await p.waitForFunction(()=>document.title==='ready',null,{timeout:120000});
await p.evaluate(()=>{const c=document.createElement('canvas');c.width=640;c.height=400;window.__vc=c;window.__vx=c.getContext('2d')});
const L=await p.evaluate(()=>Object.fromEntries(Object.entries(window.CLS.MOVES).map(([k,v])=>[k,[v.L,window.CLS.HITS[k]]])));
const ids=which==='all'?Object.keys(L):which.split(',');const meta={};
for(const id of ids){meta[id]={L:L[id][0],hits:L[id][1],len:L[id][0]+.6};for(const m of looks){const key=`${id}-${LN[m]}`;const dir=`/tmp/claude-0/sty/frames/${cls}/${key}`;fs.mkdirSync(dir,{recursive:true});const n=Math.ceil((L[id][0]+.6)*FPS);const t0=Date.now();
 await p.evaluate(m=>window.__look(m),m);
 for(let i=0;i<n;i+=10){const urls=await p.evaluate(([id,st,i,n,FPS,Lm])=>{const out=[];for(let k=i;k<Math.min(n,i+10);k++){window.__card(id,st,Math.min(k/FPS,Lm));window.__vx.drawImage(document.getElementById('cv'),0,0,640,400);out.push(window.__vc.toDataURL('image/jpeg',.88))}return out},[id,st,i,n,FPS,L[id][0]]);
  urls.forEach((u,k)=>fs.writeFileSync(`${dir}/f${String(i+k).padStart(4,'0')}.jpg`,Buffer.from(u.split(',')[1],'base64')))}
 execFileSync('ffmpeg',['-v','error','-y','-framerate',String(FPS),'-i',`${dir}/f%04d.jpg`,'-c:v','libx264','-pix_fmt','yuv420p','-crf','26','-preset','medium','-movflags','+faststart',`${out}/${cls}_${key}.silent.mp4`]);
 const h=L[id][1].find(x=>x[1])||L[id][1][L[id][1].length-1];execFileSync('ffmpeg',['-v','error','-y','-i',`${dir}/f${String(Math.min(n-1,Math.round((h[0]+.12)*FPS))).padStart(4,'0')}.jpg`,'-vf','scale=480:-1','-q:v','5',`${out}/${cls}_${key}.jpg`]);
 console.log('done',cls,key,n,((Date.now()-t0)/1000).toFixed(1)+'s')}}
fs.writeFileSync(`${out}/${cls}_meta.json`,JSON.stringify(meta));await b.close()})();
