# Popis mise: kde auto začíná, kam má zaparkovat a co je kolem.
#
# Všechno na scéně je natočený obdélník na rovině země (`Feature`). Druh
# (`Kind`) určuje, jestli je to překážka (náraz = selhání mise), nebo jen
# povrch či značení, přes které se smí přejet.

import Collision

Mission :: [].{
    Pose : { x : F64, y : F64, heading : F64 }

    # Modely zaparkovaných aut (3D modely jsou ve web/assets/models)
    CarModel : [SkodaRapid, VwJetta, HyundaiIx25, CitroenC4]

    Kind : [
        # Zaparkované auto; barva laku jako 0xRRGGBB
        ParkedCar({ model : CarModel, color : U32 }),
        Wall,
        Pillar,
        # Vysoký obrubník (chodník) – překážka
        HighCurb,
        # Nízký (pojezdový) obrubník – smí se přejet
        LowCurb,
        # Vodorovné značení
        Line,
        Sidewalk,
        Grass,
        # Strop garáže; `height` je výška jeho spodní hrany nad zemí
        Ceiling,
    ]

    # `height` je výška nad zemí (pro vykreslení), u aut výška karoserie
    Feature : { kind : Kind, rect : Collision.Rect, height : F64 }

    Spec : { start : Pose, target : Collision.Rect, features : List(Feature) }

    # Druhy překážek (náraz = selhání mise)
    Obstacle : [Car, Wall, Pillar, HighCurb]

    # Je prvek překážka, nebo se přes něj dá přejet?
    classify : Kind -> [Blocks(Obstacle), Passable]
    classify = |kind| match kind {
        ParkedCar(_) => Blocks(Car)
        Wall => Blocks(Wall)
        Pillar => Blocks(Pillar)
        HighCurb => Blocks(HighCurb)
        LowCurb => Passable
        Line => Passable
        Sidewalk => Passable
        Grass => Passable
        Ceiling => Passable
    }

    # Kolizní tvar prvku: auta mají seříznuté rohy, ostatní je obdélník
    shape : Feature -> Collision.Shape
    shape = |feature| match feature.kind {
        ParkedCar(car) => { rect: feature.rect, chamfer: car_size(car.model).chamfer }
        _ => Collision.plain(feature.rect)
    }

    # První překážka (v pořadí prvků mise), do které tvar zasahuje
    first_hit : Spec, Collision.Shape -> [Hit(Obstacle), Clear]
    first_hit = |spec, body| {
        List.fold_until(
            spec.features,
            Clear,
            |result, feature| match classify(feature.kind) {
                Blocks(obstacle) if Collision.overlaps(shape(feature), body) => Break(Hit(obstacle))
                _ => Continue(result)
            },
        )
    }

    # Všechny překážky, do kterých tvar zasahuje (v pořadí prvků mise)
    hits : Spec, Collision.Shape -> List(Obstacle)
    hits = |spec, body| {
        List.fold(
            spec.features,
            [],
            |found, feature| match classify(feature.kind) {
                Blocks(obstacle) if Collision.overlaps(shape(feature), body) => List.append(found, obstacle)
                _ => found
            },
        )
    }

    # Rozměry karoserie podle technických údajů výrobců (bez zrcátek).
    # Seříznutí rohů (`chamfer`) je změřené z 3D modelů: největší seříznutí
    # pod 45°, při kterém celá karoserie zůstane uvnitř (zaokrouhleno dolů
    # na centimetry).
    car_size : CarModel -> { length : F64, width : F64, height : F64, chamfer : Collision.Chamfer }
    car_size = |model| match model {
        SkodaRapid => { length: 4.483, width: 1.706, height: 1.461, chamfer: { front: 0.43, rear: 0.32 } }
        VwJetta => { length: 4.702, width: 1.799, height: 1.459, chamfer: { front: 0.42, rear: 0.38 } }
        HyundaiIx25 => { length: 4.300, width: 1.790, height: 1.635, chamfer: { front: 0.35, rear: 0.30 } }
        CitroenC4 => { length: 4.260, width: 1.770, height: 1.470, chamfer: { front: 0.37, rear: 0.29 } }
    }

    # Zaparkované auto se středem v (x, y), přídí ve směru `heading`
    parked_car : CarModel, U32, Pose -> Feature
    parked_car = |model, color, pose| {
        size = car_size(model)
        {
            kind: ParkedCar({ model, color }),
            rect: { x: pose.x, y: pose.y, heading: pose.heading, length: size.length, width: size.width },
            height: size.height,
        }
    }

    # Obdélník zadaný rozsahem souřadnic (nenatočený)
    box : { left : F64, right : F64, bottom : F64, top : F64 } -> Collision.Rect
    box = |{ left, right, bottom, top }| {
        x: (left + right) / 2.0,
        y: (bottom + top) / 2.0,
        heading: 0.0,
        length: right - left,
        width: top - bottom,
    }

    # Prvek scény daného druhu
    place : Kind, Collision.Rect, F64 -> Feature
    place = |kind, rect, height| { kind, rect, height }
}

