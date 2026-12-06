# Průběh mise: krok simulace a vyhodnocení úspěchu a selhání.
#
# Selhání: obrys auta zasáhne překážku (auto, zeď, sloup, vysoký obrubník).
# Do vysokého obrubníku smí auto pomalu (nejvýš 3 km/h) narazit – jen
# zastaví, jako když kolo dojede k obrubníku.
# Úspěch: po dobu 1 s současně platí, že celý obrys auta leží v cílovém
# obdélníku, auto stojí a jeho natočení se od osy místa liší nejvýše o 10°
# (je jedno, jestli auto stojí čelem dovnitř, nebo ven).

import Car
import Collision
import Mission

Game :: [].{
    Status : [Running, Parked, Crashed(Mission.Obstacle)]

    # `parked_time`: jak dlouho už v kuse platí podmínky zaparkování (s)
    State : { car : Car.State, parked_time : F64, status : Status }

    start : Mission.Spec -> State
    start = |mission| {
        car: Car.at_rest(mission.start),
        parked_time: 0.0,
        status: Running,
    }

    # Jeden krok mise. Po skončení mise (úspěch či náraz) se stav už nemění.
    step : Mission.Spec, State, Car.Controls -> State
    step = |mission, state, controls| match state.status {
        Running => {
            moved = Car.step(state.car, controls)
            match collide(mission, moved) {
                Crash(obstacle) => {
                    # Auto zůstane v poslední poloze před nárazem a zastaví se
                    { car: { ..state.car, speed: 0.0 }, parked_time: 0.0, status: Crashed(obstacle) }
                }
                Blocked => {
                    # Pomalu k obrubníku: auto stojí na místě, volantem točit jde
                    car = { ..state.car, speed: 0.0, steer: moved.steer }
                    evaluate(mission, state, car, controls.dt)
                }
                Free => evaluate(mission, state, moved, controls.dt)
            }
        }
        _ => state
    }

    # Nejvyšší rychlost (m/s), při které náraz do vysokého obrubníku auto jen zastaví
    curb_stop_speed : F64
    curb_stop_speed = 3.0 / 3.6

    # Platí v tomto okamžiku všechny podmínky zaparkování?
    is_parked : Mission.Spec, Car.State -> Bool
    is_parked = |mission, car| {
        stopped = F64.abs(car.speed) < max_parked_speed
        stopped and is_aligned(car.heading, mission.target.heading) and Collision.contains(mission.target, Car.body(car))
    }

    # Je natočení auta rovnoběžné s osou místa s tolerancí ±10°? Směr
    # (čelem dovnitř či ven) nehraje roli, proto se porovnává modulo 180°.
    is_aligned : F64, F64 -> Bool
    is_aligned = |heading, axis| F64.abs(F64.sin(heading - axis)) <= F64.sin(max_heading_error) + 1.0e-12
}

# Co se stane s autem v nové poloze `car`: náraz do auta, zdi či sloupu
# je vždy selhání, do vysokého obrubníku jen při vyšší rychlosti
collide : Mission.Spec, Car.State -> [Crash(Mission.Obstacle), Blocked, Free]
collide = |mission, car| {
    hits = Mission.hits(mission, Car.body(car))
    match List.find_first(hits, |obstacle| obstacle != HighCurb) {
        Ok(obstacle) => Crash(obstacle)
        Err(_) =>
            if List.is_empty(hits) {
                Free
            } else if F64.abs(car.speed) <= Game.curb_stop_speed {
                Blocked
            } else {
                Crash(HighCurb)
            }
    }
}

# Vyhodnocení zaparkování pro auto, které do ničeho nenarazilo
evaluate : Mission.Spec, Game.State, Car.State, F64 -> Game.State
evaluate = |mission, state, car, dt| {
    parked_time = if Game.is_parked(mission, car) { state.parked_time + dt } else { 0.0 }
    status = if parked_time >= required_time - 1.0e-9 { Parked } else { Running }
    { car, parked_time, status }
}

