# Pět misí hry. Pořadí odpovídá nabídce (web/src/missions.js).
#
# Rozměry podle běžné praxe (ČSN 73 6056): kolmé a šikmé stání 2,5 × 5 m,
# jízdní pruh ulice 3–3,5 m. Auto hráče: 4,26 × 1,77 m.

import Car
import Collision
import Mission

Missions :: [].{
    all : List(Mission.Spec)
    all = [parallel_right, parallel_left, perpendicular, angled, perpendicular_narrow]

    get : U64 -> Try(Mission.Spec, [OutOfBounds])
    get = |index| List.get(all, index)
}

# --- Pomocné funkce ---

Parked : { model : Mission.CarModel, color : U32 }

deg : F64 -> F64
deg = |degrees| degrees * F64.pi / 180.0

box : F64, F64, F64, F64 -> Collision.Rect
box = |left, right, bottom, top| Mission.box({ left, right, bottom, top })

# Barvy laku
white = 0xe6e6e3
silver = 0xa9adb1
graphite = 0x4b4f55
black = 0x1b1c1f
blue = 0x1f3d66
red = 0x8f1d1d
beige = 0xb8a88a
green = 0x2f5a46

rapid : U32 -> Parked
rapid = |color| { model: SkodaRapid, color }

jetta : U32 -> Parked
jetta = |color| { model: VwJetta, color }

ix25 : U32 -> Parked
ix25 = |color| { model: HyundaiIx25, color }

c4 : U32 -> Parked
c4 = |color| { model: CitroenC4, color }

length_of : Parked -> F64
length_of = |car| Mission.car_size(car.model).length

width_of : Parked -> F64
width_of = |car| Mission.car_size(car.model).width

# Řada aut stojících za sebou podél obrubníku (přídí na východ). `from` je
# x zadního nárazníku prvního auta, auta pokračují na východ, za každým
# autem je mezera `gap`. `curb_y` je hrana obrubníku, `side` +1 = auta stojí
# na sever od obrubníku, −1 = na jih. Od obrubníku jsou auta 0,25 m.
curb_row : List({ car : Parked, gap : F64 }), F64, F64, F64 -> List(Mission.Feature)
curb_row = |cars, from, curb_y, side| {
    result = List.fold(
        cars,
        { x: from, features: [] },
        |acc, { car, gap }| {
            length = length_of(car)
            y = curb_y + side * (0.25 + width_of(car) / 2.0)
            placed = Mission.parked_car(car.model, car.color, { x: acc.x + length / 2.0, y, heading: 0.0 })
            { x: acc.x + length + gap, features: List.append(acc.features, placed) }
        },
    )
    result.features
}

# Ulice podél osy x: obrubník s hranou v `curb_y`, za ním chodník a zeď
# domů. `road_side` +1 = vozovka leží na sever od obrubníku (chodník na
# jih), −1 = vozovka na jihu (chodník na severu).
curb_and_sidewalk : F64, F64 -> List(Mission.Feature)
curb_and_sidewalk = |curb_y, road_side| {
    span = |near, far| {
        a = curb_y - road_side * near
        b = curb_y - road_side * far
        box(-60.0, 60.0, F64.min(a, b), F64.max(a, b))
    }
    [
        Mission.place(HighCurb, span(0.0, 0.2), 0.15),
        Mission.place(Sidewalk, span(0.2, 3.2), 0.15),
        Mission.place(Wall, span(3.2, 3.6), 6.0),
    ]
}

# Přerušovaná dělicí čára podél osy x (úsečky 3 m, mezery 6 m)
dashed_line : F64 -> List(Mission.Feature)
dashed_line = |y| {
    starts = [-57.0, -48.0, -39.0, -30.0, -21.0, -12.0, -3.0, 6.0, 15.0, 24.0, 33.0, 42.0, 51.0]
    List.map(starts, |x| Mission.place(Line, box(x, x + 3.0, y - 0.06, y + 0.06), 0.0))
}

