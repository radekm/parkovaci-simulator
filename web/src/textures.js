// Textury povrchů generované v kódu (plátno 2D), bez externích souborů.
// Rozměr textury odpovídá `size` metrům ve scéně; opakuje se.

import * as THREE from 'three';

// Deterministický generátor náhodných čísel, aby textury vypadaly vždy stejně
function random(seed) {
  let state = seed >>> 0;
  return () => {
    state = (state * 1664525 + 1013904223) >>> 0;
    return state / 4294967296;
  };
}

function canvasTexture(pixels, draw, { color = true } = {}) {
  const canvas = document.createElement('canvas');
  canvas.width = pixels;
  canvas.height = pixels;
  draw(canvas.getContext('2d'), pixels);
  const texture = new THREE.CanvasTexture(canvas);
  texture.wrapS = THREE.RepeatWrapping;
  texture.wrapT = THREE.RepeatWrapping;
  texture.anisotropy = 8;
  if (color) texture.colorSpace = THREE.SRGBColorSpace;
  return texture;
}

// Zrnitý povrch: základní barva a náhodné tečky světlejší i tmavší
function speckle(ctx, pixels, base, spread, count, seed) {
  const rnd = random(seed);
  ctx.fillStyle = base;
  ctx.fillRect(0, 0, pixels, pixels);
  for (let i = 0; i < count; i++) {
    const shade = (rnd() - 0.5) * spread;
    ctx.fillStyle = shade > 0 ? `rgba(255,255,255,${shade})` : `rgba(0,0,0,${-shade})`;
    const r = 0.5 + rnd() * 1.5;
    ctx.fillRect(rnd() * pixels, rnd() * pixels, r, r);
  }
}

// Asfalt; jedna textura pokrývá 4 × 4 m
export function asphaltTexture() {
  const texture = canvasTexture(512, (ctx, px) => {
    speckle(ctx, px, '#56585b', 0.35, 26000, 1);
    // Nevýrazné skvrny (opravy, olej)
    const rnd = random(7);
    for (let i = 0; i < 14; i++) {
      ctx.fillStyle = `rgba(${rnd() > 0.5 ? '0,0,0' : '255,255,255'},${0.03 + rnd() * 0.03})`;
      ctx.beginPath();
      ctx.ellipse(rnd() * px, rnd() * px, 20 + rnd() * 70, 10 + rnd() * 40, rnd() * Math.PI, 0, Math.PI * 2);
      ctx.fill();
    }
  });
  texture.userData.size = 4;
  return texture;
}

// Zámková dlažba chodníku, dlaždice 0,25 m; textura pokrývá 1 × 1 m
export function pavingTexture() {
  const texture = canvasTexture(256, (ctx, px) => {
    speckle(ctx, px, '#a39e94', 0.2, 4000, 2);
    const rnd = random(3);
    const tile = px / 4;
    for (let row = 0; row < 4; row++) {
      for (let col = 0; col < 4; col++) {
        ctx.fillStyle = `rgba(0,0,0,${rnd() * 0.06})`;
        ctx.fillRect(col * tile, row * tile, tile, tile);
      }
    }
    ctx.strokeStyle = 'rgba(60,55,50,0.55)';
    ctx.lineWidth = 2;
    for (let i = 0; i <= 4; i++) {
      ctx.beginPath();
      ctx.moveTo(i * tile, 0);
      ctx.lineTo(i * tile, px);
      ctx.moveTo(0, i * tile);
      ctx.lineTo(px, i * tile);
      ctx.stroke();
    }
  });
  texture.userData.size = 1;
  return texture;
}

// Tráva; textura pokrývá 2 × 2 m
export function grassTexture() {
  const texture = canvasTexture(256, (ctx, px) => {
    speckle(ctx, px, '#4d7536', 0.4, 9000, 4);
    const rnd = random(5);
    for (let i = 0; i < 2500; i++) {
      ctx.fillStyle = rnd() > 0.5 ? 'rgba(120,160,70,0.5)' : 'rgba(30,60,25,0.5)';
      ctx.fillRect(rnd() * px, rnd() * px, 1, 2 + rnd() * 3);
    }
  });
  texture.userData.size = 2;
  return texture;
}

// Beton (obrubníky, stěny a strop garáže, sloupy); textura pokrývá 2 × 2 m
export function concreteTexture() {
  const texture = canvasTexture(256, (ctx, px) => speckle(ctx, px, '#a3a29c', 0.25, 7000, 6));
  texture.userData.size = 2;
  return texture;
}

// Fasáda domu s okny; jedna textura = 4 m šířky a 3 m výšky (jedno patro)
export function facadeTexture() {
  const texture = canvasTexture(256, (ctx, px) => {
    speckle(ctx, px, '#d8c9a8', 0.15, 3000, 8);
    // Okno 1,2 × 1,4 m uprostřed, parapet 0,9 m nad podlahou patra
    const mx = px / 4;
    const my = px / 3;
    const x = (4 / 2 - 0.6) * mx;
    const y = px - (0.9 + 1.4) * my;
    ctx.fillStyle = '#e9e2d0';
    ctx.fillRect(x - 6, y - 6, 1.2 * mx + 12, 1.4 * my + 12);
    ctx.fillStyle = '#3c4a57';
    ctx.fillRect(x, y, 1.2 * mx, 1.4 * my);
    ctx.fillStyle = '#e9e2d0';
    ctx.fillRect(x + 0.6 * mx - 3, y, 6, 1.4 * my);
  });
  texture.userData.width = 4;
  texture.userData.height = 3;
  return texture;
}

// Měkký stín pod autem: tmavý ovál s rozmazaným okrajem
export function contactShadowTexture() {
  return canvasTexture(
    128,
    (ctx, px) => {
      const gradient = ctx.createRadialGradient(px / 2, px / 2, px * 0.2, px / 2, px / 2, px / 2);
      gradient.addColorStop(0, 'rgba(0,0,0,0.75)');
      gradient.addColorStop(1, 'rgba(0,0,0,0)');
      ctx.fillStyle = gradient;
      ctx.fillRect(0, 0, px, px);
    },
    { color: false },
  );
}

// Kvádr L × H × W, jehož souřadnice textury odpovídají metrům (textura se
// opakuje podle `size` a nepřetahuje se se změnou rozměru)
export function texturedBoxGeometry(length, height, width, size = 1, sizeY = size) {
  const geometry = new THREE.BoxGeometry(length, height, width);
  const position = geometry.attributes.position;
  const normal = geometry.attributes.normal;
  const uv = geometry.attributes.uv;
  for (let i = 0; i < uv.count; i++) {
    const x = position.getX(i);
    const y = position.getY(i) + height / 2;
    const z = position.getZ(i);
    if (Math.abs(normal.getY(i)) > 0.5) uv.setXY(i, x / size, z / size);
    else if (Math.abs(normal.getX(i)) > 0.5) uv.setXY(i, z / size, y / sizeY);
    else uv.setXY(i, x / size, y / sizeY);
  }
  return geometry;
}
