// Popisky misí pro nabídku. Geometrii misí definuje jádro v Roc
// (core/Missions.roc); zde jsou jen texty pro uživatele ve stejném pořadí.

export const MISSIONS = [
  { title: 'Podélné stání vpravo', description: 'Zaparkujte mezi dvě auta u pravého obrubníku.' },
  { title: 'Podélné stání vlevo', description: 'Jednosměrka – zaparkujte mezi dvě auta u levého obrubníku.' },
  { title: 'Kolmé stání', description: 'Zaparkujte do volného místa v řadě aut na parkovišti.' },
  { title: 'Šikmé stání', description: 'Zaparkujte dopředu na šikmé parkovací místo.' },
  { title: 'Kolmé stání v úzkém prostoru', description: 'Garáž s úzkou uličkou – na jeden zátah to nepůjde.' },
];

// Do čeho auto narazilo (doplňuje větu „Narazili jste …“)
export const OBSTACLE_NAMES = {
  car: 'do auta',
  wall: 'do zdi',
  pillar: 'do sloupu',
  highCurb: 'do obrubníku',
};
