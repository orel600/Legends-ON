// node tiervid.cjs <class> <take A|B|C> <out.mp4> : 4 s loop, the 4 tiers in a 2x2 grid with Hebrew captions, 640 px wide, ~1 Mbps, with sound
const {chromium}=require('playwright');const serve=require('./serve.cjs');const fs=require('fs');const {execFileSync}=require('child_process');
(async()=>{const [cls,take,out]=process.argv.slice(2);const FPS=30,N=120;const b=await chromium.launch({args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']});const p=await b.newPage({viewport:{width:960,height:600}});
p.on('pageerror',e=>console.log('E:',e.message));await serve(p,__dirname);await p.goto('http://t.local/tiers.html?c='+cls);await p.waitForFunction(()=>document.title==='ready',null,{timeout:90000});
await p.evaluate(async([cls,take])=>{const T=await import('./tiers.js');const f=new FontFace('FR','url(fonts/FrankRuhlLibre-Black.ttf)');try{await f.load();document.fonts.add(f)}catch(e){}
 const o=document.createElement('canvas');o.width=640;o.height=1104;const g=o.getContext('2d');window.__o=o;
 const way=window.CLS_WAY||null;const tcol=['#9aa0aa',null,null,'#f2c45a'];
 window.__frame=(i)=>{const t=i/30,orbit=Math.sin(i/120*Math.PI*2)*.55+.15;g.fillStyle='#05060a';g.fillRect(0,0,640,1104);
  g.direction='rtl';g.textAlign='center';g.fillStyle='#e8ecf4';g.font='bold 30px FR, serif';g.fillText(T.TAKES[take][0]+' ('+take+') · '+({warrior:'הלוחם',tank:'הטנק',mage:'המכשף',archer:'הקשת',assassin:'המתנקש'})[cls],320,42);
  for(let k=0;k<4;k++){window.__tier(take,k,t+k*.37,orbit);const x=(k%2)*320,y=60+Math.floor(k/2)*520;g.drawImage(document.getElementById('cv'),290,20,380,560,x,y,320,470);
   g.fillStyle=k===3?'#f2c45a':k===0?'#9aa0aa':'#'+window.__col;g.font='bold 28px FR, serif';g.fillText(T.TIERS[k][0],x+160,y+494);
   g.fillStyle='#c9ced8';g.font='18px FR, serif';const tt=T.TITLES[cls][k];g.fillText(tt[1]+' · '+tt[0],x+160,y+514);
   g.strokeStyle='#1c2030';g.strokeRect(x+.5,y+.5,319,519)}
  return o.toDataURL('image/jpeg',.9)}},[cls,take]);
const dir=`/tmp/claude-0/cls/tierframes/${cls}-${take}`;fs.mkdirSync(dir,{recursive:true});
for(let i=0;i<N;i+=6){const u=await p.evaluate(([i])=>{const r=[];for(let k=i;k<i+6;k++)r.push(window.__frame(k));return r},[i]);u.forEach((d,k)=>fs.writeFileSync(`${dir}/f${String(i+k).padStart(4,'0')}.jpg`,Buffer.from(d.split(',')[1],'base64')))}
await b.close();
execFileSync('ffmpeg',['-v','error','-y','-framerate',String(FPS),'-i',`${dir}/f%04d.jpg`,'-i','/tmp/claude-0/cls/tier_snd.wav','-c:v','libx264','-pix_fmt','yuv420p','-b:v','1000k','-maxrate','1200k','-bufsize','2000k','-c:a','aac','-b:a','96k','-shortest','-movflags','+faststart',out]);
execFileSync('ffmpeg',['-v','error','-y','-ss','2.5','-i',out,'-frames:v','1','-q:v','4',out.replace('.mp4','.jpg')]);console.log('ok',cls,take)})();
