// node grab.cjs <class> <out.png> <json list of [id,st,t]> : renders frames into a contact sheet
const {chromium}=require('playwright');const serve=require('./serve.cjs');const fs=require('fs');
(async()=>{const [cls,out,list]=process.argv.slice(2);const L=JSON.parse(list);
const b=await chromium.launch({args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']});const p=await b.newPage({viewport:{width:960,height:600}});
p.on('console',m=>{const t=m.text();if(!/GPU stall|GL Driver/.test(t))console.log('C:',t.slice(0,300))});p.on('pageerror',e=>console.log('E:',e.message));
await serve(p,'/home/user/work-classes/art/vfx/class-preview-3d');await p.goto('http://t.local/dev.html?c='+cls+(process.env.ARM?'&armour='+process.env.ARM:'')+(process.env.DAG?'&dagger='+process.env.DAG:''));await p.waitForFunction(()=>document.title==='ready',null,{timeout:60000});
const urls=await p.evaluate(L=>{const c=document.getElementById('cv');const out=[];for(const [id,st,t] of L){if(id==='idle')window.__idle(st,t,0);else window.__card(id,st,t);out.push(c.toDataURL('image/jpeg',.85))}return out},L);
const cols=Math.min(3,urls.length),rows=Math.ceil(urls.length/cols);
await p.setViewportSize({width:480*cols,height:300*rows});
await p.setContent('<body style="margin:0;display:grid;grid-template-columns:repeat('+cols+',480px)">'+urls.map(u=>'<img src="'+u+'" width=480 height=300>').join('')+'</body>');
await p.screenshot({path:out});await b.close()})();
