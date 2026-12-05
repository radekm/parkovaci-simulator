// Načtení 3D modelů aut a jejich přizpůsobení rozměrům z jádra.

import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';

const loader = new GLTFLoader();

export const PLAYER_CAR = {
  url: new URL('../assets/models/citroen-c4.glb', import.meta.url).href,
  // Materiály laku, které se přebarvují
  paintMaterials: ['PEINTURE_C4_BLEU', 'PEINTURE_C4_B1', 'PEINTURE_C4_gris'],
  // Khaki zelená; odstín se doladí podle finálního osvětlení
  paintColor: '#6b6a3d',
};

// Načte model a vrátí skupinu, jejíž počátek je uprostřed auta na zemi
// a přední část míří po ose +x (odpovídá heading = 0 v jádru).
export async function loadCarModel({ url, paintMaterials = [], paintColor, length }) {
  const gltf = await loader.loadAsync(url);
  const model = gltf.scene;

  if (paintColor) repaint(model, paintMaterials, paintColor);

  // Zarovnání: délka auta podél osy x podle rozměru z jádra, kola na zemi
  let box = new THREE.Box3().setFromObject(model);
  const size = box.getSize(new THREE.Vector3());
  model.scale.multiplyScalar(length / size.x);
  model.updateMatrixWorld(true);
  box = new THREE.Box3().setFromObject(model);
  const center = box.getCenter(new THREE.Vector3());
  model.position.sub(new THREE.Vector3(center.x, box.min.y, center.z));

  const group = new THREE.Group();
  group.add(model);
  return group;
}

function repaint(model, materialNames, color) {
  const names = new Set(materialNames);
  const paint = new THREE.MeshStandardMaterial({ color, metalness: 0.5, roughness: 0.35 });
  model.traverse((object) => {
    if (object.isMesh && names.has(object.material.name)) object.material = paint;
  });
}
