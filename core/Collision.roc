# Natočené obdélníky na rovině země a test jejich průniku (SAT – věta
# o oddělující ose).
#
# Dva konvexní mnohoúhelníky se neprotínají právě tehdy, když existuje osa,
# na kterou se jejich průměty nepřekrývají. U dvou obdélníků stačí vyzkoušet
# čtyři osy: směr a kolmici každého z nich.

import Vec2

Collision :: [].{
    # Obdélník daný středem (x, y), natočením a rozměry. `length` se měří
    # ve směru `heading`, `width` kolmo na něj.
    Rect : { x : F64, y : F64, heading : F64, length : F64, width : F64 }

    # Rohy obdélníku proti směru hodinových ručiček: vpravo vzadu, vpravo
    # vpředu, vlevo vpředu, vlevo vzadu
    corners : Rect -> List(Vec2.Point)
    corners = |rect| {
        frame = frame_of(rect)
        [
            corner(frame, -1.0, -1.0),
            corner(frame, 1.0, -1.0),
            corner(frame, 1.0, 1.0),
            corner(frame, -1.0, 1.0),
        ]
    }

    # Překrývají se obdélníky? Pouhý dotek hran se za průnik nepočítá.
    overlaps : Rect, Rect -> Bool
    overlaps = |a, b| {
        fa = frame_of(a)
        fb = frame_of(b)
        overlap_on(fa, fb, fa.dir) and overlap_on(fa, fb, fa.side) and overlap_on(fa, fb, fb.dir) and overlap_on(fa, fb, fb.side)
    }

    # Leží celý obdélník `inner` uvnitř obdélníku `outer`? (Obdélník je
    # konvexní, takže stačí ověřit jeho rohy.)
    contains : Rect, Rect -> Bool
    contains = |outer, inner| {
        frame = frame_of(outer)
        List.all(corners(inner), |point| contains_point(frame, point))
    }
}

# Obdélník jako střed, jednotkový směr, jednotková kolmice a poloviční rozměry
Frame : { center : Vec2.Point, dir : Vec2.Point, side : Vec2.Point, half_length : F64, half_width : F64 }

frame_of : Collision.Rect -> Frame
frame_of = |rect| {
    dir = Vec2.from_angle(rect.heading)
    {
        center: { x: rect.x, y: rect.y },
        dir,
        side: Vec2.perpendicular(dir),
        half_length: rect.length / 2.0,
        half_width: rect.width / 2.0,
    }
}

corner : Frame, F64, F64 -> Vec2.Point
corner = |frame, along, across| {
    forward = Vec2.scale(frame.dir, along * frame.half_length)
    sideways = Vec2.scale(frame.side, across * frame.half_width)
    Vec2.add(frame.center, Vec2.add(forward, sideways))
}

# Polovina délky průmětu obdélníku na osu `axis` (jednotkový vektor)
projected_radius : Frame, Vec2.Point -> F64
projected_radius = |frame, axis| {
    frame.half_length * F64.abs(Vec2.dot(frame.dir, axis)) + frame.half_width * F64.abs(Vec2.dot(frame.side, axis))
}

# Překrývají se průměty obou obdélníků na osu? (s tolerancí na zaokrouhlení)
overlap_on : Frame, Frame, Vec2.Point -> Bool
overlap_on = |a, b, axis| {
    distance = F64.abs(Vec2.dot(Vec2.sub(b.center, a.center), axis))
    distance < projected_radius(a, axis) + projected_radius(b, axis) - epsilon
}

contains_point : Frame, Vec2.Point -> Bool
contains_point = |frame, point| {
    offset = Vec2.sub(point, frame.center)
    F64.abs(Vec2.dot(offset, frame.dir)) <= frame.half_length + epsilon and F64.abs(Vec2.dot(offset, frame.side)) <= frame.half_width + epsilon
}

epsilon = 1.0e-9

# --- Testy ---

deg : F64 -> F64
deg = |degrees| degrees * F64.pi / 180.0