# Jak dlouho musí auto stát v místě (s)
required_time = 1.0
max_heading_error = 10.0 * F64.pi / 180.0
# Pod touto rychlostí (m/s) auto „stojí“
max_parked_speed = 0.01

# --- Testy ---

dt = 1.0 / 60.0

deg : F64 -> F64
deg = |degrees| degrees * F64.pi / 180.0

idle = { throttle: 0.0, steer_input: 0.0, brake: 0.0, dt }
gas = { throttle: 1.0, steer_input: 0.0, brake: 0.0, dt }
reverse = { throttle: -1.0, steer_input: 0.0, brake: 0.0, dt }

run : Mission.Spec, Game.State, Car.Controls, U64 -> Game.State
run = |mission, state, controls, steps| {
    var $s = state
    var $i = 0
    while $i < steps {
        $s = Game.step(mission, $s, controls)
        $i = $i + 1
    }
    $s
}

# Cíl 6 × 2,5 m kolem počátku; auto stojí uvnitř (zadní náprava v x = -1,4)
# Vpředu zeď, vzadu nízký obrubník, vlevo zaparkované auto
test_mission : Mission.Spec
test_mission = {
    start: { x: -1.4, y: 0.0, heading: 0.0 },
    target: Mission.box({ left: -3.0, right: 3.0, bottom: -1.25, top: 1.25 }),
    features: [
        Mission.place(Wall, Mission.box({ left: 4.0, right: 4.3, bottom: -3.0, top: 3.0 }), 2.0),
        Mission.place(LowCurb, Mission.box({ left: -4.0, right: -3.8, bottom: -3.0, top: 3.0 }), 0.1),
        Mission.parked_car(VwJetta, 0xaa0000, { x: 0.0, y: 2.7, heading: 0.0 }),
    ],
}

# Auto stojící v místě zaparkuje přesně po 1 s, ne dřív
expect {
    s0 = Game.start(test_mission)
    almost = run(test_mission, s0, idle, 59)
    done = run(test_mission, s0, idle, 60)
    almost.status == Running and almost.parked_time > 0.9 and done.status == Parked
}

# Po zaparkování se stav už nemění
expect {
    done = run(test_mission, Game.start(test_mission), idle, 60)
    after = run(test_mission, done, gas, 30)
    after == done
}

# Pohyb vynuluje čas zaparkování
expect {
    s0 = Game.start(test_mission)
    half = run(test_mission, s0, idle, 30)
    moved = run(test_mission, half, gas, 1)
    half.parked_time > 0.4 and moved.parked_time == 0.0 and moved.status == Running
}

# Náraz do zdi vpředu ukončí misi; auto zůstane před zdí a stojí
expect {
    s = run(test_mission, Game.start(test_mission), gas, 300)
    front = Car.outline(s.car).x + 4.26 / 2.0
    s.status == Crashed(Wall) and s.car.speed == 0.0 and front <= 4.0
}

# Přes nízký obrubník vzadu se dá couvnout bez nárazu
expect {
    s = run(test_mission, Game.start(test_mission), reverse, 240)
    rear = Car.outline(s.car).x - 4.26 / 2.0
    s.status == Running and rear < -3.8
}

# Natočení: 9° stačí, 11° už ne; nezáleží na tom, zda je auto otočené o 180°
expect Game.is_aligned(deg(9.0), 0.0) and Game.is_aligned(deg(189.0), 0.0) and Game.is_aligned(deg(-171.0), 0.0)
expect !Game.is_aligned(deg(11.0), 0.0) and !Game.is_aligned(deg(169.0), 0.0) and !Game.is_aligned(deg(90.0), 0.0)
expect Game.is_aligned(deg(55.0), deg(60.0)) and Game.is_aligned(deg(245.0), deg(60.0))

# Auto otočené čelem ven také zaparkuje
expect {
    mission = { ..test_mission, start: { x: 1.4, y: 0.0, heading: F64.pi } }
    s = run(mission, Game.start(mission), idle, 60)
    s.status == Parked
}