# Řada kolmých stání 2,5 m širokých podél osy x. Místa jsou očíslovaná
# celými čísly k, místo k má střed v x = 2,5 · k. `near` je okraj u
# uličky, `far` zadní okraj místa. Vrací dělicí čáry míst `first`..`last`.
bay_lines : F64, F64, F64, F64 -> List(Mission.Feature)
bay_lines = |first, last, near, far| {
    var $x = 2.5 * first - 1.25
    var $lines = []
    while $x <= 2.5 * last + 1.25 + 0.001 {
        $lines = List.append($lines, Mission.place(Line, box($x - 0.06, $x + 0.06, F64.min(near, far), F64.max(near, far)), 0.0))
        $x = $x + 2.5
    }
    $lines
}

# Kolmé místo k (osa místa míří na sever) mezi y = `near` a y = `far`
bay : F64, F64, F64 -> Collision.Rect
bay = |k, near, far| { x: 2.5 * k, y: (near + far) / 2.0, heading: deg(90.0), length: F64.abs(far - near), width: 2.5 }

# Auto stojící v kolmém místě k. `far` je zadní okraj místa, `near` okraj
# u uličky; auto stojí 0,3 m od zadního okraje. `forward_in`: přídí
# dovnitř (jinak zacouvané). `shift` je drobné vybočení do strany.
bay_car : Parked, F64, F64, F64, Bool, F64 -> Mission.Feature
bay_car = |car, k, near, far, forward_in, shift| {
    inward = if far > near { 1.0 } else { -1.0 }
    y = far - inward * (0.3 + length_of(car) / 2.0)
    into_bay = if inward > 0.0 { deg(90.0) } else { deg(-90.0) }
    heading = if forward_in { into_bay } else { into_bay + F64.pi }
    Mission.parked_car(car.model, car.color, { x: 2.5 * k + shift, y, heading })
}

# --- Mise 1: podélné stání vpravo ---
#
# Ulice vede na východ, vpravo (na jihu) je vysoký obrubník s hranou y = 0.
# Mezi zaparkovanými auty je mezera 6,3 m (délka auta + 2 m). Auto začíná
# v jízdním pruhu za řadou aut.

parallel_right : Mission.Spec
parallel_right = {
    gap = 6.3
    behind = curb_row(
        [{ car: jetta(silver), gap: 0.9 }, { car: c4(red), gap: 1.1 }, { car: rapid(white), gap: gap }],
        -4.483 - 1.1 - 4.26 - 0.9 - 4.702,
        0.0,
        1.0,
    )
    ahead = curb_row(
        [{ car: ix25(blue), gap: 1.0 }, { car: jetta(black), gap: 1.2 }, { car: c4(beige), gap: 0.0 }],
        gap,
        0.0,
        1.0,
    )
    {
        start: { x: -16.0, y: 3.8, heading: 0.0 },
        target: box(0.1, gap - 0.1, 0.0, 2.2),
        features: List.join([
            curb_and_sidewalk(0.0, 1.0),
            curb_and_sidewalk(8.5, -1.0),
            dashed_line(5.35),
            behind,
            ahead,
        ]),
    }
}

# --- Mise 2: podélné stání vlevo ---
#
# Jednosměrná ulice na východ, parkuje se u levého (severního) obrubníku
# s hranou y = 0. Na pravé straně ulice stojí další auta, naproti
# volnému místu je vjezd.

