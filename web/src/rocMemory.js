// Správa paměti pro jádro v Roc: implementace importů roc_alloc, roc_dealloc
// a roc_realloc nad pamětí WebAssembly (viz docs/rozhrani.md).
//
// Alokátor dělí bloky do tříd podle mocnin dvou a uvolněné bloky si drží
// v seznamech pro opětovné použití. Každý blok má 16bajtovou hlavičku
// s indexem třídy, takže dealloc nepotřebuje znát velikost.

const HEADER = 16;
const MIN_CLASS = 4; // nejmenší blok 16 B
const PAGE = 65536;

export function createRocMemory() {
  let memory = null;
  let top = 0; // konec využité části haldy
  const freeLists = [];
  const stats = { allocations: 0, deallocations: 0 };

  function classFor(size) {
    let sizeClass = MIN_CLASS;
    while (1 << sizeClass < size) sizeClass += 1;
    return sizeClass;
  }

  function ensure(end) {
    const missing = end - memory.buffer.byteLength;
    if (missing > 0) memory.grow(Math.ceil(missing / PAGE));
  }

  // Vyhradí oblast mimo haldu Rocu pro data, která zapisuje JS (záznamy)
  function reserve(bytes) {
    const start = Math.ceil(top / 16) * 16;
    top = start + bytes;
    ensure(top);
    return start;
  }

  function alloc(size, alignment) {
    if (alignment > HEADER) throw new Error(`Unsupported alignment ${alignment}`);
    stats.allocations += 1;
    const sizeClass = classFor(size);
    const reused = freeLists[sizeClass]?.pop();
    if (reused !== undefined) return reused;
    const block = Math.ceil(top / 16) * 16;
    const ptr = block + HEADER;
    top = ptr + (1 << sizeClass);
    ensure(top);
    new Uint32Array(memory.buffer, block, 1)[0] = sizeClass;
    return ptr;
  }

  function dealloc(ptr) {
    stats.deallocations += 1;
    const sizeClass = new Uint32Array(memory.buffer, ptr - HEADER, 1)[0];
    (freeLists[sizeClass] ??= []).push(ptr);
  }

  function realloc(ptr, newSize, alignment) {
    const oldClass = new Uint32Array(memory.buffer, ptr - HEADER, 1)[0];
    if (newSize <= 1 << oldClass) return ptr;
    const newPtr = alloc(newSize, alignment);
    new Uint8Array(memory.buffer).copyWithin(newPtr, ptr, ptr + (1 << oldClass));
    dealloc(ptr);
    return newPtr;
  }

  function text(ptr, len) {
    return new TextDecoder().decode(new Uint8Array(memory.buffer, ptr, len));
  }

  return {
    imports: {
      roc_alloc: alloc,
      roc_dealloc: dealloc,
      roc_realloc: realloc,
      roc_dbg: (ptr, len) => console.debug('[roc dbg]', text(ptr, len)),
      roc_expect_failed: (ptr, len) => console.warn('[roc expect failed]', text(ptr, len)),
      roc_crashed: (ptr, len) => {
        throw new Error(`Roc crashed: ${text(ptr, len)}`);
      },
    },
    // Volá se po vytvoření instance; halda začíná za stávající pamětí modulu
    attach(wasmMemory) {
      memory = wasmMemory;
      top = memory.buffer.byteLength;
    },
    reserve,
    stats,
  };
}
