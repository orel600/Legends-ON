// node anime_render.cjs <root> <mix dir> <out dir> [classes]: renders anime 3D VFX options to <cls>-<st>.mp4 (30 fps, 960x600, with preview audio)
const {chromium}=require('playwright');const fs=require('fs');const {execFileSync}=require('child_process');const serve=require(require('path').join(process.argv[2],'serve.cjs'));
(async()=>{const [root,mix,out,which]=process.argv.slice(2);fs.mkdirSync(out,{recursive:true});const FPS=30;
const list=(which||'warrior,tank,archer,mage,assassin').split(',');
const b=await chromium.launch({args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']});
for(const cls of list){const p=await b.newPage({viewport:{width:960,height:600}});p.on('pageerror',e=>console.log('E:',e.message));
 await serve(p,root);await p.goto('http://t.local/anime.html?c='+cls);await p.waitForFunction(()=>document.title==='ready',null,{timeout:90000});
 const L=await p.evaluate(()=>window.CLS.MOVES.AN.L);
 for(const st of ['A','B','C']){const dir=`${out}/frames/${cls}-${st}`;fs.mkdirSync(dir,{recursive:true});const n=Math.ceil((L+.2)*FPS);let peak=0;
  for(let i=0;i<n;i+=10){const r=await p.evaluate(([st,i,n,FPS,L])=>{const o=[];let pk=0;for(let k=i;k<Math.min(n,i+10);k++){window.__card(st,Math.min(k/FPS,L));pk=Math.max(pk,window.TOON.tris);o.push(document.getElementById('cv').toDataURL('image/jpeg',.9))}return [o,pk]},[st,i,n,FPS,L]);
   peak=Math.max(peak,r[1]);r[0].forEach((u,k)=>fs.writeFileSync(`${dir}/f${String(i+k).padStart(4,'0')}.jpg`,Buffer.from(u.split(',')[1],'base64')))}
  const snd=`${mix}/${cls}-${st}.wav`;const args=['-v','error','-y','-framerate',String(FPS),'-i',`${dir}/f%04d.jpg`];if(fs.existsSync(snd))args.push('-i',snd);
  args.push('-c:v','libx264','-pix_fmt','yuv420p','-crf','25','-preset','medium','-movflags','+faststart');if(fs.existsSync(snd))args.push('-c:a','aac','-b:a','96k','-shortest');args.push(`${out}/${cls}-${st}.mp4`);execFileSync('ffmpeg',args);
  execFileSync('ffmpeg',['-v','error','-y','-i',`${dir}/f${String(Math.round((L*.42)*FPS)).padStart(4,'0')}.jpg`,'-vf','scale=480:-1','-q:v','4',`${out}/${cls}-${st}.jpg`]);
  console.log('done',cls,st,n,'frames, peak cel tris',peak)}
 await p.close()}
await b.close()})();
