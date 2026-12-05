// Kouřový test: načte web/public/core.wasm v Node.js a zavolá jeden krok simulace.
// Spuštění: node tools/smoke-test.mjs
import fs from 'node:fs';
import assert from 'node:assert/strict';

const bytes = fs.readFileSync(new URL('../web/public/core.wasm', import.meta.url));
const { instance } = await WebAssembly.instantiate(bytes, {
  env: {
    roc_crashed(ptr, len) {
      const text = new TextDecoder().decode(new Uint8Array(memory.buffer, ptr, len));
      throw new Error(`Roc crashed: ${text}`);
    },
  },
});
const { memory, roc_step } = instance.exports;

// Pracovní oblast pro JS: jedna nová stránka paměti (64 KiB), kam Roc nesahá.
const base = memory.grow(1) * 65536;
const carPtr = base;
const inputPtr = base + 64;
const outPtr = base + 128;

// Pořadí polí odpovídá docs/rozhrani.md (abecedně).
const car = new Float64Array(memory.buffer, carPtr, 5);
car.set([0 /* heading */, 1 /* speed */, 0 /* steer */, 0 /* x */, 0 /* y */]);
const input = new Float64Array(memory.buffer, inputPtr, 4);
input.set([0 /* brake */, 0.5 /* dt */, 0 /* steer_input */, 2 /* throttle */]);

roc_step(outPtr, carPtr, inputPtr);

const [heading, speed, steer, x, y] = new Float64Array(memory.buffer, outPtr, 5);
assert.equal(heading, 0);
assert.equal(speed, 2);
assert.equal(x, 1);
assert.equal(y, 0);
assert.equal(steer, 0);
console.log('OK', { heading, speed, steer, x, y });
