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
    ]

    # `height` je výška nad zemí (pro vykreslení), u aut výška karoserie
    Feature : { kind : Kind, rect : Collision.Rect, height : F64 }

    Spec : { start : Pose, target : Collision.Rect, features : List(Feature) }

    # Do čeho se nesmí narazit
    is_obstacle : Kind -> Bool
    is_obstacle = |kind| match kind {
        ParkedCar(_) => Bool.True
        Wall => Bool.True
        Pillar => Bool.True
        HighCurb => Bool.True
        LowCurb => Bool.False
        Line => Bool.False
        Sidewalk => Bool.False
        Grass => Bool.False
    }

    # První překážka, do které obdélník (obrys auta) zasahuje
    first_hit : Spec, Collision.Rect -> [Hit(Kind), Clear]
    first_hit = |spec, rect| {
        found = List.find_first(spec.features, |feature| is_obstacle(feature.kind) and Collision.overlaps(feature.rect, rect))
        match found {
            Ok(feature) => Hit(feature.kind)
            Err(_) => Clear
        }
    }

    # Rozměry karoserie podle technických údajů výrobců (bez zrcátek)
    car_size : CarModel -> { length : F64, width : F64, height : F64 }
    car_size = |model| match model {
        SkodaRapid => { length: 4.483, width: 1.706, height: 1.461 }
        VwJetta => { length: 4.702, width: 1.799, height: 1.459 }
        HyundaiIx25 => { length: 4.300, width: 1.790, height: 1.635 }
        CitroenC4 => { length: 4.260, width: 1.770, height: 1.470 }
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

expect Mission.is_obstacle(Wall) and Mission.is_obstacle(HighCurb) and Mission.is_obstacle(Pillar)
expect Mission.is_obstacle(ParkedCar({ model: VwJetta, color: 0 }))
expect !Mission.is_obstacle(LowCurb) and !Mission.is_obstacle(Line) and !Mission.is_obstacle(Grass) and !Mission.is_obstacle(Sidewalk)

# Čára a nízký obrubník nevadí
expect Mission.first_hit(sample, Mission.box({ left: 1.0, right: 5.0, bottom: -0.1, top: 2.05 })) == Clear

# Náraz do auta a do zdi
expect {
    match Mission.first_hit(sample, Mission.box({ left: 5.0, right: 6.0, bottom: 0.5, top: 1.5 })) {
        Hit(ParkedCar({ model: SkodaRapid, color: _ })) => Bool.True
        _ => Bool.False
    }
}
expect Mission.first_hit(sample, Mission.box({ left: -4.5, right: -3.0, bottom: 0.0, top: 1.0 })) == Hit(Wall)

# Rozměry zaparkovaného auta se berou z modelu
expect {
    car = Mission.parked_car(HyundaiIx25, 0x123456, { x: 1.0, y: 2.0, heading: 0.5 })
    car.rect.length == 4.3 and car.rect.width == 1.79 and car.rect.heading == 0.5
}