# --- Testy ---

sample : Mission.Spec
sample = {
    start: { x: 0.0, y: 0.0, heading: 0.0 },
    target: Mission.box({ left: 0.0, right: 6.0, bottom: 0.0, top: 2.2 }),
    features: [
        Mission.place(Line, Mission.box({ left: 0.0, right: 10.0, bottom: 2.0, top: 2.1 }), 0.0),
        Mission.place(LowCurb, Mission.box({ left: 0.0, right: 10.0, bottom: -0.2, top: 0.0 }), 0.1),
        Mission.parked_car(SkodaRapid, 0xffffff, { x: 8.0, y: 1.0, heading: 0.0 }),
        Mission.place(Wall, Mission.box({ left: -5.0, right: -4.0, bottom: -5.0, top: 5.0 }), 2.5),
    ],
}

expect Mission.classify(Wall) == Blocks(Wall) and Mission.classify(HighCurb) == Blocks(HighCurb) and Mission.classify(Pillar) == Blocks(Pillar)
expect Mission.classify(ParkedCar({ model: VwJetta, color: 0 })) == Blocks(Car)
expect Mission.classify(LowCurb) == Passable and Mission.classify(Line) == Passable and Mission.classify(Grass) == Passable and Mission.classify(Sidewalk) == Passable and Mission.classify(Ceiling) == Passable

# Obdélník zadaný rozsahem souřadnic jako kolizní tvar
area : { left : F64, right : F64, bottom : F64, top : F64 } -> Collision.Shape
area = |bounds| Collision.plain(Mission.box(bounds))

# Čára a nízký obrubník nevadí
expect Mission.first_hit(sample, area({ left: 1.0, right: 5.0, bottom: -0.1, top: 2.05 })) == Clear

# Náraz do auta a do zdi
expect Mission.first_hit(sample, area({ left: 5.0, right: 6.0, bottom: 0.5, top: 1.5 })) == Hit(Car)
expect Mission.first_hit(sample, area({ left: -4.5, right: -3.0, bottom: 0.0, top: 1.0 })) == Hit(Wall)

# Zaparkované auto má seříznuté rohy: do rohu jeho obdélníku (Škoda Rapid
# 4,483 × 1,706 m se středem v (8, 1), přední levý roh v (10,24; 1,85))
# se dá zajet, do boku ne
expect Mission.first_hit(sample, area({ left: 10.1, right: 11.0, bottom: 1.75, top: 2.5 })) == Clear
expect Mission.first_hit(sample, area({ left: 8.0, right: 9.0, bottom: 1.8, top: 2.5 })) == Hit(Car)

# Tvar zdi je obdélník bez seříznutí, tvar auta má seříznutí podle modelu
expect {
    wall = Mission.place(Wall, Mission.box({ left: 0.0, right: 1.0, bottom: 0.0, top: 1.0 }), 2.0)
    car = Mission.parked_car(VwJetta, 0, { x: 0.0, y: 0.0, heading: 0.0 })
    Mission.shape(wall).chamfer == { front: 0.0, rear: 0.0 } and Mission.shape(car).chamfer == { front: 0.42, rear: 0.38 } and Mission.shape(car).rect == car.rect
}

# Rozměry zaparkovaného auta se berou z modelu
expect {
    car = Mission.parked_car(HyundaiIx25, 0x123456, { x: 1.0, y: 2.0, heading: 0.5 })
    car.rect.length == 4.3 and car.rect.width == 1.79 and car.rect.heading == 0.5
}

# Všechny zasažené překážky
expect Mission.hits(sample, area({ left: -4.5, right: 9.0, bottom: 0.5, top: 1.0 })) == [Car, Wall]
expect Mission.hits(sample, area({ left: 1.0, right: 2.0, bottom: 0.5, top: 1.0 })) == []
