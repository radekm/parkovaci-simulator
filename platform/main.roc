platform ""
    requires {
        step! : CarState, Controls => CarState,
        car_spec! : U32 => CarSpec,
        wheel_angles! : F64 => WheelAngles,
    }
    exposes []
    packages {}
    provides {
        "roc_step": step_for_host!,
        "roc_car_spec": car_spec_for_host!,
        "roc_wheel_angles": wheel_angles_for_host!,
    }
    targets: {
        inputs_dir: "targets/",
        wasm32: {
            # host.wasm je prázdný relokovatelný WASM objekt, generuje ho scripts/build-core.sh.
            # Veškerou práci hostitele dělá JavaScript v prohlížeči.
            inputs: ["host.wasm", app],
            output: Shared,
            exports: ["roc_step", "roc_car_spec", "roc_wheel_angles"],
        },
    }

# Rozložení záznamů v paměti je popsané v docs/rozhrani.md.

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

step_for_host! : CarState, Controls => CarState
step_for_host! = |state, controls| step!(state, controls)

# Natočení levého a pravého předního kola pro daný `steer`
WheelAngles : { left : F64, right : F64 }

wheel_angles_for_host! : F64 => WheelAngles
wheel_angles_for_host! = |steer| wheel_angles!(steer)

# Argument nemá význam; WASM ABI neumí předat prázdný záznam
car_spec_for_host! : U32 => CarSpec
car_spec_for_host! = |unused| car_spec!(unused)
