# Rozhraní mezi jádrem (Roc) a JavaScriptem

Stav: **prototyp z fáze 0**. Ve fázi 2 se rozšíří o skutečný model auta, ve fázi 4 o mise.

## Sestavení

```sh
./scripts/build-core.sh       # vyžaduje Roc 0.1.0 v PATH
node tools/smoke-test.mjs     # ověří, že web/public/core.wasm funguje
```

Skript vytvoří prázdný relokovatelný WASM objekt `platform/targets/wasm32/host.wasm` a zavolá `roc build --target=wasm32`. Výsledek je `web/public/core.wasm` (~11 kB).

## Platforma

Vlastní minimální platforma v `platform/main.roc`. Hostitel neobsahuje žádný kód – roli hostitele hraje JavaScript v prohlížeči.

- **Exporty modulu:** `memory`, `roc_step` (a interní globály `__stack_pointer`, `__stack_low`, `__stack_high`).
- **Importy (`env`):** dokud jádro nealokuje na haldě, jen `roc_crashed(ptr, len)` (text chyby v UTF-8).
  Jakmile jádro začne používat seznamy nebo řetězce předávané přes hranici, přibudou `roc_alloc(size, align)`, `roc_dealloc(ptr, align)` a `roc_realloc(ptr, newSize, align)`, které musí implementovat JS.

## Volací konvence (WebAssembly C ABI)

- Skaláry (`F64`, `I32`, …) se předávají přímo.
- Záznamy s více poli se předávají **ukazatelem** do paměti WASM.
- Návratová hodnota typu záznam se zapisuje na adresu, kterou volající předá jako **první argument**.

Proto má `step! : Car, Input => Car` v JS podobu:

```js
roc_step(outPtr, carPtr, inputPtr);   // nic nevrací, výsledek je na outPtr
```

## Rozložení záznamů v paměti

Roc řadí pole záznamu podle zarovnání (větší první) a v rámci stejného zarovnání **abecedně**. Všechna pole jsou nyní `F64` (8 B), takže pořadí je čistě abecední:

| `Car` (40 B) | posun |
|---|---|
| `heading` | 0 |
| `speed` | 8 |
| `steer` | 16 |
| `x` | 24 |
| `y` | 32 |

| `Input` (32 B) | posun |
|---|---|
| `brake` | 0 |
| `dt` | 8 |
| `steer_input` | 16 |
| `throttle` | 24 |

Ověřeno pokusem: záznam s poli `F64` a jedním `I32` měl `I32` až za všemi `F64`.

## Pracovní paměť pro JS

JS si po načtení modulu zvětší paměť o jednu stránku (`memory.grow(1)`, 64 KiB) a záznamy zapisuje tam. Roc do této oblasti nesahá, dokud nepoužívá haldu. Po každém `memory.grow` je třeba znovu vytvořit typovaná pole nad `memory.buffer`.

## Zjištění o Roc 0.1.0

- Cíl `wasm32` funguje bez dalších nástrojů (Zig ani jiný překladač není potřeba).
- Goniometrické funkce: `F64.cos(x)`, `F64.sin(x)` atd. (`Num.cos` neexistuje).
- `roc test Soubor.roc` spouští `expect`. Hlavička `module [...]` funguje, ale překladač doporučuje nový styl: soubor definuje typ se stejným jménem jako soubor.
