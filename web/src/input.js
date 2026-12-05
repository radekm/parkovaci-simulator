// Čtení klávesnice. Vrací aktuální stav ovládacích kláves.

const CONTROL_KEYS = new Set(['ArrowLeft', 'ArrowRight', 'ArrowUp', 'ArrowDown', ' ']);
// Rozhlížení (Q doleva, E doprava) podle fyzické polohy klávesy, aby nezáleželo
// na rozložení klávesnice ani na Caps Locku
const LOOK_KEYS = new Set(['KeyQ', 'KeyE']);

export function createKeyboard(target = window) {
  const pressed = new Set();

  target.addEventListener('keydown', (event) => {
    if (CONTROL_KEYS.has(event.key)) {
      // Šipky a mezerník nesmí posouvat stránku
      event.preventDefault();
      pressed.add(event.key);
    }
    if (LOOK_KEYS.has(event.code) && !event.ctrlKey && !event.metaKey && !event.altKey) pressed.add(event.code);
  });
  target.addEventListener('keyup', (event) => {
    pressed.delete(event.key);
    pressed.delete(event.code);
  });
  // Při ztrátě fokusu by klávesa zůstala „viset“
  target.addEventListener('blur', () => pressed.clear());

  return {
    // Vstup pro jeden krok simulace (bez dt)
    controls() {
      const axis = (minus, plus) => (pressed.has(plus) ? 1 : 0) - (pressed.has(minus) ? 1 : 0);
      return {
        // Doleva = kladné natočení (proti směru hodinových ručiček)
        steer_input: axis('ArrowRight', 'ArrowLeft'),
        throttle: axis('ArrowDown', 'ArrowUp'),
        brake: pressed.has(' ') ? 1 : 0,
      };
    },
    // Směr otáčení hlavy: 1 = doleva (Q), -1 = doprava (E), 0 = nic
    look() {
      return (pressed.has('KeyQ') ? 1 : 0) - (pressed.has('KeyE') ? 1 : 0);
    },
    clear() {
      pressed.clear();
    },
  };
}
