// Pět pohledů na jednu scénu: přední sklo (celé plátno), tři zrcátka nahoře
// a pohled v rohu (shora, zezadu zleva, zezadu zprava, nebo skrytý).
// Rozložení obrazovky je v PLAN.md.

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
// Režimy pohledu v rohu v pořadí, v jakém je přepíná klávesa V
export const INSET_MODES = ['top', 'rearLeft', 'rearRight', 'hidden'];
// Pohledy zezadu z boku: vzdálenost kamery od středu auta (m, mění se
// klávesami + a -), úhel od osy auta do strany a výška nad zemí
const CHASE_DISTANCES = [4.5, 6, 8, 11, 15];
const DEFAULT_CHASE = 2;
const CHASE_SIDE_ANGLE = THREE.MathUtils.degToRad(35);
const CHASE_ELEVATION = THREE.MathUtils.degToRad(22);
// Výška bodu na autě, kam se kamera dívá (m)
const CHASE_TARGET_HEIGHT = 0.7;
const CHASE_VERTICAL_FOV = 45;
// Vrstva objektů viditelných jen v pohledu shora (značky kol)
export const TOP_ONLY_LAYER = 1;
// Vrstva obrazu na sklech zrcátek, vidí ji jen pohled předním sklem
const WINDSHIELD_ONLY_LAYER = 3;
// Sklon pohledu předním sklem (rad, záporný = dolů)
const WINDSHIELD_PITCH = -0.08;

// Otáčení hlavy řidiče (rozhlížení klávesami Q a E). Úhly v radiánech,
// kladné = doleva. Doleva jde hlava až přes levé rameno, doprava ještě dál,
// aby šlo zadním bočním oknem vidět dozadu přes pravé rameno.
export const HEAD = {
  maxLeft: THREE.MathUtils.degToRad(110),
  maxRight: THREE.MathUtils.degToRad(130),
  // Nejvyšší úhlová rychlost a zrychlení (rozjezd i dobrzdění) hlavy
  maxSpeed: THREE.MathUtils.degToRad(200),
  acceleration: THREE.MathUtils.degToRad(1000),
  // Oči leží před osou otáčení krku, při otočení se proto posunou dozadu
  // a do strany
  neckToEyes: 0.1,
};

