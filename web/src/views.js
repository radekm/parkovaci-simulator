// Pět pohledů na jednu scénu: přední sklo (celé plátno), tři zrcátka nahoře
// a pohled shora v rohu. Rozložení obrazovky je v PLAN.md.

import * as THREE from 'three';
import { DRIVER_ONLY_LAYER } from './missionScene.js';
import { addMirrorGlass } from './mirrorGlass.js';

// Obdélníky pohledů jako zlomky plátna: [vlevo, nahoře, šířka, výška]
export const LAYOUT = {
  mirrorLeft: [0.02, 0.03, 0.24, 0.2],
  mirrorInterior: [0.33, 0.02, 0.34, 0.13],
  mirrorRight: [0.74, 0.03, 0.24, 0.2],
  top: [0.69, 0.6, 0.3, 0.38],
};

// Vodorovné zorné pole pohledu předním sklem (stupně). Člověk vidí z místa
// řidiče celé čelní sklo i kus bočních oken, proto je pohled široký.
const WINDSHIELD_FOV = Number(new URLSearchParams(location.search).get('fov') ?? 115);
// Vodorovné zorné pole zrcátek (stupně). Pravé zrcátko bývá vypuklé, proto širší.
const MIRROR_FOV = { left: 24, interior: 36, right: 30 };
// Kolik metrů terénu je vidět na výšku v pohledu shora (mění se klávesami + a -)
const TOP_VIEW_HEIGHTS = [8, 11, 15, 20, 28, 40];
const DEFAULT_TOP_VIEW = 2;
// Vrstva objektů viditelných jen v pohledu shora (značky kol)
export const TOP_ONLY_LAYER = 1;
// Vrstva obrazu na sklech zrcátek, vidí ji jen pohled předním sklem
const WINDSHIELD_ONLY_LAYER = 3;

