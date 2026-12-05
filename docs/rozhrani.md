# Rozhraní mezi jádrem (Roc) a JavaScriptem

Stav: **fáze 4** – model auta, mise, kolize a vyhodnocení výsledku.

## Sestavení

```sh
npm run build:core            # vyžaduje Roc 0.1.0 v PATH
npm test                      # testy všech modulů v Roc + kouřový test WASM v Node.js
```

Skript `scripts/build-core.sh` vytvoří prázdný relokovatelný WASM objekt `platform/targets/wasm32/host.wasm` a zavolá `roc build --target=wasm32`. Výsledek je `web/public/core.wasm`.

## Platforma

Vlastní minimální platforma v `platform/main.roc`. Hostitel neobsahuje žádný kód – roli hostitele hraje JavaScript (`web/src/core.js` a `web/src/rocMemory.js`), stejný v prohlížeči i v Node.js.

### Exporty modulu

| Export | Roc | Popis |
|---|---|---|
| `roc_car_spec(outPtr, unused)` | `car_spec! : U32 => CarSpec` | rozměry a parametry auta hráče |
| `roc_wheel_angles(outPtr, steer)` | `wheel_angles! : F64 => WheelAngles` | natočení předních kol (Ackermann) |
| `roc_mission_count(unused)` | `mission_count! : U32 => U32` | počet misí (vrací se přímo) |
| `roc_mission_info(outPtr, mission)` | `mission_info! : U32 => MissionInfo` | start, cíl a počet prvků scény |
| `roc_mission_feature(outPtr, mission, i)` | `mission_feature! : U32, U32 => FeatureInfo` | i-tý prvek scény |
| `roc_game_start(outPtr, mission)` | `game_start! : U32 => GameState` | stav na začátku mise |
| `roc_game_step(outPtr, mission, statePtr, controlsPtr)` | `game_step! : U32, GameState, Controls => GameState` | jeden krok mise (pohyb, kolize, vyhodnocení) |
| `roc_step(outPtr, statePtr, controlsPtr)` | `step! : CarState, Controls => CarState` | jeden krok samotného auta bez mise (nástroje v `tools/`) |
| `memory` | | lineární paměť |

`roc_car_spec` a `roc_mission_count` mají nevýznamný argument `U32`, protože WASM ABI Rocu neumí předat prázdný záznam `{}`. Index mise je `U32` (0 = první mise); neplatný index dá prázdnou scénu.

JS si popis všech misí přečte jednou při startu (`core.missions`). Během hry volá jen `roc_game_step`. Mise ani stav nežijí v paměti Rocu: stav mise drží JS a při každém kroku ho předá jádru, které vrátí nový. Konstantní seznamy misí Roc nealokuje, takže za běhu nevzniká žádná alokace.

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

Další záznamy (pořadí polí je opět abecední, každé pole 8 B):

| Záznam | Pole |
|---|---|
| `WheelAngles` | `left`, `right` |
| `MissionInfo` | `feature_count`, `start_heading`, `start_x`, `start_y`, `target_heading`, `target_length`, `target_width`, `target_x`, `target_y` |
| `FeatureInfo` | `color`, `heading`, `height`, `kind`, `length`, `model`, `width`, `x`, `y` |
| `GameState` | `distance`, `heading`, `obstacle`, `parked_time`, `speed`, `status`, `steer`, `x`, `y` |

### Prvky scény a cíl

Každý prvek scény i cíl je **natočený obdélník**: střed (`x`, `y`), natočení `heading` (rad) a rozměry. `length` se měří ve směru `heading`, `width` kolmo na něj. U cíle je `heading` osa místa; auto musí stát rovnoběžně s ní (±10°, čelem dovnitř i ven). `height` je výška prvku nad zemí pro vykreslení (u aut výška karoserie).

| `kind` | Druh | Překážka |
|---|---|---|
| 0 | zaparkované auto (`ParkedCar`) | ano |
| 1 | zeď (`Wall`) | ano |
| 2 | sloup (`Pillar`) | ano |
| 3 | vysoký obrubník (`HighCurb`) | ano |
| 4 | nízký obrubník (`LowCurb`) | ne |
| 5 | vodorovné značení (`Line`) | ne |
| 6 | chodník (`Sidewalk`) | ne (je za vysokým obrubníkem) |
| 7 | tráva (`Grass`) | ne |
| 8 | strop garáže (`Ceiling`) | ne; `height` je výška spodní hrany stropu |

U zaparkovaného auta je `model` 0 = Škoda Rapid, 1 = VW Jetta, 2 = Hyundai ix25, 3 = Citroën C4 a `color` je barva laku jako číslo `0xRRGGBB`. U ostatních prvků je `model` −1 a `color` 0.

### Stav mise

`GameState` obsahuje stav auta (stejná pole jako `CarState`) a navíc:

| Pole | Význam |
|---|---|
| `parked_time` | jak dlouho (s) v kuse platí podmínky zaparkování; při 1 s mise končí úspěchem |
| `status` | 0 = probíhá, 1 = zaparkováno (úspěch), 2 = náraz (selhání) |
| `obstacle` | do čeho auto narazilo: 0 = auto, 1 = zeď, 2 = sloup, 3 = vysoký obrubník; jinak −1 |

Po skončení mise (`status` ≠ 0) jádro stav už nemění. Při nárazu zůstane auto v poslední poloze před nárazem a stojí.

## Pracovní paměť pro JS

Záznamy předávané do jádra zapisuje JS do oblasti, kterou si vyhradí přes `rocMemory.reserve` (mimo haldu Rocu). Po každém `memory.grow` je třeba znovu vytvořit typovaná pole nad `memory.buffer`.

## Zjištění o Roc 0.1.0

- Cíl `wasm32` funguje bez dalších nástrojů (Zig ani jiný překladač není potřeba).
- Goniometrické funkce: `F64.cos(x)`, `F64.tan(x)`, `F64.atan(x)` atd., konstanta `F64.pi` (`Num.cos` neexistuje).
- Modul je „typový“: soubor `Car.roc` definuje typ `Car`, veřejné funkce jsou jeho přidružené položky (`Car :: [].{ … }`).
- Parametr funkce nelze rozložit na část záznamu (`|{ a, b }|` vyžaduje všechna pole).
- `roc test core/X.roc` spouští `expect` v modulu i v modulech, které importuje. `scripts/test-core.sh` projde všechny moduly.
- Typy, které mají být vidět z jiných modulů, musí být definované uvnitř bloku modulu (`Car :: [].{ State : … }`); odkazuje se na ně `Car.State`.
- Jména nesmí stínit jiná jména v rozsahu (lokální proměnná se nesmí jmenovat stejně jako funkce modulu).
- `match` umí podmínky (`Blocks(x) if … => …`), smyčka `for item in list { … }` a `var $x` s `while` fungují i v čistých funkcích.
- Funkce s více skalárními argumenty (`U32, U32`) i kombinace skaláru a ukazatelů na záznamy fungují ve WASM bez úprav.
