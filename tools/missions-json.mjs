// Vypíše popis všech misí z jádra jako JSON (pro tools/plot-missions.py).
// Použití: node tools/missions-json.mjs > /tmp/missions.json
import fs from 'node:fs';
import { instantiateCore } from '../web/src/core.js';

const core = await instantiateCore(fs.readFileSync(new URL('../web/public/core.wasm', import.meta.url)));
process.stdout.write(JSON.stringify({ spec: core.carSpec, missions: core.missions }));
