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

// source: Response (nebo Promise<Response>) v prohlížeči, ArrayBuffer/Uint8Array v Node.js
export async function instantiateCore(source) {
  const rocMemory = createRocMemory();
  const imports = { env: rocMemory.imports };
  const { instance } = source instanceof ArrayBuffer || ArrayBuffer.isView(source)
    ? await WebAssembly.instantiate(source, imports)
    : await WebAssembly.instantiateStreaming(source, imports);
  const {
    memory, roc_step: rocStep, roc_car_spec: rocCarSpec, roc_wheel_angles: rocWheelAngles,
  } = instance.exports;
  rocMemory.attach(memory);

  // Pracovní oblast pro záznamy předávané přes hranici
  const statePtr = rocMemory.reserve(64);
  const controlsPtr = rocMemory.reserve(64);
  const outPtr = rocMemory.reserve(64);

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
    // Natočení levého a pravého předního kola (Ackermann)
    wheelAngles(steer) {
      rocWheelAngles(outPtr, steer);
      return read(outPtr, WHEEL_ANGLES);
    },
    memoryStats: rocMemory.stats,
  };
}
