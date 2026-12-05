// Kouřový test: načte web/public/core.wasm v Node.js přes stejnou obálku,
// jakou používá prohlížeč, a ověří základní chování auta.
// Spuštění: node tools/smoke-test.mjs
import fs from 'node:fs';
import assert from 'node:assert/strict';
import { instantiateCore } from '../web/src/core.js';

const bytes = fs.readFileSync(new URL('../web/public/core.wasm', import.meta.url));
const core = await instantiateCore(bytes);

// Rozměry auta přišly z jádra
assert.equal(core.carSpec.length, 4.26);
assert.equal(core.carSpec.wheelbase, 2.61);
assert.ok(Math.abs(core.carSpec.max_steer - (34 * Math.PI) / 180) < 1e-12);

const dt = 1 / 60;
let state = { x: 0, y: 0, heading: 0, speed: 0, steer: 0, distance: 0 };

// 5 s plynu rovně: auto jede po ose x maximálně 8 km/h
for (let i = 0; i < 300; i++) state = core.step(state, { throttle: 1, steer_input: 0, brake: 0, dt });
assert.ok(Math.abs(state.speed - 8 / 3.6) < 1e-9, `speed ${state.speed}`);
assert.ok(state.x > 5 && Math.abs(state.y) < 1e-9);
assert.ok(Math.abs(state.distance - state.x) < 1e-9);

// Natočení doleva a jízda: auto zatáčí doleva (heading roste, y roste)
for (let i = 0; i < 120; i++) state = core.step(state, { throttle: 1, steer_input: 1, brake: 0, dt });
assert.ok(state.heading > 0 && state.y > 0 && state.steer > 0);

// Brzda zastaví
for (let i = 0; i < 60; i++) state = core.step(state, { throttle: 0, steer_input: 0, brake: 1, dt });
assert.equal(state.speed, 0);

// Ackermann: při zatáčení doleva je levé kolo natočené víc než pravé
const angles = core.wheelAngles(0.3);
assert.ok(angles.left > 0.3 && angles.right < 0.3 && angles.right > 0);

// Mise: pět misí s cílem a prvky scény z jádra
assert.equal(core.missions.length, 5);
for (const mission of core.missions) {
  assert.ok(mission.features.length > 0);
  assert.ok(mission.target.length > core.carSpec.length && mission.target.width > core.carSpec.width);
  for (const feature of mission.features) {
    assert.ok(feature.kind, `unknown feature kind in ${JSON.stringify(feature)}`);
    if (feature.kind === 'parkedCar') assert.ok(feature.model && feature.color > 0);
  }
}

// Start mise: auto stojí na startu, mise běží
let game = core.startGame(2);
assert.deepEqual({ x: game.x, y: game.y, heading: game.heading }, core.missions[2].start);
assert.equal(game.status, 'running');
assert.equal(game.obstacle, null);

// Kolmé stání: rovně a pak plný rejd doleva vede do řady aut → náraz do auta
const forward = { throttle: 1, steer_input: 0, brake: 0, dt };
for (let i = 0; i < 200; i++) game = core.stepGame(2, game, forward);
for (let i = 0; i < 600 && game.status === 'running'; i++) game = core.stepGame(2, game, { ...forward, steer_input: 1 });
assert.equal(game.status, 'crashed');
assert.equal(game.obstacle, 'car');
assert.equal(game.speed, 0);
// Po nárazu se stav už nemění
assert.deepEqual(core.stepGame(2, game, forward), game);

// Paměť: každá alokace Rocu je zase uvolněna (žádný únik za běhu)
const { allocations, deallocations } = core.memoryStats;
assert.equal(allocations, deallocations, `allocations ${allocations}, deallocations ${deallocations}`);

console.log('OK', { state, memory: core.memoryStats });
