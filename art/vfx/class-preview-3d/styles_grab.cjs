// node styles_grab.cjs <class> <id> <style> <out.jpg> [times]: contact sheet of the 3 looks (now / classic / anime) at a few times
const {chromium}=require('playwright');const serve=require('./serve.cjs');const fs=require('fs');const {execFileSync}=require('child_process');
(async()=>{const [cls,id,st,out,ts]=process.argv.slice(2);const b=await chromium.launch({args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']});const p=await b.newPage({viewport:{width:960,height:600}});
p.on('pageerror',e=>console.log('E:',e.message));p.on('console',m=>{if(m.type()==='error')console.log('C:',m.text().slice(0,300))});
await serve(p,__dirname);await p.goto('http://t.local/dev.html?c='+cls+'&armour=1'+(cls==='archer'?'&bow=C&arrow=B':cls==='assassin'?'&dagger=C':''));await p.waitForFunction(()=>document.title==='ready',null,{timeout:120000});
const H=await p.evaluate(id=>[window.CLS.MOVES[id].L,window.CLS.HITS[id]],id);console.log('L',H[0],'hits',JSON.stringify(H[1]));
const times=ts?ts.split(',').map(Number):[H[1][0][0]-.25,H[1][0][0]+.02,H[1][0][0]+.06,H[1][0][0]+.4];const tmp=fs.mkdtempSync('/tmp/claude-0/sg');let k=0;
for(const m of [0,1,2]){for(const t of times){const u=await p.evaluate(([id,st,t,m])=>{window.__look(m);for(let i=0;i<3;i++)window.__card(id,st,Math.max(0,t-.06+i*.03));return document.getElementById('cv').toDataURL('image/jpeg',.85)},[id,st,t,m]);fs.writeFileSync(`${tmp}/${String(k++).padStart(2,'0')}.jpg`,Buffer.from(u.split(',')[1],'base64'))}}
execFileSync('ffmpeg',['-v','error','-y','-i',`${tmp}/%02d.jpg`,'-vf',`scale=480:300,tile=${times.length}x3`,'-frames:v','1',out]);await b.close()})();
