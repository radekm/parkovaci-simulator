# Plán: Parkovací simulátor

Parkovací simulátor běžící v prohlížeči. Jádro (auto, fyzika, kolize, mise) je napsané v Roc 0.1 a zkompilované do WebAssembly, vizualizace používá Three.js.

## 1. Zadání

### Průběh hry

1. Po spuštění se zobrazí **nabídka misí**.
2. Uživatel vybere misi a zobrazí se **pět pohledů** na jednu scénu:
   - levé zrcátko,
   - vnitřní (prostřední) zrcátko,
   - pravé zrcátko,
   - pohled předním sklem,
   - pohled shora na celou situaci.
3. Uživatel řídí auto, dokud misi nesplní nebo s autem do něčeho nenarazí.
4. Po úspěchu či selhání se zobrazí výsledek a návrat do nabídky.
5. **Esc** kdykoli ukončí misi a vrátí do nabídky.

### Ovládání

| Klávesa | Funkce |
|---|---|
| ← / → | otáčení volantem; volant **zůstane natočený** i po puštění klávesy |
| ↑ | jízda dopředu, auto mírně zrychluje až na nízkou rychlost („pomalá jednička“) |
| ↓ | jízda dozadu (couvání), obdobně pomalá |
| mezerník | brzda |
| Q / E | rozhlížení – řidič otočí hlavu doleva / doprava (jen pohled předním sklem) |
| V | přepnutí pohledu v rohu: shora, zezadu zleva, zezadu zprava, skrytý |
| + / − | přiblížení / oddálení pohledu v rohu |
| Esc | návrat do nabídky |

Navržené hodnoty (doladí se hraním):

- maximální rychlost vpřed cca **8 km/h**, vzad cca **6 km/h**,
- zrychlení cca **0,8 m/s²** (k max. rychlosti za ~3 s),
- bez plynu auto zpomaluje (1,5 m/s², zastaví z max. rychlosti za ~1,5 s), brzda zastaví z max. rychlosti za ~0,5 s,
- šipka proti směru jízdy (↓ při jízdě vpřed, ↑ při couvání) auto nejdřív zabrzdí a teprve po zastavení se rozjede opačným směrem,
- maximální rejd předních kol cca **35°**, otočení z dorazu na doraz cca 2 s.

### Selhání mise

Kontakt karoserie auta s překážkou:

- jiná auta, zdi, sloupy,
- **vysoký obrubník** při rychlosti nad 3 km/h. Pomalejší náraz do obrubníku nevadí – auto jen zastaví.

Překážkou **není** nízký (pojezdový) obrubník ani vodorovné značení (čáry).

### Úspěch mise

Současně platí po dobu **1 sekundy**:

- celý obrys auta leží uvnitř vyznačeného obdélníku,
- auto stojí (rychlost téměř 0),
- odchylka natočení auta od osy místa je nejvýše **±10°**; nezáleží na tom, zda auto stojí čelem dovnitř, nebo ven (jak zaparkuje, je na uživateli).

Bez časového limitu, bez bodování.

### Mise

1. **Podélné stání vpravo** – mezi dvěma auty u pravého okraje (vysoký obrubník).
2. **Podélné stání vlevo** – totéž u levého okraje (např. jednosměrka).
3. **Kolmé stání** – místo v řadě mezi auty, dostatek prostoru před řadou.
4. **Šikmé stání** – místa pod úhlem ~45–60°, vjíždí se dopředu.
5. **Kolmé stání v úzkém prostoru** – místo mezi auty, před řadou je málo místa (protější řada aut nebo zeď). Mise je navržená na couvání, které nejde na jeden zátah; směr zaparkování ale není vynucený.

## 2. Architektura

```
Klávesnice ──► JS (web/) ──vstup──► Roc jádro (core/, WASM)
                  ▲                        │
                  └──── stav auta, stav ◄──┘
                        mise, události
JS ──► Three.js: 1 scéna, 5 kamer, 1 renderer (výřezy plátna)
```

### Jádro v Roc (`core/`)

- `Vec2` – 2D vektory a transformace.
- `Car` – kinematický „bicycle“ model s Ackermannovým řízením (při parkovacích rychlostech stačí, smyk pneumatik se neřeší). Stav: poloha, natočení, rychlost, úhel volantu. Rozměry vycházejí z běžného auta nižší střední třídy (~4,3 × 1,8 m, rozvor ~2,6 m).
- `Collision` – test průniku tvarů na rovině země (SAT). Překážky jsou obdélníky, auta obdélníky se seříznutými rohy (zaoblené rohy karoserie). Při max. rychlosti ~2,2 m/s a kroku 1/60 s se auto posune o méně než 4 cm, takže průlet překážkou nehrozí.
- `Mission` – popis mise: start auta, překážky, cílový obdélník, povolené natočení.
- `Missions` – konkrétních pět misí.
- `Game` – hlavní funkce `step : State, Input, dt -> State` a vyhodnocení výsledku (`Running`, `Crashed`, `Parked`).

