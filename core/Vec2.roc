# Vektory v rovině země (x doprava/na východ, y nahoru/na sever).

Vec2 :: [].{
    Point : { x : F64, y : F64 }

    add : Point, Point -> Point
    add = |a, b| { x: a.x + b.x, y: a.y + b.y }

    sub : Point, Point -> Point
    sub = |a, b| { x: a.x - b.x, y: a.y - b.y }

    scale : Point, F64 -> Point
    scale = |a, factor| { x: a.x * factor, y: a.y * factor }

    dot : Point, Point -> F64
    dot = |a, b| a.x * b.x + a.y * b.y

    # Jednotkový vektor ve směru úhlu (měřeno od osy x proti směru hodinových ručiček)
    from_angle : F64 -> Point
    from_angle = |angle| { x: F64.cos(angle), y: F64.sin(angle) }

    # Kolmice otočená o 90° doleva
    perpendicular : Point -> Point
    perpendicular = |a| { x: -a.y, y: a.x }
}

close : F64, F64 -> Bool
close = |a, b| F64.abs(a - b) < 1.0e-9

expect Vec2.add({ x: 1.0, y: 2.0 }, { x: 0.5, y: -1.0 }) == { x: 1.5, y: 1.0 }
expect Vec2.sub({ x: 1.0, y: 2.0 }, { x: 0.5, y: -1.0 }) == { x: 0.5, y: 3.0 }
expect Vec2.scale({ x: 1.0, y: -2.0 }, 3.0) == { x: 3.0, y: -6.0 }
expect Vec2.dot({ x: 1.0, y: 2.0 }, { x: 3.0, y: 4.0 }) == 11.0
expect Vec2.perpendicular({ x: 1.0, y: 0.0 }) == { x: 0.0, y: 1.0 }

expect {
    v = Vec2.from_angle(F64.pi / 2.0)
    close(v.x, 0.0) and close(v.y, 1.0)
}
