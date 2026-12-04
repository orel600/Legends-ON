// node tiergrab.cjs <class> <out.png> <takes e.g. ABC> : contact sheet, one row per take, the 4 tiers across (for checking)
const {chromium}=require('playwright');const serve=require('./serve.cjs');
(async()=>{const [cls,out,takes]=process.argv.slice(2);const b=await chromium.launch({args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']});const p=await b.newPage({viewport:{width:960,height:600}});
p.on('console',m=>{const t=m.text();if(!/GPU stall|GL Driver/.test(t))console.log('C:',t.slice(0,200))});p.on('pageerror',e=>console.log('E:',e.message));
await serve(p,__dirname);await p.goto('http://t.local/tiers.html?c='+cls);await p.waitForFunction(()=>document.title==='ready',null,{timeout:90000});
const urls=await p.evaluate(T=>{const c=document.getElementById('cv');const o=[];for(const k of T)for(let i=0;i<4;i++){window.__tier(k,i,1.3,.3);const x=document.createElement('canvas');x.width=240;x.height=480;x.getContext('2d').drawImage(c,330,0,300,600,0,0,240,480);o.push(x.toDataURL('image/jpeg',.85))}return o},takes);
await p.setViewportSize({width:960,height:480*takes.length});await p.setContent('<body style="margin:0;display:grid;grid-template-columns:repeat(4,240px)">'+urls.map(u=>'<img src="'+u+'">').join('')+'</body>');await p.screenshot({path:out});await b.close()})();
