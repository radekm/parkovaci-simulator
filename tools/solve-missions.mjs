// Hledá sekvence vstupů, kterými se dají splnit mise, a ověřuje, že misi 5
// nejde zacouvat na jeden zátah. Používá jádro ve web/public/core.wasm.
//
//   node tools/solve-missions.mjs <1–5>        najde řešení mise a vypíše ho
//                                              jako seznam úseků v Roc (pro
//                                              core/MissionSolutions.roc)
//   node tools/solve-missions.mjs check-garage ověří, že misi 5 nejde zacouvat
//                                              na jeden zátah (trvá ~1–2 min)
//
// Řešení se skládá z jednoduchých kroků: natočit volant na místě, jet
// vpřed/vzad daný počet kroků simulace a zabrzdit do zastavení. Hledá se
// mřížkou přes délky jízd; jízda se simuluje postupně a končí prvním
// nárazem (delší jízda stejným směrem by narazila taky).

import fs from 'node:fs';
import { instantiateCore } from '../web/src/core.js';

const core = await instantiateCore(fs.readFileSync(new URL('../web/public/core.wasm', import.meta.url)));
const DT = 1 / 60;
const spec = core.carSpec;
const wheelStep = (((450 * Math.PI) / 180) / spec.steering_ratio) * DT;

// --- Provádění kroků ---

// Provede ovládání po daný počet kroků; při nárazu vrátí null
function hold(mission, state, controls, steps) {
  let s = state;
  for (let i = 0; i < steps; i++) {
    s = core.stepGame(mission, s, { ...controls, dt: DT });
    if (s.status === 'crashed') return null;
  }
  return s;
}

// Natočí kola na místě na zlomek `fraction` maximálního rejdu
function steer(mission, state, fraction) {
  const delta = fraction * spec.max_steer - state.steer;
  // Na doraz stačí zaokrouhlit nahoru (jádro rejd omezí), jinak na nejbližší krok
  const steps = Math.abs(fraction) === 1 ? Math.ceil(Math.abs(delta) / wheelStep - 1e-9) : Math.round(Math.abs(delta) / wheelStep);
  const controls = { throttle: 0, steer_input: Math.sign(delta), brake: 0 };
  return { state: hold(mission, state, controls, steps), segments: [{ ...controls, steps }] };
}

// Zabrzdí do zastavení
function stop(mission, state) {
  let s = state;
  let steps = 0;
  while (s && s.speed !== 0) {
    s = hold(mission, s, { throttle: 0, steer_input: 0, brake: 1 }, 1);
    steps += 1;
  }
  return { state: s, segments: [{ throttle: 0, steer_input: 0, brake: 1, steps }] };
}

// Všechny délky jízdy z/do `to` po `by` krocích (od `from`), každá zakončená
// zastavením. Generátor: { steps, state, segments }.
function* drives(mission, state, direction, { from, to, by }) {
  if (from === 0) yield { steps: 0, state, segments: [] };
  let s = state;
  const controls = { throttle: direction, steer_input: 0, brake: 0 };
  for (let n = 1; n <= to; n++) {
    s = hold(mission, s, controls, 1);
    if (!s) return;
    if (n >= from && (n - from) % by === 0) {
      const stopped = stop(mission, s);
      if (stopped.state) yield { steps: n, state: stopped.state, segments: [{ ...controls, steps: n }, ...stopped.segments] };
    }
  }
}

// Stojí auto po 1 s zaparkované? (vrátí úsek čekání, jinak null)
function waitParked(mission, state) {
  const controls = { throttle: 0, steer_input: 0, brake: 0 };
  let s = state;
  for (let n = 1; n <= 61; n++) {
    s = core.stepGame(mission, s, { ...controls, dt: DT });
    if (s.status === 'parked') return [{ ...controls, steps: n }];
  }
  return null;
}

// Může jízda rovně ještě skončit v cíli? Nutná podmínka: natočení do 10°
// od osy místa a příčná poloha, kterou jde jízdou rovně (nejvýš `reach`
// metrů) ještě opravit – za každý metr se auto posune do strany nejvýš
// o sin(odchylky).
function canFinishStraight(mission, state, reach = 9) {
  const target = core.missions[mission].target;
  const angle = state.heading - target.heading;
  if (Math.abs(Math.sin(angle)) > Math.sin((10 * Math.PI) / 180)) return false;
  const offset = spec.length / 2 - spec.rear_overhang;
  const center = { x: state.x + offset * Math.cos(state.heading), y: state.y + offset * Math.sin(state.heading) };
  // Vzdálenost středu auta od osy místa
  const lateral = Math.abs(-(center.x - target.x) * Math.sin(target.heading) + (center.y - target.y) * Math.cos(target.heading));
  const half = (spec.width / 2) * Math.abs(Math.cos(angle)) + (spec.length / 2) * Math.abs(Math.sin(angle));
  return lateral + half <= target.width / 2 + reach * Math.abs(Math.sin(angle)) + 1e-9;
}

// --- Prohledávání ---