parallel_left : Mission.Spec
parallel_left = {
    gap = 6.3
    behind = curb_row(
        [{ car: rapid(graphite), gap: 1.0 }, { car: ix25(white), gap: 0.9 }, { car: c4(silver), gap: gap }],
        -4.26 - 0.9 - 4.3 - 1.0 - 4.483,
        0.0,
        -1.0,
    )
    ahead = curb_row(
        [{ car: jetta(red), gap: 1.1 }, { car: rapid(blue), gap: 1.0 }, { car: ix25(black), gap: 0.0 }],
        gap,
        0.0,
        -1.0,
    )
    # Naproti mezeře je vjezd do dvora, takže tam nikdo nestojí
    right_side = curb_row(
        [{ car: c4(white), gap: 1.2 }, { car: jetta(graphite), gap: 0.8 }, { car: rapid(silver), gap: 0.0 }],
        -24.0,
        -7.9,
        1.0,
    )
    right_side_far = curb_row(
        [{ car: ix25(green), gap: 1.0 }, { car: c4(blue), gap: 1.1 }, { car: jetta(white), gap: 0.0 }],
        12.0,
        -7.9,
        1.0,
    )
    {
        start: { x: -16.0, y: -3.95, heading: 0.0 },
        target: box(0.1, gap - 0.1, -2.2, 0.0),
        features: List.join([
            curb_and_sidewalk(0.0, -1.0),
            curb_and_sidewalk(-7.9, 1.0),
            behind,
            ahead,
            right_side,
            right_side_far,
        ]),
    }
}

# --- Mise 3: kolmé stání ---
#
# Parkoviště: ulička 6 m (y od −3 do 3) mezi dvěma řadami míst 2,5 × 5 m.
# Cílem je místo k = 0 v severní řadě. Místa naproti jsou volná.
# Za místy je nízký obrubník a tráva.

perpendicular : Mission.Spec
perpendicular = {
    north = [
        bay_car(rapid(white), -5.0, 3.0, 8.0, Bool.True, 0.05),
        bay_car(jetta(silver), -3.0, 3.0, 8.0, Bool.False, -0.1),
        bay_car(c4(blue), -2.0, 3.0, 8.0, Bool.True, 0.1),
        bay_car(ix25(red), -1.0, 3.0, 8.0, Bool.True, -0.08),
        bay_car(jetta(black), 1.0, 3.0, 8.0, Bool.False, 0.1),
        bay_car(rapid(beige), 2.0, 3.0, 8.0, Bool.True, 0.0),
        bay_car(c4(graphite), 3.0, 3.0, 8.0, Bool.True, -0.05),
        bay_car(ix25(white), 5.0, 3.0, 8.0, Bool.False, 0.08),
    ]
    south = [
        bay_car(c4(white), -5.0, -3.0, -8.0, Bool.True, 0.0),
        bay_car(rapid(red), -4.0, -3.0, -8.0, Bool.False, 0.1),
        bay_car(ix25(silver), -3.0, -3.0, -8.0, Bool.True, -0.1),
        bay_car(jetta(blue), 3.0, -3.0, -8.0, Bool.True, 0.05),
        bay_car(c4(black), 4.0, -3.0, -8.0, Bool.False, 0.0),
    ]
    surroundings = [
        Mission.place(LowCurb, box(-60.0, 60.0, 8.0, 8.15), 0.1),
        Mission.place(Grass, box(-60.0, 60.0, 8.15, 14.0), 0.1),
        Mission.place(LowCurb, box(-60.0, 60.0, -8.15, -8.0), 0.1),
        Mission.place(Grass, box(-60.0, 60.0, -14.0, -8.15), 0.1),
    ]
    {
        start: { x: -14.0, y: -1.2, heading: 0.0 },
        target: bay(0.0, 3.0, 8.0),
        features: List.join([surroundings, bay_lines(-6.0, 6.0, 3.0, 8.0), bay_lines(-6.0, 6.0, -3.0, -8.0), north, south]),
    }
}

# --- Mise 4: šikmé stání ---
#
# Jednosměrná ulička na východ (y od −1,5 do 3), vlevo řada šikmých míst
# pod úhlem 60° k uličce, vjíždí se dopředu. Místo k = 0 je cíl.

angle = deg(60.0)
# Rozteč míst podél uličky
angled_pitch = 2.5 / F64.sin(angle)
# Střed místa (y) tak, aby přední roh místa ležel na okraji uličky y = 3
angled_center_y = 3.0 + 2.5 * F64.sin(angle) + 1.25 * F64.cos(angle)
# Zadní okraj řady (nejvzdálenější roh místa)
angled_back_y = 2.0 * angled_center_y - 3.0

