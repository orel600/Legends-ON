const {chromium}=require('playwright');const fs=require('fs');
(async()=>{const b=await chromium.launch();const p=await b.newPage();
await p.goto('file://'+__dirname+'/render.html');
const W=1280,H=800,fps=30;
for(const cut of [0,1,2]){const dir=`wn1/cut${cut}`;fs.mkdirSync(dir,{recursive:true});
 const T=[.15,.62,1.1][cut];
 for(let f=0;f<60;f++){const url=await p.evaluate(([cut,t,W,H])=>{window.ONLY=cut;const cv=document.getElementById('cv');cv.width=W;cv.height=H;renderFX(0,t,W,H,cv);return cv.toDataURL('image/png')},[cut,T+f/fps,W,H]);
  fs.writeFileSync(`${dir}/${String(f).padStart(3,'0')}.png`,Buffer.from(url.split(',')[1],'base64'))}}
await b.close()})();
