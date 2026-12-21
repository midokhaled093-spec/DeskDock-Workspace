import * as T from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { productModel, palettes } from './models.js';

const catalog=JSON.parse(document.querySelector('#workspace-catalog').textContent);
const products=new Map(catalog.map(p=>[p.id,p]));
const $=s=>document.querySelector(s);
const host=$('#room-canvas'), status=$('#designer-status');
const sizes={small:[8,6],medium:[12,9],large:[16,12]};
const tabletop=new Set(['Lighting','Keyboards','Mice','Audio','Displays','Connectivity','Power',
  'Stationery','Laptop Stands','Accessories','Design Books','Technology Books','Organization']);
const scaleFor={'Modern Furniture':1.55,'Chairs':1.05,'Lighting':.65,'Keyboards':.65,'Mice':.42,
  'Audio':.72,'Displays':.9,'Connectivity':.42,'Power':.55,'Storage':.85,'Stationery':.45,
  'Laptop Stands':.58,'Accessories':.48,'Design Books':.53,'Technology Books':.53,'Organization':.65};
let size='medium', items=new Map(), selected=null, nextId=1, history=[], room=null, outline=null;
let renderer, scene, camera, controls, topView=false, drag=null;
const ray=new T.Raycaster(), pointer=new T.Vector2();
const money=n=>Number(n).toLocaleString('en-EG',{minimumFractionDigits:2,maximumFractionDigits:2})+' EGP';
const say=text=>{status.textContent=text;};
const clamp=(n,a,b)=>Math.min(b,Math.max(a,n));
const isSupport=item=>item && products.get(item.productId)?.category==='Desks & Tables';
function dimensions(){return sizes[size];}
function snapshot(){
  return {version:1,size,items:[...items.values()].map(i=>({id:i.id,productId:i.productId,
    parent:i.parent,x:i.group.position.x,z:i.group.position.z,rotation:i.group.rotation.y}))};
}
function remember(){
  history.push(snapshot());if(history.length>50)history.shift();
  $('#undo-layout').disabled=false;
}
function setupRenderer(){
  try {
    renderer=new T.WebGLRenderer({antialias:true,alpha:true});
    renderer.setPixelRatio(Math.min(devicePixelRatio,1.6));
    renderer.shadowMap.enabled=true;renderer.shadowMap.type=T.PCFSoftShadowMap;
    renderer.toneMapping=T.ACESFilmicToneMapping;renderer.toneMappingExposure=1.3;
  }catch(e){say('3D is unavailable in this browser. Try a browser with WebGL enabled.');return false;}
  host.prepend(renderer.domElement);
  scene=new T.Scene();
  scene.add(new T.HemisphereLight(0xdfe8ff,0x716489,2.2));
  const light=new T.DirectionalLight(0xffe5d2,3.1);light.position.set(5,12,8);
  light.castShadow=true;light.shadow.mapSize.set(1024,1024);
  Object.assign(light.shadow.camera,{left:-18,right:18,top:18,bottom:-18,near:.5,far:50});
  light.shadow.camera.updateProjectionMatrix();light.shadow.normalBias=.035;scene.add(light);
  const rim=new T.DirectionalLight(0x9b89ff,2.2);rim.position.set(-6,6,-7);scene.add(rim);
  camera=new T.PerspectiveCamera(40,1,.1,120);
  controls=new OrbitControls(camera,renderer.domElement);
  controls.enableDamping=true;controls.dampingFactor=.1;controls.maxPolarAngle=Math.PI/2.03;
  controls.minDistance=3;controls.maxDistance=55;controls.target.set(0,0,0);
  resize();new ResizeObserver(resize).observe(host);
  bindCanvas();buildRoom();resetCamera();animate();return true;
}
function resize(){
  if(!renderer)return;
  const w=host.clientWidth,h=host.clientHeight;
  if(w&&h){camera.aspect=w/h;camera.updateProjectionMatrix();renderer.setSize(w,h);}
}
function buildRoom(){
  if(room){scene.remove(room);room.traverse(o=>{if(o.geometry)o.geometry.dispose();if(o.material)o.material.dispose();});}
  const [w,d]=dimensions();room=new T.Group();scene.add(room);
  const floor=new T.Mesh(new T.BoxGeometry(w,.16,d),new T.MeshStandardMaterial({color:0x60647e,roughness:.65}));
  floor.position.y=-.09;floor.receiveShadow=true;room.add(floor);
  const points=[];
  for(let x=-w/2;x<=w/2+.001;x+=.5)points.push(x,.006,-d/2,x,.006,d/2);
  for(let z=-d/2;z<=d/2+.001;z+=.5)points.push(-w/2,.006,z,w/2,.006,z);
  const grid=new T.BufferGeometry();grid.setAttribute('position',new T.Float32BufferAttribute(points,3));
  room.add(new T.LineSegments(grid,new T.LineBasicMaterial({color:0xb6b4de,transparent:true,opacity:.45})));
  const wallMat=new T.MeshStandardMaterial({color:0x9b9ccb,transparent:true,opacity:.13,side:T.DoubleSide,depthWrite:false});
  const back=new T.Mesh(new T.PlaneGeometry(w,2.7),wallMat);back.position.set(0,1.35,-d/2);room.add(back);
  const side=new T.Mesh(new T.PlaneGeometry(d,2.7),wallMat.clone());side.rotation.y=Math.PI/2;
  side.position.set(-w/2,1.35,0);room.add(side);
  const edges=new T.LineSegments(new T.EdgesGeometry(new T.BoxGeometry(w,.02,d)),
    new T.LineBasicMaterial({color:0xb9aaff}));edges.position.y=.012;room.add(edges);
  $('#room-dimensions').textContent=w+' × '+d+' units';
}
function resetCamera(){
  if(!camera)return;
  const [w,d]=dimensions(), distance=Math.max(w,d)*1.05;
  controls.target.set(0,.4,0);
  camera.position.copy(topView?new T.Vector3(0,distance*1.35,.001):
    new T.Vector3(distance*.78,distance*.75,distance*.95));
  controls.enableRotate=!topView;controls.update();
}
function animate(){
  requestAnimationFrame(animate);
  if(document.hidden)return;
  controls.update();renderer.render(scene,camera);
}
function createItem(productId,id=nextId++){
  const p=products.get(productId);if(!p)return null;
  const group=new T.Group();group.userData.itemId=id;
  const model=productModel(p.category,p.variant);model.scale.setScalar(scaleFor[p.category]||.7);
  const bounds=new T.Box3().setFromObject(model);
  model.position.y-=bounds.min.y;
  const ext=bounds.getSize(new T.Vector3());
  group.add(model);
  const item={id,productId,parent:null,group,width:ext.x,depth:ext.z,top:ext.y};
  items.set(id,item);scene.add(group);nextId=Math.max(nextId,id+1);return item;
}
function place(item,parent,x,z,rotation=0){
  const support=items.get(parent);
  if(support && isSupport(support) && support.parent===null && support.id!==item.id){
    item.parent=support.id;support.group.add(item.group);item.group.position.y=support.top+.015;
  }else{
    item.parent=null;scene.add(item.group);item.group.position.y=.01;
  }
  item.group.rotation.y=rotation;
  const [w,d]=dimensions(), width=item.parent?items.get(item.parent).width:w,
    depth=item.parent?items.get(item.parent).depth:d;
  const c=Math.abs(Math.cos(rotation)),s=Math.abs(Math.sin(rotation));
  const hx=(item.width*c+item.depth*s)/2,hz=(item.width*s+item.depth*c)/2;
  item.group.position.x=clamp(x,-Math.max(0,width/2-hx),Math.max(0,width/2-hx));
  item.group.position.z=clamp(z,-Math.max(0,depth/2-hz),Math.max(0,depth/2-hz));
}
function localSpot(support,point){
  support.group.updateWorldMatrix(true,false);
  return support.group.worldToLocal(point.clone());
}
function childrenOf(id){return [...items.values()].filter(i=>i.parent===id);}
function removeItem(item){
  childrenOf(item.id).forEach(removeItem);
  item.group.removeFromParent();
  item.group.traverse(o=>{if(o.geometry)o.geometry.dispose();});
  items.delete(item.id);
}
function select(id){
  if(outline){scene.remove(outline);outline.geometry.dispose();outline.material.dispose();outline=null;}
  selected=items.has(id)?id:null;
  const item=items.get(selected),p=item&&products.get(item.productId);
  if(item){outline=new T.BoxHelper(item.group,0xb9a5ff);scene.add(outline);}
  $('#selection-name').textContent=p?p.name:'No item selected';
  $('#selection-help').textContent=p?(item.parent?'On a desk · Drag to move':'On the floor · Drag to move'):'Select an item to move or rotate it.';
  ['#rotate-left','#rotate-right','#duplicate-item','#remove-item'].forEach(s=>$(s).disabled=!item);
  updateTotal();
}
function updateTotal(){
  const total=[...items.values()].reduce((sum,i)=>sum+products.get(i.productId).price,0);
  $('#room-total').textContent=money(total);
  $('#item-count').textContent=items.size+' '+(items.size===1?'item':'items');
  $('#room-empty-hint').hidden=items.size>0;
}
function overlap(item){
  const a=item.group.position,angle=item.group.rotation.y;
  const ext=(i)=>{const c=Math.abs(Math.cos(i.group.rotation.y)),s=Math.abs(Math.sin(i.group.rotation.y));
    return [(i.width*c+i.depth*s)/2,(i.width*s+i.depth*c)/2];};
  const [ax,az]=ext(item);
  return [...items.values()].some(b=>{
    if(b.id===item.id||b.parent!==item.parent)return false;
    const [bx,bz]=ext(b),p=b.group.position;
    return Math.abs(a.x-p.x)<ax+bx-.08&&Math.abs(a.z-p.z)<az+bz-.08;
  });
}
function addProduct(productId,point=null,support=null){
  if(!renderer){say('3D is unavailable in this browser.');return;}
  if(items.size>=100){say('This room can hold up to 100 items.');return;}
  remember();
  const item=createItem(productId);if(!item){history.pop();return;}
  const p=products.get(productId);
  if(support && tabletop.has(p.category)){
    const v=localSpot(support,point);place(item,support.id,v.x,v.z);
  }else if(!point && tabletop.has(p.category) && [...items.values()].some(isSupport)){
    const desk=[...items.values()].find(isSupport);
    const n=childrenOf(desk.id).length;
    place(item,desk.id,((n%3)-1)*desk.width*.28,(Math.floor(n/3)%3-1)*desk.depth*.27);
  }else{
    const [w,d]=dimensions();let x=point?point.x:0,z=point?point.z:0;
    place(item,null,x,z);
    if(!point && overlap(item)){
      outer:for(let zz=-d/2+1;zz<d/2;zz+=1.2)for(let xx=-w/2+1;xx<w/2;xx+=1.2){
        place(item,null,xx,zz);if(!overlap(item))break outer;
      }
    }
  }
  select(item.id);say(overlap(item)?'Item added. It may overlap another item. Drag to adjust.':'Item added. Drag it to adjust its position.');
}
function setRay(event){
  const rect=renderer.domElement.getBoundingClientRect();
  pointer.set((event.clientX-rect.left)/rect.width*2-1,-(event.clientY-rect.top)/rect.height*2+1);
  ray.setFromCamera(pointer,camera);
}
function hitItem(exclude=null){
  const roots=[...items.values()].filter(i=>i.parent===null&&i.id!==exclude).map(i=>i.group);
  for(const hit of ray.intersectObjects(roots,true)){
    let obj=hit.object;
    while(obj&&!obj.userData.itemId)obj=obj.parent;
    if(obj&&obj.userData.itemId!==exclude)return {item:items.get(obj.userData.itemId),point:hit.point};
  }return null;
}
function targetAt(event,exclude=null,allowSupport=true){
  setRay(event);
  if(allowSupport){
    const roots=[...items.values()].filter(i=>isSupport(i)&&i.id!==exclude&&i.parent===null);
    for(const hit of ray.intersectObjects(roots.map(i=>i.group),true)){
      const desk=roots.find(i=>{let o=hit.object;while(o&&o!==i.group)o=o.parent;return !!o;});
      if(desk){const v=localSpot(desk,hit.point);if(v.y>desk.top-.22)return {point:hit.point,support:desk};}
    }
  }
  const point=new T.Vector3();
  return ray.ray.intersectPlane(new T.Plane(new T.Vector3(0,1,0),0),point)?{point,support:null}:null;
}
function bindCanvas(){
  const canvas=renderer.domElement;
  canvas.addEventListener('pointerdown',e=>{
    if(e.button!==0)return;
    setRay(e);const hit=hitItem();
    if(!hit){select(null);return;}
    e.preventDefault();controls.enabled=false;select(hit.item.id);
    const origin=hit.item.group.getWorldPosition(new T.Vector3()),floorPoint=new T.Vector3();
    const plane=new T.Plane(new T.Vector3(0,1,0),-origin.y);
    const offset=ray.ray.intersectPlane(plane,floorPoint)?origin.clone().sub(floorPoint):new T.Vector3();
    drag={id:hit.item.id,startX:e.clientX,startY:e.clientY,before:snapshot(),moved:false,offset};
    canvas.setPointerCapture(e.pointerId);
  },true);
  canvas.addEventListener('pointermove',e=>{
    if(!drag)return;
    if(!drag.moved && Math.hypot(e.clientX-drag.startX,e.clientY-drag.startY)<5)return;
    drag.moved=true;
    const item=items.get(drag.id),p=products.get(item.productId);
    const target=targetAt(e,item.id,tabletop.has(p.category));
    if(!target)return;
    target.point.x+=drag.offset.x;target.point.z+=drag.offset.z;
    const rotation=item.group.rotation.y+(items.get(item.parent)?.group.rotation.y||0);
    if(target.support){
      const v=localSpot(target.support,target.point);
      place(item,target.support.id,v.x,v.z,rotation-target.support.group.rotation.y);
    }else place(item,null,target.point.x,target.point.z,rotation);
    if(outline)outline.update();
    say(overlap(item)?'Items overlap. Move the selection to adjust.':'Moving '+p.name);
  });
  function finish(){
    if(!drag)return;
    if(drag.moved){history.push(drag.before);if(history.length>50)history.shift();$('#undo-layout').disabled=false;}
    drag=null;controls.enabled=true;select(selected);
  }
  canvas.addEventListener('pointerup',finish);canvas.addEventListener('pointercancel',finish);
  host.addEventListener('dragover',e=>{e.preventDefault();if(e.dataTransfer)e.dataTransfer.dropEffect='copy';});
  host.addEventListener('drop',e=>{
    e.preventDefault();const id=Number(e.dataTransfer.getData('text/plain')),p=products.get(id);
    if(!p)return;
    const target=targetAt(e,null,tabletop.has(p.category));
    if(target)addProduct(id,target.point,target.support);
  });
}
function restore(data){
  if(!data||data.version!==1||!sizes[data.size]||!Array.isArray(data.items)||data.items.length>100)
    throw Error('This layout file is not recognized.');
  const valid=data.items.filter(i=>i&&products.has(Number(i.productId))&&Number.isFinite(i.x)&&Number.isFinite(i.z)
    &&Number.isFinite(i.rotation)&&Number.isInteger(i.id)&&i.id>0);
  if(valid.length!==data.items.length||new Set(valid.map(i=>i.id)).size!==valid.length)throw Error('The layout contains invalid items.');
  for(const i of valid)if(i.parent!==null && !valid.some(p=>p.id===i.parent&&p.parent===null&&products.get(Number(p.productId)).category==='Desks & Tables'))
    throw Error('The layout contains an invalid desk placement.');
  select(null);[...items.values()].filter(i=>i.parent===null).forEach(removeItem);
  size=data.size;$('#room-size').value=size;buildRoom();nextId=1;
  for(const i of valid.filter(i=>i.parent===null)){const item=createItem(Number(i.productId),i.id);place(item,null,i.x,i.z,i.rotation);}
  for(const i of valid.filter(i=>i.parent!==null)){const item=createItem(Number(i.productId),i.id);place(item,i.parent,i.x,i.z,i.rotation);}
  select(null);resetCamera();
}
function rotate(amount){
  const item=items.get(selected);if(!item)return;
  remember();const p=item.group.position;
  place(item,item.parent,p.x,p.z,item.group.rotation.y+amount);
  select(item.id);say(overlap(item)?'Rotation may overlap another item.':'Item rotated.');
}
function renderLibrary(){
  const query=$('#library-search').value.trim().toLowerCase(),category=$('#library-category').value;
  const list=$('#library-items');list.replaceChildren();
  const matches=catalog.filter(p=>(!category||p.category===category)&&
    (p.name+' '+p.sku+' '+p.category).toLowerCase().includes(query));
  if(!matches.length){list.textContent='No matching products.';return;}
  for(const p of matches){
    const row=document.createElement('div');row.className='library-row';row.draggable=true;
    const img=document.createElement('img');img.src=p.image;img.alt='';img.loading='lazy';img.draggable=false;
    const label=document.createElement('div');const name=document.createElement('strong');name.textContent=p.name;
    const small=document.createElement('small');small.textContent=p.category+' · '+money(p.price);label.append(name,small);
    const button=document.createElement('button');button.type='button';button.textContent='+';
    button.setAttribute('aria-label','Add '+p.name);button.addEventListener('click',()=>addProduct(p.id));
    row.addEventListener('dragstart',e=>{e.dataTransfer.setData('text/plain',String(p.id));e.dataTransfer.effectAllowed='copy';});
    row.append(img,label,button);list.append(row);
  }
}
const priority=['Desks & Tables','Modern Furniture','Chairs','Displays','Lighting','Keyboards','Design Books','Technology Books'];
catalog.sort((a,b)=>(priority.includes(a.category)?priority.indexOf(a.category):99)-
  (priority.includes(b.category)?priority.indexOf(b.category):99)||a.name.localeCompare(b.name));
