# Mise, kolize a vyhodnocení

Všechno o misích počítá jádro v Roc: geometrii scény (`core/Missions.roc`), kolize (`core/Collision.roc`) a vyhodnocení úspěchu a selhání (`core/Game.roc`). JavaScript scénu jen vykreslí podle popisu z jádra.

![Pět misí při pohledu shora](img/mise.png)

## Scéna mise

Scéna se skládá z **natočených obdélníků** na rovině země (`Mission.Feature`). Každý má druh:

| Druh | Překážka | Poznámka |
|---|---|---|
| zaparkované auto | ano | rozměry podle technických údajů modelu (bez zrcátek) |
| zeď | ano | fasády domů, stěny garáže |
| sloup | ano | v garáži |
| vysoký obrubník | ano, nad 3 km/h | okraj chodníku u ulice; pomalu auto jen zastaví |
| nízký (pojezdový) obrubník | ne | na konci parkovacích míst, smí se přejet |
| vodorovné značení | ne | čáry parkovacích míst, dělicí čára |
| chodník, tráva | ne | povrch (chodník leží za vysokým obrubníkem) |
| strop garáže | ne | ve výšce 2,6 m; v pohledu shora se nekreslí |

Auto hráče má obrys karoserie 4,26 × 1,77 m (`Car.outline`). Zpětná zrcátka do obrysu nepatří. Pro kolize mají auta (hráčovo i zaparkovaná) **seříznuté rohy**, viz níže.

### Rozměry zaparkovaných aut

| Model | Délka × šířka | Seříznutí rohů vpředu / vzadu |
|---|---|---|
| Škoda Rapid | 4,483 × 1,706 m | 0,43 / 0,32 m |
| VW Jetta | 4,702 × 1,799 m | 0,42 / 0,38 m |
| Hyundai ix25 | 4,300 × 1,790 m | 0,35 / 0,30 m |
| Citroën C4 | 4,260 × 1,770 m | 0,37 / 0,29 m |

3D model se na délku obdélníku rovnoměrně zmenší či zvětší. Barvu laku určuje mise.

## Kolize

Skutečná auta mají v půdorysu zaoblené rohy. Kdyby se počítalo s ostrými rohy obdélníku, trčel by každý roh 21–27 cm šikmo za karoserii a hra by hlásila náraz, i když mezi auty je vidět mezera (typicky při vytáčení z řady, kdy se míjí roh s rohem). Proto mají auta kolizní tvar **obdélníku se seříznutými rohy** pod 45° (osmiúhelník, `Collision.Shape`). Seříznutí udává, o kolik se v rohu zkrátí obě hrany; přední a zadní rohy mají vlastní hodnotu. Hodnoty jsou změřené z 3D modelů: největší seříznutí, při kterém celá karoserie (bez zrcátek) zůstane uvnitř, zaokrouhlené dolů na centimetry. Kolizní tvar tedy nikdy není menší než model. Zdi, obrubníky, sloupy a cílové místo zůstávají obyčejné obdélníky.

Průnik dvou tvarů se testuje **větou o oddělující ose** (SAT): konvexní tvary se neprotínají právě tehdy, když se jejich průměty na některou osu kolmou k hraně jednoho z nich nepřekrývají. Hrany seříznutého obdélníku mají jen čtyři směry (podél, napříč a dvě úhlopříčky pod 45°), takže se zkouší osm os. Pouhý dotek hran se za průnik nepočítá.

Při nejvyšší rychlosti 8 km/h se auto za jeden krok simulace (1/60 s) posune o necelé 4 cm, takže překážkou „neprolétne“ ani tenkým obrubníkem (20 cm).

## Vyhodnocení

V každém kroku jádro posune auto a zkontroluje:

- **Selhání:** obrys auta zasahuje do překážky. Mise končí okamžitě, auto zůstane v poslední poloze před nárazem a stojí. Výsledek říká, do čeho auto narazilo (auto, zeď, sloup, obrubník).
- **Pomalu k obrubníku:** zasáhne-li auto jen vysoký obrubník a jede nejvýš 3 km/h (`Game.curb_stop_speed`), mise pokračuje. Auto zůstane v poslední poloze před obrubníkem a zastaví se, jako když kolo dojede k obrubníku. S plynem jen dotlačí zbylé milimetry; volantem točit jde a couvnout také. Pokud se auto ve stejném kroku dotkne i auta, zdi nebo sloupu, je to náraz.
- **Úspěch:** současně platí
  - celý kolizní tvar auta (se seříznutými rohy) leží v cílovém obdélníku (stačí ověřit jeho vrcholy, tvar je konvexní),
  - auto stojí (rychlost pod 0,01 m/s),
  - natočení auta se od osy místa liší nejvýše o 10°; směr nehraje roli (porovnává se modulo 180°).

  Jak dlouho podmínky v kuse platí, ukazuje `parked_time`; když dosáhne 1 s, mise končí úspěchem. Jakmile podmínka přestane platit (auto se pohne, vyjede z místa), počítá se znovu od nuly. Natočení volantu se nehodnotí.

