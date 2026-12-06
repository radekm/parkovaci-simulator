# Model osobního auta pro parkovací rychlosti.
#
# Poloha auta (x, y) je střed ZADNÍ nápravy. Pohyb popisuje kinematický
# „bicycle“ model: zadní kola se nesmýkají do strany, takže auto jede po
# kružnici se středem na prodloužení zadní nápravy. Přesně tak se chová
# skutečné auto při malé rychlosti – zadek „vybírá“ zatáčku uvnitř a příď
# se vytáčí ven.
#
# Úhel `steer` je natočení předních kol pomyslného kola uprostřed přední
# nápravy (Ackermannova geometrie). Skutečné vnitřní kolo se natáčí víc
# a vnější méně; to počítá `wheel_angles`.

import Collision

Car :: [].{
    Spec : {
        length : F64,
        width : F64,
        wheelbase : F64,
        rear_overhang : F64,
        track : F64,
        max_steer : F64,
        steering_ratio : F64,
    }

    # distance: ujetá dráha zadní nápravy se znaménkem (pro otáčení kol)
    State : { x : F64, y : F64, heading : F64, speed : F64, steer : F64, distance : F64 }

    # throttle: +1 šipka nahoru, -1 šipka dolů, 0 nic
    # steer_input: +1 doleva, -1 doprava
    # brake: 1 mezerník, jinak 0
    Controls : { throttle : F64, steer_input : F64, brake : F64, dt : F64 }

    # Rozměry a parametry auta – Citroën C4 (1. generace, 5 dveří)
    spec : Spec
    spec = {
        length: 4.26,
        width: 1.77,
        wheelbase: 2.61,
        rear_overhang: 0.73,
        track: 1.50,
        # Rejd předních kol odpovídá průměru otáčení ~10,6 m mezi obrubníky
        max_steer: deg(34.0),
        # Poměr natočení volantu a kol (1,5 otáčky volantu na doraz)
        steering_ratio: 16.0,
    }

    # Stav auta na začátku mise
    at_rest : { x : F64, y : F64, heading : F64 } -> State
    at_rest = |{ x, y, heading }| { x, y, heading, speed: 0.0, steer: 0.0, distance: 0.0 }

    # Jeden krok simulace
    step : State, Controls -> State
    step = |state, controls| {
        steer = steer_after(state.steer, controls.steer_input, controls.dt)
        speed = speed_after(state.speed, controls)
        travel = speed * controls.dt
        pose = move_along_arc(state, travel, curvature(steer))
        { x: pose.x, y: pose.y, heading: pose.heading, speed, steer, distance: state.distance + travel }
    }

    # Obrys karoserie (kolizní obdélník). Střed obdélníku leží před zadní
    # nápravou o polovinu délky minus zadní převis.
    outline : State -> Collision.Rect
    outline = |state| {
        offset = spec.length / 2.0 - spec.rear_overhang
        {
            x: state.x + offset * F64.cos(state.heading),
            y: state.y + offset * F64.sin(state.heading),
            heading: state.heading,
            length: spec.length,
            width: spec.width,
        }
    }

    # Seříznutí rohů karoserie (zaoblené rohy v půdorysu), změřené z 3D
    # modelu tak, aby celá karoserie zůstala uvnitř. Musí odpovídat
    # `Mission.car_size(CitroenC4)`.
    chamfer : Collision.Chamfer
    chamfer = { front: 0.37, rear: 0.29 }

    # Kolizní tvar karoserie: obrys se seříznutými rohy
    body : State -> Collision.Shape
    body = |state| { rect: outline(state), chamfer }

    # Natočení levého a pravého předního kola (Ackermann)
    wheel_angles : F64 -> { left : F64, right : F64 }
    wheel_angles = |steer| {
        if F64.abs(steer) < 1.0e-9 {
            { left: 0.0, right: 0.0 }
        } else {
            # Poloměr zatáčení středu zadní nápravy (se znaménkem: + doleva)
            radius = spec.wheelbase / F64.tan(steer)
            half_track = spec.track / 2.0
            {
                left: F64.atan(spec.wheelbase / (radius - half_track)),
                right: F64.atan(spec.wheelbase / (radius + half_track)),
            }
        }
    }
}

# --- Parametry jízdy ---