for(const category of [...new Set(catalog.map(p=>p.category))]){
  const option=document.createElement('option');option.value=category;option.textContent=category;$('#library-category').append(option);
}
$('#library-search').addEventListener('input',renderLibrary);
$('#library-category').addEventListener('change',renderLibrary);
renderLibrary();
if(setupRenderer()){
  const initialProduct=Number(new URLSearchParams(location.search).get('product'));
  if(products.has(initialProduct))addProduct(initialProduct);
  $('#room-size').addEventListener('change',e=>{
    remember();size=e.target.value;buildRoom();
    for(const i of items.values())if(i.parent===null){const p=i.group.position;place(i,null,p.x,p.z,i.group.rotation.y);}
    resetCamera();select(selected);say('Room size updated.');
  });
  $('#view-toggle').onclick=()=>{
    topView=!topView;$('#view-toggle').textContent=topView?'3D view':'Top view';
    $('#view-toggle').setAttribute('aria-pressed',String(topView));resetCamera();
  };
  $('#camera-reset').onclick=resetCamera;
  $('#rotate-left').onclick=()=>rotate(-Math.PI/12);
  $('#rotate-right').onclick=()=>rotate(Math.PI/12);
  $('#remove-item').onclick=()=>{const i=items.get(selected);if(!i)return;remember();removeItem(i);select(null);say('Item removed.');};
  $('#duplicate-item').onclick=()=>{
    const i=items.get(selected);if(!i||items.size>=100)return;
    remember();const copy=createItem(i.productId);
    place(copy,i.parent,i.group.position.x+.5,i.group.position.z+.5,i.group.rotation.y);select(copy.id);say('Item duplicated.');
  };
  $('#room-clear').onclick=()=>{
    if(items.size&&!confirm('Remove every item from this room?'))return;
    if(items.size)remember();select(null);[...items.values()].filter(i=>i.parent===null).forEach(removeItem);
    updateTotal();say('Room is empty.');
  };
  $('#undo-layout').onclick=()=>{if(!history.length)return;restore(history.pop());$('#undo-layout').disabled=!history.length;say('Last change undone.');};
  $('#layout-save').onclick=()=>{try{localStorage.setItem('deskdock-layout',JSON.stringify(snapshot()));say('Layout saved in this browser.');}catch(e){say('Could not save in this browser. Use Export instead.');}};
  $('#layout-load').onclick=()=>{try{const data=localStorage.getItem('deskdock-layout');if(!data){say('No saved layout in this browser.');return;}
    const parsed=JSON.parse(data);remember();restore(parsed);say('Saved layout loaded.');}catch(e){say(e.message);}};
  $('#layout-export').onclick=()=>{
    const blob=new Blob([JSON.stringify(snapshot(),null,2)],{type:'application/json'});
    const url=URL.createObjectURL(blob),a=document.createElement('a');a.href=url;a.download='deskdock-layout.json';a.click();
    setTimeout(()=>URL.revokeObjectURL(url),1000);say('Layout exported.');
  };
  $('#layout-import').onclick=()=>$('#layout-file').click();
  $('#layout-file').onchange=async e=>{
    const file=e.target.files[0];if(!file)return;
    try{if(file.size>100000)throw Error('Layout file is too large.');
      const data=JSON.parse(await file.text());remember();restore(data);say('Layout imported.');
    }catch(error){say(error.message);}finally{e.target.value='';}
  };
  host.addEventListener('keydown',e=>{
    const i=items.get(selected);if(!i)return;
    const offsets={ArrowLeft:[-.15,0],ArrowRight:[.15,0],ArrowUp:[0,-.15],ArrowDown:[0,.15]};
    if(offsets[e.key]){e.preventDefault();remember();const [x,z]=offsets[e.key],p=i.group.position;
      place(i,i.parent,p.x+x,p.z+z,i.group.rotation.y);select(i.id);say('Item moved.');}
    if(e.key==='Delete'||e.key==='Backspace'){e.preventDefault();$('#remove-item').click();}
    if(e.key.toLowerCase()==='r'){e.preventDefault();rotate(Math.PI/12);}
  });
}