### Hostitel a rozhraní (`platform/`, `web/src/core.js`)

- Roc se kompiluje pro `wasm32`. JS načte `.wasm` a volá exportované funkce, např. `init(missionIndex)`, `step(inputBits)` a funkce na čtení stavu.
- Data se předávají jako ploché pole čísel v paměti WASM. Formát je popsán v `docs/rozhrani.md`.
- Popis mise (překážky, cílový obdélník) si JS přečte z jádra při startu mise a podle něj postaví scénu.

### Vizualizace (`web/`)

- **Vite** jako vývojový server a bundler, **Three.js** z npm, čistý JavaScript (ES moduly).
- Jeden `WebGLRenderer`, pět kamer, každá se kreslí do svého výřezu (`setViewport` + `setScissor`).
- Rozložení obrazovky:
  ```
  ┌──────────┬────────────┬──────────┐
  │ L zrcátko│ vnitřní zr.│ P zrcátko│
  ├──────────┴────────────┴──────────┤
  │                       ┌────────┐ │
  │   pohled předním sklem│ shora  │ │
  │                       └────────┘ │
  └──────────────────────────────────┘
  ```
- Zrcátka: kamera umístěná v místě zrcátka a otočená dozadu. Obraz se vodorovně převrátí (render do textury a zobrazení zrcadleně), aby odpovídal skutečnému zrcadlu.
- Pohled předním sklem z místa řidiče, v popředí částečně vidět palubní deska a kapota.
- 3D modely aut ve formátu glTF (`.glb`) ze Sketchfabu, v `web/assets/models/`. Zdroje a licence jsou v `web/assets/LICENSES.md`. Kolizní obdélník určuje Roc, model se na něj škáluje.
- Hráč řídí **Citroën C4 v khaki zelené** (výchozí odstín `#6b6a3d`, doladí se při finálním osvětlení). Lak tvoří materiály `PEINTURE_C4_BLEU`, `PEINTURE_C4_B1` a `PEINTURE_C4_gris`.
- Zaparkovaná auta okolo: Škoda Rapid, VW Jetta GLI, Hyundai ix25 a další C4 v různých barvách.
- Malý HUD: rychlost, směr jízdy (D/R), ukazatel natočení volantu.

### Nasazení

- Hra poběží na **GitHub Pages** (`https://radekm.github.io/parkovaci-simulator/`).
- GitHub Actions při každém pushi do `master` sestaví Roc jádro do WASM a web pomocí Vite a výsledek nasadí na Pages. Vite proto používá `base: '/parkovaci-simulator/'`.

### Struktura repozitáře

```
AGENTS.md        pravidla
PLAN.md          tento plán
README.md        jak projekt sestavit a spustit
core/            Roc jádro + testy
platform/        Roc platforma a hostitel pro WASM
web/             index.html, src/*.js, assets/
docs/            dokumentace (česky), mj. rozhrani.md
.github/         workflow pro sestavení a nasazení na GitHub Pages
```

## 3. Postup (fáze)

### Fáze 0 – Ověření technologie (nejvyšší riziko)
- [x] Nainstalovat Roc 0.1.0, zjistit, jak v této verzi funguje cíl `wasm32` a platformy.
- [x] Minimální prototyp: funkce v Roc (např. `step` posouvající bod), zkompilovaná do WASM, volaná z JS v prohlížeči.
- [x] Rozhodnout tvar platformy/hostitele a zapsat ho do `docs/rozhrani.md`.
- [ ] **Kontrolní bod s autorem** – pokud cesta Roc → WASM nefunguje, probrat alternativy.

### Fáze 1 – Kostra webu
- [x] Vite + Three.js, prázdná scéna se zemí.
- [x] Nabídka misí, přechod do mise a zpět (Esc).
- [x] Herní smyčka s pevným krokem, čtení klávesnice.
- [x] GitHub Actions: sestavení a nasazení na GitHub Pages (od začátku, ať je vždy vidět aktuální stav).

### Fáze 2 – Model auta v Roc
- [x] `Car` (řízení, plyn, couvání, brzda) + testy. Kinematický model se středem zadní nápravy jako referenčním bodem, přesná integrace po kružnici, Ackermannova geometrie předních kol. Rozměry C4: délka 4,26 m, šířka 1,77 m, rozvor 2,61 m, rejd 34° (průměr otáčení ~10,6 m), volant 1,5 otáčky na doraz.
- [x] Napojení na JS: auto jezdí po prázdné ploše, kamera shora.

