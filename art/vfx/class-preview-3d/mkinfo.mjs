const out={};
for(const k of ['archer','mage','assassin']){const c=(await import('/home/user/work-classes/art/vfx/class-preview-3d/'+k+'.js')).default;
 out[k]={he:c.he,styles:c.STYLES,moves:c.INFO.map(m=>({id:m.id,name:m.name,desc:m.desc})),ways:Object.entries(c.ways).map(([w,v])=>[w,v.he,`linear-gradient(90deg,${v.cells[0]} 0 38%,${v.cells[2]} 38% 66%,${v.cells[3]} 66% 84%,${v.main} 84%)`]),def:c.defaultWay}}
process.stdout.write('window.CLS_INFO='+JSON.stringify(out)+';');
