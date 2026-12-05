// Obraz zrcátek přímo na jejich sklech v pohledu předním sklem. Obraz pochází
// z kamer zrcátek (views.js), které ho kreslí do textur.

import * as THREE from 'three';
import { toFloatGeometry } from './carModel.js';

function glassMaterial(texture) {
  return new THREE.MeshBasicMaterial({
    map: texture,
    toneMapped: false,
    side: THREE.DoubleSide,
    // Sklo z modelu leží ve stejné rovině; obraz se kreslí před něj
    polygonOffset: true,
    polygonOffsetFactor: -2,
    polygonOffsetUnits: -2,
  });
}

// Z trojúhelníků jedné strany skla (z < 0 levé, z > 0 pravé) postaví síť
// se souřadnicemi textury podle polohy: obraz je vodorovně převrácený jako
// ve skutečném zrcadle (kamera zrcátka se dívá dozadu).
function sideGlass(positions, side, texture) {
  const kept = [];
  for (let i = 0; i < positions.length; i += 9) {
    const centerZ = (positions[i + 2] + positions[i + 5] + positions[i + 8]) / 3;
    if (Math.sign(centerZ) === side) kept.push(...positions.slice(i, i + 9));
  }
  const box = new THREE.Box3();
  for (let i = 0; i < kept.length; i += 3) box.expandByPoint(new THREE.Vector3(kept[i], kept[i + 1], kept[i + 2]));
  const uvs = [];
  for (let i = 0; i < kept.length; i += 3) {
    uvs.push(1 - (kept[i + 2] - box.min.z) / (box.max.z - box.min.z), (kept[i + 1] - box.min.y) / (box.max.y - box.min.y));
  }
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(kept, 3));
  geometry.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2));
  return new THREE.Mesh(geometry, glassMaterial(texture));
}

// Přidá obraz zrcátek do auta. `textures`: { left, interior, right }.
// Vše je ve vrstvě `layer`, kterou vidí jen kamera předního skla (kamery
// zrcátek nesmí kreslit do textury, kterou samy čtou).
export function addMirrorGlass(car, config, textures, layer) {
  car.updateMatrixWorld(true);
  const toCar = new THREE.Matrix4().copy(car.matrixWorld).invert();
  const parts = [];

  const glass = car.getObjectByName(config.mirrorGlassMesh);
  if (glass) {
    // Trojúhelníky skla v soustavě auta, bez indexů
    const geometry = toFloatGeometry(glass.geometry)
      .applyMatrix4(new THREE.Matrix4().multiplyMatrices(toCar, glass.matrixWorld))
      .toNonIndexed();
    const positions = Array.from(geometry.attributes.position.array);
    parts.push(sideGlass(positions, -1, textures.left), sideGlass(positions, 1, textures.right));
  }

  // Vnitřní zrcátko: tmavé pouzdro a sklo natočené k očím řidiče
  const { x, y, z, width, height } = config.interiorMirror;
  const interior = new THREE.Group();
  interior.position.set(x, y, z);
  const housing = new THREE.Mesh(
    new THREE.BoxGeometry(width + 0.02, height + 0.02, 0.03),
    new THREE.MeshStandardMaterial({ color: 0x1c1c1e, roughness: 0.6 }),
  );
  housing.position.z = -0.016;
  const plane = new THREE.PlaneGeometry(width, height);
  // Obraz vodorovně převrácený (viz výše)
  const uv = plane.attributes.uv;
  for (let i = 0; i < uv.count; i++) uv.setX(i, 1 - uv.getX(i));
  interior.add(housing, new THREE.Mesh(plane, glassMaterial(textures.interior)));
  // Sklo (+z roviny) míří k očím řidiče
  const eye = config.driverEye;
  interior.lookAt(new THREE.Vector3(eye.x, eye.y, eye.z).applyMatrix4(car.matrixWorld));
  parts.push(interior);

  for (const part of parts) {
    part.traverse((object) => object.layers.set(layer));
    car.add(part);
  }
}
