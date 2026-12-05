# Licence a původ assetů

Všechny 3D modely aut pocházejí ze serveru [Sketchfab](https://sketchfab.com). Stáhl je autor projektu 5. 12. 2026 ve formátu glTF. Modely zůstávají pod licencemi svých autorů. Tento soubor slouží jako jejich uvedení podle podmínek licencí.

## Úpravy (platí pro všechny modely)

Původní soubory `scene.gltf` + `scene.bin` + textury byly převedeny nástrojem [glTF Transform](https://gltf-transform.dev) 4.5.1:

1. sloučení do jednoho souboru `.glb` (`copy`),
2. odstranění duplicit a nepoužitých dat (`dedup`, `prune`),
3. zmenšení textur na nejvýše 1024 × 1024 px (`resize`) a převod do formátu WebP (`webp`),
4. kvantizace geometrie (`quantize`, rozšíření `KHR_mesh_quantization`).

Hra navíc za běhu mění barvu laku (materiálu karoserie) a měřítko modelu a u zaparkovaných aut slučuje části modelu se stejným materiálem do jedné sítě (rychlejší vykreslování).

## Modely

### Citroën C4 – auto, které řídí hráč

- **Soubor:** `models/citroen-c4.glb`
- **Původní název:** Citroen C4 3D model
- **Zdroj:** https://sketchfab.com/3d-models/citroen-c4-3d-model-1d14eaf9cfcb4bed8fcb3b3ce32f9091
- **Autor:** ziedarchi – https://sketchfab.com/ziedjemai83
- **Licence:** [CC BY 4.0](http://creativecommons.org/licenses/by/4.0/)
- **Poznámka:** ve hře přebarven na khaki zelenou.
- **Uvedení autora:** This work is based on "Citroen C4 3D model" (https://sketchfab.com/3d-models/citroen-c4-3d-model-1d14eaf9cfcb4bed8fcb3b3ce32f9091) by ziedarchi (https://sketchfab.com/ziedjemai83) licensed under CC-BY-4.0 (http://creativecommons.org/licenses/by/4.0/)

### Škoda Rapid (2020) – zaparkované auto

- **Soubor:** `models/skoda-rapid-2020.glb`
- **Původní název:** 2020 Skoda Rapid
- **Zdroj:** https://sketchfab.com/3d-models/2020-skoda-rapid-40dc7c8a08e1479ba3bbd93d06744ede
- **Autor:** Ddiaz Design – https://sketchfab.com/ddiaz-design
- **Licence:** [CC BY-NC-SA 4.0](http://creativecommons.org/licenses/by-nc-sa/4.0/) – nekomerční použití; upravená verze (soubor `.glb` výše) je šířena pod stejnou licencí.
- **Uvedení autora:** This work is based on "2020 Skoda Rapid" (https://sketchfab.com/3d-models/2020-skoda-rapid-40dc7c8a08e1479ba3bbd93d06744ede) by Ddiaz Design (https://sketchfab.com/ddiaz-design) licensed under CC-BY-NC-SA-4.0 (http://creativecommons.org/licenses/by-nc-sa/4.0/)

### Volkswagen Jetta GLI (2025) – zaparkované auto

- **Soubor:** `models/volkswagen-jetta-gli-2025.glb`
- **Původní název:** 2025 Volkswagen Jetta GLI
- **Zdroj:** https://sketchfab.com/3d-models/2025-volkswagen-jetta-gli-3708a8c3ccd84b7299ab294b33ec3f22
- **Autor:** Ddiaz Design – https://sketchfab.com/ddiaz-design
- **Licence:** [CC BY-NC-SA 4.0](http://creativecommons.org/licenses/by-nc-sa/4.0/) – nekomerční použití; upravená verze (soubor `.glb` výše) je šířena pod stejnou licencí.
- **Uvedení autora:** This work is based on "2025 Volkswagen Jetta GLI" (https://sketchfab.com/3d-models/2025-volkswagen-jetta-gli-3708a8c3ccd84b7299ab294b33ec3f22) by Ddiaz Design (https://sketchfab.com/ddiaz-design) licensed under CC-BY-NC-SA-4.0 (http://creativecommons.org/licenses/by-nc-sa/4.0/)

### Hyundai ix25 (2020) / Creta (2022) – zaparkované auto

- **Soubor:** `models/hyundai-ix25-2020.glb`
- **Původní název:** 2020 Hyundai ix25 - 2022 Hyundai Creta
- **Zdroj:** https://sketchfab.com/3d-models/2020-hyundai-ix25-2022-hyundai-creta-fa88bbdbe0df406b8eab167b9591d2f2
- **Autor:** Ddiaz Design – https://sketchfab.com/ddiaz-design
- **Licence:** [CC BY-NC 4.0](http://creativecommons.org/licenses/by-nc/4.0/) – nekomerční použití.
- **Uvedení autora:** This work is based on "2020 Hyundai ix25 - 2022 Hyundai Creta" (https://sketchfab.com/3d-models/2020-hyundai-ix25-2022-hyundai-creta-fa88bbdbe0df406b8eab167b9591d2f2) by Ddiaz Design (https://sketchfab.com/ddiaz-design) licensed under CC-BY-NC-4.0 (http://creativecommons.org/licenses/by-nc/4.0/)

## Důsledek pro projekt

**Projekt je nekomerční** kvůli třem modelům s licencí NC: Škoda Rapid, VW Jetta GLI a Hyundai ix25. Dokud jsou v projektu, nesmí se projekt (ani nasazení na GitHub Pages) používat komerčně.

Citroën C4 je pod licencí CC BY 4.0 a komerční použití **neomezuje**. Pro komerční verzi by stačilo odstranit nebo nahradit jen tři modely výše.

Názvy a podoba vozů (Citroën, Škoda, Volkswagen, Hyundai) jsou ochranné známky svých vlastníků. Projekt s nimi není nijak spojen.