# Nejvyšší rychlost vpřed (8 km/h) a vzad (6 km/h) v m/s
max_speed_forward = 8.0 / 3.6
max_speed_reverse = 6.0 / 3.6
# Největší zrychlení rozjezdu (m/s²) a časová konstanta náběhu rychlosti (s)
max_acceleration = 1.0
min_acceleration = 0.15
acceleration_time = 0.8
# Zpomalení bez plynu (valivý odpor + motor), brzdou a šipkou proti směru jízdy
coast_deceleration = 1.5
brake_deceleration = 4.5
reverse_deceleration = 3.0
# Rychlost otáčení volantu: 1,5 otáčky za 1,2 s
steering_wheel_rate = deg(450.0)

deg : F64 -> F64
deg = |degrees| degrees * F64.pi / 180.0

clamp : F64, F64, F64 -> F64
clamp = |value, low, high| F64.max(low, F64.min(high, value))

# Posune hodnotu k cíli nejvýše o `delta`
move_toward : F64, F64, F64 -> F64
move_toward = |value, target, delta| {
    if value < target {
        F64.min(value + delta, target)
    } else {
        F64.max(value - delta, target)
    }
}

steer_after : F64, F64, F64 -> F64
steer_after = |steer, steer_input, dt| {
    wheel_rate = steering_wheel_rate / Car.spec.steering_ratio
    max = Car.spec.max_steer
    clamp(steer + steer_input * wheel_rate * dt, -max, max)
}

speed_after : F64, Car.Controls -> F64
speed_after = |speed, controls| {
    { throttle, brake, dt } = { throttle: controls.throttle, brake: controls.brake, dt: controls.dt }
    if brake > 0.0 {
        move_toward(speed, 0.0, brake_deceleration * dt)
    } else if throttle == 0.0 {
        move_toward(speed, 0.0, coast_deceleration * dt)
    } else if speed * throttle < 0.0 {
        # Šipka proti směru jízdy: nejdřív brzdí, rozjede se až po zastavení
        move_toward(speed, 0.0, reverse_deceleration * dt)
    } else {
        max_speed = if throttle > 0.0 { max_speed_forward } else { max_speed_reverse }
        current = F64.abs(speed)
        # Plynulý náběh: zrychlení klesá, jak se rychlost blíží maximu
        # (minimum zaručí, že maxima opravdu dosáhne)
        acceleration = clamp((max_speed - current) / acceleration_time, min_acceleration, max_acceleration)
        new_speed = F64.min(max_speed, current + acceleration * dt)
        if throttle > 0.0 { new_speed } else { -new_speed }
    }
}

# Křivost dráhy zadní nápravy (1/poloměr, kladná doleva)
curvature : F64 -> F64
curvature = |steer| F64.tan(steer) / Car.spec.wheelbase

# Přesný posun po kružnici o délku oblouku `distance` (záporná = couvání)
move_along_arc : Car.State, F64, F64 -> { x : F64, y : F64, heading : F64 }
move_along_arc = |state, distance, kappa| {
    heading = state.heading
    if F64.abs(kappa * distance) < 1.0e-9 {
        {
            x: state.x + distance * F64.cos(heading),
            y: state.y + distance * F64.sin(heading),
            heading,
        }
    } else {
        new_heading = heading + kappa * distance
        {
            x: state.x + (F64.sin(new_heading) - F64.sin(heading)) / kappa,
            y: state.y - (F64.cos(new_heading) - F64.cos(heading)) / kappa,
            heading: new_heading,
        }
    }
}

# --- Testy ---

dt = 1.0 / 60.0

close : F64, F64 -> Bool
close = |a, b| F64.abs(a - b) < 1.0e-6

# Simuluje `steps` kroků se stejným ovládáním
drive : Car.State, Car.Controls, U64 -> Car.State
drive = |state, controls, steps| {
    var $s = state
    var $i = 0
    while $i < steps {
        $s = Car.step($s, controls)
        $i = $i + 1
    }
    $s
}

start = Car.at_rest({ x: 0.0, y: 0.0, heading: 0.0 })
gas = { throttle: 1.0, steer_input: 0.0, brake: 0.0, dt }
reverse = { throttle: -1.0, steer_input: 0.0, brake: 0.0, dt }
idle = { throttle: 0.0, steer_input: 0.0, brake: 0.0, dt }

