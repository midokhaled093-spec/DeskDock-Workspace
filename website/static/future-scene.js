import * as T from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { box, desk, chair, monitor, keyboard, lamp, books, gadget, palettes } from './models.js';

const host=document.querySelector('#workspace-scene');
if(host) {
  try { start(); } catch(error) {
    host.classList.add('scene-fallback');
    document.querySelector('.scene-hint').textContent='· Studio preview';
    document.querySelector('.scene-controls').hidden=true;
  }
}
function start() {
  const scene=new T.Scene();
  const renderer=new T.WebGLRenderer({antialias:true,alpha:true});
  renderer.setPixelRatio(Math.min(devicePixelRatio,1.6));
  renderer.shadowMap.enabled=true;
  renderer.shadowMap.type=T.PCFSoftShadowMap;
  renderer.toneMapping=T.ACESFilmicToneMapping;
  renderer.toneMappingExposure=1.35;
  renderer.outputColorSpace=T.SRGBColorSpace;
  host.append(renderer.domElement);
  const camera=new T.PerspectiveCamera(35,1,.1,60);
  const initial=new T.Vector3(5.1,3.7,6.4);
  camera.position.copy(initial);
  const controls=new OrbitControls(camera,renderer.domElement);
  controls.target.set(0,1.1,0);
  controls.enableDamping=true; controls.dampingFactor=.08;
  controls.minDistance=5.1; controls.maxDistance=11;
  controls.minPolarAngle=.65; controls.maxPolarAngle=1.48;
  controls.minAzimuthAngle=-1.1; controls.maxAzimuthAngle=1.25;
  controls.enablePan=false;
  controls.update();
  const stage=new T.Group();scene.add(stage);
  const p=palettes[0];
  box(stage,[5.6,.19,3.8],[0,-.13,0],0x22263f,.14,.4);
  box(stage,[5.45,.025,3.65],[0,-.025,0],0x34354e,.12,.3);
  for(let x=-2.5;x<=2.5;x+=.35) box(stage,[.009,.003,3.35],[x,-.009,0],0x55536d,0);
  for(let z=-1.6;z<=1.6;z+=.35) box(stage,[5.2,.003,.009],[0,-.008,z],0x55536d,0);
  const table=desk(p);stage.add(table);
  const screen1=monitor(p);screen1.position.set(-.65,1.57,-.37);screen1.rotation.y=.1;stage.add(screen1);
  const screen2=monitor(p,.78);screen2.position.set(.67,1.57,-.4);screen2.rotation.y=-.23;stage.add(screen2);
  const keys=keyboard(p);keys.position.set(-.22,1.57,.42);stage.add(keys);
  const mouse=gadget(p,'mouse');mouse.scale.setScalar(.44);mouse.position.set(.77,1.57,.43);stage.add(mouse);
  const light=lamp(p);light.scale.setScalar(.72);light.position.set(-1.38,1.57,-.3);stage.add(light);
  const seat=chair(p);seat.position.set(.12,0,1.18);seat.rotation.y=Math.PI+.12;stage.add(seat);
  const volume=books(p);volume.scale.setScalar(.49);volume.position.set(1.4,1.57,-.32);volume.rotation.y=-.1;stage.add(volume);
  const ambient=new T.HemisphereLight(0xc6d9ff,0x5d476d,2.1);scene.add(ambient);
  const key=new T.DirectionalLight(0xffe6d3,3.2);
  key.position.set(1,7,4);key.castShadow=true;key.shadow.mapSize.set(1024,1024);
  key.shadow.camera.left=-5;key.shadow.camera.right=5;key.shadow.camera.top=5;key.shadow.camera.bottom=-5;
  key.shadow.normalBias=.025;scene.add(key);
  const rim=new T.PointLight(0x8b73ff,38,12);rim.position.set(-2,3,-2);scene.add(rim);
  const fill=new T.PointLight(0x52d9e9,18,10);fill.position.set(3,2,1);scene.add(fill);
  const colors={violet:[0x8b73ff,0x52d9e9],cyan:[0x32e6e0,0x727dff],amber:[0xffac50,0xe46d94]};
  document.querySelectorAll('[data-scene-color]').forEach(button=>button.addEventListener('click',()=>{
    const pair=colors[button.dataset.sceneColor];
    rim.color.setHex(pair[0]);fill.color.setHex(pair[1]);
    document.querySelectorAll('[data-scene-color]').forEach(b=>{
      b.classList.toggle('active',b===button);b.setAttribute('aria-pressed',String(b===button));
    });
  }));
  document.querySelector('#scene-reset').addEventListener('click',()=>{
    camera.position.copy(initial);controls.target.set(0,1.1,0);controls.update();
    document.querySelector('[data-scene-color="violet"]').click();
  });
  function resize(){
    const {clientWidth:w,clientHeight:h}=host;
    if(!w||!h)return;
    camera.aspect=w/h;camera.updateProjectionMatrix();renderer.setSize(w,h);
  }
  new ResizeObserver(resize).observe(host);resize();
  let visible=true;
  new IntersectionObserver(entries=>{visible=entries[0].isIntersecting;}).observe(host);
  function animate(){
    requestAnimationFrame(animate);
    if(!visible||document.hidden)return;
    controls.update();renderer.render(scene,camera);
  }
  animate();
}
