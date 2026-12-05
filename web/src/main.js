// Vstupní bod aplikace: nabídka misí a přepínání do mise a zpět.

import './style.css';
import { instantiateCore } from './core.js';
import { createKeyboard } from './input.js';
import { createLoop } from './loop.js';
import { MISSIONS } from './missions.js';
import { createWorld, applyPose } from './scene.js';
import { loadCarModel, updateWheels, addTopViewWheelMarkers, PLAYER_CAR } from './carModel.js';
import { createViews, TOP_ONLY_LAYER } from './views.js';

const elements = {
  canvas: document.querySelector('#view'),
  menu: document.querySelector('#menu'),
  missionList: document.querySelector('#mission-list'),
  hud: document.querySelector('#hud'),
  hudMission: document.querySelector('#hud-mission'),
  hudSpeed: document.querySelector('#hud-speed'),
  hudWheel: document.querySelector('#hud-wheel'),
  viewFrames: document.querySelector('#view-frames'),
  status: document.querySelector('#status'),
};

let core;
let playerCar;
try {
  // core.wasm leží ve web/public/, Vite ho kopíruje beze změny
  core = await instantiateCore(fetch(`${import.meta.env.BASE_URL}core.wasm`));
  playerCar = await loadCarModel(PLAYER_CAR, core.carSpec);
} catch (error) {
  elements.status.textContent = `Hru se nepodařilo načíst: ${error.message}`;
  throw error;
}
elements.status.hidden = true;

const world = createWorld(elements.canvas);
world.scene.add(playerCar);
addTopViewWheelMarkers(playerCar, TOP_ONLY_LAYER);
const views = createViews({
  renderer: world.renderer,
  scene: world.scene,
  car: playerCar,
  carConfig: PLAYER_CAR,
  overlay: elements.viewFrames,
});
window.addEventListener('resize', () => views.resize());

// Ve vývojovém režimu je scéna dostupná z konzole prohlížeče (ladění)
if (import.meta.env.DEV) window.parkingSim = { world, playerCar };
const keyboard = createKeyboard();

let car = null;

const loop = createLoop({
  update(dt) {
    car = core.step(car, { ...keyboard.controls(), dt });
  },
  render() {
    applyPose(playerCar, car);
    updateWheels(playerCar, core.wheelAngles(car.steer), car.distance);
    const gear = car.speed < -0.01 ? 'R' : 'D';
    elements.hudSpeed.textContent = `${gear} ${Math.round(Math.abs(car.speed) * 3.6)} km/h`;
    // Natočení volantu ve stupních (kladné = doleva)
    const wheelDegrees = Math.round((car.steer * core.carSpec.steering_ratio * 180) / Math.PI);
    elements.hudWheel.textContent = `volant ${wheelDegrees > 0 ? '↺' : wheelDegrees < 0 ? '↻' : ''} ${Math.abs(wheelDegrees)}°`;
    views.render();
  },
});

function startMission(index) {
  car = { x: 0, y: 0, heading: 0, speed: 0, steer: 0, distance: 0 };
  keyboard.clear();
  elements.hudMission.textContent = MISSIONS[index].title;
  elements.menu.hidden = true;
  elements.hud.hidden = false;
  elements.viewFrames.hidden = false;
  views.resize();
  loop.start();
}

function showMenu() {
  loop.stop();
  elements.hud.hidden = true;
  elements.viewFrames.hidden = true;
  elements.menu.hidden = false;
  elements.missionList.querySelector('button')?.focus();
}

MISSIONS.forEach((mission, index) => {
  const item = document.createElement('li');
  const button = document.createElement('button');
  button.innerHTML = `<strong>${index + 1}. ${mission.title}</strong><span>${mission.description}</span>`;
  button.addEventListener('click', () => startMission(index));
  item.append(button);
  elements.missionList.append(item);
});

window.addEventListener('keydown', (event) => {
  if (!elements.menu.hidden) return;
  if (event.key === 'Escape') showMenu();
  if (event.key === '+' || event.key === '=') views.zoomTop(1);
  if (event.key === '-') views.zoomTop(-1);
});

showMenu();
