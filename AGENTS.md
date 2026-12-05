# Pravidla projektu

Tento soubor platí pro každého, kdo do repozitáře přispívá, lidi i AI agenty.
Před začátkem práce si přečti také [PLAN.md](PLAN.md).

## Jazyk

- Komunikace s autorem projektu probíhá **česky**.
- Kód (identifikátory, názvy souborů, commit zprávy) se píše **anglicky**, výhradně v **americké angličtině** (`color`, ne `colour`; `center`, ne `centre`).
- Komentáře v kódu se píší **česky**.
- Dokumentace (`README.md`, `docs/`, tento soubor, `PLAN.md`) se píše **česky**.

## Git

- Pracuje se pouze ve větvi **`master`**. Jiné větve se nezakládají.
- Commit zprávy jsou anglicky, v rozkazovacím způsobu, první řádek do 72 znaků (např. `Add kinematic car model`).
- Jeden commit = jedna logická změna. Nerozbitý stav: po každém commitu musí jít projekt sestavit a testy musí projít.

## Když si nejsi jistý, zeptej se

- Nejasnosti v zadání, volba knihovny, změna architektury, přidání závislosti, změna pravidel v tomto souboru → **nejdřív se zeptej autora**.
- Nevymýšlej chování hry, které není popsané v `PLAN.md`. Pokud chybí, doplň ho do sekce „Otevřené otázky“ a zeptej se.

## Architektura – pevná pravidla

- **Veškerá herní logika je v Roc** (`core/`): model auta, fyzika, kolize, definice misí, vyhodnocení úspěchu a selhání.
- **JavaScript (`web/`) logiku nepočítá.** Jen čte klávesnici, volá jádro, vykresluje scénu pomocí Three.js a obsluhuje nabídku.
- Jediným zdrojem pravdy o geometrii mise (rozměry aut, obrubníků, parkovacího místa) je Roc. JS z ní pouze vykresluje; 3D modely se na kolizní tvary škálují, nikdy naopak.
- Simulace běží s **pevným časovým krokem 1/60 s**. JS volá krok jádra tolikrát, kolikrát je třeba (akumulátor času), aby byla simulace deterministická a nezávislá na snímkové frekvenci.
- Rozhraní mezi Roc a JS je malé a zdokumentované v `docs/rozhrani.md`. Každá jeho změna se tam musí promítnout.

## Jednotky a souřadnice

- Délky v **metrech**, čas v **sekundách**, úhly v **radiánech** (ve stupních jen v dokumentaci a UI).
- Jádro v Roc počítá ve 2D na rovině země: osa `x` doprava (východ), osa `y` nahoru (sever), úhel natočení auta `heading` měřen od osy `x` proti směru hodinových ručiček.
- Převod do Three.js (osa `y` míří nahoru): `three.x = x`, `three.z = -y`, `three.y` = výška. Převod se dělá na jediném místě v JS.

## Roc 0.1

- Používá se **Roc 0.1.0**. Syntaxe a standardní knihovna se oproti starším verzím (a starým příkladům na internetu) výrazně změnily. Ověřuj vždy podle oficiální dokumentace k verzi 0.1.
- Čisté funkce jsou výchozí. Efekty (pokud vůbec budou potřeba) jen na hranici s platformou.

## Testy

- Každá funkce fyziky a kolizí v Roc má testy (`expect`). Spouští se `roc test`.
- Opravená chyba = nový test, který ji zachytí.
- Před commitem musí projít všechny testy.

## Závislosti a assety

- Nová závislost (npm balíček, Roc balíček) jen po odsouhlasení autorem.
- 3D modely a textury musí mít licenci umožňující použití v projektu (ideálně CC0). Zdroj a licence každého assetu se zapisují do `web/assets/LICENSES.md`.

## Plán

- `PLAN.md` je živý dokument. Po dokončení úkolu ho zaškrtni; když se plán změní, uprav ho (po domluvě s autorem).
