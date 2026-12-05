app [step!, car_spec!, wheel_angles!] { pf: platform "../platform/main.roc" }

import Car

step! = |state, controls| Car.step(state, controls)

car_spec! = |_unused| Car.spec

wheel_angles! = |steer| Car.wheel_angles(steer)
