app [step!, car_spec!] { pf: platform "../platform/main.roc" }

import Car

step! = |state, controls| Car.step(state, controls)

car_spec! = |_unused| Car.spec
