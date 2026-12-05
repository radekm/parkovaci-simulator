// Herní smyčka s pevným krokem simulace (viz AGENTS.md).

export const FIXED_DT = 1 / 60;
// Ochrana proti „spirále smrti“ po dlouhé pauze (např. neaktivní záložka)
const MAX_STEPS_PER_FRAME = 10;

export function createLoop({ update, render }) {
  let running = false;
  let lastTime = 0;
  let accumulator = 0;
  let frameId = 0;

  function frame(time) {
    if (!running) return;
    const frameDt = Math.min((time - lastTime) / 1000, MAX_STEPS_PER_FRAME * FIXED_DT);
    accumulator += frameDt;
    lastTime = time;
    while (accumulator >= FIXED_DT) {
      update(FIXED_DT);
      accumulator -= FIXED_DT;
    }
    // Skutečná doba snímku pro to, co do simulace nepatří (otáčení hlavy)
    render(Math.max(0, frameDt));
    frameId = requestAnimationFrame(frame);
  }

  return {
    start() {
      if (running) return;
      running = true;
      accumulator = 0;
      lastTime = performance.now();
      frameId = requestAnimationFrame(frame);
    },
    stop() {
      running = false;
      cancelAnimationFrame(frameId);
    },
  };
}
