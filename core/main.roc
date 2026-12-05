app [step!] { pf: platform "../platform/main.roc" }

# Prototyp z fáze 0: jen ověřuje cestu Roc -> WASM -> JavaScript.
# Skutečný model auta přijde ve fázi 2.
step! = |car, input| {
    speed = car.speed + input.throttle * input.dt
    x = car.x + speed * F64.cos(car.heading) * input.dt
    y = car.y + speed * F64.sin(car.heading) * input.dt
    { ..car, x, y, speed }
}
