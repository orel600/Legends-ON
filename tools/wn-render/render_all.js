// Renders the WN2-WN6 layers (jobs.json) from render.html into frames/<job>/NNN.png (1280x800).
const {chromium}=require('playwright');const fs=require('fs');
(async()=>{const jobs=JSON.parse(fs.readFileSync(__dirname+'/jobs.json'));
const b=await chromium.launch();const p=await b.newPage();
await p.goto('file://'+process.cwd()+'/render.html');
const W=1280,H=800;
for(const j of jobs){const dir=`frames/${j.name}`;fs.mkdirSync(dir,{recursive:true});
 let times=j.times;if(!times){times=[];const n=Math.round((j.t1-j.t0)*j.fps);for(let f=0;f<n;f++)times.push(j.t0+f/j.fps)}
 for(let f=0;f<times.length;f++){const url=await p.evaluate(([j,t,W,H])=>{
   window.NOCRESC=0;window.HITONLY=0;window.PART=null;window.ONLY=null;FX[4].hits=[.7,1.7];
   if(j.setup)eval(j.setup);
   const cv=document.getElementById('cv');cv.width=W;cv.height=H;renderFX(j.fx,t,W,H,cv);return cv.toDataURL('image/png')},[j,times[f],W,H]);
  fs.writeFileSync(`${dir}/${String(f).padStart(3,'0')}.png`,Buffer.from(url.split(',')[1],'base64'))}
 console.log(j.name,times.length)}
await b.close()})();
