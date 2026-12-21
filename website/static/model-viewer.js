import * as T from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { productModel } from './models.js';

let active;
export function openModel(dialog) {
  if(active) active();
  if(!dialog.open) return;
  const host=dialog.querySelector('.model-stage');
  host.replaceChildren();
  const renderer=new T.WebGLRenderer({antialias:true,alpha:true});
  renderer.setPixelRatio(Math.min(devicePixelRatio,1.6));
  renderer.shadowMap.enabled=true;
  renderer.toneMapping=T.ACESFilmicToneMapping;
  renderer.toneMappingExposure=1.35;
  host.append(renderer.domElement);
  const scene=new T.Scene();
  const model=productModel(dialog.dataset.category,Number(dialog.dataset.variant));
  scene.add(model);
  const bounds=new T.Box3().setFromObject(model), center=bounds.getCenter(new T.Vector3());
  const size=bounds.getSize(new T.Vector3()), radius=size.length()/2;
  model.position.y-=bounds.min.y;center.y-=bounds.min.y;
  scene.add(new T.HemisphereLight(0xe1eaff,0x766385,2.3));
  const light=new T.DirectionalLight(0xffe2d0,3.1);light.position.set(4,7,4);light.castShadow=true;
  light.shadow.mapSize.set(1024,1024);
  const span=radius*3;
  Object.assign(light.shadow.camera,{left:-span,right:span,top:span,bottom:-span});
  light.shadow.camera.updateProjectionMatrix();light.shadow.normalBias=.025;scene.add(light);
  const rim=new T.DirectionalLight(0x9b8aff,2.5);rim.position.set(-4,3,-3);scene.add(rim);
  const floor=new T.Mesh(new T.PlaneGeometry(100,100),new T.ShadowMaterial({opacity:.2}));
  floor.rotation.x=-Math.PI/2;floor.receiveShadow=true;scene.add(floor);
  const camera=new T.PerspectiveCamera(34,1,.05,100);
  camera.position.copy(center).add(new T.Vector3(1.25,.85,1.65).normalize().multiplyScalar(radius*4));
  const controls=new OrbitControls(camera,renderer.domElement);
  controls.target.copy(center);controls.enableDamping=true;controls.minDistance=radius*1.7;
  controls.maxDistance=radius*8;controls.update();
  function resize(){
    const w=host.clientWidth,h=host.clientHeight;
    if(w&&h){camera.aspect=w/h;camera.updateProjectionMatrix();renderer.setSize(w,h);}
  }
  const observer=new ResizeObserver(resize);observer.observe(host);resize();
  let frame;
  function draw(){frame=requestAnimationFrame(draw);controls.update();renderer.render(scene,camera);}
  function close(){
    cancelAnimationFrame(frame);observer.disconnect();controls.dispose();renderer.dispose();
    scene.traverse(o=>{if(o.geometry)o.geometry.dispose();});
    host.replaceChildren();dialog.removeEventListener('close',close);active=null;
  }
  active=close;dialog.addEventListener('close',close);draw();
}
