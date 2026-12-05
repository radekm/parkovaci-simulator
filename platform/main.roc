platform ""
    requires {
        step! : CarState, Controls => CarState,
        car_spec! : U32 => CarSpec,
        wheel_angles! : F64 => WheelAngles,
        mission_count! : U32 => U32,
        mission_info! : U32 => MissionInfo,
        mission_feature! : U32, U32 => FeatureInfo,
        game_start! : U32 => GameState,
        game_step! : U32, GameState, Controls => GameState,
    }
    exposes []
    packages {}
    provides {
        "roc_step": step_for_host!,
        "roc_car_spec": car_spec_for_host!,
        "roc_wheel_angles": wheel_angles_for_host!,
        "roc_mission_count": mission_count_for_host!,
        "roc_mission_info": mission_info_for_host!,
        "roc_mission_feature": mission_feature_for_host!,
        "roc_game_start": game_start_for_host!,
        "roc_game_step": game_step_for_host!,
    }
    targets: {
        inputs_dir: "targets/",
        wasm32: {
            # host.wasm je prázdný relokovatelný WASM objekt, generuje ho scripts/build-core.sh.
            # Veškerou práci hostitele dělá JavaScript v prohlížeči.
            inputs: ["host.wasm", app],
            output: Shared,
            exports: [
                "roc_step",
                "roc_car_spec",
                "roc_wheel_angles",
                "roc_mission_count",
                "roc_mission_info",
                "roc_mission_feature",
                "roc_game_start",
                "roc_game_step",
            ],
        },
    }

# Rozložení záznamů v paměti a význam číselných kódů jsou popsané
# v docs/rozhrani.md. Přes hranici jdou jen záznamy s poli F64.

# Stav auta; (x, y) je střed zadní nápravy
CarState : { x : F64, y : F64, heading : F64, speed : F64, steer : F64, distance : F64 }

# Vstup z klávesnice za jeden krok simulace
Controls : { throttle : F64, steer_input : F64, brake : F64, dt : F64 }

# Rozměry a parametry auta hráče
CarSpec : {
    length : F64,
    width : F64,
    wheelbase : F64,
    rear_overhang : F64,
    track : F64,
    max_steer : F64,
    steering_ratio : F64,
}

# Natočení levého a pravého předního kola pro daný `steer`
WheelAngles : { left : F64, right : F64 }

# Start auta, cílový obdélník a počet prvků scény
MissionInfo : {
    start_x : F64,
    start_y : F64,
    start_heading : F64,
    target_x : F64,
    target_y : F64,
    target_heading : F64,
    target_length : F64,
    target_width : F64,
    feature_count : F64,
}

# Jeden prvek scény (natočený obdélník) s kódem druhu, modelu a barvy
FeatureInfo : {
    kind : F64,
    model : F64,
    color : F64,
    x : F64,
    y : F64,
    heading : F64,
    length : F64,
    width : F64,
    height : F64,
}

# Stav mise: auto, doba stání v cíli, stav a druh překážky při nárazu
GameState : {
    x : F64,
    y : F64,
    heading : F64,
    speed : F64,
    steer : F64,
    distance : F64,
    parked_time : F64,
    status : F64,
    obstacle : F64,
}

step_for_host! : CarState, Controls => CarState
step_for_host! = |state, controls| step!(state, controls)

wheel_angles_for_host! : F64 => WheelAngles
wheel_angles_for_host! = |steer| wheel_angles!(steer)

# Argument nemá význam; WASM ABI neumí předat prázdný záznam
car_spec_for_host! : U32 => CarSpec
car_spec_for_host! = |unused| car_spec!(unused)

# Argument nemá význam (viz car_spec)
mission_count_for_host! : U32 => U32
mission_count_for_host! = |unused| mission_count!(unused)

mission_info_for_host! : U32 => MissionInfo
mission_info_for_host! = |mission| mission_info!(mission)

mission_feature_for_host! : U32, U32 => FeatureInfo
mission_feature_for_host! = |mission, index| mission_feature!(mission, index)

game_start_for_host! : U32 => GameState
game_start_for_host! = |mission| game_start!(mission)

game_step_for_host! : U32, GameState, Controls => GameState
game_step_for_host! = |mission, state, controls| game_step!(mission, state, controls)
