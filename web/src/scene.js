// Three.js scéna: renderer, světla, země a kamera.
// Jediné místo, kde se převádějí souřadnice jádra (x, y na zemi) do Three.js.

import * as THREE from 'three';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';

// Převod bodu z roviny země jádra do Three.js (osa y míří nahoru)
export function toThree(x, y, height = 0) {
  return new THREE.Vector3(x, height, -y);
}

// Natočení objektu podle úhlu heading z jádra
export function applyPose(object, { x, y, heading }) {
  object.position.copy(toThree(x, y));
  object.rotation.set(0, heading, 0);
}

export function createWorld(canvas) {
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));

  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0xa9c4dc);
  const pmrem = new THREE.PMREMGenerator(renderer);
  scene.environment = pmrem.fromScene(new RoomEnvironment(), 0.04).texture;
  scene.environmentIntensity = 0.6;

  scene.add(new THREE.HemisphereLight(0xdfeaf5, 0x4a4a40, 1.2));
  const sun = new THREE.DirectionalLight(0xffffff, 1.8);
  sun.position.set(20, 40, 10);
  scene.add(sun);

  // Asfaltová plocha
  const ground = new THREE.Mesh(
    new THREE.PlaneGeometry(200, 200),
    new THREE.MeshStandardMaterial({ color: 0x4d4f52, roughness: 0.95 }),
  );
  ground.rotation.x = -Math.PI / 2;
  scene.add(ground);

  // Pomocná mřížka po 1 m (do doby, než budou mise mít vlastní značení)
  const grid = new THREE.GridHelper(200, 200, 0x6a6c70, 0x5a5c60);
  grid.position.y = 0.005;
  scene.add(grid);

  // Prozatímní pohled shora za autem; pět pohledů přijde ve fázi 3
  const camera = new THREE.PerspectiveCamera(50, 1, 0.1, 500);

  function resize() {
    const { clientWidth: width, clientHeight: height } = canvas;
    renderer.setSize(width, height, false);
    camera.aspect = width / height;
    camera.updateProjectionMatrix();
  }
  window.addEventListener('resize', resize);
  resize();

  return {
    scene,
    render(followed) {
      if (followed) {
        const target = followed.position;
        camera.position.set(target.x, 22, target.z + 12);
        camera.lookAt(target);
      }
      renderer.render(scene, camera);
    },
    resize,
  };
}
