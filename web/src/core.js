// Obálka nad jádrem v Roc (WebAssembly). Funguje v prohlížeči i v Node.js.
// Rozložení záznamů v paměti je popsané v docs/rozhrani.md.

import { createRocMemory } from './rocMemory.js';

// Roc řadí pole záznamu podle zarovnání a pak abecedně. Všechna naše pole
// jsou F64, takže stačí abecední pořadí.
function recordLayout(fields) {
  return [...fields].sort();
}

const CAR_STATE = recordLayout(['x', 'y', 'heading', 'speed', 'steer', 'distance']);
const WHEEL_ANGLES = recordLayout(['left', 'right']);
const CONTROLS = recordLayout(['throttle', 'steer_input', 'brake', 'dt']);
const CAR_SPEC = recordLayout([
  'length', 'width', 'wheelbase', 'rear_overhang', 'track', 'max_steer', 'steering_ratio',
]);
const MISSION_INFO = recordLayout([
  'start_x', 'start_y', 'start_heading',
  'target_x', 'target_y', 'target_heading', 'target_length', 'target_width',
  'feature_count',
]);
const FEATURE_INFO = recordLayout(['kind', 'model', 'color', 'x', 'y', 'heading', 'length', 'width', 'height']);
const GAME_STATE = recordLayout([
  'x', 'y', 'heading', 'speed', 'steer', 'distance', 'parked_time', 'status', 'obstacle',
]);

// Číselné kódy z jádra (docs/rozhrani.md) převedené na názvy
export const FEATURE_KINDS = ['parkedCar', 'wall', 'pillar', 'highCurb', 'lowCurb', 'line', 'sidewalk', 'grass', 'ceiling'];
export const CAR_MODELS = ['skodaRapid', 'vwJetta', 'hyundaiIx25', 'citroenC4'];
export const GAME_STATUSES = ['running', 'parked', 'crashed'];
export const OBSTACLES = ['car', 'wall', 'pillar', 'highCurb'];

// source: Response (nebo Promise<Response>) v prohlížeči, ArrayBuffer/Uint8Array v Node.js
export async function instantiateCore(source) {
  const rocMemory = createRocMemory();
  const imports = { env: rocMemory.imports };
  const { instance } = source instanceof ArrayBuffer || ArrayBuffer.isView(source)
    ? await WebAssembly.instantiate(source, imports)
    : await WebAssembly.instantiateStreaming(source, imports);
  const {
    memory,
    roc_step: rocStep,
    roc_car_spec: rocCarSpec,
    roc_wheel_angles: rocWheelAngles,
    roc_mission_count: rocMissionCount,
    roc_mission_info: rocMissionInfo,
    roc_mission_feature: rocMissionFeature,
    roc_game_start: rocGameStart,
    roc_game_step: rocGameStep,
  } = instance.exports;
  rocMemory.attach(memory);

  // Pracovní oblast pro záznamy předávané přes hranici
  const statePtr = rocMemory.reserve(128);
  const controlsPtr = rocMemory.reserve(64);
  const outPtr = rocMemory.reserve(128);

  // Typovaná pole se musí vytvářet znovu, protože memory.grow mění buffer
  const f64 = (ptr, count) => new Float64Array(memory.buffer, ptr, count);

  function write(ptr, fields, record) {
    const view = f64(ptr, fields.length);
    fields.forEach((name, i) => {
      if (typeof record[name] !== 'number') throw new Error(`Missing field ${name}`);
      view[i] = record[name];
    });
  }

  function read(ptr, fields) {
    const view = f64(ptr, fields.length);
    return Object.fromEntries(fields.map((name, i) => [name, view[i]]));
  }

  rocCarSpec(outPtr, 0);
  const carSpec = read(outPtr, CAR_SPEC);

  // Popis všech misí se načte jednou při startu
  const missions = [];
  const missionCount = rocMissionCount(0);
  for (let index = 0; index < missionCount; index++) {
    rocMissionInfo(outPtr, index);
    const info = read(outPtr, MISSION_INFO);
    const features = [];
    for (let i = 0; i < info.feature_count; i++) {
      rocMissionFeature(outPtr, index, i);
      const f = read(outPtr, FEATURE_INFO);
      features.push({
        kind: FEATURE_KINDS[f.kind],
        model: f.model >= 0 ? CAR_MODELS[f.model] : null,
        color: f.color,
        rect: { x: f.x, y: f.y, heading: f.heading, length: f.length, width: f.width },
        height: f.height,
      });
    }
    missions.push({
      start: { x: info.start_x, y: info.start_y, heading: info.start_heading },
      target: {
        x: info.target_x,
        y: info.target_y,
        heading: info.target_heading,
        length: info.target_length,
        width: info.target_width,
      },
      features,
    });
  }

  // Stav mise z jádra: auto + doba stání v cíli + stav (running/parked/crashed)
  function readGame(ptr) {
    const raw = read(ptr, GAME_STATE);
    return {
      ...raw,
      status: GAME_STATUSES[raw.status],
      obstacle: raw.obstacle >= 0 ? OBSTACLES[raw.obstacle] : null,
    };
  }

  function writeGame(ptr, state) {
    write(ptr, GAME_STATE, {
      ...state,
      status: GAME_STATUSES.indexOf(state.status),
      obstacle: state.obstacle ? OBSTACLES.indexOf(state.obstacle) : -1,
    });
  }

  return {
    // Rozměry a parametry auta hráče
    carSpec,
    // Jeden krok simulace: (stav auta, ovládání) -> nový stav auta
    step(state, controls) {
      write(statePtr, CAR_STATE, state);
      write(controlsPtr, CONTROLS, controls);
      rocStep(outPtr, statePtr, controlsPtr);
      return read(outPtr, CAR_STATE);
    },
    // Mise: [{ start, target, features }], geometrie pochází z jádra
    missions,
    // Začátek mise s daným indexem
    startGame(missionIndex) {
      rocGameStart(outPtr, missionIndex);
      return readGame(outPtr);
    },
    // Jeden krok mise: (index mise, stav mise, ovládání) -> nový stav mise
    stepGame(missionIndex, state, controls) {
      writeGame(statePtr, state);
      write(controlsPtr, CONTROLS, controls);
      rocGameStep(outPtr, missionIndex, statePtr, controlsPtr);
      return readGame(outPtr);
    },
    // Natočení levého a pravého předního kola (Ackermann)
    wheelAngles(steer) {
      rocWheelAngles(outPtr, steer);
      return read(outPtr, WHEEL_ANGLES);
    },
    memoryStats: rocMemory.stats,
  };
}