### Fáze 3 – Pět pohledů
- [x] Natáčení předních kol (Ackermann) a otáčení všech kol podle ujeté dráhy.
- [x] Výřezy plátna podle rozložení.
- [x] Kamera předním sklem, tři zrcátka (zrcadlený obraz), pohled shora.
- [x] HUD.
- [x] Pohled shora: větší, přiblížení klávesami + a −, značky kol vlastního auta (natáčejí se).
- [x] Rozhlížení do stran v pohledu předním sklem (Q/E), plynulé otáčení hlavy kolem osy krku; kamery zrcátek se neotáčejí.
- [x] Přepínání pohledu v rohu klávesou V: shora, zezadu zleva, zezadu zprava, skrytý; + a − mění měřítko či vzdálenost kamery.

### Fáze 4 – Kolize a vyhodnocení
- [x] `Collision` (SAT) + testy.
- [x] `Mission`, vyhodnocení úspěchu a selhání + testy (`Game`).
- [x] Obrazovka výsledku (zopakovat misi – Enter, nabídka – Esc). Cílové místo se během odpočtu 1 s zbarví zeleně.

### Fáze 5 – Mise
- [x] Pět misí podle zadání (`core/Missions.roc`, popis v `docs/mise.md`).
- [x] Splnitelnost: test v Roc s předem nahranou sekvencí vstupů pro každou misi (`core/MissionSolutions.roc`), sekvence hledá `tools/solve-missions.mjs`.
- [x] Mise 5 nejde zacouvat na jeden zátah (ověřeno nástrojem, ulička 3,4 m).

### Fáze 6 – Grafika
- [x] Vybrat a schválit modely aut, zapsat zdroje a licence (`web/assets/LICENSES.md`).
- [x] Scéna mise z popisu v jádře: modely zaparkovaných aut (Škoda Rapid, VW Jetta, Hyundai ix25, C4) v barvách podle mise, značení na zemi, obrubníky, chodníky, zdi, sloupy.
- [x] Textury povrchů generované v kódu (asfalt, dlažba, tráva, beton, fasády s okny), měkké stíny pod auty, strop garáže (pohled shora ho nekreslí).
- [ ] Případně dál: osvětlení garáže, vykreslení vjezdu v misi 2 (nízká priorita).

### Fáze 7 – Dokončení
- [ ] Doladit parametry jízdy hraním.
- [ ] `README.md` a dokumentace v `docs/`.

## 4. Otevřené otázky

- Mise 5: ulička 3,4 m (po zavedení seříznutých rohů šlo při 3,5 m ještě zacouvat na jeden zátah) – čeká na potvrzení autorem. Podrobnosti v `docs/mise.md`.

## 5. Rozhodnuté otázky

- Šipka proti směru jízdy nejdřív brzdí, pak se auto rozjede opačně. (2026-12-05)
- Směr zaparkování (čelem dovnitř či ven) se nehodnotí. (2026-12-05)
- Hra se nasazuje na GitHub Pages. (2026-12-05)
- Web: Vite + čistý JavaScript, Three.js z npm. (2026-12-05)
- Mise 2: naproti volnému místu je vjezd do dvora (mezera v řadě aut). Zatím se nijak nevykresluje, má nízkou prioritu. (2026-12-05)
- Pohled předním sklem má vodorovné zorné pole 115°, pohled shora je v pravém dolním rohu přes palubní desku. (2026-12-05)
- Po puštění šipky auto zpomaluje 1,5 m/s² (z 8 km/h zastaví na ~1,6 m). (2026-12-05)
- Pomalý náraz do vysokého obrubníku auto jen zastaví, mise pokračuje. Hranice 3 km/h zvolena při implementaci. (2026-12-05)
- Mezera pro podélné stání je 6,3 m (délka auta + 2 m). (2026-12-05)
- Obrazovka výsledku nabízí zopakování mise (Enter) i návrat do nabídky (Esc). (2026-12-05)
- Modely aut ze Sketchfabu (C4 pod CC BY, ostatní pod CC BY-NC/BY-NC-SA). Hráč řídí khaki zelený Citroën C4, ostatní modely stojí okolo. Projekt je proto nekomerční. (2026-12-05)
- Rozhlížení klávesami Q/E: hlava se otáčí, dokud je klávesa stisknutá, doleva až 110°, doprava až 130° (přes rameno); po puštění se plynule vrátí dopředu. Při couvání se hlava sama neotáčí. (2026-12-06)
- Pohled v rohu se přepíná klávesou V cyklicky (shora → zezadu zleva → zezadu zprava → skrytý). V pohledech zezadu mění + a − vzdálenost kamery od auta. (2026-12-06)
- Kolizní tvar aut má seříznuté rohy pod 45° (osmiúhelník), velikost seříznutí je změřená z 3D modelů pro přední a zadní rohy zvlášť. Ostré rohy obdélníku hlásily náraz, i když byla vidět mezera. Zrcátka se do kolizí nepočítají. (2026-12-06)