export function createViews({ renderer, scene, car, carConfig, carSpec, overlay }) {
  const canvas = renderer.domElement;

  // --- Přední sklo: kamera v očích řidiče, pohybuje se s autem ---
  const windshield = new THREE.PerspectiveCamera(55, 1, 0.05, 500);
  const eye = carConfig.driverEye;
  windshield.layers.enable(DRIVER_ONLY_LAYER);
  car.add(windshield);
  // Osa krku leží svisle za očima (v soustavě auta míří +x dopředu)
  const neck = new THREE.Vector3(eye.x - HEAD.neckToEyes, eye.y, eye.z);
  const head = createHead();
  placeWindshield(0);

  // Kamera v očích pro natočení hlavy `yaw` (kladné = doleva)
  function placeWindshield(yaw) {
    // Oči opisují kružnici kolem osy krku; doleva (+yaw) je v autě -z
    windshield.position.set(
      neck.x + HEAD.neckToEyes * Math.cos(yaw),
      neck.y,
      neck.z - HEAD.neckToEyes * Math.sin(yaw),
    );
    // Kamera v Three.js se dívá po -z; otočením o -90° se dívá dopředu (+x),
    // pak se natočí hlava a nakonec sklon dolů
    windshield.rotation.set(WINDSHIELD_PITCH, -Math.PI / 2 + yaw, 0, 'YXZ');
  }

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

  // --- Pohled zezadu z boku: kamera pevně spojená s autem ---
  // Strop garáže (vrstva DRIVER_ONLY_LAYER) nevidí, stejně jako pohled shora,
  // protože kamera je výš než strop.
  const chase = new THREE.PerspectiveCamera(CHASE_VERTICAL_FOV, 1, 0.1, 300);
  car.add(chase);
  let chaseZoom = DEFAULT_CHASE;
  // Střed auta v soustavě auta (počátek je ve středu zadní nápravy); rozměry z jádra
  const carCenterX = carSpec.length / 2 - carSpec.rear_overhang;
  let insetMode = 'top';

  // Umístí kameru za auto na levou (side = -1) nebo pravou (side = 1) stranu
  function placeChase(side) {
    const distance = CHASE_DISTANCES[chaseZoom];
    const horizontal = distance * Math.cos(CHASE_ELEVATION);
    // Dozadu je v soustavě auta -x, doprava +z
    chase.position.set(
      carCenterX - horizontal * Math.cos(CHASE_SIDE_ANGLE),
      CHASE_TARGET_HEIGHT + distance * Math.sin(CHASE_ELEVATION),
      side * horizontal * Math.sin(CHASE_SIDE_ANGLE),
    );
    chase.up.set(0, 1, 0);
    // lookAt pracuje ve světových souřadnicích
    chase.lookAt(new THREE.Vector3(carCenterX, CHASE_TARGET_HEIGHT, 0).applyMatrix4(car.matrixWorld));
  }

  // Rámečky pohledů v HTML (popisky a okraje)
  const frames = {};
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
    frames[key] = frame;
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
    const insetRect = pixelRect(LAYOUT.top);
    chase.aspect = insetRect.width / insetRect.height;
    chase.updateProjectionMatrix();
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
    // Přiblížení (+1) a oddálení (-1) pohledu v rohu: shora mění měřítko,
    // zezadu vzdálenost kamery od auta
    zoomInset(direction) {
      if (insetMode === 'top') {
        topZoom = THREE.MathUtils.clamp(topZoom - direction, 0, TOP_VIEW_HEIGHTS.length - 1);
        updateTopProjection();
      } else if (insetMode !== 'hidden') {
        chaseZoom = THREE.MathUtils.clamp(chaseZoom - direction, 0, CHASE_DISTANCES.length - 1);
      }
    },
    // Další režim pohledu v rohu (shora → zezadu zleva → zezadu zprava → skrytý)
    cycleInset() {
      insetMode = INSET_MODES[(INSET_MODES.indexOf(insetMode) + 1) % INSET_MODES.length];
      frames.top.hidden = insetMode === 'hidden';
      return insetMode;
    },
    // Hlava zpět dopředu (nová mise)
    resetHead() {
      head.reset();
      placeWindshield(0);
    },
    // `frameDt`: skutečná doba snímku (s); `look`: směr otáčení hlavy (1 doleva, -1 doprava, 0 zpět dopředu)
    render(frameDt = 0, look = 0) {
      placeWindshield(head.update(frameDt, look));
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

      // 3) Pohled v rohu
      if (insetMode === 'top') {
        top.position.set(car.position.x, 100, car.position.z);
        top.lookAt(car.position.x, 0, car.position.z);
        renderInto(pixelRect(LAYOUT.top), top);
      } else if (insetMode !== 'hidden') {
        placeChase(insetMode === 'rearLeft' ? -1 : 1);
        renderInto(pixelRect(LAYOUT.top), chase);
      }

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

// Natočení hlavy řidiče. Dokud je klávesa stisknutá, hlava se otáčí až
// k dorazu; po puštění se vrátí dopředu. Rychlost se mění s omezeným
// zrychlením, takže se hlava plynule rozjede i zastaví (u dorazu
// i v přímém směru). Kamery zrcátek se neotáčejí.
export function createHead(limits = HEAD) {
  let yaw = 0;
  let speed = 0;
  return {
    get yaw() {
      return yaw;
    },
    reset() {
      yaw = 0;
      speed = 0;
    },
    // Posune hlavu o `dt` sekund a vrátí nové natočení
    update(dt, look) {
      if (dt <= 0) return yaw;
      // Cíl: doraz ve směru stisknuté klávesy, jinak přímý směr
      const target = look > 0 ? limits.maxLeft : look < 0 ? -limits.maxRight : 0;
      const distance = target - yaw;
      // Nejvyšší rychlost, ze které hlava ještě plynule dobrzdí v cíli
      const reachable = Math.min(limits.maxSpeed, Math.sqrt(2 * limits.acceleration * Math.abs(distance)));
      const desired = Math.sign(distance) * reachable;
      const change = limits.acceleration * dt;
      speed += THREE.MathUtils.clamp(desired - speed, -change, change);
      const next = yaw + speed * dt;
      // Cíl se nepřejede
      if ((target - next) * distance <= 0) {
        yaw = target;
        speed = 0;
      } else {
        yaw = next;
      }
      return yaw;
    },
  };
}

// Svislé zorné pole (stupně) odvozené z vodorovného a poměru stran
function verticalFov(horizontalDegrees, aspect) {
  const half = THREE.MathUtils.degToRad(horizontalDegrees / 2);
  return THREE.MathUtils.radToDeg(2 * Math.atan(Math.tan(half) / aspect));
}
