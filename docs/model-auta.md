# Model auta

Jak jádro (`core/Car.roc`) počítá pohyb auta a proč se chová jako skutečné auto při parkování.

## Kinematický model

Referenčním bodem auta je **střed zadní nápravy**. Zadní kola se nesmýkají do strany, takže auto při každém natočení předních kol opisuje kružnici, jejíž střed leží na prodloužení zadní nápravy. Poloměr dráhy zadní nápravy je

```
R = rozvor / tan(natočení kol)
```

Z toho plyne chování známé z praxe:

- vnitřní zadní kolo jede po nejmenším oblouku – zadek v zatáčce „vybírá“ vnitřní stranu,
- příď se vytáčí ven a vnější přední roh opisuje největší oblouk,
- při couvání se auto stáčí kolem zadní nápravy, příď se vychyluje do strany.

Pozice se v každém kroku (1/60 s) posouvá přesně po oblouku kružnice, ne po úsečce, takže dráha nezávisí na délce kroku. Natočení kol se během jízdy mění plynule, takže přechod do zatáčky je plynulý.

Přední kola se natáčejí podle **Ackermannovy geometrie**: vnitřní kolo víc, vnější méně (`Car.wheel_angles`). Ve hře je to vidět na modelu.

## Stopy kol

![Stopy kol při jízdě vpřed s plným rejdem doleva a couvání s plným rejdem doprava](img/stopy-kol.png)

Obrázek ukazuje stopy všech čtyř kol a obrysy auta po 0,75 s. Auto se nejdřív rozjede rovně, za jízdy točí volantem na plný rejd doleva, zastaví a couvá s plným rejdem doprava. Je vidět, jak vnitřní zadní kolo jede po nejmenším oblouku a jak plynulé natáčení volantu vytváří přechodnici na začátku obou oblouků.

Obrázek se dá vygenerovat znovu (vyžaduje Python s knihovnou matplotlib):

```sh
npm run build:core
node tools/wheel-tracks.mjs > /tmp/trace.json
python3 tools/plot-wheel-tracks.py /tmp/trace.json docs/img/stopy-kol.png
```

## Pět pohledů

![Přední sklo, tři zrcátka a pohled shora](img/pet-pohledu.png)

Pohled předním sklem je z očí řidiče (sedí vlevo) a má vodorovné zorné pole 115° – z místa řidiče je vidět celé čelní sklo i kus bočních oken. Pro vyzkoušení jiné šířky stačí přidat do adresy např. `?fov=100`. Pohled shora leží v pravém dolním rohu přes palubní desku, aby nezakrýval silnici. Zrcátka jsou kamery umístěné v zrcátkách auta, které se dívají dozadu; jejich obraz se vodorovně převrací jako ve skutečném zrcadle. V bočních zrcátkách je u vnitřního okraje vidět bok vlastního auta. Pravé zrcátko má širší záběr (vypuklé zrcadlo). Stejný obraz je vidět i přímo na sklech zrcátek v pohledu předním sklem: levé boční zrcátko a vnitřní zrcátko (to v modelu C4 chybí, je dokreslené jako jednoduchý tvar). Pravé zrcátko je od očí řidiče skoro 70° do strany, do pohledu se vejde až při zorném poli kolem 150°, proto zůstávají i rámečky nahoře. Pohled shora má sever vždy nahoře, sleduje auto a dá se přibližovat klávesami + a −. Kola vlastního auta jsou v něm vyznačená černými obdélníky s oranžovým okrajem nad střechou (jinak by je zakrývala karoserie); přední se natáčejí s volantem. 

## Parametry (Citroën C4, 1. generace)

| Parametr | Hodnota |
|---|---|
| délka × šířka | 4,26 × 1,77 m |
| rozvor | 2,61 m (ověřeno podle poloh kol ve 3D modelu) |
| zadní převis | 0,73 m |
| rozchod kol | 1,50 m |
| maximální natočení kol | 34° → průměr otáčení mezi obrubníky ~10,6 m |
| volant | 1,5 otáčky na doraz (převod 16 : 1), otáčení 450 °/s |

## Jízda

| Situace | Chování |
|---|---|
| ↑ / ↓ | plynulý rozjezd; nejvýše 8 km/h vpřed, 6 km/h vzad, maximum za ~4 s |
| bez plynu | auto zpomaluje 1,5 m/s² – z 8 km/h zastaví do 1,5 s na ~1,6 m |
| šipka proti směru jízdy | brzdí (3 m/s²), po zastavení se auto rozjede opačně |
| mezerník | brzda (4,5 m/s², z 8 km/h stojí do 0,5 s) |
| volant | zůstává natočený i po puštění šipky |

Vše je pokryté testy v `core/Car.roc` (`roc test core/Car.roc`).
