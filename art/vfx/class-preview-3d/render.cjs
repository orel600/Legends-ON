// node render.cjs <class> <ids comma list or all> <outdir> : frames -> mp4 with mix variant 1
const {chromium}=require('playwright');const serve=require('./serve.cjs');const fs=require('fs');const {execFileSync}=require('child_process');
(async()=>{const [cls,which,out]=process.argv.slice(2);fs.mkdirSync(out,{recursive:true});const FPS=30;
const b=await chromium.launch({args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']});const p=await b.newPage({viewport:{width:960,height:600}});
p.on('pageerror',e=>console.log('E:',e.message));
await serve(p,'/home/user/work-classes/art/vfx/class-preview-3d');await p.goto('http://t.local/dev.html?c='+cls+'&armour=1');await p.waitForFunction(()=>document.title==='ready',null,{timeout:90000});
await p.evaluate(()=>{const c=document.createElement('canvas');c.width=640;c.height=400;window.__vc=c;window.__vx=c.getContext('2d')});
const L=await p.evaluate(()=>Object.fromEntries(Object.entries(window.CLS.MOVES).map(([k,v])=>[k,v.L])));
const ids=which==='all'?Object.keys(L):which.split(',');
for(const id of ids)for(const st of (process.env.STY||'ABC').split('')){const key=id+'-'+st;const dir=`/tmp/claude-0/cls/frames/${key}`;fs.mkdirSync(dir,{recursive:true});const n=Math.ceil((L[id]+.6)*FPS);const t0=Date.now();
 for(let i=0;i<n;i+=10){const urls=await p.evaluate(([id,st,i,n,FPS,Lm])=>{const out=[];for(let k=i;k<Math.min(n,i+10);k++){window.__card(id,st,Math.min(k/FPS,Lm));window.__vx.drawImage(document.getElementById('cv'),0,0,640,400);out.push(window.__vc.toDataURL('image/jpeg',.9))}return out},[id,st,i,n,FPS,L[id]]);
  urls.forEach((u,k)=>fs.writeFileSync(`${dir}/f${String(i+k).padStart(4,'0')}.jpg`,Buffer.from(u.split(',')[1],'base64')))}
 const snd=`/tmp/claude-0/cls/mix/${key}-1.mp3`;const args=['-v','error','-y','-framerate',String(FPS),'-i',`${dir}/f%04d.jpg`];if(fs.existsSync(snd))args.push('-i',snd);
 args.push('-c:v','libx264','-pix_fmt','yuv420p','-crf','24','-preset','medium','-movflags','+faststart');if(fs.existsSync(snd))args.push('-c:a','aac','-b:a','96k','-shortest');args.push(`${out}/${key}.mp4`);execFileSync('ffmpeg',args);
 console.log('done',key,n,((Date.now()-t0)/1000).toFixed(1)+'s',fs.existsSync(snd)?'snd':'NOSND')}
await b.close()})();
