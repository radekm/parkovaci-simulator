// Vstupní bod aplikace: nabídka misí, průběh mise a obrazovka výsledku.

import './style.css';
import { instantiateCore } from './core.js';
import { createKeyboard } from './input.js';
import { createLoop } from './loop.js';
import { MISSIONS, OBSTACLE_NAMES } from './missions.js';
import { createWorld, applyPose } from './scene.js';
import { loadCarModel, loadParkedCars, updateWheels, addTopViewWheelMarkers, PLAYER_CAR } from './carModel.js';
import { buildMissionScene, shadowUnder } from './missionScene.js';
import { createViews, TOP_ONLY_LAYER } from './views.js';

const elements = {
  canvas: document.querySelector('#view'),
  menu: document.querySelector('#menu'),
  missionList: document.querySelector('#mission-list'),
  hud: document.querySelector('#hud'),
  hudMission: document.querySelector('#hud-mission'),
  hudSpeed: document.querySelector('#hud-speed'),
  hudWheel: document.querySelector('#hud-wheel'),
  hudParking: document.querySelector('#hud-parking'),
  viewFrames: document.querySelector('#view-frames'),
  result: document.querySelector('#result'),
  resultTitle: document.querySelector('#result-title'),
  resultText: document.querySelector('#result-text'),
  resultRetry: document.querySelector('#result-retry'),
  resultMenu: document.querySelector('#result-menu'),
  status: document.querySelector('#status'),
};

let core;
let playerCar;
let createParkedCar;
try {
  // core.wasm leží ve web/public/, Vite ho kopíruje beze změny
  core = await instantiateCore(fetch(`${import.meta.env.BASE_URL}core.wasm`));
  [playerCar, createParkedCar] = await Promise.all([loadCarModel(PLAYER_CAR, core.carSpec), loadParkedCars()]);
  if (core.missions.length !== MISSIONS.length) throw new Error('Počet misí v jádře a v nabídce nesouhlasí');
} catch (error) {
  elements.status.textContent = `Hru se nepodařilo načíst: ${error.message}`;
  throw error;
}
elements.status.hidden = true;

const world = createWorld(elements.canvas);
world.scene.add(playerCar);
// Stín pod autem hráče; počátek auta je ve středu zadní nápravy
const playerShadow = shadowUnder(core.carSpec.length, core.carSpec.width);
playerShadow.position.x = core.carSpec.length / 2 - core.carSpec.rear_overhang;
playerCar.add(playerShadow);
addTopViewWheelMarkers(playerCar, TOP_ONLY_LAYER);
const views = createViews({
  renderer: world.renderer,
  scene: world.scene,
  car: playerCar,
  carConfig: PLAYER_CAR,
  carSpec: core.carSpec,
  overlay: elements.viewFrames,
});
window.addEventListener('resize', () => views.resize());

const keyboard = createKeyboard();

// Scény misí se staví jednou a pak se jen přepínají
const missionScenes = new Map();
let missionIndex = 0;
let missionScene = null;
let game = null;

// Ve vývojovém režimu je stav dostupný z konzole prohlížeče (ladění)
if (import.meta.env.DEV) {
  window.parkingSim = {
    world,
    playerCar,
    core,
    get game() {
      return game;
    },
    // Přehraje úseky ovládání { throttle, steer_input, brake, steps } od startu mise
    replay(segments) {
      game = core.startGame(missionIndex);
      for (const { steps, ...controls } of segments) {
        for (let i = 0; i < steps && game.status === 'running'; i++) {
          game = core.stepGame(missionIndex, game, { ...controls, dt: 1 / 60 });
        }
      }
      if (game.status !== 'running') showResult();
      return game;
    },
  };
}

const loop = createLoop({
  update(dt) {
    if (game.status !== 'running') return;
    game = core.stepGame(missionIndex, game, { ...keyboard.controls(), dt });
    if (game.status !== 'running') showResult();
  },
  render(frameDt) {
    applyPose(playerCar, game);
    updateWheels(playerCar, core.wheelAngles(game.steer), game.distance);
    missionScene.target.setProgress(game.parked_time);
    const gear = game.speed < -0.01 ? 'R' : 'D';
    elements.hudSpeed.textContent = `${gear} ${Math.round(Math.abs(game.speed) * 3.6)} km/h`;
    // Natočení volantu ve stupních (kladné = doleva)
    const wheelDegrees = Math.round((game.steer * core.carSpec.steering_ratio * 180) / Math.PI);
    elements.hudWheel.textContent = `volant ${wheelDegrees > 0 ? '↺' : wheelDegrees < 0 ? '↻' : ''} ${Math.abs(wheelDegrees)}°`;
    elements.hudParking.hidden = !(game.parked_time > 0 && game.status === 'running');
    views.render(frameDt, keyboard.look());
  },
});

function sceneFor(index) {
  if (!missionScenes.has(index)) missionScenes.set(index, buildMissionScene(core.missions[index], createParkedCar));
  return missionScenes.get(index);
}

function startMission(index) {
  if (missionScene) world.scene.remove(missionScene.group);
  missionIndex = index;
  missionScene = sceneFor(index);
  world.scene.add(missionScene.group);
  game = core.startGame(index);
  keyboard.clear();
  views.resetHead();
  elements.hudMission.textContent = `${index + 1}. ${MISSIONS[index].title}`;
  elements.menu.hidden = true;
  elements.result.hidden = true;
  elements.hud.hidden = false;
  elements.viewFrames.hidden = false;
  views.resize();
  loop.start();
}

// Obrazovka výsledku; scéna se dál vykresluje, auto stojí
function showResult() {
  const parked = game.status === 'parked';
  elements.result.dataset.outcome = parked ? 'success' : 'failure';
  elements.resultTitle.textContent = parked ? 'Zaparkováno!' : 'Náraz!';
  elements.resultText.textContent = parked
    ? 'Auto stojí celé v místě. Mise je splněná.'
    : `Narazili jste ${OBSTACLE_NAMES[game.obstacle]}. Mise se nepovedla.`;
  elements.hudParking.hidden = true;
  // Tlačítko se nefokusuje: mezerník (brzda) by ho při puštění stiskl
  elements.result.hidden = false;
}

function showMenu() {
  loop.stop();
  elements.hud.hidden = true;
  elements.result.hidden = true;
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

elements.resultRetry.addEventListener('click', () => startMission(missionIndex));
elements.resultMenu.addEventListener('click', showMenu);

window.addEventListener('keydown', (event) => {
  if (!elements.menu.hidden) return;
  if (event.key === 'Escape') showMenu();
  if (event.key === 'Enter' && !elements.result.hidden) startMission(missionIndex);
  if (event.key === '+' || event.key === '=') views.zoomInset(1);
  if (event.key === '-') views.zoomInset(-1);
  // Přepnutí pohledu v rohu (podle fyzické klávesy, nezáleží na rozložení)
  if (event.code === 'KeyV' && !event.repeat && !event.ctrlKey && !event.metaKey && !event.altKey) views.cycleInset();
});

showMenu();
