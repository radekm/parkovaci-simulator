// Three.js scéna: renderer, světla a země.
// Jediné místo, kde se převádějí souřadnice jádra (x, y na zemi) do Three.js.

import * as THREE from 'three';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';
import { asphaltTexture } from './textures.js';

// Převod bodu z roviny země jádra do Three.js (osa y míří nahoru)
export function toThree(x, y, height = 0) {
  return new THREE.Vector3(x, height, -y);
}

// Umístí objekt podle polohy a natočení z jádra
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
  const asphalt = asphaltTexture();
  asphalt.repeat.set(400 / asphalt.userData.size, 400 / asphalt.userData.size);
  const ground = new THREE.Mesh(
    new THREE.PlaneGeometry(400, 400),
    new THREE.MeshStandardMaterial({ map: asphalt, roughness: 0.95 }),
  );
  ground.rotation.x = -Math.PI / 2;
  scene.add(ground);

  return { renderer, scene };
}
