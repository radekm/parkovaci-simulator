app [step!, car_spec!, wheel_angles!, mission_count!, mission_info!, mission_feature!, game_start!, game_step!] { pf: platform "../platform/main.roc" }

# Převod mezi typy jádra a plochými záznamy čísel F64, které jdou přes
# hranici s JavaScriptem. Číselné kódy jsou popsané v docs/rozhrani.md.

import Car
import Game
import Mission
import Missions

step! = |state, controls| Car.step(state, controls)

car_spec! = |_unused| Car.spec

wheel_angles! = |steer| Car.wheel_angles(steer)

mission_count! = |_unused| U64.to_u32_wrap(List.len(Missions.all))

mission_info! = |index| {
    mission = mission_at(index)
    {
        start_x: mission.start.x,
        start_y: mission.start.y,
        start_heading: mission.start.heading,
        target_x: mission.target.x,
        target_y: mission.target.y,
        target_heading: mission.target.heading,
        target_length: mission.target.length,
        target_width: mission.target.width,
        feature_count: U64.to_f64(List.len(mission.features)),
    }
}

mission_feature! = |index, feature_index| {
    match List.get(mission_at(index).features, U32.to_u64(feature_index)) {
        Ok(feature) => {
            { model, color } = match feature.kind {
                ParkedCar(car) => { model: model_code(car.model), color: U32.to_f64(car.color) }
                _ => { model: -1.0, color: 0.0 }
            }
            {
                kind: kind_code(feature.kind),
                model,
                color,
                x: feature.rect.x,
                y: feature.rect.y,
                heading: feature.rect.heading,
                length: feature.rect.length,
                width: feature.rect.width,
                height: feature.height,
            }
        }
        Err(_) => { kind: -1.0, model: -1.0, color: 0.0, x: 0.0, y: 0.0, heading: 0.0, length: 0.0, width: 0.0, height: 0.0 }
    }
}

game_start! = |index| to_host(Game.start(mission_at(index)))

game_step! = |index, state, controls| to_host(Game.step(mission_at(index), from_host(state), controls))

# Mise podle indexu; neplatný index dá prázdnou scénu
mission_at = |index| match Missions.get(U32.to_u64(index)) {
    Ok(mission) => mission
    Err(_) => {
        start: { x: 0.0, y: 0.0, heading: 0.0 },
        target: Mission.box({ left: -3.0, right: 3.0, bottom: -1.25, top: 1.25 }),
        features: [],
    }
}

to_host = |state| {
    { status, obstacle } = match state.status {
        Running => { status: 0.0, obstacle: -1.0 }
        Parked => { status: 1.0, obstacle: -1.0 }
        Crashed(hit) => { status: 2.0, obstacle: obstacle_code(hit) }
    }
    car = state.car
    {
        x: car.x,
        y: car.y,
        heading: car.heading,
        speed: car.speed,
        steer: car.steer,
        distance: car.distance,
        parked_time: state.parked_time,
        status,
        obstacle,
    }
}

from_host = |flat| {
    status =
        if flat.status == 1.0 {
            Parked
        } else if flat.status == 2.0 {
            Crashed(obstacle_from_code(flat.obstacle))
        } else {
            Running
        }
    {
        car: { x: flat.x, y: flat.y, heading: flat.heading, speed: flat.speed, steer: flat.steer, distance: flat.distance },
        parked_time: flat.parked_time,
        status,
    }
}

kind_code = |kind| match kind {
    ParkedCar(_) => 0.0
    Wall => 1.0
    Pillar => 2.0
    HighCurb => 3.0
    LowCurb => 4.0
    Line => 5.0
    Sidewalk => 6.0
    Grass => 7.0
    Ceiling => 8.0
}

model_code = |model| match model {
    SkodaRapid => 0.0
    VwJetta => 1.0
    HyundaiIx25 => 2.0
    CitroenC4 => 3.0
}

obstacle_code = |obstacle| match obstacle {
    Car => 0.0
    Wall => 1.0
    Pillar => 2.0
    HighCurb => 3.0
}

obstacle_from_code = |code| {
    if code == 0.0 {
        Car
    } else if code == 1.0 {
        Wall
    } else if code == 2.0 {
        Pillar
    } else {
        HighCurb
    }
}
