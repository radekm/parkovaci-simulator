# Rozhraní mezi jádrem (Roc) a JavaScriptem

Stav: **fáze 2** – model auta. Ve fázi 4 přibudou mise a kolize.

## Sestavení

```sh
npm run build:core            # vyžaduje Roc 0.1.0 v PATH
npm test                      # testy v Roc + kouřový test WASM v Node.js
```

Skript `scripts/build-core.sh` vytvoří prázdný relokovatelný WASM objekt `platform/targets/wasm32/host.wasm` a zavolá `roc build --target=wasm32`. Výsledek je `web/public/core.wasm`.

## Platforma

Vlastní minimální platforma v `platform/main.roc`. Hostitel neobsahuje žádný kód – roli hostitele hraje JavaScript (`web/src/core.js` a `web/src/rocMemory.js`), stejný v prohlížeči i v Node.js.

### Exporty modulu

| Export | Roc | Popis |
|---|---|---|
| `roc_step(outPtr, statePtr, controlsPtr)` | `step! : CarState, Controls => CarState` | jeden krok simulace |
| `roc_car_spec(outPtr, unused)` | `car_spec! : U32 => CarSpec` | rozměry a parametry auta hráče |
| `memory` | | lineární paměť |

`roc_car_spec` má nevýznamný argument `U32`, protože WASM ABI Rocu neumí předat prázdný záznam `{}`.

### Importy (`env`)

`roc_alloc(size, align)`, `roc_dealloc(ptr, align)`, `roc_realloc(ptr, newSize, align)`, případně `roc_crashed(ptr, len)`, `roc_dbg(ptr, len)`, `roc_expect_failed(ptr, len)`. Implementuje je `web/src/rocMemory.js` (alokátor s třídami velikostí po mocninách dvou a 16bajtovou hlavičkou). Kouřový test hlídá, že počet alokací a uvolnění je stejný.

## Volací konvence (WebAssembly C ABI)

- Skaláry (`F64`, `U32`, …) se předávají přímo.
- Záznamy s více poli se předávají **ukazatelem** do paměti WASM.
- Návratová hodnota typu záznam se zapisuje na adresu, kterou volající předá jako **první argument**.

## Rozložení záznamů v paměti

Roc řadí pole záznamu podle zarovnání (větší první) a v rámci stejného zarovnání **abecedně**. Všechna pole jsou `F64` (8 B), takže pořadí je čistě abecední. `core.js` ho počítá funkcí `recordLayout`.

| `CarState` | posun |
|---|---|
| `heading` | 0 |
| `speed` | 8 |
| `steer` | 16 |
| `x` | 24 |
| `y` | 32 |

`x`, `y` je **střed zadní nápravy** (m), `heading` směr auta (rad), `speed` rychlost (m/s, záporná = couvání), `steer` natočení předních kol (rad, kladné = doleva).

| `Controls` | posun |
|---|---|
| `brake` | 0 |
| `dt` | 8 |
| `steer_input` | 16 |
| `throttle` | 24 |

`throttle` ∈ {−1, 0, 1}, `steer_input` ∈ {−1, 0, 1} (kladné = doleva), `brake` ∈ {0, 1}, `dt` v sekundách.

| `CarSpec` | posun |
|---|---|
| `length` | 0 |
| `max_steer` | 8 |
| `rear_overhang` | 16 |
| `steering_ratio` | 24 |
| `track` | 32 |
| `wheelbase` | 40 |
| `width` | 48 |

## Pracovní paměť pro JS

Záznamy předávané do jádra zapisuje JS do oblasti, kterou si vyhradí přes `rocMemory.reserve` (mimo haldu Rocu). Po každém `memory.grow` je třeba znovu vytvořit typovaná pole nad `memory.buffer`.

## Zjištění o Roc 0.1.0

- Cíl `wasm32` funguje bez dalších nástrojů (Zig ani jiný překladač není potřeba).
- Goniometrické funkce: `F64.cos(x)`, `F64.tan(x)`, `F64.atan(x)` atd., konstanta `F64.pi` (`Num.cos` neexistuje).
- Modul je „typový“: soubor `Car.roc` definuje typ `Car`, veřejné funkce jsou jeho přidružené položky (`Car :: [].{ … }`).
- Parametr funkce nelze rozložit na část záznamu (`|{ a, b }|` vyžaduje všechna pole).
- `roc test core/Car.roc` spouští `expect`.