box : F64, F64, F64, F64, F64 -> Collision.Rect
box = |x, y, heading, length, width| { x, y, heading, length, width }

close : F64, F64 -> Bool
close = |a, b| F64.abs(a - b) < 1.0e-9

# Rohy osově zarovnaného obdélníku
expect {
    points = Collision.corners(box(1.0, 2.0, 0.0, 4.0, 2.0))
    points == [{ x: -1.0, y: 1.0 }, { x: 3.0, y: 1.0 }, { x: 3.0, y: 3.0 }, { x: -1.0, y: 3.0 }]
}

# Rohy obdélníku otočeného o 90°: délka míří po ose y
expect {
    points = Collision.corners(box(0.0, 0.0, deg(90.0), 4.0, 2.0))
    match List.get(points, 1) {
        Ok(p) => close(p.x, 1.0) and close(p.y, 2.0)
        Err(_) => Bool.False
    }
}

# Osově zarovnané obdélníky: překryv, mezera a pouhý dotek
expect Collision.overlaps(box(0.0, 0.0, 0.0, 4.0, 2.0), box(3.0, 0.5, 0.0, 4.0, 2.0))
expect !Collision.overlaps(box(0.0, 0.0, 0.0, 4.0, 2.0), box(4.5, 0.0, 0.0, 4.0, 2.0))
expect !Collision.overlaps(box(0.0, 0.0, 0.0, 4.0, 2.0), box(4.0, 0.0, 0.0, 4.0, 2.0))
expect !Collision.overlaps(box(0.0, 0.0, 0.0, 4.0, 2.0), box(0.0, 2.0, 0.0, 4.0, 2.0))

# Průnik je symetrický a obdélník se překrývá sám se sebou
expect {
    a = box(0.0, 0.0, deg(30.0), 4.0, 2.0)
    b = box(2.5, 1.5, deg(-20.0), 3.0, 1.0)
    Collision.overlaps(a, b) == Collision.overlaps(b, a) and Collision.overlaps(a, a)
}

# Natočený obdélník: osově zarovnané obálky (AABB) se překrývají, ale
# obdélníky ne – rozhodne až osa natočeného obdélníku
expect {
    diamond = box(0.0, 0.0, deg(45.0), 2.0, 2.0)
    # obálka kosočtverce sahá do ±1,414; čtverec v rohu obálky se ho nedotkne
    corner_box = box(1.3, 1.3, 0.0, 0.6, 0.6)
    !Collision.overlaps(diamond, corner_box) and !Collision.overlaps(corner_box, diamond)
}

# Natočený obdélník, který do druhého zasahuje jen rohem
expect {
    diamond = box(0.0, 0.0, deg(45.0), 2.0, 2.0)
    wall = box(2.0, 0.0, 0.0, 1.4, 4.0)
    Collision.overlaps(diamond, wall)
}

# Křížem přes sebe položené tenké obdélníky (žádný roh neleží v druhém)
expect Collision.overlaps(box(0.0, 0.0, 0.0, 10.0, 0.2), box(0.0, 0.0, deg(90.0), 10.0, 0.2))

# Obdélník uvnitř obdélníku, včetně natočení
expect Collision.contains(box(0.0, 0.0, 0.0, 6.0, 2.5), box(0.5, 0.0, deg(5.0), 4.26, 1.77))
expect !Collision.contains(box(0.0, 0.0, 0.0, 6.0, 2.5), box(0.5, 0.0, deg(25.0), 4.26, 1.77))
expect !Collision.contains(box(0.0, 0.0, 0.0, 6.0, 2.5), box(1.0, 0.0, 0.0, 4.26, 1.77))
expect !Collision.contains(box(0.0, 0.0, 0.0, 4.0, 2.0), box(0.0, 0.0, 0.0, 6.0, 1.0))
# Shodný obdélník leží uvnitř (hrana na hraně)
expect Collision.contains(box(1.0, 2.0, deg(60.0), 5.0, 2.5), box(1.0, 2.0, deg(60.0), 5.0, 2.5))