Po skončení mise se stav už nemění. Obrazovka výsledku nabízí misi zopakovat (Enter) nebo se vrátit do nabídky (Esc).

Během mise se cílový obdélník vybarví zeleně, jakmile auto stojí v místě a běží odpočet, a v HUD se ukáže „v místě…“.

## Mise

Souřadnice jsou v metrech, osa x vede na východ, y na sever. Auto vždy začíná natočené na východ.

### 1. Podélné stání vpravo

Obousměrná ulice, vpravo vysoký obrubník (hrana y = 0), za ním chodník a domy. U obrubníku stojí řada aut 0,25 m od obrubníku, mezi dvěma z nich je mezera **6,3 m** (délka C4 + 2 m). Cíl je 6,1 × 2,2 m; auto tedy smí stát nejvýš 0,43 m od obrubníku.

Mezera 6 m by na dva oblouky s plným rejdem šla zacouvat jen při rozjezdu v úzkém rozmezí ±15 cm, proto je o něco delší.

### 2. Podélné stání vlevo

Jednosměrná ulice (jízdní pruh 3,5 m), parkuje se u levého obrubníku. Na pravé straně stojí další řada aut; naproti volnému místu je vjezd do dvora, jinak by příď auta při couvání do místa narazila do aut naproti.

### 3. Kolmé stání

Parkoviště s uličkou 6 m mezi dvěma řadami míst 2,5 × 5 m (podle ČSN 73 6056). Cíl je místo v severní řadě, místa naproti jsou volná. Za místy je nízký obrubník a tráva – přejet ho nevadí, auto ale musí skončit celé v místě.

### 4. Šikmé stání

Jednosměrná ulička 4,5 m, vlevo řada míst pod úhlem **60°** k uličce, vjíždí se dopředu. Místa jsou 2,5 m široká a 5 m hluboká, dělicí čáry vedou od okraje uličky k zadnímu okraji řady.

### 5. Kolmé stání v úzkém prostoru

Garáž: místa 2,5 × 5 m se zdí hned za nimi, naproti další řada aut, mezi místy sloupy. Ulička je jen **3,4 m** široká. Šířka je zvolená tak, aby místo nešlo zacouvat na jeden zátah:

- při šířce 4,5 m i 4,0 m šlo auto zacouvat jedním couváním (po natočení přídí od řady),
- při 3,75 m nástroj nenašel žádné řešení s jediným couváním, ale našel řešení na tři zátahy (couvat – opravit dopředu – couvat),
- po zavedení seříznutých rohů aut (2026-12-06) šlo zacouvat na jeden zátah i při 3,75 m a 3,5 m; při **3,4 m** nástroj řešení s jediným couváním nenašel, řešení na tři zátahy ano (stejně tak při 3,25 m).

Ověření je v `tools/solve-missions.mjs check-garage`. Hledání prochází mřížkou délek jízd a natočení kol (s jemností několika centimetrů), takže nejde o matematický důkaz; dokládá ale, že běžné postupy na jeden zátah nevycházejí. Směr zaparkování není vynucený, do místa jde vjet i přídí napřed.

## Splnitelnost misí

Každou misi ověřuje test v `core/MissionSolutions.roc`: předem nahraná sekvence vstupů (jako z klávesnice) přehraná přes `Game.step` musí skončit zaparkováním. Sekvence našel nástroj

```sh
npm run build:core
node tools/solve-missions.mjs 1     # číslo mise 1–5
node tools/solve-missions.mjs check-garage
```

Nástroj skládá řešení z jednoduchých kroků (natočit volant na místě, popojet o daný počet kroků, zabrzdit) a hledá délky jízd na mřížce. Po změně geometrie mise je potřeba řešení najít znovu a přepsat do testu.

Obrázek misí výše se dá vygenerovat znovu (vyžaduje Python s knihovnou matplotlib):

```sh
npm run build:core
node tools/missions-json.mjs > /tmp/missions.json
python3 tools/plot-missions.py /tmp/missions.json docs/img/mise.png
```