angled_bay : F64 -> Collision.Rect
angled_bay = |k| { x: k * angled_pitch, y: angled_center_y, heading: angle, length: 5.0, width: 2.5 }

# Auto v šikmém místě k, přídí dovnitř, 0,3 m od zadního okraje místa
angled_car : Parked, F64 -> Mission.Feature
angled_car = |car, k| {
    along = 2.5 - 0.3 - length_of(car) / 2.0
    Mission.parked_car(
        car.model,
        car.color,
        { x: k * angled_pitch + along * F64.cos(angle), y: angled_center_y + along * F64.sin(angle), heading: angle },
    )
}

# Dělicí čáry šikmých míst: od okraje uličky k zadnímu okraji řady
angled_lines : List(Mission.Feature)
angled_lines = {
    length = (angled_back_y - 3.0) / F64.sin(angle)
    ks = [-6.0, -5.0, -4.0, -3.0, -2.0, -1.0, 0.0, 1.0, 2.0, 3.0, 4.0, 5.0]
    List.map(
        ks,
        |k| Mission.place(Line, { x: (k + 0.5) * angled_pitch, y: angled_center_y, heading: angle, length, width: 0.12 }, 0.0),
    )
}

angled : Mission.Spec
angled = {
    cars = [
        angled_car(jetta(white), -5.0),
        angled_car(rapid(silver), -4.0),
        angled_car(ix25(blue), -2.0),
        angled_car(c4(red), -1.0),
        angled_car(jetta(graphite), 1.0),
        angled_car(rapid(black), 2.0),
        angled_car(c4(white), 3.0),
        angled_car(ix25(beige), 5.0),
    ]
    surroundings = [
        Mission.place(LowCurb, box(-60.0, 60.0, angled_back_y, angled_back_y + 0.15), 0.1),
        Mission.place(Grass, box(-60.0, 60.0, angled_back_y + 0.15, angled_back_y + 6.0), 0.1),
        Mission.place(Line, box(-60.0, 60.0, 2.94, 3.06), 0.0),
    ]
    {
        start: { x: -15.0, y: 0.7, heading: 0.0 },
        target: angled_bay(0.0),
        features: List.join([surroundings, curb_and_sidewalk(-1.5, 1.0), angled_lines, cars]),
    }
}

# --- Mise 5: kolmé stání v úzkém prostoru ---
#
# Garáž: místa 2,5 × 5 m (y od 0 do 5) se zdí za nimi, ulička je jen
# 3,4 m široká a naproti stojí další řada aut. Mezi místy jsou sloupy.
# Při šířce 3,5 m by se dalo zacouvat na jeden zátah (viz docs/mise.md).

aisle = 3.4

