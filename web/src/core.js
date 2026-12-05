// Načtení jádra v Roc (WebAssembly) a obálka nad jeho funkcemi.
// Rozložení záznamů v paměti je popsané v docs/rozhrani.md.

// core.wasm leží ve web/public/, Vite ho kopíruje beze změny
const coreUrl = `${import.meta.env.BASE_URL}core.wasm`;

// Posuny polí záznamu Car (v počtu F64)
const CAR_FIELDS = ['heading', 'speed', 'steer', 'x', 'y'];
// Posuny polí záznamu Input (v počtu F64)
const INPUT_FIELDS = ['brake', 'dt', 'steer_input', 'throttle'];

export async function loadCore() {
  let memory;
  const imports = {
    env: {
      roc_crashed(ptr, len) {
        const text = new TextDecoder().decode(new Uint8Array(memory.buffer, ptr, len));
        throw new Error(`Roc crashed: ${text}`);
      },
    },
  };
  const response = await fetch(coreUrl);
  const { instance } = await WebAssembly.instantiateStreaming(response, imports);
  memory = instance.exports.memory;
  const rocStep = instance.exports.roc_step;

  // Pracovní oblast pro JS: nová stránka paměti, kam Roc nesahá.
  const base = memory.grow(1) * 65536;
  const carPtr = base;
  const inputPtr = base + 64;
  const outPtr = base + 128;

  // Typovaná pole se musí vytvářet znovu, protože memory.grow mění buffer.
  const f64 = (ptr, count) => new Float64Array(memory.buffer, ptr, count);

  function writeRecord(ptr, fields, record) {
    const view = f64(ptr, fields.length);
    fields.forEach((name, i) => { view[i] = record[name]; });
  }

  function readRecord(ptr, fields) {
    const view = f64(ptr, fields.length);
    return Object.fromEntries(fields.map((name, i) => [name, view[i]]));
  }

  return {
    // Jeden krok simulace: (stav auta, vstup) -> nový stav auta
    step(car, input) {
      writeRecord(carPtr, CAR_FIELDS, car);
      writeRecord(inputPtr, INPUT_FIELDS, input);
      rocStep(outPtr, carPtr, inputPtr);
      return readRecord(outPtr, CAR_FIELDS);
    },
  };
}
