const {chromium}=require('playwright');const fs=require('fs'),path=require('path');
const ids=JSON.parse(process.argv[2]);const FPS=30;
const L={TN1:2.7,TN2:2.8,TN3:2.9,TN4:3.6,TN5:4.2,TN6:2.6,TN7:3.2,TN8:3.8};
(async()=>{const b=await chromium.launch({args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']});
const p=await b.newPage({viewport:{width:1280,height:800}});p.on('pageerror',e=>console.log('E:',e.message));
await p.route('http://t.local/**',r=>{const u=new URL(r.request().url());let f=path.join('/tmp/claude-0/tank3d/www',decodeURIComponent(u.pathname));if(!fs.existsSync(f))return r.fulfill({status:404,body:'nf'});const ext=path.extname(f);r.fulfill({status:200,body:fs.readFileSync(f),headers:{'content-type':{'.html':'text/html','.js':'text/javascript','.png':'image/png'}[ext]||'application/octet-stream'}})});
await p.goto('http://t.local/dev.html');await p.waitForFunction(()=>document.body.classList.contains('ready'),null,{timeout:60000});
await p.evaluate(()=>{window.__stop=true;const c=document.createElement('canvas');c.width=640;c.height=400;window.__vc=c;window.__vx=c.getContext('2d')});
for(const key of ids){const [id,st]=key.split('-');const n=Math.ceil((L[id]+.5)*FPS);const dir=`frames/${key}`;fs.mkdirSync(dir,{recursive:true});
 for(let i=0;i<n;i+=10){const urls=await p.evaluate(([id,st,i,n,FPS,Lm])=>{const out=[];for(let k=i;k<Math.min(n,i+10);k++){window.__renderAtCtx(id,st,Math.min(k/FPS,Lm),window.__vx);out.push(window.__vc.toDataURL('image/jpeg',.88))}return out},[id,st,i,n,FPS,L[id]]);
  urls.forEach((u,k)=>fs.writeFileSync(`${dir}/f${String(i+k).padStart(4,'0')}.jpg`,Buffer.from(u.split(',')[1],'base64')))}
 console.log('done',key,n)}
await b.close()})();
