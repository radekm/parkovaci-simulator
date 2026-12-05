// Vstupní bod aplikace: nabídka misí a přepínání do mise a zpět.

import './style.css';
import { loadCore } from './core.js';
import { createKeyboard } from './input.js';
import { createLoop } from './loop.js';
import { MISSIONS } from './missions.js';
import { createWorld, applyPose } from './scene.js';
import { loadCarModel, PLAYER_CAR } from './carModel.js';

// Délka auta hráče v metrech (Citroën C4). Ve fázi 2 ji bude dodávat jádro.
const PLAYER_CAR_LENGTH = 4.26;

const elements = {
  canvas: document.querySelector('#view'),
  menu: document.querySelector('#menu'),
  missionList: document.querySelector('#mission-list'),
  hud: document.querySelector('#hud'),
  hudMission: document.querySelector('#hud-mission'),
  hudSpeed: document.querySelector('#hud-speed'),
  status: document.querySelector('#status'),
};

const [core, playerCar] = await Promise.all([
  loadCore(),
  loadCarModel({ ...PLAYER_CAR, length: PLAYER_CAR_LENGTH }),
]).catch((error) => {
  elements.status.textContent = `Hru se nepodařilo načíst: ${error.message}`;
  throw error;
});
elements.status.hidden = true;

const world = createWorld(elements.canvas);
world.scene.add(playerCar);
const keyboard = createKeyboard();

let car = null;

const loop = createLoop({
  update(dt) {
    car = core.step(car, { ...keyboard.controls(), dt });
  },
  render() {
    applyPose(playerCar, car);
    elements.hudSpeed.textContent = `${Math.round(Math.abs(car.speed) * 3.6)} km/h`;
    world.render(playerCar);
  },
});

function startMission(index) {
  car = { x: 0, y: 0, heading: 0, speed: 0, steer: 0 };
  keyboard.clear();
  elements.hudMission.textContent = MISSIONS[index].title;
  elements.menu.hidden = true;
  elements.hud.hidden = false;
  world.resize();
  loop.start();
}

function showMenu() {
  loop.stop();
  elements.hud.hidden = true;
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
  if (event.key === 'Escape' && elements.menu.hidden) showMenu();
});

showMenu();
