// Načtení 3D modelů aut, jejich přizpůsobení rozměrům z jádra
// a oživení kol (natáčení a otáčení).

import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';

const loader = new GLTFLoader();

// Souřadnice v této části jsou v soustavě auta: počátek ve středu zadní
// nápravy na zemi, x dopředu, y nahoru, z doprava (Three.js).
export const PLAYER_CAR = {
  url: new URL('../assets/models/citroen-c4.glb', import.meta.url).href,
  // Materiály laku, které se přebarvují
  paintMaterials: ['PEINTURE_C4_BLEU', 'PEINTURE_C4_B1', 'PEINTURE_C4_gris'],
  // Khaki zelená; odstín se doladí podle finálního osvětlení
  paintColor: '#6b6a3d',
  // Model je v souboru pootočený o ~2,5° (změřeno podle poloh kol)
  yawCorrection: 0.0445,
  // Opravy barev jednotlivých dílů (v modelu chybí textury)
  meshColors: { Object_22: '#b9b5aa' }, // čalounění stropu
  // Podle materiálu pneumatik se najdou kola
  tireMaterial: /^tires/,
  // Oči řidiče (řídí se vlevo)
  driverEye: { x: 1.25, y: 1.27, z: -0.37 },
  // Zrcátka: poloha skla a směr pohledu (yaw: natočení kolem svislé osy,
  // záporné = doleva; pitch: záporné = dolů)
  mirrors: {
    left: { x: 1.78, y: 1.02, z: -0.96, yaw: -0.08, pitch: -0.05 },
    interior: { x: 1.62, y: 1.28, z: 0, yaw: 0, pitch: -0.04 },
    right: { x: 1.78, y: 1.02, z: 0.96, yaw: 0.1, pitch: -0.05 },
  },
};

// Načte model a vrátí skupinu, jejíž počátek je ve středu zadní nápravy na zemi
// a přední část míří po ose +x (odpovídá heading = 0 v jádru).
// Rozměry (spec) dodává jádro; model se na ně škáluje.
export async function loadCarModel(config, spec) {
  const { url, paintMaterials = [], paintColor, yawCorrection = 0, tireMaterial, meshColors = {} } = config;
  const gltf = await loader.loadAsync(url);
  const model = gltf.scene;

  if (paintColor) repaint(model, paintMaterials, paintColor);
  model.traverse((object) => {
    const color = object.isMesh && meshColors[object.name];
    if (color) object.material = new THREE.MeshStandardMaterial({ color, roughness: 0.9 });
  });

  model.rotation.y = yawCorrection;
  model.updateMatrixWorld(true);

  // Zarovnání: délka auta podél osy x podle rozměru z jádra, kola na zemi
  const { length } = spec;
  let box = new THREE.Box3().setFromObject(model, true);
  const size = box.getSize(new THREE.Vector3());
  model.scale.multiplyScalar(length / size.x);
  model.updateMatrixWorld(true);
  box = new THREE.Box3().setFromObject(model, true);
  const center = box.getCenter(new THREE.Vector3());
  model.position.sub(new THREE.Vector3(center.x, box.min.y, center.z));
  // Posun dopředu, aby počátek ležel ve středu zadní nápravy
  model.position.x += length / 2 - spec.rear_overhang;

  const group = new THREE.Group();
  group.add(model);
  group.updateMatrixWorld(true);
  group.userData.wheels = tireMaterial ? rigWheels(group, tireMaterial) : null;
  return group;
}