// Plán je seznam kroků: číslo = natočení volantu (zlomek rejdu), objekt
// { direction, from, to, by } = jízda s délkou z mřížky. Vrací nalezená řešení.
function search(mission, plan, limit) {
  const found = [];
  const visit = (state, index, segments, lengths) => {
    if (found.length >= limit) return;
    if (index === plan.length) {
      const wait = waitParked(mission, state);
      if (wait) found.push({ lengths, segments: [...segments, ...wait] });
      return;
    }
    const step = plan[index];
    // Poslední dva kroky jsou srovnat volant a jet rovně: nemá-li to šanci, dál se nehledá
    if (index === plan.length - 2 && step === 0 && !canFinishStraight(mission, state)) return;
    if (typeof step === 'number') {
      const turned = steer(mission, state, step);
      if (turned.state) visit(turned.state, index + 1, [...segments, ...turned.segments], lengths);
      return;
    }
    for (const drive of drives(mission, state, step.direction, step)) {
      visit(drive.state, index + 1, [...segments, ...drive.segments], [...lengths, drive.steps]);
    }
  };
  visit(core.startGame(mission), 0, [], []);
  return found;
}

const forward = (from, to, by) => ({ direction: 1, from, to, by });
const backward = (from, to, by) => ({ direction: -1, from, to, by });

// Manévry pro jednotlivé mise
const PLANS = [
  // 1. Podélně vpravo: popojet, couvat s rejdem doprava, pak doleva, srovnat
  [forward(600, 760, 4), -1, backward(60, 240, 4), 1, backward(60, 240, 4), 0, forward(0, 40, 10)],
  // 2. Podélně vlevo: zrcadlově
  [forward(600, 760, 4), 1, backward(60, 240, 4), -1, backward(60, 240, 4), 0, forward(0, 40, 10)],
  // 3. Kolmé stání: dopředu s rejdem doleva, srovnat a dojet
  [forward(200, 700, 10), 1, forward(10, 300, 5), 0, forward(0, 150, 5)],
  // 4. Šikmé stání: totéž s menším úhlem
  [forward(200, 600, 4), 1, forward(10, 200, 3), 0, forward(0, 150, 5)],
  // 5. Úzká garáž: popojet za místo, (případně natočit auto přídí od řady
  //    rejdem doprava), couvat s rejdem doleva, opravit dopředu s rejdem
  //    doprava, znovu couvat s rejdem doleva, srovnat a dojet dozadu
  [
    forward(480, 600, 6), -1, forward(0, 200, 6), 0.7, backward(3, 400, 3),
    -1, forward(6, 150, 6), 1, backward(4, 300, 4), 0, backward(0, 300, 3),
  ],
];

function toRoc(segments) {
  // Sloučí sousední úseky se stejným ovládáním
  const merged = [];
  for (const s of segments.filter((seg) => seg.steps > 0)) {
    const last = merged.at(-1);
    if (last && last.throttle === s.throttle && last.steer_input === s.steer_input && last.brake === s.brake) last.steps += s.steps;
    else merged.push({ ...s });
  }
  const num = (v) => (Number.isInteger(v) ? `${v}.0` : String(v));
  return merged
    .map((s) => `    { throttle: ${num(s.throttle)}, steer_input: ${num(s.steer_input)}, brake: ${num(s.brake)}, steps: ${s.steps} },`)
    .join('\n');
}

// --- Mise 5 na jeden zátah ---
//
// Zkouší všechna řešení tvaru: dopředu, dopředu s rejdem doprava (natočit
// auto), jediné couvání s rejdem doleva (100 %, 85 %, 70 %) a pak rovně.
// Pokud nic nenajde, na jeden zátah to v rámci těchto manévrů nejde.
function checkGarage() {
  const mission = 4;
  let tried = 0;
  for (const a of drives(mission, core.startGame(mission), 1, { from: 100, to: 700, by: 6 })) {
    for (const b of drives(mission, steer(mission, a.state, -1).state, 1, { from: 0, to: 200, by: 6 })) {
      for (const fraction of [1, 0.85, 0.7]) {
        const turned = steer(mission, b.state, fraction).state;
        if (!turned) continue;
        for (const c of drives(mission, turned, -1, { from: 3, to: 400, by: 3 })) {
          tried += 1;
          if (!canFinishStraight(mission, c.state)) continue;
          const straight = steer(mission, c.state, 0).state;
          if (!straight) continue;
          for (const d of drives(mission, straight, -1, { from: 0, to: 400, by: 1 })) {
            if (waitParked(mission, d.state)) return { possible: true, tried, lengths: [a.steps, b.steps, fraction, c.steps, d.steps] };
          }
        }
      }
    }
  }
  return { possible: false, tried };
}

const arg = process.argv[2];
if (arg === 'check-garage') {
  const result = checkGarage();
  console.log(result.possible ? `Na jeden zátah to jde: ${JSON.stringify(result.lengths)}` : `Na jeden zátah to nejde (vyzkoušeno ${result.tried} couvání).`);
  process.exit(result.possible ? 1 : 0);
} else {
  const mission = Number(arg) - 1;
  if (!PLANS[mission]) {
    console.error('Použití: node tools/solve-missions.mjs <1–5> | check-garage');
    process.exit(2);
  }
  // Z několika řešení vybere prostřední (nejvíc vzdálené od okrajů mřížky)
  const found = search(mission, PLANS[mission], mission === 4 ? 5 : 40);
  if (found.length === 0) {
    console.error('Řešení nenalezeno.');
    process.exit(1);
  }
  const chosen = found[Math.floor(found.length / 2)];
  console.log(`# délky jízd: ${chosen.lengths.join(', ')}`);
  console.log(toRoc(chosen.segments));
}
