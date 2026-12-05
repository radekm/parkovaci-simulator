# Důkaz, že se dají všechny mise splnit: předem nahrané sekvence vstupů
# (stejné jako z klávesnice) přehrané přes Game.step musí skončit
# zaparkováním. Sekvence našel nástroj tools/solve-missions.mjs.
#
# Úsek = ovládání držené po daný počet kroků (1 krok = 1/60 s). Volant se
# v sekvencích točí jen při stání, aby šly snadno vyhledat; hráč může
# točit i za jízdy.

import Game
import Mission
import Missions

MissionSolutions :: [].{
    Segment : { throttle : F64, steer_input : F64, brake : F64, steps : U64 }

    # Přehraje úseky od startu mise a vrátí konečný stav
    replay : Mission.Spec, List(Segment) -> Game.State
    replay = |mission, segments| {
        var $state = Game.start(mission)
        for segment in segments {
            controls = { throttle: segment.throttle, steer_input: segment.steer_input, brake: segment.brake, dt }
            var $i = 0
            while $i < segment.steps {
                $state = Game.step(mission, $state, controls)
                $i = $i + 1
            }
        }
        $state
    }
}

dt = 1.0 / 60.0

# Výsledek přehrání sekvence v misi s daným indexem (0 = první mise)
outcome : U64, List(MissionSolutions.Segment) -> Game.Status
outcome = |index, segments| match Missions.get(index) {
    Ok(mission) => MissionSolutions.replay(mission, segments).status
    Err(_) => Running
}

expect outcome(0, solution_1) == Parked
expect outcome(1, solution_2) == Parked
expect outcome(2, solution_3) == Parked
expect outcome(3, solution_4) == Parked
expect outcome(4, solution_5) == Parked

# Kontrola testu samotného: stejná sekvence v jiné misi neuspěje
expect outcome(1, solution_1) != Parked
expect outcome(3, solution_3) != Parked

# Kdo v podélném stání vpravo začne couvat o 1,5 m později, narazí do
# zadního auta
expect {
    late = List.map(solution_1, |segment| if segment.steps == 680 { { ..segment, steps: 720 } } else { segment })
    outcome(0, late) == Crashed(Car)
}

# 1. Podélné stání vpravo
solution_1 : List(MissionSolutions.Segment)
solution_1 = [
    { throttle: 1.0, steer_input: 0.0, brake: 0.0, steps: 680 },
    { throttle: 0.0, steer_input: 0.0, brake: 1.0, steps: 30 },
    { throttle: 0.0, steer_input: -1.0, brake: 0.0, steps: 73 },
    { throttle: -1.0, steer_input: 0.0, brake: 0.0, steps: 168 },
    { throttle: 0.0, steer_input: 0.0, brake: 1.0, steps: 22 },
    { throttle: 0.0, steer_input: 1.0, brake: 0.0, steps: 146 },
    { throttle: -1.0, steer_input: 0.0, brake: 0.0, steps: 164 },
    { throttle: 0.0, steer_input: 0.0, brake: 1.0, steps: 22 },
    { throttle: 0.0, steer_input: -1.0, brake: 0.0, steps: 73 },
    { throttle: 1.0, steer_input: 0.0, brake: 0.0, steps: 20 },
    { throttle: 0.0, steer_input: 0.0, brake: 0.0, steps: 61 },
]

# 2. Podélné stání vlevo
solution_2 : List(MissionSolutions.Segment)
solution_2 = [
    { throttle: 1.0, steer_input: 0.0, brake: 0.0, steps: 684 },
    { throttle: 0.0, steer_input: 0.0, brake: 1.0, steps: 30 },
    { throttle: 0.0, steer_input: 1.0, brake: 0.0, steps: 73 },
    { throttle: -1.0, steer_input: 0.0, brake: 0.0, steps: 168 },
    { throttle: 0.0, steer_input: 0.0, brake: 1.0, steps: 22 },
    { throttle: 0.0, steer_input: -1.0, brake: 0.0, steps: 146 },
    { throttle: -1.0, steer_input: 0.0, brake: 0.0, steps: 172 },
    { throttle: 0.0, steer_input: 0.0, brake: 1.0, steps: 22 },
    { throttle: 0.0, steer_input: 1.0, brake: 0.0, steps: 73 },
    { throttle: 0.0, steer_input: 0.0, brake: 0.0, steps: 61 },
]

