platform ""
    requires { step! : Car, Input => Car }
    exposes []
    packages {}
    provides { "roc_step": step_for_host! }
    targets: {
        inputs_dir: "targets/",
        wasm32: {
            # host.wasm je prázdný relokovatelný WASM objekt, generuje ho scripts/build-core.sh.
            # Veškerou práci hostitele dělá JavaScript v prohlížeči.
            inputs: ["host.wasm", app],
            output: Shared,
            exports: ["roc_step"],
        },
    }

# Stav auta. Rozložení v paměti je popsané v docs/rozhrani.md.
Car : { x : F64, y : F64, heading : F64, speed : F64, steer : F64 }

# Vstup z klávesnice za jeden krok simulace.
Input : { throttle : F64, steer_input : F64, brake : F64, dt : F64 }

step_for_host! : Car, Input => Car
step_for_host! = |car, input| step!(car, input)
