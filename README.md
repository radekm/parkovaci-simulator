# Parkovací simulátor

Simulátor parkování osobního auta v prohlížeči. Jádro (auto, fyzika, kolize, mise) je napsané v [Roc](https://www.roc-lang.org) 0.1.0 a přeložené do WebAssembly, scénu vykresluje [Three.js](https://threejs.org).

Hra běží na https://radekm.github.io/parkovaci-simulator/.

- Pravidla projektu: [AGENTS.md](AGENTS.md)
- Plán a zadání: [PLAN.md](PLAN.md)
- Rozhraní mezi Roc a JavaScriptem: [docs/rozhrani.md](docs/rozhrani.md)
- Jak se počítá pohyb auta (se stopami kol), pohledy a rozhlížení: [docs/model-auta.md](docs/model-auta.md)
- Mise, kolize a vyhodnocení: [docs/mise.md](docs/mise.md)

## Ovládání

| Klávesa | Funkce |
|---|---|
| ← / → | volant |
| ↑ / ↓ | jízda dopředu / dozadu |
| mezerník | brzda |
| Q / E | rozhlížení: otočení hlavy doleva / doprava (po puštění se pohled vrátí dopředu) |
| V | pohled v rohu: shora → zezadu zleva → zezadu zprava → skrytý |
| + / − | přiblížení / oddálení pohledu v rohu |
| Enter | po skončení mise: zkusit znovu |
| Esc | návrat do nabídky misí |

## Sestavení

Potřeba je [Roc 0.1.0](https://www.roc-lang.org/install) v `PATH` a Node.js 22 nebo novější.

```sh
npm install
npm run dev        # sestaví jádro a spustí vývojový server
npm test           # testy jádra v Roc + kouřový test WASM
npm run build      # produkční sestavení do dist/
```

## Licence a nekomerční použití

**Projekt je nekomerční.** Důvodem jsou tři modely aut (Škoda Rapid, VW Jetta GLI, Hyundai ix25), které jsou pod licencemi CC BY-NC-SA 4.0 a CC BY-NC 4.0 a nesmí se používat komerčně.

Čtvrtý model, Citroën C4, který řídí hráč, je pod licencí CC BY 4.0 a komerční použití nijak neomezuje. Pokud by projekt měl být komerční, stačí tři zmíněné modely odstranit nebo nahradit.

Zdroje, autoři a přesné licence všech modelů jsou v [web/assets/LICENSES.md](web/assets/LICENSES.md).