# Auto, které přesahuje cíl, nezaparkuje
expect {
    mission = { ..test_mission, start: { x: 0.0, y: 0.0, heading: 0.0 } }
    s = run(mission, Game.start(mission), idle, 120)
    s.status == Running and s.parked_time == 0.0
}

# Jedoucí auto nezaparkuje
expect {
    car = { ..Car.at_rest(test_mission.start), speed: 0.5 }
    !Game.is_parked(test_mission, car)
}

# --- Vysoký obrubník ---

# Překážka daného druhu napříč před autem ve vzdálenosti `curb_x` (přední
# nárazník je v x = 2,13); cíl je jinde, aby auto nezaparkovalo
barrier_mission : Mission.Kind, F64 -> Mission.Spec
barrier_mission = |kind, x| {
    start: { x: -1.4, y: 0.0, heading: 0.0 },
    target: Mission.box({ left: 20.0, right: 26.0, bottom: -1.25, top: 1.25 }),
    features: [Mission.place(kind, Mission.box({ left: x, right: x + 0.2, bottom: -3.0, top: 3.0 }), 0.15)],
}

curb_mission : F64 -> Mission.Spec
curb_mission = |x| barrier_mission(HighCurb, x)

# Pomalu (krátký plyn a dojetí) k obrubníku: auto jen zastaví, mise běží
expect {
    mission = curb_mission(2.5)
    nudged = run(mission, Game.start(mission), gas, 40)
    s = run(mission, nudged, idle, 120)
    front = Car.outline(s.car).x + 4.26 / 2.0
    s.status == Running and s.car.speed == 0.0 and front <= 2.5 and front > 2.45
}

# Auto u obrubníku: s plynem jen dotlačí zbylé milimetry, dál nepojede;
# volantem točit jde a couvnout jde
expect {
    mission = curb_mission(2.5)
    at_curb = run(mission, run(mission, Game.start(mission), gas, 40), idle, 120)
    pushed = run(mission, at_curb, gas, 120)
    turned = run(mission, at_curb, { ..idle, steer_input: 1.0 }, 30)
    backed = run(mission, at_curb, reverse, 60)
    pushed.status == Running and pushed.car.x - at_curb.car.x < 0.05 and Car.outline(pushed.car).x + 4.26 / 2.0 <= 2.5 and turned.car.steer > 0.2 and turned.car.x == at_curb.car.x and backed.car.x < at_curb.car.x - 0.3
}

# Rychle do obrubníku: náraz
expect {
    mission = curb_mission(6.0)
    s = run(mission, Game.start(mission), gas, 300)
    s.status == Crashed(HighCurb)
}

# Zeď je překážka i při malé rychlosti
expect {
    mission = barrier_mission(Wall, 2.5)
    s = run(mission, run(mission, Game.start(mission), gas, 40), idle, 120)
    s.status == Crashed(Wall)
}

# --- Seříznuté rohy ---

# Auto hráče má stejné seříznutí rohů jako zaparkovaný Citroën C4
expect Car.chamfer == Mission.car_size(CitroenC4).chamfer

# Vytáčení z řady kolem rohu zaparkovaného auta: zadní roh auta hráče by
# obdélníkem zasáhl přední roh auta za ním, seříznuté rohy se ale minou
expect {
    car = { ..Car.at_rest({ x: 0.0, y: 0.0, heading: deg(30.0) }), speed: 0.0 }
    body = Car.body(car)
    # Zadní pravý roh obdélníku auta hráče
    rear_right = match List.first(Collision.corners(body.rect)) {
        Ok(p) => p
        Err(_) => { x: 0.0, y: 0.0 }
    }
    # Zaparkovaný C4 vlevo dole: jeho přední levý roh zasahuje 5 cm na
    # sever i na východ od rohu hráče
    parked = Mission.parked_car(CitroenC4, 0xffffff, { x: rear_right.x + 0.05 - 2.13, y: rear_right.y + 0.05 - 0.885, heading: 0.0 })
    mission = { ..barrier_mission(Wall, 50.0), features: [parked] }
    Collision.overlaps(Collision.plain(body.rect), Collision.plain(parked.rect)) and collide(mission, car) == Free
}
