import * as T from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';

export const palettes = [
  [0x222a3e,0x8584ff,0xb4c4d5], [0x364353,0x65d9e8,0xd3aa79],
  [0x303442,0xffb36b,0x9b8070], [0xddd9d0,0x908afa,0x75869b],
  [0x202b34,0x61c8b9,0xa8a2a0], [0x54515f,0xe593bd,0xb8a98c],
  [0x454c5c,0x73a9ff,0xb8c4ca], [0xc5c0b5,0x7e91e5,0x615c55]
];
const materials = new Map();
function material(color, metal=0.1, rough=.42, glow=0) {
  const key = [color,metal,rough,glow].join('/');
  if (!materials.has(key)) materials.set(key,new T.MeshStandardMaterial({
    color, metalness:metal, roughness:rough, ...(glow ? {emissive:color,emissiveIntensity:glow} : {})
  }));
  return materials.get(key);
}
export function box(parent, size, pos, color, radius=.04, metal=.1, rough=.42, glow=0) {
  const geometry = radius ? new RoundedBoxGeometry(...size, 3, Math.min(radius,...size.map(x=>x/2.1))) : new T.BoxGeometry(...size);
  const mesh = new T.Mesh(geometry,material(color,metal,rough,glow));
  mesh.position.set(...pos); mesh.castShadow=true; mesh.receiveShadow=true; parent.add(mesh); return mesh;
}
function cylinder(parent, radius, height, pos, color, metal=.15) {
  const m=new T.Mesh(new T.CylinderGeometry(radius,radius,height,32),material(color,metal));
  m.position.set(...pos); m.castShadow=true; m.receiveShadow=true; parent.add(m); return m;
}
function rod(parent,a,b,r,color) {
  const start=new T.Vector3(...a), end=new T.Vector3(...b), delta=end.clone().sub(start);
  const m=new T.Mesh(new T.CylinderGeometry(r,r,delta.length(),16),material(color,.5));
  m.position.copy(start.add(end).multiplyScalar(.5));
  m.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),delta.normalize()); m.castShadow=true; parent.add(m);
}
export function desk(p=palettes[0]) {
  const g=new T.Group(), [dark,accent,wood]=p;
  box(g,[3.5,.17,1.65],[0,1.48,0],wood,.08,.16);
  box(g,[3.35,.045,1.52],[0,1.38,0],accent,.02,.2,.4,.55);
  for(const x of [-1.45,1.45]) for(const z of [-.61,.61]) {
    box(g,[.12,1.38,.12],[x,.69,z],dark,.035,.55);
    box(g,[.23,.07,.22],[x,.035,z],dark,.035);
  }
  return g;
}
export function chair(p=palettes[0]) {
  const g=new T.Group(), [dark,accent,light]=p;
  cylinder(g,.13,.7,[0,.48,0],dark,.55);
  for(let i=0;i<5;i++){
    const a=i*Math.PI*2/5, x=Math.cos(a)*.65,z=Math.sin(a)*.65;
    rod(g,[0,.24,0],[x,.13,z],.055,dark);
    const wheel=cylinder(g,.105,.09,[x,.105,z],dark); wheel.rotation.z=Math.PI/2;
  }
  box(g,[1.05,.22,.98],[0,.88,0],dark,.13);
  box(g,[.96,.15,.9],[0,1,0],light,.1);
  const back=box(g,[.99,1.13,.19],[0,1.52,-.43],dark,.16); back.rotation.x=-.1;
  const pad=box(g,[.82,.93,.11],[0,1.54,-.31],light,.1); pad.rotation.x=-.1;
  for(let i=0;i<6;i++) box(g,[.71,.012,.012],[0,1.24+i*.115,-.235-i*.011],accent,.005);
  for(const x of [-.59,.59]){
    rod(g,[x,.91,0],[x,1.3,-.05],.035,dark);
    box(g,[.15,.08,.55],[x,1.32,-.01],dark,.04);
  }
  return g;
}
export function monitor(p=palettes[0],wide=1) {
  const g=new T.Group(), [dark,accent]=p;
  box(g,[.65,.045,.42],[0,.03,0],dark,.04,.5);
  box(g,[.11,.65,.11],[0,.36,-.04],dark,.035,.6);
  box(g,[1.48*wide,.88,.1],[0,.87,0],dark,.065,.5);
  const canvas=document.createElement('canvas'); canvas.width=512; canvas.height=288;
  const c=canvas.getContext('2d'), grad=c.createLinearGradient(0,0,480,280);
  grad.addColorStop(0,'#171b40'); grad.addColorStop(.55,'#6659d2'); grad.addColorStop(1,'#4ac7d7');
  c.fillStyle=grad;c.fillRect(0,0,512,288);
  for(let j=0;j<18;j++){
    c.beginPath();c.moveTo(0,220+j*6);
    c.bezierCurveTo(140,50+j*9,300,310-j*3,512,65+j*8);
    c.strokeStyle='rgba(205,225,255,.22)';c.lineWidth=2;c.stroke();
  }
  const tex=new T.CanvasTexture(canvas); tex.colorSpace=T.SRGBColorSpace;
  const screen=new T.Mesh(new T.PlaneGeometry(1.39*wide,.77),new T.MeshBasicMaterial({map:tex}));
  screen.position.set(0,.875,.056);g.add(screen);
  box(g,[.05,.015,.009],[.62*wide,.46,.054],accent,.005,.1,.4,1);
  return g;
}
export function keyboard(p=palettes[0]) {
  const g=new T.Group(),[dark,accent,light]=p;
  box(g,[1.38,.075,.5],[0,.045,0],dark,.05,.35);
  for(let r=0;r<5;r++) for(let c=0;c<14;c++) {
    if(r===4 && c>3 && c<9) continue;
    const width=r===4&&c===3?.53:.075;
    const x=r===4&&c===3?-.02:-.61+c*.094;
    box(g,[width,.045,.072],[x,.102,-.19+r*.092],(c+r*3)%13===0?accent:light,.013,.15);
  }
  return g;
}
export function lamp(p=palettes[0]) {
  const g=new T.Group(),[dark,accent]=p;
  cylinder(g,.34,.08,[0,.04,0],dark,.5);
  rod(g,[0,.08,0],[-.18,.85,0],.055,dark);
  rod(g,[-.18,.85,0],[.35,1.3,0],.055,dark);
  const head=box(g,[.55,.14,.28],[.38,1.27,0],dark,.07,.45);head.rotation.z=-.2;
  box(g,[.45,.025,.2],[.39,1.19,0],accent,.01,.1,.3,2); return g;
}
export function books(p=palettes[0], variant=0) {
  const g=new T.Group(),[dark,accent,light]=p;
  for(let i=0;i<4;i++){
    const b=new T.Group(), w=.19+(i%2)*.045,h=.76+(i%3)*.09;
    const col=[dark,accent,light,0x68748d][(i+variant)%4];
    box(b,[w-.035,h-.065,.52],[0,h/2,-.015],0xe6daca,.008);
    for(const x of [-w/2,w/2]) box(b,[.026,h,.59],[x,h/2,0],col,.009);
    box(b,[w,h,.055],[0,h/2,.275],col,.012);
    for(const y of [h*.17,h*.76,h*.7])
      box(b,[w*.72,.012,.012],[0,y,.307],0xe9dfc5,.004);
    for(let j=1;j<5;j++) box(b,[w-.047,.004,.51],[0,h-.045-j*.012,-.016],0xbdb2a0,.001);
    b.position.x=(i-1.5)*.24;g.add(b);
  } return g;
}
export function book(p=palettes[0], index=0, category='Design Books') {
  const titles=category==='Design Books'
    ? ['Architecture Studies','Modern Interiors','Form and Material','The Furniture Archive','Design Methods','Spatial Thinking','Color in Design','Urban Spaces']
    : ['Computing Foundations','Creative Coding','Digital Systems','Machine Learning Notes','Computer Architecture','Data Structures Guide','Human Computer Interaction','Networks and Platforms'];
  const g=new T.Group(),[dark,accent]=p;
  box(g,[.78,1.14,.17],[0,.57,0],0xe4d9c7,.025);
  for(const z of [-.1,.1]) box(g,[.84,1.19,.035],[0,.595,z],dark,.014);
  box(g,[.05,1.19,.22],[-.4,.595,0],dark,.015);
  for(let i=0;i<7;i++) box(g,[.76,.005,.004],[0,.18+i*.13,.087],0xb9ad9c,.002);
  const canvas=document.createElement('canvas');canvas.width=512;canvas.height=720;
  const c=canvas.getContext('2d'), hex='#'+dark.toString(16).padStart(6,'0'), tint='#'+accent.toString(16).padStart(6,'0');
  c.fillStyle=hex;c.fillRect(0,0,512,720);
  c.fillStyle=tint;c.fillRect(38,38,52,7);
  c.font='600 18px sans-serif';c.fillText('DESKDOCK / EDITIONS',38,80);
  c.fillStyle='#f3f2ff';c.font='600 49px sans-serif';
  const words=titles[index%8].split(' ');let line='',y=155;
  for(const word of words) {
    const next=line?line+' '+word:word;
    if(c.measureText(next).width>435&&line){c.fillText(line,38,y);y+=57;line=word;}else line=next;
  }
  c.fillText(line,38,y);
  c.save();c.translate(256,485);c.rotate(index*.13);
  c.strokeStyle=tint;c.lineWidth=5;
  for(let n=0;n<9;n++){
    c.beginPath();c.ellipse(0,0,43+n*17,29+n*12,0,0,Math.PI*2);c.stroke();
  }
  c.restore();c.font='500 16px sans-serif';c.fillStyle='#dedaff';c.fillText('STUDIO LIBRARY',38,677);
  const tex=new T.CanvasTexture(canvas);tex.colorSpace=T.SRGBColorSpace;
  const cover=new T.Mesh(new T.PlaneGeometry(.795,1.14),new T.MeshStandardMaterial({map:tex,roughness:.55}));
  cover.position.set(0,.595,.12);g.add(cover);return g;
}
export function furniture(p=palettes[0], kind=0) {
  const g=new T.Group(),[dark,accent,light]=p;
  if(kind===0 || kind===1) {
    const width=kind===0?1.85:1.05;
    box(g,[width,.27,.94],[0,.42,0],dark,.12);
    box(g,[width,.64,.22],[0,.78,-.39],light,.1);
    const n=kind===0?2:1;
    for(let i=0;i<n;i++) box(g,[width/n-.06,.18,.78],[(i-(n-1)/2)*width/n,.61,.02],light,.09);
    for(const x of [-width/2,width/2]) box(g,[.17,.47,.91],[x,.65,0],light,.08);
    for(const x of [-width*.36,width*.36]) for(const z of [-.31,.31]) cylinder(g,.045,.28,[x,.14,z],dark,.5);
  } else if(kind===7) {
    box(g,[1.15,1.7,.1],[0,.85,-.3],dark,.035);
    for(const x of [-.55,.55]) box(g,[.09,1.7,.66],[x,.85,0],light,.025);
    for(let i=0;i<5;i++) box(g,[1.12,.075,.66],[0,.05+i*.4,0],light,.02);
    for(let i=0;i<6;i++) box(g,[.12,.3,.38],[-.38+i*.15,.62,.06],i%2?accent:dark,.01);
  } else if(kind===2) {
    box(g,[1.02,.42,.9],[0,.43,0],light,.16);
    box(g,[1.05,.19,.94],[0,.69,0],light,.12);
    box(g,[.8,.1,.65],[0,.17,0],dark,.06);
  } else {
    box(g,[1.55,.13,.9],[0,.77,0],light,.07);
    for(const x of [-.62,.62]) for(const z of [-.32,.32]) box(g,[.09,.7,.09],[x,.35,z],dark,.03,.5);
    if(kind===3) box(g,[1.3,.08,.66],[0,.29,0],accent,.03);
    if(kind===4) {g.scale.set(.68,.9,.8);}
    if(kind===5 || kind===6) {
      box(g,[1.42,.44,.8],[0,.53,0],dark,.05);
      for(const x of [-.46,0,.46]) box(g,[.43,.35,.035],[x,.54,.42],light,.02);
    }
  } return g;
}
export function table(p=palettes[0],kind=0) {
  if(kind===0) return desk(p);
  const g=new T.Group(), [dark,accent,light]=p;
  const width=[3.5,3.1,2.5,3.8,2.9,3.6,2.5,2.3][kind%8];
  box(g,[width,.16,1.5],[0,1.46,0],light,.07,.18);
  box(g,[width-.14,.035,1.36],[0,1.36,0],accent,.015,.2);
  for(const x of [-width*.39,width*.39]) {
    if(kind===1 || kind===5) {
      box(g,[.17,1.22,.17],[x,.69,0],dark,.035,.55);
      box(g,[.24,.09,1.12],[x,.05,0],dark,.04,.5);
    } else {
      for(const z of [-.56,.56]) box(g,[.11,1.35,.11],[x,.675,z],dark,.03,.45);
    }
  }
  if(kind===4) box(g,[.65,.12,.38],[0,1.58,-.4],dark,.04);
  return g;
}
export function gadget(p=palettes[0], type='hub') {
  const g=new T.Group(),[dark,accent,light]=p;
  if(type==='mouse') {
    const body=new T.Mesh(new T.SphereGeometry(1,32,20),material(light,.2));
    body.scale.set(.31,.17,.49);body.position.y=.16;body.castShadow=true;g.add(body);
    box(g,[.018,.018,.32],[0,.31,-.21],dark,.005);
    box(g,[.06,.06,.13],[0,.32,-.17],accent,.028);
  } else if(type==='audio') {
    const arc=new T.Mesh(new T.TorusGeometry(.53,.07,12,48,Math.PI),material(dark,.35));
    arc.position.y=.61;g.add(arc);
    for(const x of [-.5,.5]) box(g,[.22,.49,.35],[x,.48,0],light,.1,.2);
  } else if(type==='power') {
    box(g,[.56,.18,1.65],[0,.09,0],light,.08,.2);
    for(let i=0;i<3;i++) {
      cylinder(g,.15,.012,[0,.186,-.48+i*.45],dark);
      for(const x of [-.055,.055]) box(g,[.026,.012,.075],[x,.198,-.48+i*.45],accent,.008);
    }
    box(g,[.15,.025,.13],[0,.19,.67],accent,.025,.2,.4,1);
  } else if(type==='storage') {
    box(g,[1.32,.69,.93],[0,.35,0],light,.09,.18);
    box(g,[1.4,.12,1],[0,.72,0],dark,.06,.35);
    box(g,[.35,.11,.03],[0,.49,.475],accent,.025);
  } else if(type==='speaker') {
    for(const x of [-.43,.43]) {
      box(g,[.55,.95,.52],[x,.48,0],dark,.08,.2);
      for(const y of [.32,.68]) {
        const disk=cylinder(g,.17,.025,[x,y,.27],light);
        disk.rotation.x=Math.PI/2;
      }
    }
  } else if(type==='rest') {
    box(g,[1.35,.14,.36],[0,.08,0],light,.065);
    box(g,[1.15,.018,.24],[0,.15,0],accent,.008);
  } else if(type==='paper') {
    for(let i=0;i<3;i++){
      box(g,[.78,.11,1.06],[i*.055,.07+i*.13,0],i===2?accent:dark,.035);
      box(g,[.74,.055,.99],[i*.055,.07+i*.13,.01],light,.015);
    }
  } else if(type==='shelf' || type==='stand') {
    box(g,[1.6,.12,.8],[0,.53,0],light,.05);
    for(const x of [-.68,.68]) box(g,[.1,.48,.69],[x,.24,0],dark,.03,.3);
  } else {
    box(g,[1.32,.2,.61],[0,.14,0],light,.09,.35);
    for(let i=0;i<5;i++) box(g,[.15,.07,.025],[-.48+i*.24,.14,.305],dark,.018);
    box(g,[.055,.035,.02],[.57,.21,.3],accent,.008,.1,.3,2);
  } return g;
}
export function productModel(category, index=0) {
  const p=palettes[index%palettes.length];
  if(category==='Lighting') return lamp(p);
  if(category==='Keyboards') return keyboard(p);
  if(category==='Mice') return gadget(p,'mouse');
  if(category==='Audio') return gadget(p,index%3===1?'speaker':'audio');
  if(category==='Displays') return monitor(p,index%3===2?1.3:1);
  if(category==='Chairs') return chair(p);
  if(category==='Modern Furniture') return furniture(p,index%8);
  if(category==='Desks & Tables') return table(p,index);
  if(category.includes('Books')) return book(p,index,category);
  if(category==='Stationery') return gadget(p,'paper');
  if(category==='Organization' || category==='Laptop Stands') return gadget(p,'shelf');
  if(category==='Power') return gadget(p,'power');
  if(category==='Storage') return gadget(p,'storage');
  if(category==='Accessories') return gadget(p,'rest');
  return gadget(p);
}
