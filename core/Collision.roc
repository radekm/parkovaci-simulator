# Tvary na rovině země a test jejich průniku (SAT – věta o oddělující ose).
#
# Základem je natočený obdélník (`Rect`). Auta mají v půdorysu zaoblené rohy,
# proto se u nich rohy obdélníku seříznou pod úhlem 45° (`Shape` – obecně
# osmiúhelník). Bez seříznutí by kolize hlásila náraz, i když mezi auty je
# vidět mezera (roh obdélníku trčí ~20–27 cm za zaoblený roh karoserie).
#
# Dva konvexní mnohoúhelníky se neprotínají právě tehdy, když existuje osa,
# na kterou se jejich průměty nepřekrývají. Stačí vyzkoušet kolmice ke všem
# hranám obou tvarů. Hrany seříznutého obdélníku mají jen čtyři různé
# směry: směr obdélníku, kolmici k němu a dvě úhlopříčky pod 45°.

import Vec2

Collision :: [].{
    # Obdélník daný středem (x, y), natočením a rozměry. `length` se měří
    # ve směru `heading`, `width` kolmo na něj.
    Rect : { x : F64, y : F64, heading : F64, length : F64, width : F64 }

    # Seříznutí rohů pod 45°: o kolik metrů se zkrátí každá z hran, které
    # se v rohu stýkají. Přední rohy (ve směru `heading`) a zadní zvlášť.
    Chamfer : { front : F64, rear : F64 }

    # Obdélník se seříznutými rohy
    Shape : { rect : Rect, chamfer : Chamfer }

    # Obdélník bez seříznutí (zdi, obrubníky, sloupy, cílové místo)
    plain : Rect -> Shape
    plain = |rect| { rect, chamfer: { front: 0.0, rear: 0.0 } }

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

    # Vrcholy tvaru proti směru hodinových ručiček, začíná se na zadní
    # hraně vpravo. Neseříznutý roh dá dva shodné vrcholy, což nevadí.
    vertices : Shape -> List(Vec2.Point)
    vertices = |shape| {
        frame = frame_of(shape.rect)
        hl = frame.half_length
        hw = frame.half_width
        f = shape.chamfer.front
        r = shape.chamfer.rear
        [
            local(frame, -hl + r, -hw),
            local(frame, hl - f, -hw),
            local(frame, hl, -hw + f),
            local(frame, hl, hw - f),
            local(frame, hl - f, hw),
            local(frame, -hl + r, hw),
            local(frame, -hl, hw - r),
            local(frame, -hl, -hw + r),
        ]
    }

    # Překrývají se tvary? Pouhý dotek hran se za průnik nepočítá.
    overlaps : Shape, Shape -> Bool
    overlaps = |a, b| {
        points_a = Collision.vertices(a)
        points_b = Collision.vertices(b)
        List.all(List.concat(axes(a.rect), axes(b.rect)), |axis| overlap_on(points_a, points_b, axis))
    }

    # Leží celý tvar `inner` uvnitř obdélníku `outer`? (Tvar je konvexní,
    # takže stačí ověřit jeho vrcholy.)
    contains : Rect, Shape -> Bool
    contains = |outer, inner| {
        frame = frame_of(outer)
        List.all(Collision.vertices(inner), |point| contains_point(frame, point))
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
corner = |frame, along, across| local(frame, along * frame.half_length, across * frame.half_width)

# Bod zadaný v soustavě obdélníku (podél směru, napříč doleva)
local : Frame, F64, F64 -> Vec2.Point
local = |frame, along, across| {
    forward = Vec2.scale(frame.dir, along)
    sideways = Vec2.scale(frame.side, across)
    Vec2.add(frame.center, Vec2.add(forward, sideways))
}

# Osy pro SAT: kolmice ke všem směrům hran seříznutého obdélníku. U
# neseříznutého obdélníku úhlopříčky nejsou potřeba, ale neuškodí – osa,
# na které se průměty nepřekrývají, tvary vždy odděluje.
axes : Collision.Rect -> List(Vec2.Point)
axes = |rect| {
    frame = frame_of(rect)
    [
        frame.dir,
        frame.side,
        Vec2.scale(Vec2.add(frame.dir, frame.side), inv_sqrt2),
        Vec2.scale(Vec2.sub(frame.dir, frame.side), inv_sqrt2),
    ]
}

inv_sqrt2 = 0.7071067811865476

# Průmět bodů na osu jako interval
project : List(Vec2.Point), Vec2.Point -> { low : F64, high : F64 }
project = |points, axis| {
    List.fold(
        points,
        { low: 1.0e300, high: -1.0e300 },
        |acc, point| {
            value = Vec2.dot(point, axis)
            {
                low: if value < acc.low { value } else { acc.low },
                high: if value > acc.high { value } else { acc.high },
            }
        },
    )
}

# Překrývají se průměty obou tvarů na osu? (s tolerancí na zaokrouhlení)
overlap_on : List(Vec2.Point), List(Vec2.Point), Vec2.Point -> Bool
overlap_on = |a, b, axis| {
    pa = project(a, axis)
    pb = project(b, axis)
    pa.low < pb.high - epsilon and pb.low < pa.high - epsilon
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

plain_box : F64, F64, F64, F64, F64 -> Collision.Shape
plain_box = |x, y, heading, length, width| Collision.plain(box(x, y, heading, length, width))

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
expect Collision.overlaps(plain_box(0.0, 0.0, 0.0, 4.0, 2.0), plain_box(3.0, 0.5, 0.0, 4.0, 2.0))
expect !Collision.overlaps(plain_box(0.0, 0.0, 0.0, 4.0, 2.0), plain_box(4.5, 0.0, 0.0, 4.0, 2.0))
expect !Collision.overlaps(plain_box(0.0, 0.0, 0.0, 4.0, 2.0), plain_box(4.0, 0.0, 0.0, 4.0, 2.0))
expect !Collision.overlaps(plain_box(0.0, 0.0, 0.0, 4.0, 2.0), plain_box(0.0, 2.0, 0.0, 4.0, 2.0))

# Průnik je symetrický a obdélník se překrývá sám se sebou
expect {
    a = box(0.0, 0.0, deg(30.0), 4.0, 2.0)
    b = box(2.5, 1.5, deg(-20.0), 3.0, 1.0)
    Collision.overlaps(Collision.plain(a), Collision.plain(b)) == Collision.overlaps(Collision.plain(b), Collision.plain(a)) and Collision.overlaps(Collision.plain(a), Collision.plain(a))
}

# Natočený obdélník: osově zarovnané obálky (AABB) se překrývají, ale
# obdélníky ne – rozhodne až osa natočeného obdélníku
expect {
    diamond = box(0.0, 0.0, deg(45.0), 2.0, 2.0)
    # obálka kosočtverce sahá do ±1,414; čtverec v rohu obálky se ho nedotkne
    corner_box = box(1.3, 1.3, 0.0, 0.6, 0.6)
    !Collision.overlaps(Collision.plain(diamond), Collision.plain(corner_box)) and !Collision.overlaps(Collision.plain(corner_box), Collision.plain(diamond))
}

# Natočený obdélník, který do druhého zasahuje jen rohem
expect {
    diamond = box(0.0, 0.0, deg(45.0), 2.0, 2.0)
    wall = box(2.0, 0.0, 0.0, 1.4, 4.0)
    Collision.overlaps(Collision.plain(diamond), Collision.plain(wall))
}

# Křížem přes sebe položené tenké obdélníky (žádný roh neleží v druhém)
expect Collision.overlaps(plain_box(0.0, 0.0, 0.0, 10.0, 0.2), plain_box(0.0, 0.0, deg(90.0), 10.0, 0.2))

# Obdélník uvnitř obdélníku, včetně natočení
expect Collision.contains(box(0.0, 0.0, 0.0, 6.0, 2.5), plain_box(0.5, 0.0, deg(5.0), 4.26, 1.77))
expect !Collision.contains(box(0.0, 0.0, 0.0, 6.0, 2.5), plain_box(0.5, 0.0, deg(25.0), 4.26, 1.77))
expect !Collision.contains(box(0.0, 0.0, 0.0, 6.0, 2.5), Collision.plain(box(1.0, 0.0, 0.0, 4.26, 1.77)))
expect !Collision.contains(box(0.0, 0.0, 0.0, 4.0, 2.0), Collision.plain(box(0.0, 0.0, 0.0, 6.0, 1.0)))
# Shodný obdélník leží uvnitř (hrana na hraně)
expect Collision.contains(box(1.0, 2.0, deg(60.0), 5.0, 2.5), plain_box(1.0, 2.0, deg(60.0), 5.0, 2.5))

# --- Seříznuté rohy ---

# Auto 4,26 × 1,77 m se seříznutím vpředu 0,37 m a vzadu 0,29 m
car : F64, F64, F64 -> Collision.Shape
car = |x, y, heading| { rect: box(x, y, heading, 4.26, 1.77), chamfer: { front: 0.37, rear: 0.29 } }

# Vrcholy seříznutého obdélníku
expect {
    points = Collision.vertices(car(0.0, 0.0, 0.0))
    points
    == [
        { x: -2.13 + 0.29, y: -0.885 },
        { x: 2.13 - 0.37, y: -0.885 },
        { x: 2.13, y: -0.885 + 0.37 },
        { x: 2.13, y: 0.885 - 0.37 },
        { x: 2.13 - 0.37, y: 0.885 },
        { x: -2.13 + 0.29, y: 0.885 },
        { x: -2.13, y: 0.885 - 0.29 },
        { x: -2.13, y: -0.885 + 0.29 },
    ]
}

# Bez seříznutí jsou vrcholy rohy obdélníku (každý dvakrát)
expect {
    points = Collision.vertices(plain_box(0.0, 0.0, 0.0, 4.0, 2.0))
    List.all(points, |p| F64.abs(p.x) == 2.0 and F64.abs(p.y) == 1.0) and List.len(points) == 8
}

# Roh proti rohu (situace při vytáčení z řady): obdélníky se v rozích
# překrývají o 20 × 20 cm, seříznuté tvary se ale nedotknou. Při překryvu
# 40 × 40 cm už ano.
expect {
    parked = car(0.0, 0.0, 0.0)
    near = car(4.26 - 0.2, 1.77 - 0.2, 0.0)
    Collision.overlaps(Collision.plain(parked.rect), Collision.plain(near.rect)) and !Collision.overlaps(parked, near) and !Collision.overlaps(near, parked)
}
expect {
    parked = car(0.0, 0.0, 0.0)
    hit = car(4.26 - 0.4, 1.77 - 0.4, 0.0)
    Collision.overlaps(parked, hit) and Collision.overlaps(hit, parked)
}

# Natočené auto rohem k rohu jiného auta: obdélníky se překrývají, tvary ne
expect {
    parked = car(0.0, 0.0, 0.0)
    # Zadní pravý roh natočeného auta leží 5 cm za předním levým rohem
    # zaparkovaného, v místě, kde je u skutečného auta už prázdno
    turned = { rect: box(2.13 + 2.13 * 0.866 + 0.885 * 0.5 - 0.05, 0.885 + 2.13 * 0.5 - 0.885 * 0.866 - 0.05, deg(30.0), 4.26, 1.77), chamfer: { front: 0.37, rear: 0.29 } }
    Collision.overlaps(Collision.plain(parked.rect), Collision.plain(turned.rect)) and !Collision.overlaps(parked, turned)
}

# Seříznutí nic nemění na kolizích celou hranou: náraz čelem i bokem
expect Collision.overlaps(car(0.0, 0.0, 0.0), car(4.25, 0.0, 0.0))
expect Collision.overlaps(car(0.0, 0.0, 0.0), car(0.0, 1.76, 0.0))
expect !Collision.overlaps(car(0.0, 0.0, 0.0), car(4.27, 0.0, 0.0))
expect Collision.overlaps(car(0.0, 0.0, 0.0), plain_box(2.2, 0.0, 0.0, 0.2, 4.0))

# Seříznutý roh se vejde do obdélníku, do kterého by se ostrý roh nevešel
expect {
    target = box(0.0, 0.0, 0.0, 4.4, 2.04)
    turned = car(0.0, 0.0, deg(4.0))
    Collision.contains(target, turned) and !Collision.contains(target, Collision.plain(turned.rect))
}