# Rovně vpřed: auto zůstává na ose x a nepřekročí 8 km/h
expect {
    s = drive(start, gas, 600)
    close(s.y, 0.0) and close(s.heading, 0.0) and close(s.speed, max_speed_forward) and s.x > 10.0 and close(s.distance, s.x)
}

# Rozjezd je plynulý: po 1 s ještě není na maximu, po 4 s už ano
expect {
    after1 = drive(start, gas, 60)
    after4 = drive(start, gas, 240)
    after1.speed > 0.5 and after1.speed < max_speed_forward - 0.1 and close(after4.speed, max_speed_forward)
}

# Couvání: maximálně 6 km/h dozadu
expect {
    s = drive(start, reverse, 600)
    close(s.speed, -max_speed_reverse) and s.x < -10.0
}

# Šipka dolů za jízdy vpřed nejdřív zabrzdí, pak teprve couvá
expect {
    moving = drive(start, gas, 600)
    braking = drive(moving, reverse, 10)
    stopped = drive(moving, reverse, 45)
    braking.speed > 0.0 and braking.speed < moving.speed and stopped.speed <= 0.0
}

# Mezerník zastaví z plné rychlosti do 0,5 s a auto stojí
expect {
    moving = drive(start, gas, 600)
    s = drive(moving, { throttle: 1.0, steer_input: 0.0, brake: 1.0, dt }, 30)
    s.speed == 0.0
}

# Bez plynu auto samo zastaví a necouvá: z 8 km/h do 1,5 s a na méně
# než 1,7 m (puštění šipky skoro jako jemné brzdění), ale ne hned
expect {
    moving = drive(start, gas, 600)
    slowing = drive(moving, idle, 30)
    s = drive(moving, idle, 90)
    after = drive(moving, idle, 600)
    slowing.speed > 0.5 and s.speed == 0.0 and s.x - moving.x < 1.7 and after.speed == 0.0
}

# Volant zůstane natočený a nepřekročí doraz
expect {
    turned = drive(start, { throttle: 0.0, steer_input: 1.0, brake: 0.0, dt }, 600)
    kept = drive(turned, idle, 60)
    close(turned.steer, Car.spec.max_steer) and close(kept.steer, Car.spec.max_steer)
}

# Na plný rejd opíše zadní náprava kružnici o poloměru rozvor / tan(rejd)
expect {
    full_left = { ..start, steer: Car.spec.max_steer, speed: max_speed_forward }
    radius = Car.spec.wheelbase / F64.tan(Car.spec.max_steer)
    s = drive(full_left, gas, 300)
    # střed otáčení leží vlevo od auta ve vzdálenosti `radius`
    dx = s.x - 0.0
    dy = s.y - radius
    F64.abs(F64.sqrt(dx * dx + dy * dy) - radius) < 1.0e-6 and s.heading > 0.0
}

# Průměr otáčení mezi obrubníky (stopa vnějšího předního kola) odpovídá
# skutečnému C4: zhruba 10,6 m
expect {
    radius = Car.spec.wheelbase / F64.tan(Car.spec.max_steer)
    outer_wheel = radius + Car.spec.track / 2.0
    diameter = 2.0 * F64.sqrt(outer_wheel * outer_wheel + Car.spec.wheelbase * Car.spec.wheelbase)
    diameter > 10.3 and diameter < 11.0
}

# Ackermann: vnitřní kolo je natočené víc než vnější
expect {
    angles = Car.wheel_angles(deg(20.0))
    angles.left > deg(20.0) and angles.right < deg(20.0) and angles.right > 0.0
}

# Obrys: zadní nárazník je 0,73 m za zadní nápravou, přední 3,53 m před ní
expect {
    rect = Car.outline(Car.at_rest({ x: 1.0, y: 2.0, heading: deg(90.0) }))
    close(rect.x, 1.0) and close(rect.y, 2.0 + 4.26 / 2.0 - 0.73) and rect.length == 4.26 and rect.width == 1.77
}

expect {
    rect = Car.outline(Car.at_rest({ x: 0.0, y: 0.0, heading: 0.0 }))
    back = rect.x - rect.length / 2.0
    front = rect.x + rect.length / 2.0
    close(back, -0.73) and close(front, 3.53)
}
