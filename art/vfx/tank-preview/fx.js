{
const CY='#4de8ff',BL='#1f4bff',PU='#8a2bff',WH='#ffffff',DK='#05050a',RD='#ff1a2e',DR='#b0001a',VI='#c06bff';
const TAU=Math.PI*2;
const cl=(x,a,b)=>Math.min(Math.max(x,a),b);
const eo=x=>1-(1-cl(x,0,1))**3;
const eio=x=>{x=cl(x,0,1);return x<.5?4*x*x*x:1-((-2*x+2)**3)/2};
const lin=x=>cl(x,0,1);
function rng(seed){let s=seed%2147483647||1;return()=>(s=s*16807%2147483647)/2147483647}
function rgba(h,a){const n=parseInt(h.slice(1),16);return `rgba(${n>>16&255},${n>>8&255},${n&255},${cl(a,0,1)})`}
/* keyframes: [[time,value,ease?],...] */
function kf(t,K){if(t<=K[0][0])return K[0][1];for(let i=1;i<K.length;i++){if(t<=K[i][0]){const u=(t-K[i-1][0])/((K[i][0]-K[i-1][0])||1);return K[i-1][1]+(K[i][1]-K[i-1][1])*(K[i][2]||eio)(u)}}return K[K.length-1][1]}

/* ---------- audio ---------- */
const KEN=['cloth_1','cloth_3','draw_knife_1','draw_knife_2','chop','impact_punch_heavy_000','impact_punch_heavy_001','impact_metal_heavy_000','impact_metal_heavy_002','impact_metal_light_000','impact_plate_heavy_000','impact_bell_heavy_000','impact_bell_heavy_001','impact_mining_000','impact_glass_heavy_000'];
const NAMES=KEN.slice(),RAW={},BUF={};let AC=null,OUT=null;
KEN.forEach(n=>{RAW[n]=fetch('snd/'+n+'.mp3').then(r=>r.ok?r.arrayBuffer():null).catch(()=>null)});
/* ElevenLabs Sound Effects v2 set (Creative Claw), embedded so the page offers no loose audio files */
const EL={}/*EL_SLOT*/;
Object.keys(EL).forEach(n=>{NAMES.push(n);const b=atob(EL[n]),u=new Uint8Array(b.length);for(let i=0;i<b.length;i++)u[i]=b.charCodeAt(i);RAW[n]=Promise.resolve(u.buffer)});
function audio(){
  if(!AC){const C=window.AudioContext||window.webkitAudioContext;if(!C)return null;AC=new C();
    const comp=AC.createDynamicsCompressor();comp.threshold.value=-12;comp.ratio.value=5;
    OUT=AC.createGain();OUT.gain.value=.9;OUT.connect(comp);comp.connect(AC.destination);
    NAMES.forEach(n=>RAW[n].then(ab=>{if(!ab)return;AC.decodeAudioData(ab.slice(0),b=>{BUF[n]=b},()=>{})}));}
  if(AC.state==='suspended')AC.resume().catch(()=>{});return AC}
const vary=()=>.95+Math.random()*.1;
function play(n,t,g,rate){const b=BUF[n];if(!b||!AC)return;t=Math.max(t,AC.currentTime);const s=AC.createBufferSource();s.buffer=b;s.playbackRate.value=(rate||1)*vary();const v=AC.createGain();v.gain.value=g==null?.8:g;s.connect(v);v.connect(OUT);s.start(t)}
/* free fallback (Kenney CC0) if a generated sound is missing */
const FB={
 rod_swing:(t,g)=>{play('cloth_1',t,.9*g,.75);play('draw_knife_1',t+.02,.5*g,.6)},
 rod_hit:(t,g)=>{play('impact_punch_heavy_000',t,g,.75);play('impact_metal_heavy_000',t,.6*g,.7)},
 finisher_slam:(t,g)=>{play('impact_punch_heavy_001',t,g,.55);play('impact_mining_000',t,.8*g,.6);play('impact_plate_heavy_000',t,.7*g,.55)},
 charge_rumble:(t,g)=>{for(let i=0;i<8;i++)play('impact_mining_000',t+i*.14,.25*g*(.4+i/8),.4+i*.03)},
 earth_slam:(t,g)=>{play('impact_mining_000',t,g,.45);play('impact_punch_heavy_000',t,g,.45);play('impact_plate_heavy_000',t,.8*g,.45)},
 chain_throw:(t,g)=>{play('draw_knife_2',t,.6*g,.8);for(let i=0;i<5;i++)play('impact_metal_light_000',t+.03+i*.04,.25*g,1.4+i*.08)},
 chain_latch:(t,g)=>{play('impact_metal_heavy_002',t,.9*g,1.05)},
 chain_pull:(t,g)=>{for(let i=0;i<7;i++)play('impact_metal_light_000',t+i*.045,.3*g,1.6-i*.05)},
 body_throw:(t,g)=>{play('cloth_1',t,g,.6);play('cloth_3',t+.05,.8*g,.55)},
 body_impact:(t,g)=>{play('impact_punch_heavy_001',t,g,.5);play('impact_mining_000',t,.7*g,.7)},
 guard_raise:(t,g)=>{play('impact_metal_heavy_002',t,.6*g,.8);play('cloth_3',t,.5*g,.8)},
 block:(t,g)=>{play('impact_metal_heavy_000',t,g,.75);play('impact_plate_heavy_000',t,.8*g,.7)},
 parry_whip:(t,g)=>{play('chop',t,.8*g,.8);play('impact_bell_heavy_000',t,.8*g,.8)},
 stun:(t,g)=>{play('impact_bell_heavy_001',t,.3*g,1.6)},
 acc_molten:(t,g)=>{play('impact_glass_heavy_000',t,.35*g,.5)},
 acc_void:(t,g)=>{play('impact_bell_heavy_001',t,.35*g,.35)},
 acc_rune:(t,g)=>{play('impact_bell_heavy_000',t,.35*g,1.5)},
 titan_spin:(t,g)=>{for(let i=0;i<4;i++)play('cloth_1',t+.15+i*.17,.8*g,.7+i*.05)},
};
function sfx(n,t,g,rate){g=g==null?1:g;if(BUF[n]){play(n,t,g,rate);return}const f=FB[n];if(f)f(t,g)}
const ACC={A:'acc_molten',B:'acc_void',C:'acc_rune'};

/* ---------- basic drawing ---------- */
function bg(c,W,H,seed){
  const g=c.createLinearGradient(0,0,0,H);g.addColorStop(0,'#050308');g.addColorStop(.58,'#170a18');g.addColorStop(.581,'#130a12');g.addColorStop(1,'#050305');
  c.fillStyle=g;c.fillRect(0,0,W,H);
  const r=rng(seed||7);c.fillStyle='rgba(210,200,255,.45)';for(let i=0;i<20;i++){const s=r()*1.6+.6;c.fillRect(r()*W,r()*H*.45,s,s)}
  c.fillStyle='#0b050b';for(let i=0;i<6;i++){const x=r()*W,w=W*.03+r()*W*.05,h=H*(.06+r()*.12);c.fillRect(x,H*.58-h,w,h)}
  c.strokeStyle='rgba(160,60,255,.07)';c.lineWidth=1;c.beginPath();
  for(let i=-9;i<=9;i++){c.moveTo(W/2+i*W*.07,H*.58);c.lineTo(W/2+i*W*.3,H)}
  for(let k=1;k<7;k++){const y=H*.58+H*.42*(k/6)**1.7;c.moveTo(0,y);c.lineTo(W,y)}c.stroke();
}
function poly(c,p,fill){c.beginPath();c.moveTo(p[0],p[1]);for(let i=2;i<p.length;i+=2)c.lineTo(p[i],p[i+1]);c.closePath();c.fillStyle=fill;c.fill()}
function shadow(c,x,y,rx,a){c.fillStyle=`rgba(0,0,0,${a==null?.45:a})`;c.beginPath();c.ellipse(x,y,rx,rx*.22,0,0,TAU);c.fill()}
function glow(c,x,y,r,col,a){if(r<=0||a<=0)return;const g=c.createRadialGradient(x,y,0,x,y,r);g.addColorStop(0,rgba(col,a));g.addColorStop(1,rgba(col,0));c.fillStyle=g;c.fillRect(x-r,y-r,r*2,r*2)}
function star(c,x,y,ro,ri,n,rot,fill,stroke,lw){c.beginPath();for(let i=0;i<n*2;i++){const r=i%2?ri:ro,a=rot+i*Math.PI/n;c.lineTo(x+Math.cos(a)*r,y+Math.sin(a)*r)}c.closePath();if(fill){c.fillStyle=fill;c.fill()}if(stroke){c.strokeStyle=stroke;c.lineWidth=lw;c.stroke()}}
function shake(c,a,amt,dur){dur=dur||.2;if(a>=0&&a<dur){const k=1-a/dur;c.translate(Math.sin(a*130)*amt*k,Math.cos(a*97)*amt*k*.6)}}
function ell(c,x,y,rx,ry){c.beginPath();c.ellipse(x,y,Math.max(rx,.1),Math.max(ry,.1),0,0,TAU)}

/* ---------- the tank: two rods, each through a studded ball, rings at the grip ends, chain between the rings ---------- */
function tgeo(x,y,s,o){const k=s/100,dir=o.dir||1,cr=(o.crouch||0)*8*k,L=70*k;
  const side=(sx,a,h,grip)=>{const d=[Math.cos(a)*dir,Math.sin(a)],sh=[x+sx*k*dir,y-74*k+cr];
    const hand=h?[x+h[0]*k*dir,y+h[1]*k+cr]:[sh[0]+d[0]*24*k,sh[1]+d[1]*24*k];const g=grip||0;
    const p0=[hand[0]-d[0]*(L*g+6*k),hand[1]-d[1]*(L*g+6*k)],p1=[hand[0]+d[0]*L*(1-g),hand[1]+d[1]*L*(1-g)];
    return{sh,hand,p0,p1,ball:[p0[0]+d[0]*L*.7,p0[1]+d[1]*L*.7],d}};
  return{k,cr,dir,R:side(14,o.aR==null?-.6:o.aR,o.hR,o.grip),L:side(-8,o.aL==null?-1:o.aL,o.hL,o.grip)}}
function rodDraw(c,g,k,front,o,T){
  const st=o.style,gl=o.glow||0;
  c.lineCap='round';c.strokeStyle=T||(front?'#2f2839':'#211b2a');c.lineWidth=5.5*k;c.beginPath();c.moveTo(g.p0[0],g.p0[1]);c.lineTo(g.p1[0],g.p1[1]);c.stroke();
  if(!T){c.strokeStyle='rgba(150,130,190,.45)';c.lineWidth=1.4*k;c.beginPath();c.moveTo(g.p0[0],g.p0[1]-1.5*k);c.lineTo(g.p1[0],g.p1[1]-1.5*k);c.stroke()}
  c.strokeStyle=T||'#8e86a0';c.lineWidth=2.2*k;c.beginPath();c.arc(g.p0[0],g.p0[1],5*k,0,TAU);c.stroke();
  const [bx,by]=g.ball;
  if(gl>0&&!T){c.save();c.globalCompositeOperation='lighter';glow(c,bx,by,30*k,st==='B'?PU:RD,.75*gl);c.restore()}
  if(T){c.fillStyle=T;ell(c,bx,by,10*k,10*k);c.fill();return}
  const gr=c.createRadialGradient(bx-3*k,by-3*k,1,bx,by,10*k);gr.addColorStop(0,'#4a3866');gr.addColorStop(1,'#0c0812');c.fillStyle=gr;ell(c,bx,by,10*k,10*k);c.fill();
  c.fillStyle='#a58ad0';for(let i=0;i<7;i++){const a=i/7*TAU+.3;c.fillRect(bx+Math.cos(a)*7*k-1.1*k,by+Math.sin(a)*7*k-1.1*k,2.2*k,2.2*k)}
  if(gl>0){c.save();c.globalCompositeOperation='lighter';c.fillStyle=rgba(st==='B'?VI:st==='C'?WH:RD,.85*gl);ell(c,bx,by,6.5*k,6.5*k);c.fill();c.restore()}
}
function armDraw(c,g,k,front,T){c.strokeStyle=T||(front?'#2d2238':'#211a2b');c.lineWidth=12*k;c.lineCap='round';c.beginPath();c.moveTo(g.sh[0],g.sh[1]);c.lineTo(g.hand[0],g.hand[1]);c.stroke();
  c.fillStyle=T||'#7c5442';ell(c,g.hand[0],g.hand[1],5.5*k,5.5*k);c.fill()}
function tank(c,x,y,s,o){o=o||{};const G=tgeo(x,y,s,o),k=G.k,cr=G.cr,dir=G.dir,T=o.tint,col=v=>T||v;
  const X=px=>x+px*k*dir,Y=(py,b)=>y+py*k+(b?cr:0),P=(pts,b)=>{const q=[];for(let i=0;i<pts.length;i+=2){q.push(X(pts[i]),Y(pts[i+1],b&&pts[i+1]<-36))}return q};
  c.save();c.globalAlpha=o.a==null?1:o.a;
  if(!T&&!o.air)shadow(c,x,y,32*k);
  if(!o.noRods)rodDraw(c,G.L,k,false,o,T);armDraw(c,G.L,k,false,T);
  poly(c,P([-22,-40,-6,-40,-5,0,-24,0],1),col('#15111d'));poly(c,P([4,-40,20,-40,22,0,5,0],1),col('#1d1728'));
  poly(c,P([-25,-6,-5,-6,-4,0,-26,0]),col('#2b2333'));poly(c,P([4,-6,23,-6,24,0,4,0]),col('#2b2333'));
  poly(c,P([-26,-38,24,-38,31,-80,-28,-80],1),col('#241a33'));poly(c,P([2,-38,24,-38,31,-80,2,-80],1),col('#1b1428'));
  poly(c,P([-27,-45,26,-45,26,-38,-27,-38],1),col('#4b1f7a'));
  if(!T){c.strokeStyle='#6a34b0';c.lineWidth=1.6*k;c.beginPath();c.moveTo(X(-18),Y(-74,1));c.lineTo(X(2),Y(-58,1));c.lineTo(X(24),Y(-74,1));c.stroke()}
  poly(c,P([-30,-84,-10,-86,-8,-68,-28,-66],1),col('#2c2040'));
  poly(c,P([-9,-80,10,-80,11,-100,-8,-101],1),col('#7c5442'));
  poly(c,P([-10,-97,11,-97,9,-106,-8,-107],1),col('#120d14'));
  if(!T){c.strokeStyle=DR;c.lineWidth=1.5*k;c.beginPath();c.moveTo(X(2),Y(-97,1));c.lineTo(X(5),Y(-84,1));c.stroke();c.fillStyle='#d8f6ff';c.fillRect(Math.min(X(5),X(8)),Y(-93,1),3*k,1.7*k)}
  poly(c,P([12,-86,34,-84,36,-68,14,-66],1),col('#3a2a50'));
  if(!T){c.fillStyle='#6a34b0';c.fillRect(Math.min(X(14),X(34)),Y(-86,1),20*k,2*k)}
  armDraw(c,G.R,k,true,T);if(!o.noRods)rodDraw(c,G.R,k,true,o,T);
  if(o.chain!==false&&!o.noRods&&!T)chainDraw(c,G.R.p0,G.L.p0,10*k,null,0,0,3.2*k);
  c.restore();return G}

/* enemy: blocky goblin. o.flash, o.tilt (pivot at feet), o.arm, o.club, o.a, o.dy (lift), o.rot (spin about the middle) */
function enemy(c,x,y,s,o){o=o||{};const k=s/100;
  const draw=w=>{const col=v=>w||v;
    poly(c,[-14*k,-34*k,-3*k,-34*k,-4*k,0,-15*k,0],col('#36452f'));poly(c,[3*k,-34*k,14*k,-34*k,15*k,0,4*k,0],col('#3d4e35'));
    poly(c,[-19*k,-34*k,19*k,-34*k,22*k,-70*k,-22*k,-70*k],col('#4f6b4c'));poly(c,[0,-34*k,19*k,-34*k,22*k,-70*k,0,-70*k],col('#435c40'));
    poly(c,[-14*k,-70*k,14*k,-70*k,15*k,-92*k,-15*k,-92*k],col('#6a8a5f'));
    poly(c,[-24*k,-88*k,-15*k,-84*k,-15*k,-78*k],col('#6a8a5f'));poly(c,[24*k,-88*k,15*k,-84*k,15*k,-78*k],col('#5c7a52'));
    poly(c,[-10*k,-84*k,-4*k,-84*k,-4*k,-80*k,-10*k,-80*k],w||'#ffd84d');
    const r=o.arm||0,ax=-20*k-r*40*k,ay=-58*k+(o.club||0)*-30*k;
    c.strokeStyle=col('#5c7a52');c.lineWidth=9*k;c.lineCap='round';c.beginPath();c.moveTo(-16*k,-64*k);c.lineTo(ax,ay);c.stroke();
    poly(c,[ax-7*k,ay-7*k,ax+7*k,ay-7*k,ax+7*k,ay+7*k,ax-7*k,ay+7*k],col('#2c3a28'))};
  c.save();c.globalAlpha=o.a==null?1:o.a;
  if(!o.dy)shadow(c,x,y,24*k);else shadow(c,x,y,24*k*cl(1-o.dy/(s*1.5),.3,1),.3);
  c.translate(x,y-(o.dy||0));
  if(o.rot){c.translate(0,-45*k);c.rotate(o.rot);c.translate(0,45*k)}
  c.rotate(o.tilt||0);draw(null);
  if(o.flash>0){c.globalAlpha=(o.a==null?1:o.a)*cl(o.flash,0,1);draw('#ffffff')}
  if(o.mark)o.mark(c,k);
  c.restore()}
function stunStars(c,x,y,a,W,H,al){c.save();c.globalCompositeOperation='lighter';for(let i=0;i<4;i++){const an=a*5+i*TAU/4,X=x+Math.cos(an)*W*.05,Y=y+Math.sin(an)*H*.025;star(c,X,Y,H*.032,H*.013,5,an,rgba(i%2?RD:PU,al));star(c,X,Y,H*.011,H*.005,5,an,rgba(WH,al))}c.restore()}

/* ---------- particles (built once per card so every loop looks the same) ---------- */
function burst(seed,n,cols,spd,life){const r=rng(seed);return Array.from({length:n},()=>({a:r()*TAU,s:spd*(.5+r()*.7),l:life*(.6+r()*.5),c:cols[Math.floor(r()*cols.length)],z:.6+r()*.8,rot:r()*TAU,u:r()}))}
function mkCracks(seed,n){const r=rng(seed);return Array.from({length:n||9},(_,i)=>{const a=i/(n||9)*TAU+r()*.5,pts=[[0,0]];let d=0,an=a;for(let j=0;j<5;j++){d+=.12+r()*.1;an+=(r()-.5)*.6;pts.push([Math.cos(an)*d,Math.sin(an)*d])}return pts})}
const PAL={A:{sp:[RD,RD,DR,WH,DK,DK],em:[RD,DR,WH,RD],gl:[RD,DR,WH]},B:{sp:[PU,VI,WH,BL,DK,DK],em:[PU,VI,BL,WH],gl:[PU,VI,BL,WH]},C:{sp:[RD,WH,RD,DK,DK,PU],em:[RD,WH,RD],gl:[RD,WH,PU,RD]}};
function mkP(seed,st){const p=PAL[st];return{sp:burst(seed,36,p.sp,3.8,.45),sh:burst(seed+3,12,[DK],2.6,.55),sm:burst(seed+5,7,[DK],1,1),em:burst(seed+7,20,p.em,1.6,.8),rk:burst(seed+11,18,[DK],1,1.1),gl:burst(seed+13,18,p.gl,2.4,.7),cr:mkCracks(seed+9)}}
function sparks(c,x,y,a,S,P,grav,dirA,spread){c.save();c.lineCap='round';
  P.forEach(p=>{if(a<0||a>p.l)return;const ang=dirA==null?p.a:dirA+(p.a/TAU-.5)*spread;const d=p.s*S*(a-a*a/(2.4*p.l));
    const vx=Math.cos(ang),vy=Math.sin(ang),px=x+vx*d,py=y+vy*d+grav*S*a*a,len=S*.22*(1-a/p.l)*p.z;
    c.globalCompositeOperation=p.c===DK?'source-over':'lighter';c.strokeStyle=rgba(p.c,1-a/p.l);c.lineWidth=Math.max(1.5,S*.035*p.z);c.beginPath();c.moveTo(px,py);c.lineTo(px-vx*len,py-vy*len);c.stroke()});c.restore()}
function shards(c,x,y,a,S,P,grav,edge){P.forEach(p=>{if(a<0||a>p.l)return;const d=p.s*S*a,px=x+Math.cos(p.a)*d,py=y+Math.sin(p.a)*d+grav*S*a*a,z=S*.07*p.z;
  c.save();c.translate(px,py);c.rotate(p.rot+a*12);c.globalAlpha=1-a/p.l;poly(c,[-z,-z*.6,z*.8,-z,z,z*.7,-z*.7,z],DK);c.strokeStyle=edge;c.lineWidth=1.2;c.stroke();c.restore()})}
function smoke(c,x,y,a,S,P,dur,tint){if(a<0||a>dur)return;const k=a/dur;P.sm.forEach(p=>{c.fillStyle=rgba(tint||'#0b0710',.55*(1-k));c.beginPath();c.arc(x+Math.cos(p.a)*S*.8*eo(k),y+Math.sin(p.a)*S*.35*eo(k)-S*.35*k,S*(.25+.35*k)*p.z,0,TAU);c.fill()})}
function embers(c,x,y,a,S,E,dur,down){if(a<0||a>dur)return;c.save();c.globalCompositeOperation='lighter';E.forEach(p=>{const L=p.l*dur/.8;if(a>L)return;const u=a/L;
  const X=x+Math.cos(p.a)*S*p.s*.5*eo(u)+Math.sin(a*6+p.rot)*S*.08,Y=y+Math.sin(p.a)*S*p.s*.25+(down?S*1.4*a*a*3:-S*1.3*a*p.z);c.fillStyle=rgba(p.c,1-u);const z=S*.055*p.z;c.fillRect(X-z/2,Y-z/2,z,z)});c.restore()}
function glyph(c,X,Y,z,type,col,al,rot){if(al<=0)return;c.save();c.translate(X,Y);c.rotate(rot);c.strokeStyle=rgba(col,al);c.lineWidth=Math.max(1.2,z*.28);c.lineCap='round';c.beginPath();
  if(type<.33){c.moveTo(-z,z);c.lineTo(0,-z);c.lineTo(z,z);c.moveTo(-z*.5,z*.1);c.lineTo(z*.5,z*.1)}else if(type<.66){c.moveTo(0,-z);c.lineTo(0,z);c.moveTo(0,-z*.2);c.lineTo(z*.8,-z);c.moveTo(0,z*.2);c.lineTo(-z*.8,z*.9)}else{c.moveTo(-z,-z);c.lineTo(z,-z);c.lineTo(-z,z);c.lineTo(z,z)}c.stroke();c.restore()}
function rocks(c,x,y,a,R,P,edge,float){P.forEach(p=>{if(a<0||a>p.l*1.3)return;const L=p.l*1.3,u=a/L;
  const X=x+Math.cos(p.a)*R*(.12+.6*eo(a/L))*p.z;let Y=y+Math.sin(p.a)*R*.1*p.z;
  if(float){Y-=R*.45*p.z*eo(a/.45)-(a>.85?R*2.2*(a-.85)**2:0)+Math.sin(a*7+p.rot)*R*.015}else{Y-=R*1.5*p.z*a-R*3.4*a*a;if(Y>y+R*.15)return}
  const z=R*.03*(.6+p.z);c.save();c.translate(X,Y);c.rotate(p.rot+a*(float?2:9));c.globalAlpha=1-u*u;poly(c,[-z,-z*.6,z*.8,-z,z,z*.7,-z*.7,z],'#0a070d');c.strokeStyle=edge;c.lineWidth=1.4;c.stroke();c.restore()})}

/* ---------- STYLE A: molten iron ---------- */
function hitA(c,x,y,a,S,P){if(a<0||a>1)return;
  smoke(c,x,y,a,S,P,.8);
  if(a<.22)star(c,x,y,S*1.6*(.6+.6*eo(a/.22)),S*.32,7,.3,rgba(DK,.95*(1-a/.22)));
  if(a<.35){const k=eo(a/.35);c.save();c.globalCompositeOperation='lighter';c.strokeStyle=rgba(RD,1-a/.35);c.lineWidth=S*.18*(1-k)+1;ell(c,x,y,S*(.3+2*k),S*(.3+2*k)*.7);c.stroke();c.restore()}
  sparks(c,x,y,a,S,P.sp,1.8);shards(c,x,y,a,S,P.sh,2.2,'rgba(255,40,50,.85)');embers(c,x,y,a,S,P.em,.9);
  if(a<.13){c.save();c.globalCompositeOperation='lighter';glow(c,x,y,S*2.2,RD,.85*(1-a/.13));glow(c,x,y,S*.8,WH,.75*(1-a/.13));star(c,x,y,S*(.5+.9*eo(a/.13)),S*.14,4,0,rgba(WH,1-a/.13));c.restore()}}
function slamA(c,x,y,a,R,P){if(a<0||a>2)return;
  const al=a<1?1:1-(a-1),g=eo(a/.14);
  P.cr.forEach(pl=>{[[DK,R*.035,'source-over',.9],[RD,R*.014,'lighter',1],[WH,R*.005,'lighter',a<.35?1-a/.35:0]].forEach(([col,lw,mode,m])=>{if(m<=0)return;c.save();c.globalCompositeOperation=mode;c.strokeStyle=rgba(col,al*m);c.lineWidth=lw;c.lineJoin='round';c.lineCap='round';c.beginPath();pl.forEach((q,i)=>{const X=x+q[0]*R*g,Y=y+q[1]*R*.3*g;i?c.lineTo(X,Y):c.moveTo(X,Y)});c.stroke();c.restore()})});
  if(a<.9){c.save();c.globalCompositeOperation='lighter';c.translate(x,y);c.scale(1,.3);glow(c,0,0,R*.85,RD,.65*(1-a/.9));c.restore()}
  if(a<.45){const k=eo(a/.45);c.save();c.strokeStyle=rgba(DK,.8*(1-k));c.lineWidth=R*.08*(1-k)+2;ell(c,x,y,R*(.1+.95*k),R*(.1+.95*k)*.3);c.stroke();c.globalCompositeOperation='lighter';c.strokeStyle=rgba(RD,1-a/.45);c.lineWidth=R*.04*(1-k)+1.5;ell(c,x,y,R*(.12+k),R*(.12+k)*.3);c.stroke();c.restore()}
  rocks(c,x,y,a,R,P.rk,'rgba(255,40,40,.9)');smoke(c,x,y-R*.05,a,R*.45,P,1.2);embers(c,x,y,a,R*.6,P.em,1.2);
  if(a<.14){c.save();c.globalCompositeOperation='lighter';glow(c,x,y-R*.1,R*.7,RD,.9*(1-a/.14));glow(c,x,y-R*.05,R*.3,WH,.9*(1-a/.14));c.restore()}}
/* ---------- STYLE B: void gravity ---------- */
function hitB(c,x,y,a,S,P){if(a<-.1||a>1)return;
  if(a<0){const k=(a+.1)/.1;c.save();c.globalCompositeOperation='lighter';c.strokeStyle=rgba(PU,k);c.lineWidth=S*.06;ell(c,x,y,S*(1.8-1.4*k),S*(1.8-1.4*k)*.75);c.stroke();
    P.gl.forEach(p=>{const d=S*1.9*(1-k)*p.z;c.fillStyle=rgba(p.c,k);c.fillRect(x+Math.cos(p.a)*d,y+Math.sin(p.a)*d*.8,S*.05,S*.05)});c.restore();return}
  smoke(c,x,y,a,S,P,.7,'#12061c');
  if(a<.3){c.fillStyle=rgba(DK,.9*(1-a/.3));ell(c,x,y,S*.55*(1+.3*eo(a/.3)),S*.55*(1+.3*eo(a/.3)));c.fill()}
  if(a<.5){const k=eo(a/.5),al=1-a/.5;c.save();c.strokeStyle=rgba(DK,.8*al);c.lineWidth=S*.3*(1-k)+1;ell(c,x,y,S*(.4+2.4*k),S*(.4+2.4*k)*.75);c.stroke();
    c.globalCompositeOperation='lighter';c.strokeStyle=rgba(PU,al);c.lineWidth=S*.1*(1-k)+1;ell(c,x,y,S*(.45+2.6*k),S*(.45+2.6*k)*.75);c.stroke();
    c.strokeStyle=rgba(WH,.8*al);c.lineWidth=1.5;ell(c,x,y,S*(.5+2.2*k),S*(.5+2.2*k)*.75);c.stroke();c.strokeStyle=rgba(BL,.6*al);c.lineWidth=S*.04;ell(c,x,y,S*(.3+1.6*k),S*(.3+1.6*k)*.75);c.stroke();c.restore()}
  sparks(c,x,y,a,S,P.sp,.4);shards(c,x,y,a,S*.8,P.sh,.6,'rgba(192,107,255,.9)');embers(c,x,y,a,S,P.em,.8);
  if(a<.13){c.save();c.globalCompositeOperation='lighter';glow(c,x,y,S*2.2,PU,.85*(1-a/.13));glow(c,x,y,S*.7,WH,.7*(1-a/.13));star(c,x,y,S*(.4+.8*eo(a/.13)),S*.12,4,Math.PI/4,rgba(WH,1-a/.13));c.restore();c.fillStyle=rgba(DK,.9);ell(c,x,y,S*.14,S*.14);c.fill()}}
function slamB(c,x,y,a,R,P){if(a<-.15||a>2)return;
  if(a<0){const k=(a+.15)/.15;c.fillStyle=rgba(DK,.7*k);ell(c,x,y,R*.5*k,R*.5*k*.3);c.fill();c.save();c.globalCompositeOperation='lighter';c.lineCap='round';
    P.gl.forEach(p=>{const d=R*(1.15-1*k)*p.z,X=x+Math.cos(p.a)*d,Y=y+Math.sin(p.a)*d*.3;c.strokeStyle=rgba(p.c,k);c.lineWidth=2;c.beginPath();c.moveTo(X,Y);c.lineTo(X-(X-x)*.25,Y-(Y-y)*.25);c.stroke()});c.restore();return}
  if(a<.5){const k=eo(a/.5);c.fillStyle=rgba(DK,.85*(1-k));ell(c,x,y,R*(.5+.25*k),R*(.5+.25*k)*.3);c.fill()}
  if(a<.4){const al=1-a/.4;c.save();c.globalCompositeOperation='lighter';const g=c.createLinearGradient(x,y,x,y-R*1.2);g.addColorStop(0,rgba(PU,.9*al));g.addColorStop(1,rgba(PU,0));c.fillStyle=g;const w=R*.14*(1+a*2);c.fillRect(x-w/2,y-R*1.2,w,R*1.2);glow(c,x,y-R*.15,R*.4,WH,.5*al);c.restore()}
  [[0,.6],[.22,.8]].forEach(([d,dur],j)=>{const b=a-d;if(b<0||b>dur)return;const k=eo(b/dur),al=1-b/dur;c.save();c.strokeStyle=rgba(DK,.8*al);c.lineWidth=R*.06*(1-k)+2;ell(c,x,y,R*(.15+k),R*(.15+k)*.3);c.stroke();
    c.globalCompositeOperation='lighter';c.strokeStyle=rgba(j?VI:PU,al);c.lineWidth=R*.035*(1-k)+1.5;ell(c,x,y,R*(.18+1.02*k),R*(.18+1.02*k)*.3);c.stroke();
    if(!j){c.strokeStyle=rgba(WH,.9*al);c.lineWidth=1.5;ell(c,x,y,R*(.12+.9*k),R*(.12+.9*k)*.3);c.stroke();c.strokeStyle=rgba(BL,.7*al);c.lineWidth=R*.02;ell(c,x,y,R*(.1+.7*k),R*(.1+.7*k)*.3);c.stroke()}c.restore()});
  rocks(c,x,y,a,R,P.rk,'rgba(192,107,255,.9)',true);embers(c,x,y-R*.1,a,R*.6,P.em,1.4);
  if(a<.13){c.save();c.globalCompositeOperation='lighter';glow(c,x,y-R*.1,R*.8,PU,.9*(1-a/.13));glow(c,x,y-R*.05,R*.25,WH,.9*(1-a/.13));c.restore()}}
/* ---------- STYLE C: blood runes ---------- */
function runeCircle(c,x,y,r,rot,al,prog,flat){if(r<=1||al<=0)return;prog=prog==null?1:prog;flat=flat||.3;c.save();c.translate(x,y);c.scale(1,flat);
  c.strokeStyle=rgba(DK,.6*al);c.lineWidth=r*.09;ell(c,0,0,r*1.02,r*1.02);c.stroke();
  c.globalCompositeOperation='lighter';c.lineCap='round';
  c.strokeStyle=rgba(RD,al);c.lineWidth=r*.035;c.beginPath();c.arc(0,0,r,rot,rot+prog*TAU);c.stroke();
  c.strokeStyle=rgba(WH,.85*al);c.lineWidth=Math.max(1,r*.012);c.beginPath();c.arc(0,0,r*.88,-rot,-rot+prog*TAU);c.stroke();
  c.strokeStyle=rgba(RD,.8*al);c.lineWidth=r*.02;c.beginPath();c.arc(0,0,r*.74,rot*1.3,rot*1.3+prog*TAU);c.stroke();
  const n=Math.floor(24*prog);for(let i=0;i<n;i++){const an=rot+i/24*TAU;c.strokeStyle=rgba(i%3?RD:WH,al);c.lineWidth=Math.max(1,r*.012);c.beginPath();c.moveTo(Math.cos(an)*r*.9,Math.sin(an)*r*.9);c.lineTo(Math.cos(an)*r*.98,Math.sin(an)*r*.98);c.stroke()}
  for(let i=0;i<Math.floor(8*prog);i++){const an=-rot+i/8*TAU;glyph(c,Math.cos(an)*r*.81,Math.sin(an)*r*.81,r*.045,(i*.37)%1,i%2?WH:RD,al,an+Math.PI/2)}
  if(prog>=1){c.strokeStyle=rgba(RD,.7*al);c.lineWidth=Math.max(1,r*.012);for(let j=0;j<2;j++){c.beginPath();for(let i=0;i<3;i++){const an=-rot*.7+j*Math.PI/3+i*TAU/3;i?c.lineTo(Math.cos(an)*r*.7,Math.sin(an)*r*.7):c.moveTo(Math.cos(an)*r*.7,Math.sin(an)*r*.7)}c.closePath();c.stroke()}}
  c.restore()}
function hitC(c,x,y,a,S,P){if(a<0||a>1)return;
  smoke(c,x,y,a,S*.8,P,.6);
  if(a<.18)star(c,x,y,S*1.4*(.6+.6*eo(a/.18)),S*.25,8,0,rgba(DK,.9*(1-a/.18)));
  if(a<.45){const k=eo(a/.45),al=1-a/.45;c.save();c.globalCompositeOperation='lighter';
    [[RD,1,S*.09],[WH,.78,S*.025]].forEach(([col,m,lw])=>{c.save();c.translate(x,y);c.rotate(a*3+Math.PI/4);const r=S*(.4+1.5*k)*m;c.strokeStyle=rgba(col,al);c.lineWidth=lw*(1-k)+1.2;c.strokeRect(-r*.7,-r*.7,r*1.4,r*1.4);c.restore()});
    const rr=S*(.5+2*k);c.strokeStyle=rgba(WH,al*.9);c.lineWidth=1.5;ell(c,x,y,rr,rr*.75);c.stroke();c.strokeStyle=rgba(RD,al);c.lineWidth=S*.05;
    for(let i=0;i<16;i++){const an=i/16*TAU+a;c.beginPath();c.moveTo(x+Math.cos(an)*rr,y+Math.sin(an)*rr*.75);c.lineTo(x+Math.cos(an)*rr*1.12,y+Math.sin(an)*rr*.84);c.stroke()}c.restore()}
  if(a<.7){c.save();c.globalCompositeOperation='lighter';P.gl.forEach(p=>{if(a>p.l)return;const d=S*p.s*.9*eo(a/p.l);glyph(c,x+Math.cos(p.a)*d,y+Math.sin(p.a)*d*.8-S*.4*a,S*.09*p.z,p.u,p.c,1-a/p.l,p.rot+a*4)});c.restore()}
  sparks(c,x,y,a,S,P.sp,1.2);
  if(a<.14){const k=eo(a/.14),l=S*(.4+.9*k);c.save();c.globalCompositeOperation='lighter';glow(c,x,y,S*2,RD,.75*(1-a/.14));glow(c,x,y,S*.6,WH,.6*(1-a/.14));c.strokeStyle=rgba(WH,1-a/.14);c.lineWidth=S*.09*(1-k)+1.5;c.lineCap='round';
    [Math.PI/4,-Math.PI/4].forEach(an=>{c.beginPath();c.moveTo(x-Math.cos(an)*l,y-Math.sin(an)*l);c.lineTo(x+Math.cos(an)*l,y+Math.sin(an)*l);c.stroke()});c.restore()}}
function slamC(c,x,y,a,R,P){if(a<0||a>2)return;
  const al=a<1.2?1:1-(a-1.2)/.8,g=eo(a/.18),rot=a*.6;
  runeCircle(c,x,y,R*.62*g,rot,al,1);
  if(a<.55){const a2=1-a/.55;c.save();c.globalCompositeOperation='lighter';for(let i=0;i<6;i++){const an=rot+i/6*TAU,X=x+Math.cos(an)*R*.62*g,Y=y+Math.sin(an)*R*.62*.3*g,h=R*(.45+.35*(i%2))*eo(a/.12);
    const gr=c.createLinearGradient(X,Y,X,Y-h);gr.addColorStop(0,rgba(RD,.95*a2));gr.addColorStop(1,rgba(RD,0));c.fillStyle=gr;c.fillRect(X-R*.02,Y-h,R*.04,h);c.fillStyle=rgba(WH,.9*a2);c.fillRect(X-R*.005,Y-h*.8,R*.01,h*.8)}c.restore()}
  if(a<.35){const k=eo(a/.35);c.save();c.globalCompositeOperation='lighter';c.strokeStyle=rgba(RD,1-a/.35);c.lineWidth=R*.05*(1-k)+1;ell(c,x,y,R*(.1+k),R*(.1+k)*.3);c.stroke();c.strokeStyle=rgba(WH,1-a/.35);c.lineWidth=R*.015*(1-k)+1;ell(c,x,y,R*(.08+.92*k),R*(.08+.92*k)*.3);c.stroke();c.restore()}
  if(a<.16)star(c,x,y-R*.03,R*.35*(.6+.6*eo(a/.16)),R*.07,8,0,rgba(DK,.9*(1-a/.16)));
  if(a<.8){c.save();c.globalCompositeOperation='lighter';P.gl.forEach((p,i)=>{if(a>p.l)return;const an=rot+(i%6)/6*TAU,X=x+Math.cos(an)*R*.62*g,Y=y+Math.sin(an)*R*.62*.3*g-R*.9*a*p.z;glyph(c,X+Math.cos(p.a)*R*.05,Y,R*.025*p.z,p.u,p.c,1-a/p.l,p.rot+a*3)});c.restore()}
  sparks(c,x,y-R*.03,a,R*.35,P.sp,1.5);
  if(a<.13){c.save();c.globalCompositeOperation='lighter';glow(c,x,y-R*.1,R*.65,RD,.85*(1-a/.13));glow(c,x,y-R*.05,R*.25,WH,.9*(1-a/.13));c.restore()}}
const STY={A:{hit:hitA,slam:slamA,col:RD,edge:'rgba(255,40,50,.85)'},B:{hit:hitB,slam:slamB,col:PU,edge:'rgba(192,107,255,.9)'},C:{hit:hitC,slam:slamC,col:RD,edge:'rgba(255,255,255,.7)'}};

/* ---------- trails, chain, hook head ---------- */
function trail(c,st,pts,w,al){const n=pts.length;if(n<2||al<=0)return;c.save();c.lineCap='round';c.lineJoin='round';
  const L=(col,lw,mode,a2,off)=>{c.globalCompositeOperation=mode;c.strokeStyle=rgba(col,a2);for(let i=1;i<n;i++){c.lineWidth=Math.max(.8,lw*(i/(n-1)));c.beginPath();c.moveTo(pts[i-1][0],pts[i-1][1]+(off||0));c.lineTo(pts[i][0],pts[i][1]+(off||0));c.stroke()}};
  if(st==='A'){L(DK,w*1.6,'source-over',.6*al);L(DR,w,'lighter',.8*al);L(RD,w*.55,'lighter',al);L(WH,w*.14,'lighter',al)}
  else if(st==='B'){L(DK,w*1.8,'source-over',.7*al);L(PU,w*.9,'lighter',.85*al);L(BL,w*.35,'lighter',.7*al);L(VI,w*.12,'lighter',al,w*.5);L(PU,w*.12,'lighter',.6*al,-w*.6)}
  else{L(DK,w*1.3,'source-over',.6*al);L(RD,w*.7,'lighter',.95*al);L(WH,w*.1,'lighter',al);c.globalCompositeOperation='lighter';c.strokeStyle=rgba(WH,al);c.lineWidth=1.5;
    for(let i=2;i<n;i+=2){const dx=pts[i][0]-pts[i-1][0],dy=pts[i][1]-pts[i-1][1],l=Math.hypot(dx,dy)||1,nx=-dy/l,ny=dx/l,s=w*.5*(i/(n-1));c.beginPath();c.moveTo(pts[i][0]-nx*s,pts[i][1]-ny*s);c.lineTo(pts[i][0]+nx*s,pts[i][1]+ny*s);c.stroke()}}
  c.restore()}
function chainPts(a,b,sag,n){const mx=(a[0]+b[0])/2,my=(a[1]+b[1])/2+sag,pts=[];for(let i=0;i<=n;i++){const u=i/n,v=1-u;pts.push([v*v*a[0]+2*v*u*mx+u*u*b[0],v*v*a[1]+2*v*u*my+u*u*b[1]])}return pts}
function chainDraw(c,a,b,sag,st,gl,t,lk){const len=Math.hypot(b[0]-a[0],b[1]-a[1]),n=Math.max(2,Math.round(len/(lk*1.5))),pts=chainPts(a,b,sag,n);c.save();c.lineCap='round';
  if(gl>0&&st){c.globalCompositeOperation='lighter';c.strokeStyle=rgba(st==='B'?PU:RD,.4*gl);c.lineWidth=lk*2.8;c.beginPath();pts.forEach((p,i)=>i?c.lineTo(p[0],p[1]):c.moveTo(p[0],p[1]));c.stroke();
    if(st==='C'){c.strokeStyle=rgba(WH,.85*gl);c.lineWidth=Math.max(1,lk*.3);c.stroke()}c.globalCompositeOperation='source-over';
    if(st==='B')pts.forEach((p,i)=>{if(i%2)return;c.fillStyle=rgba('#12061c',.35*gl);ell(c,p[0]+Math.sin(t*6+i)*lk,p[1]-lk*1.5-((t*20+i*3)%8)*lk*.3,lk*1.3,lk*1.3);c.fill()})}
  for(let i=0;i<n;i++){const p=pts[i],q=pts[i+1],an=Math.atan2(q[1]-p[1],q[0]-p[0]);c.save();c.translate((p[0]+q[0])/2,(p[1]+q[1])/2);c.rotate(an);ell(c,0,0,lk*.95,i%2?lk*.22:lk*.5);
    c.strokeStyle=gl>0&&st?rgba(st==='A'?'#ff5a4a':st==='B'?'#c89aff':'#ffffff',.45+.55*gl):'#6d6478';c.lineWidth=Math.max(1.2,lk*.32);c.stroke();c.restore()}
  if(gl>0&&st==='C'){c.globalCompositeOperation='lighter';for(let j=0;j<3;j++){const u=(t*1.6+j/3)%1,p=pts[Math.min(n,Math.floor(u*n))];c.save();c.translate(p[0],p[1]);c.rotate(Math.PI/4);c.fillStyle=rgba(RD,gl);c.fillRect(-lk*.7,-lk*.7,lk*1.4,lk*1.4);c.restore()}}
  if(gl>0&&st==='A'){c.globalCompositeOperation='lighter';for(let j=0;j<5;j++){const p=pts[Math.floor((j*.21+.08)*n)],dy=(t*1.4+j*.31)%1;c.fillStyle=rgba(j%2?RD:WH,gl*(1-dy));c.fillRect(p[0],p[1]+dy*lk*8,lk*.4,lk*.7)}}
  c.restore();return pts}
function hookHead(c,x,y,an,st,s,al){if(al<=0)return;c.save();c.globalAlpha=al;c.translate(x,y);c.rotate(an);const col=st==='B'?PU:RD;
  c.save();c.globalCompositeOperation='lighter';glow(c,0,0,s*2.4,col,.7);c.restore();
  poly(c,[-s*.6,-s*.4,s*.7,0,-s*.6,s*.4],'#2a2232');c.strokeStyle=st==='C'?WH:st==='B'?VI:'#ff5a4a';c.lineWidth=s*.22;c.lineCap='round';
  c.beginPath();c.moveTo(s*.4,0);c.quadraticCurveTo(s*1.1,-s*.9,s*.3,-s*1.1);c.moveTo(s*.4,0);c.quadraticCurveTo(s*1.1,s*.9,s*.3,s*1.1);c.stroke();
  if(st==='B'){c.fillStyle=DK;ell(c,-s*.1,0,s*.32,s*.32);c.fill();c.strokeStyle=rgba(VI,.9);c.lineWidth=1.5;c.stroke()}
  if(st==='C')glyph(c,-s*.05,0,s*.25,.9,RD,1,0);c.restore()}
/* ball positions along a swing, for trails */
function swingPts(t,from,to,fn,n){const pts=[];const a=Math.max(from,t-.11),b=Math.min(t,to);if(b<=a)return pts;for(let i=0;i<=n;i++)pts.push(fn(a+(b-a)*i/n));return pts}
/* style aura around a held/marked enemy */
function mark(st,a,al){return(c,k)=>{if(al<=0)return;c.save();c.globalCompositeOperation='lighter';
  if(st==='A'){glow(c,0,-50*k,45*k,RD,.4*al);c.strokeStyle=rgba(RD,.9*al);c.lineWidth=2*k;c.beginPath();c.moveTo(-8*k,-62*k);c.lineTo(0,-50*k);c.lineTo(8*k,-62*k);c.moveTo(0,-50*k);c.lineTo(0,-40*k);c.stroke()}
  else if(st==='B'){glow(c,0,-50*k,48*k,PU,.45*al);c.strokeStyle=rgba(VI,.8*al);c.lineWidth=1.5*k;for(let i=0;i<2;i++){c.beginPath();c.ellipse(0,-50*k,(30+i*8)*k,(10+i*3)*k,a*2+i,0,TAU);c.stroke()}}
  else{glow(c,0,-50*k,40*k,RD,.35*al);c.save();c.translate(0,-112*k);c.rotate(a*2);c.strokeStyle=rgba(RD,al);c.lineWidth=2*k;c.strokeRect(-7*k,-7*k,14*k,14*k);c.restore();glyph(c,0,-112*k,4.5*k,.1,WH,al,0)}
  c.restore()}}

/* ---------- the moves (each drawn in styles A, B, C) ---------- */
const MOVES=[
{id:'TN1',name:'מכת סיום של השילוב',kit:'Rod Strike 3',desc:'ימין, שמאל, ואז שני המוטות יחד מלמעלה. המכה השלישית מפילה את האויב. (TankKitConfig: 3 מכות, 12/12/22 נזק)',L:2.7,key:1.27,
 v:{A:'שובל אדום-לוהט מאחורי כל כדור. במכת הסיום: פיצוץ אדום, סדקים לוהטים מתחת לאויב, סלעים שחורים וגחלים.',B:'שובל סגול-שחור. לפני כל פגיעה האוויר נשאב פנימה, ואז טבעות סגולות מתפוצצות החוצה. בסיום הסלעים מרחפים לרגע.',C:'שובל אדום עם סימוני לבן. כל פגיעה מציירת יהלום ו-X לבן. בסיום מעגל רונות נחתם באדמה עם עמודי אור.'},
 init(st){this.P=[mkP(11,st),mkP(21,st),mkP(31,st),mkP(41,st)]},
 KR:[[0,-.6],[.13,-2.0],[.27,.5,eo],[.45,.4],[.6,-.6],[.85,-.7],[1.12,-1.85],[1.26,.55,eo],[1.95,.55],[2.35,-.6]],
 KL:[[0,-1],[.4,-1],[.52,-2.3],[.64,.35,eo],[.8,.3],[.9,-1],[1.12,-1.95],[1.26,.5,eo],[1.95,.5],[2.35,-1]],
 draw(c,W,H,t,st){bg(c,W,H,3);const ky=H*.84,ts=H*.5,kx=W*.27,ex=kx+ts*.86,ks=H*.44;
  const o=t=>({aR:kf(t,this.KR),aL:kf(t,this.KL),crouch:kf(t,[[0,0],[1.12,0],[1.26,.8,eo],[1.95,.8],[2.35,0]]),style:st});
  const F=1.25,fa=t-F;c.save();shake(c,fa,H*.03,.25);
  const fall=fa>0?eo(fa/.3):0,getup=t>2.3?eo((t-2.3)/.3):0;let ef=0,tilt=0;[.25,.62].forEach(T=>{const a=t-T;if(a>=0&&a<.08)ef=1-a/.08;if(a>=0&&a<.35)tilt=Math.max(tilt,.12*(1-a/.35))});if(fa>=0&&fa<.08)ef=1;
  enemy(c,ex+W*.05*fall*(1-getup),ky,ks,{flash:ef,tilt:Math.max(tilt,1.35*fall*(1-getup))});
  if(st==='C'&&fa>-.02)runeCircle(c,ex+W*.02,ky,W*.16*eo(fa/.15),fa*.6,fa<1?1:1-(fa-1),1);
  const G=tank(c,kx,ky,ts,o(t));
  const ball=(side)=>tt=>tgeo(kx,ky,ts,o(tt))[side].ball;
  [[.13,.3,'R'],[.52,.67,'L'],[1.12,1.3,'R'],[1.12,1.3,'L']].forEach(([a0,a1,s])=>{if(t<a0||t>a1+.15)return;trail(c,st,swingPts(t,a0,a1,ball(s),12),H*(a0>1?.05:.035),t>a1?1-(t-a1)/.15:1)});
  const S=STY[st];
  S.hit(c,...tgeo(kx,ky,ts,o(.27)).R.ball,t-.26,H*.12,this.P[0]);S.hit(c,...tgeo(kx,ky,ts,o(.64)).L.ball,t-.63,H*.12,this.P[1]);
  if(st!=='C')S.slam(c,ex,ky,fa-.02,W*.24,this.P[2]);else slamC(c,ex+W*.02,ky,fa-.02,W*.26,this.P[2]);
  S.hit(c,...tgeo(kx,ky,ts,o(1.28)).R.ball,fa,H*.22,this.P[3]);c.restore()},
 snd(t0,st){sfx('rod_swing',t0+.12,.8,1.1);sfx('rod_hit',t0+.25,.8);sfx('rod_swing',t0+.5,.8,1.15);sfx('rod_hit',t0+.62,.8,1.05);sfx('rod_swing',t0+1.08,1,.9);sfx('finisher_slam',t0+1.24,1);sfx(ACC[st],t0+1.25,.6)}},

{id:'TN2',name:'חסימה: מוטות מוצלבים',kit:'Guard (X)',desc:'המוטות מוצלבים מול החזה והשרשרת נמתחת. חוסם 100% מקדימה ב-120 מעלות. כאן שתי מכות נחסמות.',L:2.8,key:.74,
 v:{A:'X לוהט: המוטות זוהרים באדום-לבן כמו ברזל מותך, אוויר חם רוטט. בכל מכה ניצוצות ונטפי מתכת לוהטת נופלים.',B:'קיר כבידה: דיסק סגול-שחור מול הטנק. מכה נבלעת בו באדוות, והחלקיקים נשאבים פנימה.',C:'מגן רונות: מתומן אדום עם סמלים לבנים מסתובב מול ה-X. מכה מאירה אותו בלבן ומשאירה סדקי אור.'},
 init(st){this.P=[mkP(61,st),mkP(62,st)]},hits:[.7,1.7],
 draw(c,W,H,t,st){bg(c,W,H,13);const ky=H*.84,ts=H*.5,kx=W*.36,ks=H*.44;
  const up=t<.18?eo(t/.18):t>2.45?1-eo((t-2.45)/.2):1,k=ts/100;
  const o={aR:-.6+(-1.02+.6)*up,aL:-1+(-2.12+1)*up,grip:.5*up,hR:up>0?[14+16*up,-74+12*up]:null,hL:up>0?[-8+34*up,-74+14*up]:null,crouch:.3*up,style:st,glow:st==='A'?.6*up:0};
  let arm=0,stg=0;this.hits.forEach(T=>{const a=t-T;if(a>-.25&&a<0)arm=Math.max(arm,eo((a+.25)/.25));if(a>=0&&a<.35){arm=Math.max(arm,1-a/.35);stg=Math.max(stg,1-a/.35)}});
  const ex=W*.7+stg*W*.02;
  enemy(c,ex,ky,ks*1.05,{arm:arm*.9,tilt:stg*.1});
  const G=tank(c,kx,ky,ts,o);const cx=kx+30*k,cy=ky-61*k+G.cr,R=ts*.48;
  let fl=0;this.hits.forEach(T=>{const a=t-T;if(a>=0&&a<.25)fl=Math.max(fl,1-a/.25)});
  const hx=cx+R*.22,hy=cy-R*.05;
  if(up>0){c.save();
   if(st==='A'){c.globalCompositeOperation='lighter';[[G.R.p0,G.R.p1],[G.L.p0,G.L.p1]].forEach(([p,q])=>{[[DR,ts*.06,.5],[RD,ts*.03,.9],[WH,ts*.008+fl*ts*.01,.8+fl*.2]].forEach(([col,lw,al])=>{c.strokeStyle=rgba(col,al*up);c.lineWidth=lw;c.lineCap='round';c.beginPath();c.moveTo(p[0],p[1]);c.lineTo(q[0],q[1]);c.stroke()})});
     glow(c,cx,cy,R*.9,RD,(.25+.5*fl)*up);c.strokeStyle=rgba(RD,.18*up);c.lineWidth=2;for(let i=0;i<4;i++){c.beginPath();for(let j=0;j<=12;j++){const yy=cy-R*.4-j*R*.07,xx=cx-R*.3+i*R*.2+Math.sin(t*8+j*.9+i)*R*.03;j?c.lineTo(xx,yy):c.moveTo(xx,yy)}c.stroke()}}
   else if(st==='B'){const dx=cx+R*.18,rx=R*.3*up,ry=R*.95*up;c.save();ell(c,dx,cy,rx,ry);c.clip();const g=c.createRadialGradient(dx,cy,1,dx,cy,ry);g.addColorStop(0,'rgba(0,0,0,.55)');g.addColorStop(.7,'rgba(30,0,50,.5)');g.addColorStop(1,rgba(PU,.45));c.fillStyle=g;c.fillRect(dx-rx,cy-ry,rx*2,ry*2);
     c.globalCompositeOperation='lighter';this.hits.forEach(T=>{const a=t-T;if(a<0||a>.6)return;for(let j=0;j<3;j++){const rr=R*(a*2.2-j*.15);if(rr<=0)continue;c.strokeStyle=rgba(j%2?WH:VI,(1-a/.6)*.9);c.lineWidth=H*.01;ell(c,hx,hy,rr*.4,rr);c.stroke()}});c.restore();
     c.globalCompositeOperation='lighter';c.strokeStyle=rgba(PU,.95);c.lineWidth=H*.012;ell(c,dx,cy,rx,ry);c.stroke();c.strokeStyle=rgba(WH,.7);c.lineWidth=1.5;ell(c,dx,cy,rx*.9,ry*.96);c.stroke();
     for(let i=0;i<14;i++){const an=t*(2+i%3)+i,rr=(.3+((t*.8+i*.13)%1)*.7);c.fillStyle=rgba(i%2?VI:BL,up*(1-rr));c.fillRect(dx+Math.cos(an)*rx*rr*1.6,cy+Math.sin(an)*ry*rr*1.1,3,3)}}
   else{c.translate(cx+R*.12,cy);c.globalCompositeOperation='lighter';const rr=R*.95*up;c.save();c.rotate(t*.5);c.scale(.42,1);c.strokeStyle=rgba(fl>0?WH:RD,.9);c.lineWidth=H*.012;c.beginPath();for(let i=0;i<8;i++){const an=i/8*TAU+Math.PI/8;i?c.lineTo(Math.cos(an)*rr,Math.sin(an)*rr):c.moveTo(Math.cos(an)*rr,Math.sin(an)*rr)}c.closePath();c.stroke();c.fillStyle=rgba(RD,.08+.25*fl);c.fill();
     c.strokeStyle=rgba(WH,.7);c.lineWidth=1.5;ell(c,0,0,rr*.78,rr*.78);c.stroke();for(let i=0;i<8;i++){const an=i/8*TAU;glyph(c,Math.cos(an)*rr*.88,Math.sin(an)*rr*.88,rr*.06,(i*.41)%1,i%2?WH:RD,1,an)}c.restore();
     this.hits.forEach(T=>{const a=t-T;if(a<0||a>.7)return;const r2=rng(300+Math.round(T*10));c.strokeStyle=rgba(WH,1-a/.7);c.lineWidth=1.6;for(let j=0;j<5;j++){let X=R*.1,Y=-R*.05;c.beginPath();c.moveTo(X,Y);for(let s=0;s<4;s++){const an=(j/5-.5)*2.6+Math.PI+(r2()-.5)*.6;X+=Math.cos(an)*R*.1*.42;Y+=Math.sin(an)*R*.12;c.lineTo(X,Y)}c.stroke()}})}
   c.restore()}
  this.hits.forEach((T,i)=>{const a=t-T;STY[st].hit(c,hx,hy,a,H*.12,this.P[i]);if(st==='A')embers(c,hx,hy,a,H*.16,this.P[i].em,.8,true)});
  if(up>0&&t<.5){const a=t-.18;if(a>0&&a<.3){c.save();c.globalCompositeOperation='lighter';glow(c,cx,cy,R*.7,STY[st].col,.6*(1-a/.3));c.restore()}}},
 snd(t0,st){sfx('guard_raise',t0,.9);sfx('block',t0+.69,1);sfx(ACC[st],t0+.7,.45);sfx('block',t0+1.69,1,.96);sfx(ACC[st],t0+1.7,.45)}},

{id:'TN3',name:'הדיפה מושלמת (פרי)',kit:'Parry',desc:'חסימה בדיוק ברגע הפגיעה: השרשרת מצליפה קדימה, התוקף נהדף 6 צעדים ומסוחרר לשנייה.',L:2.9,key:.62,
 v:{A:'השרשרת נהיית שוט לוהט, מצליפה באויב ומתפוצצת עליו באדום-לבן. המסך מתכהה לרגע.',B:'גל דחייה: כיפה סגולה-שחורה מתפוצצת מה-X החוצה ועפה על האויב. האוויר מתעוות בטבעות.',C:'X ענק של רונות (לבן על אדום) נחתם באוויר, ומעגל רונות זורק את האויב אחורה.'},
 init(st){this.P=mkP(71,st);this.P2=mkP(72,st)},
 draw(c,W,H,t,st){bg(c,W,H,17);const ky=H*.84,ts=H*.5,kx=W*.3,ks=H*.44,C=.55,a=t-C,k=ts/100;c.save();shake(c,a,H*.025);
  const open=a>.1?eo((a-.1)/.3):0,o={aR:-1.02+(.4)*open,aL:-2.12+(1.1)*open,grip:.5*(1-open),hR:[30-16*open,-62-12*open],hL:[26-34*open,-60-14*open],crouch:.3,style:st,glow:st==='A'?.6:0,chain:!(a>-.02&&a<.45)};
  const kb=a>0?W*.1*eo(a/.25):0;let club=0,arm=0;if(t<.45){club=eo(t/.45);arm=.2}else if(t<C){club=1-eo((t-.45)/.1);arm=.2+.6*eo((t-.45)/.1)}else arm=.8*(1-cl(a/.3,0,1));
  const ex=W*.64+kb;
  enemy(c,ex,ky,ks,{club,arm,tilt:a>0?.25*eo(a/.2)*(1-cl((a-.9)/.6,0,.85)):0,flash:a>=0&&a<.08?1:0});
  const G=tank(c,kx,ky,ts,o);const cx=kx+30*k,cy=ky-61*k+G.cr,my=ky-ks*.6;
  if(a>=0&&a<.3){c.fillStyle=`rgba(0,0,0,${a<.1?.6:.6*(1-(a-.1)/.2)})`;c.fillRect(-W,-H,W*3,H*3)}
  if(st==='A'&&a>-.02&&a<.45){const ext=a<.1?eo((a+.02)/.12):1-eo((a-.15)/.3),tip=[cx+(ex-W*.03-cx)*ext,my+(cy-my)*(1-ext)];chainDraw(c,G.R.p0,tip,Math.sin(a*40)*H*.06*(1-ext),'A',1,t,3.2*k);hookHead(c,tip[0],tip[1],0,'A',H*.03,ext)}
  if(st==='B'&&a>=0&&a<.5){const kk=eo(a/.5),al=1-a/.5;c.save();for(let j=0;j<3;j++){const r=W*(.05+.45*kk)-j*W*.04;if(r<=0)continue;c.strokeStyle=rgba(DK,.7*al);c.lineWidth=H*.05*(1-kk)+2;c.beginPath();c.ellipse(cx,cy,r*.6,r,0,-1.2,1.2);c.stroke();c.globalCompositeOperation='lighter';c.strokeStyle=rgba(j===1?WH:PU,al);c.lineWidth=H*.02*(1-kk)+1.5;c.beginPath();c.ellipse(cx,cy,r*.6,r,0,-1.2,1.2);c.stroke();c.globalCompositeOperation='source-over'}c.restore()}
  if(st==='C'&&a>=0&&a<.6){const kk=eo(a/.2),al=a<.3?1:1-(a-.3)/.3,mx=(cx+ex)/2,l=H*(.1+.3*kk);c.save();c.globalCompositeOperation='lighter';runeCircle(c,mx,my,H*.32*kk,a,al,1,.95);c.lineCap='round';[[RD,H*.05],[WH,H*.015]].forEach(([col,lw])=>{c.strokeStyle=rgba(col,al);c.lineWidth=lw*(1-a/.6)+1;[Math.PI/4,-Math.PI/4].forEach(an=>{c.beginPath();c.moveTo(mx-Math.cos(an)*l,my-Math.sin(an)*l);c.lineTo(mx+Math.cos(an)*l,my+Math.sin(an)*l);c.stroke()})});c.restore()}
  STY[st].hit(c,ex-W*.03,my,a-.08,H*.2,this.P);
  if(a>=0&&a<.2){c.save();c.globalCompositeOperation='lighter';glow(c,cx,cy,H*.3,WH,.7*(1-a/.2));glow(c,cx,cy,H*.25,STY[st].col,.6*(1-a/.2));c.restore()}
  if(a>.2&&a<2.05)stunStars(c,ex,ky-ks*1.08,a,W,H,a<.35?(a-.2)/.15:a>1.8?1-(a-1.8)/.25:1);
  c.restore()},
 snd(t0,st){sfx('parry_whip',t0+.53,1);sfx(ACC[st],t0+.56,.55);if(st==='A')sfx('chain_throw',t0+.53,.4);sfx('stun',t0+.85,.55)}},

{id:'TN4',name:'שובר האדמה (טעינה)',kit:'Earth Breaker',desc:'מחזיקים 1.2 שניות: שני המוטות מעל הראש, ואז שני הכדורים לאדמה. גל הדף ברדיוס 8 מפיל את כולם (40 נזק).',L:3.6,key:1.5,
 v:{A:'בטעינה הכדורים מתלהטים, סדקים אדומים מתחילים מתחת לרגליים וגחלים עולים. בנחיתה: סדקי לבה לכל הכיוונים, סלעים עפים, טבעת אדומה.',B:'בטעינה הכול נשאב פנימה אל הכדורים ובור שחור נפתח. בנחיתה: עמוד סגול, שתי טבעות כבידה, והסלעים מרחפים ואז נופלים.',C:'בטעינה מעגל רונות מצטייר סביב הטנק, סמל אחרי סמל. בנחיתה הוא נחתם באדמה, שישה עמודי אור אדומים עולים, וסמלים עפים.'},
 init(st){this.P=mkP(81,st);this.Pc=mkP(82,st);this.Ph=[mkP(83,st),mkP(84,st),mkP(85,st)]},
 draw(c,W,H,t,st){bg(c,W,H,9);const ky=H*.84,ts=H*.5,kx=W*.42,ks=H*.4,S0=1.42,a=t-S0,k=ts/100;
  const ch=cl((t-.1)/1.2,0,1),tr=t<S0&&t>.3?Math.sin(t*44)*.035*ch:0;
  const ang=t<S0?kf(t,[[0,-.8],[.35,-1.8,eo]])+tr:kf(t,[[S0,-1.85],[S0+.08,1.05,eo],[2.6,1.05],[3.1,-.7]]),angL=t<S0?kf(t,[[0,-1],[.35,-1.95,eo]])-tr:kf(t,[[S0,-1.95],[S0+.08,1,eo],[2.6,1],[3.1,-1]]);
  const o={aR:ang,aL:angL,crouch:t<S0?.4*ch:kf(t,[[S0,.4],[S0+.08,1,eo],[2.6,1],[3.1,0]]),style:st,glow:t<S0?ch:a<.4?1-a/.4:0};
  const sx=kx+46*k,R=W*.34;c.save();shake(c,a,H*.04,.3);
  const ens=[[W*.15,0,-1],[W*.8,0,1],[W*.69,-H*.035,1]];
  ens.forEach(([x,dy,s],i)=>{const b=a-.06,f=b>0?eo(b/.3)*(1-(t>3.1?eo((t-3.1)/.3):0)):0;enemy(c,x+s*W*.04*f,ky+dy,ks*(dy?.85:1),{flash:b>=0&&b<.08?1:0,tilt:s*1.3*f})});
  if(t<S0)STY_CH[st](c,kx,ky,sx,ch,t,R,this.Pc,ts);
  const G=tank(c,kx,ky,ts,o);
  if(t<S0)STY_CH2[st](c,G,ch,t,this.Pc,ts);
  if(t>S0-.02&&t<S0+.2){const fn=tt=>tgeo(kx,ky,ts,{aR:kf(tt,[[S0,-1.85],[S0+.08,1.05,eo]]),aL:0,crouch:kf(tt,[[S0,.4],[S0+.08,1,eo]])}).R.ball;trail(c,st,swingPts(t,S0,S0+.08,fn,12),H*.06,t>S0+.08?1-(t-S0-.08)/.12:1)}
  STY[st].slam(c,sx,ky,a,R,this.P);
  ens.forEach(([x,dy],i)=>STY[st].hit(c,x,ky+dy-ks*.45,a-.06,H*.1,this.Ph[i]));
  c.restore()},
 snd(t0,st){sfx('charge_rumble',t0+.1,.9);sfx('rod_swing',t0+1.34,.8,.85);sfx('earth_slam',t0+1.42,1);sfx(ACC[st],t0+1.43,.6)}},

{id:'TN5',name:'וו השרשרת + זריקה',kit:'Chain Hook + Throw',desc:'השרשרת נורית 12 צעדים, נתפסת באויב, מושכת ומרימה אותו מול הטנק. ואז זריקה: האויב עף ונוחת על אויב אחר (20 + 10 נזק).',L:4.2,key:.6,
 v:{A:'שרשרת לוהטת שמטפטפת גחלים. התפיסה מתפוצצת באדום, האויב המורם בוער, והנחיתה מבקיעה סדקים לוהטים.',B:'וו עם כדור שחור שנשאב אל האויב, שובל עשן סגול לאורך השרשרת, והאויב מרחף בהילת כבידה. בנחיתה טבעות סגולות.',C:'יהלומי רונות רצים לאורך השרשרת. מעגל רונות קטן ננעל על האויב ברגע התפיסה, ומעגל גדול נחתם בנחיתה.'},
 init(st){this.P=mkP(91,st);this.P2=mkP(92,st);this.P3=mkP(93,st);this.P4=mkP(94,st)},
 draw(c,W,H,t,st){bg(c,W,H,21);const ky=H*.84,ts=H*.5,kx=W*.17,ks=H*.42,k=ts/100,ex0=W*.74,land=W*.8,ex2=W*.9;
  const LT=.55,P0=.7,P1=1.0,TH0=2.0,TH1=2.35,FL=2.75,a=t-LT,la=t-FL;
  const aR=kf(t,[[0,-.6],[.3,-2.3],[.4,.05,eo],[P0,.05],[P1,-1.1],[TH0,-1.1],[TH1,-2.4],[TH1+.15,.3,eo],[3.6,.3],[4,-.6]]);
  const G0=tgeo(kx,ky,ts,{aR,aL:-1});const hand=G0.R.hand;
  const hold=[kx+ts*.62,ky-H*.13];let ep,erot=0,edy=0,show=1;
  const chest=[ex0,ky-ks*.55];
  if(t<P0)ep=[ex0,ky];else if(t<P1){const u=eio((t-P0)/(P1-P0));ep=[ex0+(hold[0]-ex0)*u,ky];edy=H*.13*u}else if(t<TH0){ep=[hold[0],ky];edy=H*.13+Math.sin(t*5)*H*.008}
  else if(t<FL){const u0=(t-TH0)/(FL-TH0);if(t<TH1){const u=eio((t-TH0)/(TH1-TH0));ep=[hold[0]+(kx+ts*.15-hold[0])*u,ky];edy=H*.13+H*.33*u;erot=-.8*u}else{const u=lin((t-TH1)/(FL-TH1));ep=[kx+ts*.15+(land-kx-ts*.15)*u,ky];edy=H*.46*(1-u)+H*.25*Math.sin(Math.PI*u)*.6;erot=-.8+TAU*1.25*u}}
  else{ep=[land,ky];erot=1.45}
  if(t>3.75)show=1-eo((t-3.75)/.3);if(t<.2)show=eo(t/.2);
  c.save();shake(c,la,H*.03,.25);
  const kb=la>.04?eo((la-.04)/.3)*(1-(t>3.75?eo((t-3.75)/.3):0)):0;
  enemy(c,ex2+W*.04*kb,ky,ks*.9,{flash:la>=.04&&la<.12?1:0,tilt:1.2*kb});
  if(t>FL-.1&&t<FL+.2&&false){}
  if(t>=TH1&&t<FL){const pts=[];for(let i=0;i<=10;i++){const tt=Math.max(TH1,t-.18+i*.018);if(tt>t)break;const u=lin((tt-TH1)/(FL-TH1));pts.push([kx+ts*.15+(land-kx-ts*.15)*u,ky-ks*.5-(H*.46*(1-u)+H*.25*Math.sin(Math.PI*u)*.6)])}trail(c,st,pts,H*.05,1)}
  STY[st].slam(c,land,ky,la,W*.22,this.P3);
  enemy(c,ep[0],ep[1],ks,{dy:edy,rot:erot,a:show,flash:(a>=0&&a<.08)?1:0,tilt:t>=FL?0:(a>0&&a<.3?.15*(1-a/.3):0),mark:t>LT&&t<FL?mark(st,t,1):null});
  if(st==='C'&&a>-.02&&a<.45)runeCircle(c,ex0,ky-ks*.5,H*.2*eo(a/.12),a*2,a<.25?1:1-(a-.25)/.2,1,.95);
  const chainOn=t>.33&&t<TH1+.15;
  const G=tank(c,kx,ky,ts,{aR,aL:kf(t,[[0,-1],[TH0,-1],[TH1,-1.6],[TH1+.15,-.6],[3.6,-.6],[4,-1]]),style:st,chain:!chainOn});
  if(chainOn){const tgt=[ep[0]-ks*.12,ep[1]-ks*.55-edy];let tip;if(t<LT){const u=eo((t-.33)/(LT-.33));tip=[G.R.hand[0]+(chest[0]-ks*.12-G.R.hand[0])*u,G.R.hand[1]+(chest[1]-G.R.hand[1])*u]}else if(t>TH1){const u=eo((t-TH1)/.15);tip=[tgt[0]+(G.R.hand[0]-tgt[0])*u,tgt[1]+(G.R.hand[1]-tgt[1])*u]}else tip=tgt;
    const gl=t<P1+.1?1:.6;chainDraw(c,G.R.hand,tip,t>P1&&t<TH0?H*.02:0,st,gl,t,3*k);
    if(st==='B'&&t>P0&&t<P1){c.save();c.globalCompositeOperation='lighter';const r=rng(500+Math.floor(t*30));for(let i=0;i<10;i++){const u=r(),X=G.R.hand[0]+(tip[0]-G.R.hand[0])*u,Y=G.R.hand[1]+(tip[1]-G.R.hand[1])*u+(r()-.5)*H*.08;c.strokeStyle=rgba(i%2?VI:PU,.8);c.lineWidth=2;c.beginPath();c.moveTo(X,Y);c.lineTo(X-W*.04,Y);c.stroke()}c.restore()}
    if(t<LT+.05)hookHead(c,tip[0],tip[1],Math.atan2(tip[1]-G.R.hand[1],tip[0]-G.R.hand[0]),st,H*.03,1)}
  if(t>P0&&t<P1+.1){c.save();c.strokeStyle='rgba(0,0,0,.6)';c.lineWidth=2;for(let i=0;i<6;i++){const y=ep[1]-edy-ks*(.2+i*.13),x=ep[0]+ks*.3;c.beginPath();c.moveTo(x,y);c.lineTo(x+W*.06,y);c.stroke()}c.restore()}
  STY[st].hit(c,chest[0]-ks*.12,chest[1],a,H*.12,this.P);
  STY[st].hit(c,land,ky-ks*.3,la,H*.18,this.P2);STY[st].hit(c,ex2,ky-ks*.4,la-.04,H*.1,this.P4);
  c.restore()},
 snd(t0,st){sfx('rod_swing',t0+.28,.6,1.2);sfx('chain_throw',t0+.33,.9);sfx('chain_latch',t0+.55,1);sfx(ACC[st],t0+.56,.45);sfx('chain_pull',t0+.68,.9);sfx('body_throw',t0+2.15,.9);sfx('body_impact',t0+2.75,1);sfx(ACC[st],t0+2.76,.55)}},

{id:'TN6',name:'רקיעת רעידה',kit:'Quake Stomp (רמה 5)',desc:'רקיעה שסודקת את האדמה בריבוע 18 על 18 סביב הטנק. מי שנפגע מסומן "חשוף" (+25% נזק) ל-5 שניות.',L:2.6,key:.42,
 v:{A:'הרגל נוחתת, סדקים לוהטים בתוך הריבוע וגחלים. כל אויב חשוף מקבל סימן אדום-לוהט על החזה.',B:'האדמה בריבוע שוקעת לכהה וחוזרת בגל סגול. כל אויב חשוף מוקף בטבעות כבידה סגולות.',C:'ריבוע רונות נחתם באדמה עם פינות זוהרות. מעל כל אויב חשוף מסתובב יהלום רונות קטן.'},
 init(st){this.P=mkP(101,st);this.Ph=[mkP(102,st),mkP(103,st),mkP(104,st)]},
 draw(c,W,H,t,st){bg(c,W,H,25);const ky=H*.84,ts=H*.5,kx=W*.48,ks=H*.38,S0=.4,a=t-S0;c.save();shake(c,a,H*.025);
  const lift=t<S0?eo(t/.3):0;const o={aR:-.5,aL:-1.1,crouch:a>0&&a<.4?.6*(1-a/.4):0,style:st};
  const hw=W*.36,hd=hw*.3,al=a<1.4?1:1-(a-1.4)/.6,g=eo(a/.12);
  if(a>0&&al>0){c.save();c.beginPath();c.moveTo(kx-hw*g,ky);c.lineTo(kx,ky-hd*g);c.lineTo(kx+hw*g,ky);c.lineTo(kx,ky+hd*g);c.closePath();
   if(st==='B'){c.fillStyle=rgba(DK,.5*al);c.fill()}
   c.globalCompositeOperation='lighter';c.strokeStyle=rgba(st==='B'?PU:RD,.9*al);c.lineWidth=H*.008;c.stroke();if(st!=='B'){c.strokeStyle=rgba(WH,.5*al);c.lineWidth=1;c.stroke()}c.restore();
   if(st==='C'){c.save();c.globalCompositeOperation='lighter';[[kx-hw*g,ky],[kx,ky-hd*g],[kx+hw*g,ky],[kx,ky+hd*g]].forEach(([X,Y],i)=>{glow(c,X,Y,H*.06,RD,.8*al);glyph(c,X,Y-H*.03,H*.018,i/4,WH,al,0)});
     for(let i=1;i<8;i++){const u=i/8;glyph(c,kx-hw*g+(hw*g)*u,ky-hd*g*u,H*.01,u,RD,al*.8,0);glyph(c,kx+hw*g-(hw*g)*u,ky+hd*g*u,H*.01,u,RD,al*.8,0)}c.restore()}}
  if(st==='A'){const P=this.P;P.cr.forEach(pl=>{c.save();c.globalCompositeOperation='lighter';c.strokeStyle=rgba(RD,al*(a>0?1:0));c.lineWidth=H*.006;c.beginPath();pl.forEach((q,i)=>{const X=kx+cl(q[0],-1,1)*hw*.85*g,Y=ky+cl(q[1],-1,1)*hd*.85*g;i?c.lineTo(X,Y):c.moveTo(X,Y)});c.stroke();c.restore()});embers(c,kx,ky,a,H*.4,this.P.em,1.2)}
  if(st==='B'&&a>0&&a<.7){const k=eo(a/.7);c.save();c.globalCompositeOperation='lighter';c.strokeStyle=rgba(VI,1-k);c.lineWidth=H*.02*(1-k)+1;c.beginPath();c.moveTo(kx-hw*k,ky);c.lineTo(kx,ky-hd*k);c.lineTo(kx+hw*k,ky);c.lineTo(kx,ky+hd*k);c.closePath();c.stroke();c.restore();rocks(c,kx,ky,a,W*.3,this.P.rk,'rgba(192,107,255,.9)',true)}
  if(st==='C')sparks(c,kx,ky,a,H*.25,this.P.sp,1.5);
  if(a>0&&a<.3){c.save();c.strokeStyle=rgba(DK,.7*(1-a/.3));c.lineWidth=H*.03*(1-a/.3)+1;ell(c,kx,ky,W*.06+W*.3*eo(a/.3),(W*.06+W*.3*eo(a/.3))*.3);c.stroke();c.restore()}
  if(a>0&&a<.12){c.save();c.globalCompositeOperation='lighter';glow(c,kx,ky-H*.02,H*.3,STY[st].col,.9*(1-a/.12));glow(c,kx,ky,H*.1,WH,.8*(1-a/.12));c.restore()}
  const ens=[[W*.2,-H*.01],[W*.75,-H*.03],[W*.66,H*.04]];
  ens.forEach(([x,dy],i)=>{const b=a-.05,mk=b>0?(b<.2?b/.2:t>2.2?1-(t-2.2)/.3:1):0;enemy(c,x,ky+dy,ks,{flash:b>=0&&b<.08?1:0,tilt:b>0&&b<.4?(i?.12:-.12)*Math.sin(b*40)*(1-b/.4):0,mark:mk>0?mark(st,t,mk):null})});
  tank(c,kx,ky-(t<S0?H*.0:0),ts,{...o,crouch:t<S0?-.4*lift:o.crouch});
  ens.forEach(([x,dy],i)=>STY[st].hit(c,x,ky+dy-ks*.4,a-.05,H*.08,this.Ph[i]));
  c.restore()},
 snd(t0,st){sfx('earth_slam',t0+.38,.8,1.25);sfx('rod_hit',t0+.4,.5,.7);sfx(ACC[st],t0+.42,.6)}},

{id:'TN7',name:'מחסום ברזל',kit:'Iron Bulwark (רמה 15)',desc:'מחסום אבן סביב הטנק: גדל ככל שיש יותר מפלצות מסביב (עד 5). מי שמכה בו נפגע בחזרה (קוצים, 6 נזק). 6 שניות.',L:3.2,key:1.25,
 v:{A:'טבעת סלעי אובסידיאן שחורים עם תפרים לוהטים עולה מהאדמה וגדלה עם כל אויב. מכה בה יורה קוץ לוהט בחזרה.',B:'כיפת כבידה סגולה עם סלעים שמסתובבים סביב הטנק. היא מתרחבת לכל אויב, ומכה בה נהדפת בגל סגול.',C:'חומת רונות: טבעת של עמודי אור אדומים ולבנים. כל אויב מוסיף עמודים, ומכה בה מקבלת חרב רונות בחזרה.'},
 init(st){this.P=mkP(111,st);this.Ph=[mkP(112,st),mkP(113,st)];const r=rng(114);this.st=Array.from({length:14},(_,i)=>({a:i/14*TAU+r()*.2,h:.6+r()*.5,w:.7+r()*.5}))},
 hits:[1.55,2.25],
 draw(c,W,H,t,st){bg(c,W,H,29);const ky=H*.84,ts=H*.5,kx=W*.48,ks=H*.4,k=ts/100,S0=.25,a=t-S0;
  const ens=[[W*.16,0,.1],[W*.83,0,.3],[W*.72,-H*.05,.5]];
  const grow=a<0?0:eo(a/.3)*.7+(a>.35?.15*eo((a-.35)/.2):0)+(a>.6?.15*eo((a-.6)/.2):0);
  const end=t>2.85?1-eo((t-2.85)/.3):1,R=W*.2*grow*end,Rz=R*.3,cy=ky;
  let atk=[0,0,0];this.hits.forEach((T,i)=>{const b=t-T,j=i?0:1;if(b>-.25&&b<0)atk[j]=eo((b+.25)/.25);if(b>=0&&b<.3)atk[j]=1-b/.3});
  ens.forEach(([x,dy,d],i)=>{const sh=t<d?eo(t/d):1;enemy(c,x,ky+dy,ks*(dy?.85:1),{arm:atk[i]*.9,a:sh,flash:this.hits.some((T,j)=>{const b=t-T-.05;return (j?i===0:i===1)&&b>=0&&b<.08})?1:0})});
  const back=s=>{const q=[];this.st.forEach(p=>{const sn=Math.sin(p.a);if((sn<0)===s)q.push(p)});return q};
  const drawStones=(list)=>{if(R<=1)return;list.forEach((p,i)=>{const X=kx+Math.cos(p.a+(st==='B'?t*.8:0))*R,Y=cy+Math.sin(p.a+(st==='B'?t*.8:0))*Rz-(st==='B'?H*.06+Math.sin(t*3+p.a*3)*H*.01:0),h=H*.16*p.h*grow*end,w=W*.022*p.w;
    if(st==='A'){poly(c,[X-w,Y,X-w*.7,Y-h,X+w*.3,Y-h*1.1,X+w,Y-h*.6,X+w,Y],'#0d0a10');c.save();c.globalCompositeOperation='lighter';c.strokeStyle=rgba(RD,.9);c.lineWidth=1.6;c.beginPath();c.moveTo(X-w*.2,Y);c.lineTo(X,Y-h*.5);c.lineTo(X-w*.3,Y-h*.9);c.stroke();c.restore()}
    else if(st==='B'){c.save();c.translate(X,Y);c.rotate(t*2+p.a);poly(c,[-w*.6,-w*.4,w*.5,-w*.6,w*.7,w*.4,-w*.4,w*.6],'#0d0a10');c.strokeStyle=rgba(VI,.9);c.lineWidth=1.4;c.stroke();c.restore()}
    else{c.save();c.globalCompositeOperation='lighter';const g=c.createLinearGradient(X,Y,X,Y-h*1.2);g.addColorStop(0,rgba(RD,.95));g.addColorStop(1,rgba(RD,0));c.fillStyle=g;c.fillRect(X-w*.35,Y-h*1.2,w*.7,h*1.2);c.fillStyle=rgba(WH,.9);c.fillRect(X-w*.08,Y-h,w*.16,h);glyph(c,X,Y-h*1.05,w*.35,p.h%1,WH,1,0);c.restore()}})};
  if(R>1){if(st==='B'){c.save();c.globalCompositeOperation='lighter';c.strokeStyle=rgba(PU,.8*end);c.lineWidth=H*.008;c.beginPath();c.ellipse(kx,cy-H*.2*grow,R*1.05,R*1.05,0,Math.PI,TAU);c.stroke();c.fillStyle=rgba(PU,.07*end);c.beginPath();c.ellipse(kx,cy,R*1.05,H*.2*grow+R*.05,0,Math.PI,TAU);c.fill();c.restore()}
    c.save();c.globalCompositeOperation='lighter';c.strokeStyle=rgba(STY[st].col,.8*end);c.lineWidth=H*.006;ell(c,kx,cy,R,Rz);c.stroke();c.restore();
    if(st==='C')runeCircle(c,kx,cy,R*.95,t*.4,end,1)}
  drawStones(back(true));
  tank(c,kx,ky,ts,{aR:kf(t,[[0,-.6],[.15,-1.7],[.3,-.4,eo]]),aL:kf(t,[[0,-1],[.15,-2],[.3,-1.2,eo]]),crouch:a>0&&a<.3?.6*(1-a/.3):0,style:st});
  drawStones(back(false));
  if(a>0&&a<.3){c.save();c.globalCompositeOperation='lighter';glow(c,kx,ky-H*.05,W*.2,STY[st].col,.6*(1-a/.3));c.restore()}
  [.35,.6].forEach((d,i)=>{const b=t-S0-d;if(b>0&&b<.35){c.save();c.globalCompositeOperation='lighter';c.strokeStyle=rgba(STY[st].col,1-b/.35);c.lineWidth=H*.01;ell(c,kx,cy,R+W*.03*b/.35,(R+W*.03*b/.35)*.3);c.stroke();c.restore()}});
  this.hits.forEach((T,i)=>{const b=t-T,hx=i?kx-R*.95:kx+R*.95,hy=cy-H*.12,ex=i?W*.16:W*.83;STY[st].hit(c,hx,hy,b,H*.1,this.Ph[i]);
   if(b>.02&&b<.35){const u=eo((b-.02)/.12),al=1-b/.35,x1=hx+(ex-hx)*u*.85;c.save();c.globalCompositeOperation='lighter';c.lineCap='round';
    if(st==='A'){c.strokeStyle=rgba(RD,al);c.lineWidth=H*.02;c.beginPath();c.moveTo(hx,hy);c.lineTo(x1,hy-H*.03*u);c.stroke();c.strokeStyle=rgba(WH,al);c.lineWidth=H*.005;c.stroke()}
    else if(st==='B'){for(let j=0;j<3;j++){const r=Math.abs(ex-hx)*u*(.4+j*.25);c.strokeStyle=rgba(j===1?WH:PU,al);c.lineWidth=2;c.beginPath();c.ellipse(hx,hy,r*.5,H*.1,0,i?Math.PI-1:-1,i?Math.PI+1:1);c.stroke()}}
    else{c.strokeStyle=rgba(WH,al);c.lineWidth=H*.008;c.beginPath();c.moveTo(hx,hy);c.lineTo(x1,hy);c.stroke();c.strokeStyle=rgba(RD,al);c.lineWidth=H*.02;c.beginPath();c.moveTo(x1-(i?-1:1)*W*.02,hy-H*.02);c.lineTo(x1-(i?-1:1)*W*.02,hy+H*.02);c.stroke()}
    c.restore()}})},
 snd(t0,st){sfx('guard_raise',t0+.1,.9,.8);sfx('earth_slam',t0+.25,.55,1.15);sfx(ACC[st],t0+.3,.6);sfx('block',t0+1.55,.8,.85);sfx(ACC[st],t0+1.57,.4);sfx('block',t0+2.25,.8,.8);sfx(ACC[st],t0+2.27,.4)}},

{id:'TN8',name:'מכת הטיטאן (קפיצה בסיבוב)',kit:'Titan Slam (רמה 30)',desc:'סימון באדמה, קפיצה של 16 צעדים בסיבוב: מכה במוט אחד ביד אחת כל פעם, לסירוגין (4 מכות), ואז נחיתה שמפילה את כולם בריבוע 20 על 20. אויב חשוף חוטף +50%.',L:3.8,key:1.5,
 v:{A:'סימון לוהט במקום הנחיתה. בכל סיבוב שובל אדום-לוהט של מוט אחד, ובנחיתה פיצוץ לבה עם סדקים וסלעים.',B:'בור שחור נפתח במקום הנחיתה ומושך. הסיבובים משאירים טבעות סגולות, והנחיתה קורסת פנימה ואז מתפוצצת.',C:'מעגל רונות מצטייר במקום הנחיתה. כל סיבוב משאיר קשת רונות, והנחיתה חותמת את המעגל עם עמודי אור.'},
 init(st){this.P=mkP(121,st);this.Ps=[mkP(122,st),mkP(123,st),mkP(124,st),mkP(125,st)];this.Ph=[mkP(126,st),mkP(127,st)]},
 draw(c,W,H,t,st){bg(c,W,H,33);const ky=H*.84,ts=H*.48,ks=H*.38,x0=W*.14,x1=W*.6,J0=.55,J1=1.35,a=t-J1,k=ts/100;
  const u=cl((t-J0)/(J1-J0),0,1),air=t>J0&&t<J1,x=t<J0?x0:t<J1?x0+(x1-x0)*eio(u):x1,yy=ky-(air?H*.22*Math.sin(Math.PI*u):0);
  const sw=[0,1,2,3].map(i=>J0+.06+i*(J1-J0-.12)/4),swing=i=>{const b=t-sw[i];return b>=0&&b<.17?b/.17:-1};
  let dir=1,aR=-.6,aL=-1,o2={};
  if(t<J0){const tl=t/J0;o2.crouch=.8*eo(tl);aR=-.6-1.1*eo(tl);aL=-1-.9*eo(tl)}
  else if(air){dir=1;for(let i=0;i<4;i++){const p=swing(i);if(p>=0){dir=i%2?-1:1;const ang=-2.6+3.4*eo(p);if(i%2)aL=ang;else aR=ang;if(i%2)aR=-1.4;else aL=-1.6}}
    if(sw.every((s,i)=>swing(i)<0)){const nxt=sw.findIndex(s=>s>t);dir=nxt<0?1:(nxt%2?-1:1)}}
  else{o2.crouch=kf(a,[[0,1],[.05,1],[.9,1],[1.4,0]]);aR=kf(a,[[0,-2.2],[.07,.95,eo],[.9,.95],[1.4,-.6]]);aL=kf(a,[[0,-2.2],[.07,1,eo],[.9,1],[1.4,-1]])}
  const ens=[[W*.42,0],[W*.79,0],[W*.52,-H*.045]];
  c.save();shake(c,a,H*.045,.3);
  if(t<J1+.05){const tl=cl(t/J0,0,1),R=W*.26;c.save();
   if(st==='A'){c.globalCompositeOperation='lighter';c.strokeStyle=rgba(RD,.4+.5*tl);c.lineWidth=H*.008;ell(c,x1,ky,R*tl,R*tl*.3);c.stroke();c.translate(x1,ky);c.scale(1,.3);glow(c,0,0,R*.6,RD,.4*tl);c.restore()}
   else if(st==='B'){c.fillStyle=rgba(DK,.6*tl);ell(c,x1,ky,R*.6*tl,R*.6*tl*.3);c.fill();c.globalCompositeOperation='lighter';c.strokeStyle=rgba(PU,.8*tl);c.lineWidth=H*.006;ell(c,x1,ky,R*.6*tl,R*.6*tl*.3);c.stroke();c.restore()}
   else{c.restore();runeCircle(c,x1,ky,R*.62,t*.5,.9,tl)}}
  ens.forEach(([ex,dy],i)=>{const b=a-.05,f=b>0?eo(b/.3)*(1-(t>3.4?eo((t-3.4)/.3):0)):0,s=ex<x1?-1:1;enemy(c,ex+s*W*.04*f,ky+dy,ks*(dy?.85:1),{flash:b>=0&&b<.08?1:0,tilt:s*1.3*f})});
  if(air){const cx=x,cy=yy-ts*.5;for(let i=0;i<4;i++){const b=t-sw[i];if(b<0||b>.35)continue;const p=eo(b/.17),al=b<.17?1:1-(b-.17)/.18,r=ts*.72,a0=i%2?Math.PI*1.1:-.1,sweep=(i%2?-1:1)*Math.PI*1.3;
    const pts=[];const n=16,s0=Math.max(0,p-.6);for(let j=0;j<=n;j++){const q=s0+(p-s0)*j/n,an=a0+sweep*q;pts.push([cx+Math.cos(an)*r,cy+Math.sin(an)*r*.35])}trail(c,st,pts,H*.045,al);
    if(b<.17){const an=a0+sweep*p;STY[st].hit(c,cx+Math.cos(an)*r,cy+Math.sin(an)*r*.35,b-.12,H*.06,this.Ps[i])}}}
  if(air){c.save();c.globalAlpha=.4;shadow(c,x,ky,30*k*(1-.5*Math.sin(Math.PI*u)));c.restore()}
  tank(c,x,yy,ts,{dir,aR,aL,crouch:o2.crouch||0,style:st,air,glow:air?.5:0});
  STY[st].slam(c,x1+W*.02,ky,a-.02,W*.36,this.P);
  ens.forEach(([ex,dy],i)=>{if(i<2)STY[st].hit(c,ex,ky+dy-ks*.45,a-.05,H*.1,this.Ph[i])});
  c.restore()},
 snd(t0,st){sfx('rod_swing',t0+.45,.6,.8);sfx('titan_spin',t0+.55,1);sfx('finisher_slam',t0+1.33,.9);sfx('earth_slam',t0+1.36,.9,.95);sfx(ACC[st],t0+1.38,.6)}},
];
/* charge effects for Earth Breaker (ground layer, then rod layer) */
const STY_CH={
 A(c,kx,ky,sx,ch,t,R,P,ts){P.cr.forEach(pl=>{c.save();c.globalCompositeOperation='lighter';c.strokeStyle=rgba(RD,ch);c.lineWidth=2;c.beginPath();pl.forEach((q,i)=>{const X=kx+q[0]*R*.35*ch,Y=ky+q[1]*R*.1*ch;i?c.lineTo(X,Y):c.moveTo(X,Y)});c.stroke();c.restore()});
   c.save();c.globalCompositeOperation='lighter';c.translate(kx,ky);c.scale(1,.3);glow(c,0,0,R*.5,RD,.5*ch);c.restore();
   c.save();c.globalCompositeOperation='lighter';const r=rng(5);for(let i=0;i<26;i++){const ph=(r()+t*.9)%1,X=kx+(r()-.5)*ts*1.1,Y=ky-ph*ts*1.4;c.fillStyle=rgba(i%3?RD:WH,ch*(1-ph));c.fillRect(X,Y,3,3)}c.restore()},
 B(c,kx,ky,sx,ch,t,R,P,ts){c.fillStyle=rgba(DK,.7*ch);ell(c,kx,ky,R*.45*ch,R*.45*ch*.3);c.fill();c.save();c.globalCompositeOperation='lighter';c.strokeStyle=rgba(PU,.8*ch);c.lineWidth=2;ell(c,kx,ky,R*.45*ch,R*.45*ch*.3);c.stroke();
   for(let j=0;j<3;j++){c.strokeStyle=rgba(j%2?VI:PU,.6*ch);c.lineWidth=2;c.beginPath();c.ellipse(kx,ky-ts*.55,ts*(.55+j*.1),ts*(.18+j*.04),0,t*(3+j)+j*2,t*(3+j)+j*2+2.2);c.stroke()}c.restore()},
 C(c,kx,ky,sx,ch,t,R,P,ts){runeCircle(c,kx,ky,R*.48,t*.5,1,ch)}};
const STY_CH2={
 A(){},
 B(c,G,ch,t,P,ts){c.save();c.globalCompositeOperation='lighter';[G.R.ball,G.L.ball].forEach((b,j)=>{const r=rng(7+j);for(let i=0;i<14;i++){const an=r()*TAU,ph=(r()+t*1.8)%1,d=ts*.6*(1-ph);c.fillStyle=rgba(i%2?VI:BL,ph*ch);c.fillRect(b[0]+Math.cos(an)*d,b[1]+Math.sin(an)*d,3,3)}});c.restore()},
 C(c,G,ch,t,P,ts){c.save();c.globalCompositeOperation='lighter';[G.R.ball,G.L.ball].forEach((b,j)=>{for(let i=0;i<3;i++){const an=t*4+i*TAU/3+j,X=b[0]+Math.cos(an)*ts*.14,Y=b[1]+Math.sin(an)*ts*.06;c.save();c.translate(X,Y);c.rotate(Math.PI/4);c.fillStyle=rgba(i%2?WH:RD,ch);c.fillRect(-3,-3,6,6);c.restore()}});c.restore()}};

/* ---------- page wiring ---------- */
const SNAME={A:'ברזל מותך',B:'כבידה סגולה',C:'רוני דם'};
const root=document.getElementById('moves'),reduce=matchMedia('(prefers-reduced-motion: reduce)').matches;let active=null;const cards=[];
MOVES.forEach(m=>{const sec=document.createElement('section');sec.className='move';
  sec.innerHTML=`<div class="mh"><span class="mid">${m.id}</span><div><h2>${m.name} <small>${m.kit}</small></h2><p>${m.desc}</p></div></div><div class="grid"></div>`;
  root.appendChild(sec);const grid=sec.querySelector('.grid');
  ['A','B','C'].forEach(st=>{const fx=Object.create(m);fx.init&&fx.init(st);const code=`${m.id}-${st}`;
    const fig=document.createElement('figure');fig.className='card s'+st;
    fig.innerHTML=`<div class="fig"><canvas aria-label="${code} ${m.name}, ${SNAME[st]}" role="img"></canvas></div><figcaption class="cap"><b>${code}</b><div><h3>${SNAME[st]}</h3><p>${m.v[st]}</p></div><button type="button" aria-pressed="false">▶ נגן עם סאונד</button></figcaption>`;
    grid.appendChild(fig);const cv=fig.querySelector('canvas'),btn=fig.querySelector('button');
    const s={fx,st,cv,btn,c:cv.getContext('2d'),W:0,H:0,start:performance.now(),cyc:-1,vis:false,once:false};
    const fit=()=>{const d=Math.min(devicePixelRatio||1,2);s.W=cv.clientWidth;s.H=cv.clientHeight;cv.width=Math.round(s.W*d);cv.height=Math.round(s.H*d);s.c.setTransform(d,0,0,d,0,0);if(reduce&&!s.once)paint(s,m.key)};
    new ResizeObserver(fit).observe(cv);
    btn.addEventListener('click',()=>{const ac=audio();
      if(active===s){active=null;btn.setAttribute('aria-pressed','false');btn.textContent='▶ נגן עם סאונד';return}
      if(active){active.btn.setAttribute('aria-pressed','false');active.btn.textContent='▶ נגן עם סאונד'}
      active=ac?s:null;s.start=performance.now()+120;s.cyc=-1;s.once=true;if(ac){btn.setAttribute('aria-pressed','true');btn.textContent='■ השתק'}});
    cards.push(s)})});
const io=new IntersectionObserver(es=>es.forEach(e=>{const s=cards.find(q=>q.cv===e.target);if(s)s.vis=e.isIntersecting}));cards.forEach(s=>io.observe(s.cv));
function paint(s,t){const c=s.c;c.save();c.clearRect(0,0,s.W,s.H);try{s.fx.draw(c,s.W,s.H,t,s.st)}catch(err){console.error(s.fx.id,s.st,err)}c.restore()}
window.__tank={cards,paint};
function frame(now){cards.forEach(s=>{if(!s.vis||!s.W)return;const el=Math.max(0,(now-s.start)/1000),L=s.fx.L,cyc=Math.floor(el/L),t=el-cyc*L;
  if(reduce&&!s.once)return;if(reduce&&s.once&&cyc>0){s.once=false;paint(s,s.fx.key);return}
  if(active===s&&AC&&cyc!==s.cyc){s.cyc=cyc;try{s.fx.snd(AC.currentTime-t,s.st)}catch(err){console.error(err)}}paint(s,t)});requestAnimationFrame(frame)}
requestAnimationFrame(frame);
}