# 3. Kolmé stání
solution_3 : List(MissionSolutions.Segment)
solution_3 = [
    { throttle: 1.0, steer_input: 0.0, brake: 0.0, steps: 320 },
    { throttle: 0.0, steer_input: 0.0, brake: 1.0, steps: 30 },
    { throttle: 0.0, steer_input: 1.0, brake: 0.0, steps: 73 },
    { throttle: 1.0, steer_input: 0.0, brake: 0.0, steps: 210 },
    { throttle: 0.0, steer_input: 0.0, brake: 1.0, steps: 30 },
    { throttle: 0.0, steer_input: -1.0, brake: 0.0, steps: 73 },
    { throttle: 1.0, steer_input: 0.0, brake: 0.0, steps: 110 },
    { throttle: 0.0, steer_input: 0.0, brake: 1.0, steps: 24 },
    { throttle: 0.0, steer_input: 0.0, brake: 0.0, steps: 61 },
]

# 4. Šikmé stání
solution_4 : List(MissionSolutions.Segment)
solution_4 = [
    { throttle: 1.0, steer_input: 0.0, brake: 0.0, steps: 312 },
    { throttle: 0.0, steer_input: 0.0, brake: 1.0, steps: 30 },
    { throttle: 0.0, steer_input: 1.0, brake: 0.0, steps: 73 },
    { throttle: 1.0, steer_input: 0.0, brake: 0.0, steps: 166 },
    { throttle: 0.0, steer_input: 0.0, brake: 1.0, steps: 28 },
    { throttle: 0.0, steer_input: -1.0, brake: 0.0, steps: 73 },
    { throttle: 1.0, steer_input: 0.0, brake: 0.0, steps: 130 },
    { throttle: 0.0, steer_input: 0.0, brake: 1.0, steps: 26 },
    { throttle: 0.0, steer_input: 0.0, brake: 0.0, steps: 61 },
]

# 5. Kolmé stání v úzkém prostoru (na tři zátahy: couvat, dopředu, couvat)
solution_5 : List(MissionSolutions.Segment)
solution_5 = [
    { throttle: 1.0, steer_input: 0.0, brake: 0.0, steps: 480 },
    { throttle: 0.0, steer_input: 0.0, brake: 1.0, steps: 30 },
    { throttle: 0.0, steer_input: -1.0, brake: 0.0, steps: 73 },
    { throttle: 1.0, steer_input: 0.0, brake: 0.0, steps: 24 },
    { throttle: 0.0, steer_input: 0.0, brake: 1.0, steps: 6 },
    { throttle: 0.0, steer_input: 1.0, brake: 0.0, steps: 123 },
    { throttle: -1.0, steer_input: 0.0, brake: 0.0, steps: 147 },
    { throttle: 0.0, steer_input: 0.0, brake: 1.0, steps: 21 },
    { throttle: 0.0, steer_input: -1.0, brake: 0.0, steps: 123 },
    { throttle: 1.0, steer_input: 0.0, brake: 0.0, steps: 48 },
    { throttle: 0.0, steer_input: 0.0, brake: 1.0, steps: 11 },
    { throttle: 0.0, steer_input: 1.0, brake: 0.0, steps: 146 },
    { throttle: -1.0, steer_input: 0.0, brake: 0.0, steps: 188 },
    { throttle: 0.0, steer_input: 0.0, brake: 1.0, steps: 23 },
    { throttle: 0.0, steer_input: -1.0, brake: 0.0, steps: 73 },
    { throttle: -1.0, steer_input: 0.0, brake: 0.0, steps: 114 },
    { throttle: 0.0, steer_input: 0.0, brake: 1.0, steps: 20 },
    { throttle: 0.0, steer_input: 0.0, brake: 0.0, steps: 59 },
]
