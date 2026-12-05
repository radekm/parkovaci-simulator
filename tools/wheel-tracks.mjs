// Nasimuluje ukázkový manévr jádrem v Roc a uloží stopy kol do JSON.
// Použití: node tools/wheel-tracks.mjs > /tmp/trace.json
//          python3 tools/plot-wheel-tracks.py /tmp/trace.json docs/img/stopy-kol.png
import fs from 'node:fs';
import { instantiateCore } from '../web/src/core.js';

const core = await instantiateCore(fs.readFileSync(new URL('../web/public/core.wasm', import.meta.url)));
const dt = 1 / 60;
let state = { x: 0, y: 0, heading: 0, speed: 0, steer: 0, distance: 0 };
const rows = [];

function phase(steps, controls, tag) {
  for (let i = 0; i < steps; i++) {
    state = core.step(state, { ...controls, dt });
    rows.push([tag, state.x, state.y, state.heading, state.steer, state.speed]);
  }
}

// Rozjezd rovně, za jízdy plný rejd doleva, zastavit, couvat s plným rejdem doprava
phase(120, { throttle: 1, steer_input: 0, brake: 0 }, 'A');
phase(330, { throttle: 1, steer_input: 1, brake: 0 }, 'A');
phase(60, { throttle: 0, steer_input: 0, brake: 1 }, 'B');
phase(400, { throttle: -1, steer_input: -1, brake: 0 }, 'C');

process.stdout.write(JSON.stringify({ spec: core.carSpec, rows }));