export function createViews({ renderer, scene, car, carConfig, overlay }) {
  const canvas = renderer.domElement;

  // --- Přední sklo: kamera v očích řidiče, pohybuje se s autem ---
  const windshield = new THREE.PerspectiveCamera(55, 1, 0.05, 500);
  const eye = carConfig.driverEye;
  windshield.position.set(eye.x, eye.y, eye.z);
  // Kamera se v Three.js dívá po -z; otočením o -90° se dívá dopředu (+x)
  windshield.rotation.set(0, -Math.PI / 2, 0, 'YXZ');
  windshield.rotateX(-0.08);
  windshield.layers.enable(DRIVER_ONLY_LAYER);
  car.add(windshield);

  // --- Zrcátka: kamery dívající se dozadu, obraz se zrcadlově převrátí ---
  const mirrors = Object.entries({
    left: 'mirrorLeft',
    interior: 'mirrorInterior',
    right: 'mirrorRight',
  }).map(([name, layoutKey]) => {
    const pose = carConfig.mirrors[name];
    const camera = new THREE.PerspectiveCamera(30, 2, 0.05, 300);
    camera.position.set(pose.x, pose.y, pose.z);
    camera.layers.enable(DRIVER_ONLY_LAYER);
    // Dozadu (-x) = otočení o +90° kolem svislé osy, pak natočení ven a dolů
    camera.rotation.set(pose.pitch, Math.PI / 2 + pose.yaw, 0, 'YXZ');
    car.add(camera);
    const target = new THREE.WebGLRenderTarget(1, 1, { samples: 4 });
    return { name, layoutKey, camera, target, horizontalFov: MIRROR_FOV[name] };
  });

  // Obraz zrcátek i přímo na jejich sklech v pohledu předním sklem
  windshield.layers.enable(WINDSHIELD_ONLY_LAYER);
  addMirrorGlass(
    car,
    carConfig,
    Object.fromEntries(mirrors.map((mirror) => [mirror.name, mirror.target.texture])),
    WINDSHIELD_ONLY_LAYER,
  );

  // Čtverec, na který se vykreslí obraz zrcátka, převrácený vodorovně
  const quadScene = new THREE.Scene();
  const quadCamera = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);
  const quadGeometry = new THREE.PlaneGeometry(2, 2);
  const uv = quadGeometry.attributes.uv;
  for (let i = 0; i < uv.count; i++) uv.setX(i, 1 - uv.getX(i));
  const quadMaterial = new THREE.MeshBasicMaterial({ toneMapped: false });
  quadScene.add(new THREE.Mesh(quadGeometry, quadMaterial));

  // --- Pohled shora: pravoúhlé promítání, sever nahoře, sleduje auto ---
  const top = new THREE.OrthographicCamera(-1, 1, 1, -1, 0.1, 200);
  top.up.set(0, 0, -1);
  top.layers.enable(TOP_ONLY_LAYER);
  let topZoom = DEFAULT_TOP_VIEW;

  // Rámečky pohledů v HTML (popisky a okraje)
  for (const [key, rect] of Object.entries(LAYOUT)) {
    const frame = document.createElement('div');
    frame.className = `view-frame view-${key}`;
    Object.assign(frame.style, {
      left: `${rect[0] * 100}%`,
      top: `${rect[1] * 100}%`,
      width: `${rect[2] * 100}%`,
      height: `${rect[3] * 100}%`,
    });
    overlay.append(frame);
  }

  // Obdélník v pixelech pro WebGL (počátek vlevo dole)
  function pixelRect([left, topFraction, width, height]) {
    const w = canvas.clientWidth;
    const h = canvas.clientHeight;
    return {
      x: Math.round(left * w),
      y: Math.round((1 - topFraction - height) * h),
      width: Math.round(width * w),
      height: Math.round(height * h),
    };
  }

  function resize() {
    const w = canvas.clientWidth;
    const h = canvas.clientHeight;
    renderer.setSize(w, h, false);
    windshield.aspect = w / h;
    windshield.fov = verticalFov(WINDSHIELD_FOV, windshield.aspect);
    windshield.updateProjectionMatrix();

    const ratio = renderer.getPixelRatio();
    for (const mirror of mirrors) {
      const rect = pixelRect(LAYOUT[mirror.layoutKey]);
      mirror.target.setSize(Math.max(1, rect.width * ratio), Math.max(1, rect.height * ratio));
      const aspect = rect.width / rect.height;
      mirror.camera.aspect = aspect;
      mirror.camera.fov = verticalFov(mirror.horizontalFov, aspect);
      mirror.camera.updateProjectionMatrix();
    }

    updateTopProjection();
  }

  function updateTopProjection() {
    const rect = pixelRect(LAYOUT.top);
    const halfHeight = TOP_VIEW_HEIGHTS[topZoom] / 2;
    const halfWidth = halfHeight * (rect.width / rect.height);
    Object.assign(top, { left: -halfWidth, right: halfWidth, top: halfHeight, bottom: -halfHeight });
    top.updateProjectionMatrix();
  }

  function renderInto(rect, camera, sceneToRender = scene) {
    renderer.setViewport(rect.x, rect.y, rect.width, rect.height);
    renderer.setScissor(rect.x, rect.y, rect.width, rect.height);
    renderer.render(sceneToRender, camera);
  }

  return {
    resize,
    // Přiblížení (+1) a oddálení (-1) pohledu shora
    zoomTop(direction) {
      topZoom = THREE.MathUtils.clamp(topZoom - direction, 0, TOP_VIEW_HEIGHTS.length - 1);
      updateTopProjection();
    },
    render() {
      car.updateMatrixWorld(true);

      // 1) Obraz každého zrcátka do vlastní textury
      for (const mirror of mirrors) {
        renderer.setRenderTarget(mirror.target);
        renderer.setScissorTest(false);
        renderer.render(scene, mirror.camera);
      }
      renderer.setRenderTarget(null);
      renderer.setScissorTest(true);

      // 2) Přední sklo přes celé plátno
      renderInto(pixelRect([0, 0, 1, 1]), windshield);

      // 3) Pohled shora
      top.position.set(car.position.x, 100, car.position.z);
      top.lookAt(car.position.x, 0, car.position.z);
      renderInto(pixelRect(LAYOUT.top), top);

      // 4) Zrcátka (převrácený obraz)
      for (const mirror of mirrors) {
        quadMaterial.map = mirror.target.texture;
        quadMaterial.needsUpdate = true;
        renderInto(pixelRect(LAYOUT[mirror.layoutKey]), quadCamera, quadScene);
      }
      renderer.setScissorTest(false);
    },
  };
}

// Svislé zorné pole (stupně) odvozené z vodorovného a poměru stran
function verticalFov(horizontalDegrees, aspect) {
  const half = THREE.MathUtils.degToRad(horizontalDegrees / 2);
  return THREE.MathUtils.radToDeg(2 * Math.atan(Math.tan(half) / aspect));
}
