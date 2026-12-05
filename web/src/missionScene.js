// Scéna mise postavená z popisu, který dodává jádro (core.missions).
// JS jen vykresluje: každý prvek je natočený obdélník na zemi s výškou.

import * as THREE from 'three';
import { applyPose } from './scene.js';
import {
  pavingTexture, grassTexture, concreteTexture, facadeTexture, contactShadowTexture, texturedBoxGeometry,
} from './textures.js';

// Vrstva objektů, které vidí jen kamery z auta (ne pohled shora) – strop garáže
export const DRIVER_ONLY_LAYER = 2;

const TEXTURES = {
  paving: pavingTexture(),
  grass: grassTexture(),
  concrete: concreteTexture(),
  facade: facadeTexture(),
};

// Vzhled povrchů a staveb podle druhu prvku
const MATERIALS = {
  line: new THREE.MeshStandardMaterial({
    color: 0xf2f2ee,
    roughness: 0.8,
    polygonOffset: true,
    polygonOffsetFactor: -2,
    polygonOffsetUnits: -2,
  }),
  highCurb: new THREE.MeshStandardMaterial({ map: TEXTURES.concrete, color: 0xc9c8c2, roughness: 0.9 }),
  lowCurb: new THREE.MeshStandardMaterial({ map: TEXTURES.concrete, color: 0xe2e0d6, roughness: 0.9 }),
  sidewalk: new THREE.MeshStandardMaterial({ map: TEXTURES.paving, roughness: 0.95 }),
  grass: new THREE.MeshStandardMaterial({ map: TEXTURES.grass, roughness: 1 }),
  facade: new THREE.MeshStandardMaterial({ map: TEXTURES.facade, roughness: 0.9 }),
  concrete: new THREE.MeshStandardMaterial({ map: TEXTURES.concrete, color: 0xb4b3ae, roughness: 0.9 }),
  ceiling: new THREE.MeshStandardMaterial({ map: TEXTURES.concrete, color: 0x8f8e8a, roughness: 0.95 }),
  pillar: new THREE.MeshStandardMaterial({ map: TEXTURES.concrete, color: 0xc4c3bd, roughness: 0.85 }),
  pillarStripe: new THREE.MeshStandardMaterial({ color: 0xe2b021, roughness: 0.7 }),
};

const contactShadow = new THREE.MeshBasicMaterial({
  map: contactShadowTexture(),
  transparent: true,
  depthWrite: false,
  polygonOffset: true,
  polygonOffsetFactor: -3,
  polygonOffsetUnits: -3,
});

// Kvádr nad obdélníkem z jádra (x podél délky, z podél šířky). Textura se
// opakuje podle skutečných rozměrů.
function block(rect, height, material, bottom = 0) {
  const map = material.map;
  const size = map?.userData.size ?? map?.userData.width ?? 1;
  const sizeY = map?.userData.height ?? size;
  const mesh = new THREE.Mesh(texturedBoxGeometry(rect.length, height, rect.width, size, sizeY), material);
  applyPose(mesh, rect);
  mesh.position.y = bottom + height / 2;
  return mesh;
}

// Měkký stín pod autem (obdélník délka × šířka v soustavě auta, střed v počátku)
export function shadowUnder(length, width) {
  const mesh = new THREE.Mesh(new THREE.PlaneGeometry(length * 1.15, width * 1.35), contactShadow);
  mesh.rotation.x = -Math.PI / 2;
  mesh.position.y = 0.006;
  return mesh;
}

// Tenký plochý obdélník těsně nad zemí (značení)
function patch(rect, material, elevation) {
  const mesh = new THREE.Mesh(new THREE.PlaneGeometry(rect.length, rect.width), material);
  mesh.rotation.x = -Math.PI / 2;
  const holder = new THREE.Group();
  holder.add(mesh);
  applyPose(holder, rect);
  holder.position.y = elevation;
  return holder;
}

function featureObject(feature, createParkedCar) {
  const { kind, rect, height } = feature;
  switch (kind) {
    case 'parkedCar': {
      const group = new THREE.Group();
      group.add(createParkedCar(feature.model, feature.color, rect.length));
      group.add(shadowUnder(rect.length, rect.width));
      applyPose(group, rect);
      return group;
    }
    case 'line':
      return patch(rect, MATERIALS.line, 0.004);
    case 'highCurb':
      return block(rect, height, MATERIALS.highCurb);
    case 'lowCurb':
      return block(rect, height, MATERIALS.lowCurb);
    case 'sidewalk':
      return block(rect, height, MATERIALS.sidewalk);
    case 'grass':
      return block(rect, height, MATERIALS.grass);
    case 'wall':
      // Vysoké zdi jsou fasády domů, nízké stěny garáže
      return block(rect, height, height > 4 ? MATERIALS.facade : MATERIALS.concrete);
    case 'ceiling': {
      const slab = block(rect, 0.3, MATERIALS.ceiling, height);
      slab.layers.set(DRIVER_ONLY_LAYER);
      return slab;
    }
    case 'pillar': {
      const group = new THREE.Group();
      group.add(block(rect, height, MATERIALS.pillar));
      // Výstražný žlutý pruh u země
      group.add(block({ ...rect, length: rect.length + 0.01, width: rect.width + 0.01 }, 0.4, MATERIALS.pillarStripe, 0.2));
      return group;
    }
    default:
      return null;
  }
}

// Cílový obdélník: průsvitná plocha s okrajem. Zezelená, když auto stojí
// v místě a odpočítává se 1 s.
function targetObject(rect) {
  const group = new THREE.Group();
  const fill = new THREE.MeshBasicMaterial({
    color: 0x3aa0ff,
    transparent: true,
    opacity: 0.22,
    depthWrite: false,
    polygonOffset: true,
    polygonOffsetFactor: -4,
    polygonOffsetUnits: -4,
  });
  const plane = new THREE.Mesh(new THREE.PlaneGeometry(rect.length, rect.width), fill);
  plane.rotation.x = -Math.PI / 2;
  group.add(plane);

  const edge = new THREE.LineBasicMaterial({ color: 0x3aa0ff });
  const halfL = rect.length / 2;
  const halfW = rect.width / 2;
  const outline = new THREE.LineLoop(
    new THREE.BufferGeometry().setFromPoints([
      new THREE.Vector3(-halfL, 0, -halfW),
      new THREE.Vector3(halfL, 0, -halfW),
      new THREE.Vector3(halfL, 0, halfW),
      new THREE.Vector3(-halfL, 0, halfW),
    ]),
    edge,
  );
  group.add(outline);
  applyPose(group, rect);
  group.position.y = 0.012;

  const idle = new THREE.Color(0x3aa0ff);
  const ready = new THREE.Color(0x36d16a);
  return {
    object: group,
    // progress: 0 = auto není v místě, 0..1 = odpočet zaparkování
    setProgress(progress) {
      const color = progress > 0 ? ready : idle;
      fill.color.copy(color);
      edge.color.copy(color);
      fill.opacity = progress > 0 ? 0.25 + 0.35 * progress : 0.22;
    },
  };
}

export function buildMissionScene(mission, createParkedCar) {
  const group = new THREE.Group();
  for (const feature of mission.features) {
    const object = featureObject(feature, createParkedCar);
    if (object) group.add(object);
  }
  const target = targetObject(mission.target);
  group.add(target.object);
  return { group, target };
}