perpendicular_narrow : Mission.Spec
perpendicular_narrow = {
    south_near = -aisle
    south_far = -aisle - 5.0
    north = [
        bay_car(c4(silver), -5.0, 0.0, 5.0, Bool.False, 0.0),
        bay_car(jetta(white), -4.0, 0.0, 5.0, Bool.True, 0.05),
        bay_car(rapid(red), -3.0, 0.0, 5.0, Bool.True, -0.05),
        bay_car(ix25(graphite), -2.0, 0.0, 5.0, Bool.False, 0.0),
        bay_car(jetta(blue), -1.0, 0.0, 5.0, Bool.True, -0.05),
        bay_car(c4(white), 1.0, 0.0, 5.0, Bool.False, 0.05),
        bay_car(rapid(black), 2.0, 0.0, 5.0, Bool.True, 0.0),
        bay_car(ix25(silver), 4.0, 0.0, 5.0, Bool.True, 0.05),
        bay_car(jetta(beige), 5.0, 0.0, 5.0, Bool.False, -0.05),
    ]
    south = [
        bay_car(rapid(white), -5.0, south_near, south_far, Bool.True, 0.0),
        bay_car(ix25(red), -4.0, south_near, south_far, Bool.False, 0.05),
        bay_car(c4(black), -3.0, south_near, south_far, Bool.True, 0.0),
        bay_car(jetta(silver), -2.0, south_near, south_far, Bool.True, -0.05),
        bay_car(rapid(green), -1.0, south_near, south_far, Bool.False, 0.0),
        bay_car(c4(blue), 0.0, south_near, south_far, Bool.True, 0.05),
        bay_car(ix25(white), 1.0, south_near, south_far, Bool.True, 0.0),
        bay_car(jetta(graphite), 2.0, south_near, south_far, Bool.False, 0.0),
        bay_car(c4(red), 3.0, south_near, south_far, Bool.True, -0.05),
        bay_car(rapid(silver), 5.0, south_near, south_far, Bool.True, 0.0),
    ]
    # Sloupy 0,5 × 0,5 m na dělicích čarách, 0,3 m od okraje uličky
    pillar = |x, y| Mission.place(Pillar, box(x - 0.25, x + 0.25, y - 0.25, y + 0.25), 2.6)
    pillars = [
        pillar(-6.25, 0.55),
        pillar(6.25, 0.55),
        pillar(-6.25, south_near - 0.55),
        pillar(6.25, south_near - 0.55),
    ]
    walls = [
        Mission.place(Wall, box(-21.0, 21.0, 5.0, 5.3), 2.6),
        Mission.place(Wall, box(-21.0, 21.0, south_far - 0.3, south_far), 2.6),
        Mission.place(Wall, box(-21.0, -20.7, south_far, 5.0), 2.6),
        Mission.place(Wall, box(20.7, 21.0, south_far, 5.0), 2.6),
    ]
    # Strop garáže ve výšce 2,6 m
    ceiling = Mission.place(Ceiling, box(-21.0, 21.0, south_far - 0.3, 5.3), 2.6)
    {
        start: { x: -12.0, y: -aisle / 2.0, heading: 0.0 },
        target: bay(0.0, 0.0, 5.0),
        features: List.join([walls, [ceiling], bay_lines(-6.0, 6.0, 0.0, 5.0), bay_lines(-6.0, 6.0, south_near, south_far), pillars, north, south]),
    }
}

# --- Testy ---

expect List.len(Missions.all) == 5

# Auto na startu do ničeho nezasahuje a ještě nestojí v cíli
expect {
    List.all(
        Missions.all,
        |mission| {
            car = Car.body(Car.at_rest(mission.start))
            Mission.first_hit(mission, car) == Clear and !Collision.contains(mission.target, car)
        },
    )
}

# Cílový obdélník je volný: nezasahuje do žádné překážky
expect List.all(Missions.all, |mission| Mission.first_hit(mission, Collision.plain(mission.target)) == Clear)

# Auto hráče se do cílového obdélníku vejde (délka obdélníku je ve směru
# osy místa)
expect List.all(Missions.all, |mission| mission.target.length > 4.26 + 0.3 and mission.target.width > 1.77 + 0.3)

# Překážky se navzájem nepřekrývají (kromě zdí a obrubníků, které se
# mohou stýkat v rozích)
expect {
    List.all(
        Missions.all,
        |mission| {
            cars = List.keep_if(mission.features, |f| Mission.classify(f.kind) == Blocks(Car))
            List.all(cars, |car| Mission.first_hit({ ..mission, features: List.keep_if(mission.features, |f| f != car) }, Mission.shape(car)) == Clear)
        },
    )
}

# Na startu je kolem auta volno: 0,5 m do všech stran nic nepřekáží
expect {
    List.all(
        Missions.all,
        |mission| {
            car = Car.outline(Car.at_rest(mission.start))
            Mission.first_hit(mission, Collision.plain({ ..car, length: car.length + 1.0, width: car.width + 1.0 })) == Clear
        },
    )
}