// Značky kol nad střechou, viditelné jen v pohledu shora (kola jsou jinak
// schovaná pod karoserií). Natáčejí se spolu s předními koly.
export function addTopViewWheelMarkers(group, layer) {
  const wheels = group.userData.wheels;
  if (!wheels) return;
  const geometry = new THREE.BoxGeometry(wheels.radius * 2, 0.02, wheels.width);
  const material = new THREE.MeshBasicMaterial({ color: 0x111111 });
  const edge = new THREE.LineBasicMaterial({ color: 0xffc04d });
  for (const wheel of wheels.all) {
    const marker = new THREE.Mesh(geometry, material);
    marker.add(new THREE.LineSegments(new THREE.EdgesGeometry(geometry), edge));
    // Nad střechou (střed kola je ve výšce poloměru)
    marker.position.y = 2.2;
    marker.traverse((object) => object.layers.set(layer));
    wheel.steer.add(marker);
  }
}

// Nastaví natočení předních kol a otočení všech kol podle ujeté dráhy
export function updateWheels(group, angles, distance) {
  const wheels = group.userData.wheels;
  if (!wheels) return;
  wheels.frontLeft.steer.rotation.y = angles.left;
  wheels.frontRight.steer.rotation.y = angles.right;
  // Jízda vpřed (+x) = otáčení kolem osy z záporným směrem
  const spin = -distance / wheels.radius;
  for (const wheel of wheels.all) wheel.spin.rotation.z = spin;
}

function repaint(model, materialNames, color) {
  const names = new Set(materialNames);
  const paint = new THREE.MeshStandardMaterial({ color, metalness: 0.5, roughness: 0.35 });
  model.traverse((object) => {
    if (object.isMesh && names.has(object.material.name)) object.material = paint;
  });
}

// Najde kola podle pneumatik a přesune všechny jejich části (pneumatika,
// disk, brzda…) pod dva vnořené uzly: `steer` (natáčení) a `spin` (otáčení).
function rigWheels(group, tireMaterial) {
  const meshes = [];
  group.traverse((object) => {
    if (object.isMesh) meshes.push({ mesh: object, box: new THREE.Box3().setFromObject(object, true) });
  });

  const tires = meshes.filter(({ mesh }) => tireMaterial.test(mesh.material.name));
  if (tires.length === 0) return null;

  // Rozdělení pneumatik do čtyř kol podle polohy
  const midX = tires.reduce((sum, { box }) => sum + box.getCenter(new THREE.Vector3()).x, 0) / tires.length;
  const corners = { frontLeft: [], frontRight: [], rearLeft: [], rearRight: [] };
  for (const tire of tires) {
    const c = tire.box.getCenter(new THREE.Vector3());
    const key = `${c.x > midX ? 'front' : 'rear'}${c.z < 0 ? 'Left' : 'Right'}`;
    corners[key].push(tire);
  }

  let radius = 0;
  let width = 0;
  const wheels = {};
  const claimed = new Set();
  for (const [key, parts] of Object.entries(corners)) {
    if (parts.length === 0) return null;
    const box = parts.reduce((acc, { box: b }) => acc.union(b), new THREE.Box3());
    const center = box.getCenter(new THREE.Vector3());
    const size = box.getSize(new THREE.Vector3());
    radius = Math.max(radius, size.y / 2);
    width = Math.max(width, size.z);

    // Oblast kola: vše, co se celé vejde do válce kola (s rezervou do stran)
    const region = new THREE.Box3(
      center.clone().sub(new THREE.Vector3(size.x / 2 + 0.02, size.y / 2 + 0.02, size.z / 2 + 0.15)),
      center.clone().add(new THREE.Vector3(size.x / 2 + 0.02, size.y / 2 + 0.02, size.z / 2 + 0.15)),
    );

    const steer = new THREE.Group();
    steer.position.copy(center);
    const spin = new THREE.Group();
    steer.add(spin);
    group.add(steer);
    steer.updateMatrixWorld(true);

    for (const { mesh, box: meshBox } of meshes) {
      if (!claimed.has(mesh) && region.containsBox(meshBox)) {
        claimed.add(mesh);
        spin.attach(mesh);
      }
    }
    wheels[key] = { steer, spin };
  }

  return { ...wheels, all: Object.values(wheels), radius, width };
}
