# Průběh mise: krok simulace a vyhodnocení úspěchu a selhání.
#
# Selhání: obrys auta zasáhne překážku (auto, zeď, sloup, vysoký obrubník).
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
            car = Car.step(state.car, controls)
            match Mission.first_hit(mission, Car.outline(car)) {
                Hit(obstacle) => {
                    # Auto zůstane v poslední poloze před nárazem a zastaví se
                    { car: { ..state.car, speed: 0.0 }, parked_time: 0.0, status: Crashed(obstacle) }
                }
                Clear => {
                    parked_time = if is_parked(mission, car) { state.parked_time + controls.dt } else { 0.0 }
                    status = if parked_time >= required_time - 1.0e-9 { Parked } else { Running }
                    { car, parked_time, status }
                }
            }
        }
        _ => state
    }

    # Platí v tomto okamžiku všechny podmínky zaparkování?
    is_parked : Mission.Spec, Car.State -> Bool
    is_parked = |mission, car| {
        stopped = F64.abs(car.speed) < max_parked_speed
        stopped and is_aligned(car.heading, mission.target.heading) and Collision.contains(mission.target, Car.outline(car))
    }

    # Je natočení auta rovnoběžné s osou místa s tolerancí ±10°? Směr
    # (čelem dovnitř či ven) nehraje roli, proto se porovnává modulo 180°.
    is_aligned : F64, F64 -> Bool
    is_aligned = |heading, axis| F64.abs(F64.sin(heading - axis)) <= F64.sin(max_heading_error) + 1.0e-12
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
