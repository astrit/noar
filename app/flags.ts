/*
 * Noar's flags: Switzerland, Kosovo and Albania.
 * Drawn as SVG (not emoji, which Windows shows as plain letters) and shared by
 * the pages and the 3D scene. The eagle and the map are simplified for small sizes.
 */

function star(cx: number, cy: number, r: number) {
  const pts: string[] = [];
  for (let i = 0; i < 10; i++) {
    const rr = i % 2 === 0 ? r : r * 0.4;
    const a = -Math.PI / 2 + (i * Math.PI) / 5;
    pts.push(`${(cx + rr * Math.cos(a)).toFixed(2)},${(cy + rr * Math.sin(a)).toFixed(2)}`);
  }
  return `<polygon points="${pts.join(" ")}"/>`;
}

const SWISS = `<svg xmlns="http://www.w3.org/2000/svg" width="320" height="320" viewBox="0 0 32 32">
<rect width="32" height="32" fill="#DA291C"/>
<path d="M13 6h6v7h7v6h-7v7h-6v-7H6v-6h7z" fill="#fff"/>
</svg>`;

const KOSOVO_MAP =
  "30,24 34,21 38,22 41,19 45,20 48,23 52,22 55,25 54,29 56,32 54,36 51,38 50,42 46,45 44,48 41,47 39,44 35,43 32,40 29,37 30,33 27,30 28,27";
const KOSOVO_STARS: [number, number][] = [
  [24.5, 18], [31, 14], [38.5, 11.8], [45.5, 11.8], [53, 14], [59.5, 18],
];
const KOSOVO = `<svg xmlns="http://www.w3.org/2000/svg" width="840" height="600" viewBox="0 0 84 60">
<rect width="84" height="60" fill="#244AA5"/>
<polygon points="${KOSOVO_MAP}" fill="#D0A650"/>
<g fill="#fff">${KOSOVO_STARS.map(([x, y]) => star(x, y, 2.7)).join("")}</g>
</svg>`;

// Right half of the double-headed eagle; mirrored for the left half
const EAGLE_HALF = [
  // neck and head, beak pointing outward
  "M0.5,-6 C1.5,-10 3,-12.5 5.5,-13.5 C7,-14.2 8.6,-14 9.6,-13 L12.2,-13.6 L10.4,-11.9 L11.6,-11 L9.4,-11.1 C8.5,-10.6 7.4,-10.6 6.6,-11.1 C5,-10 3.6,-8.4 3,-6 Z",
  // wing with feather tips
  "M2.5,-5 C4,-8 6,-9.5 8.5,-10 C11,-10.5 14,-12.5 16.5,-15 L16.2,-12.5 L18.6,-13.6 L17.4,-10.8 L20,-11.2 L18.2,-8.4 L20.6,-8.2 L18.4,-5.8 L20.6,-5 L17.8,-3.4 L19.4,-1.8 L16.2,-1.2 L17,0.6 L13.6,0.2 C10.5,0 7,0.5 4,2.5 Z",
  // body
  "M0,-7 C2.5,-7 4.2,-4.5 4.2,-0.5 C4.2,3.5 3,7 0,9 Z",
  // leg and claw
  "M3,5 L6.5,8.5 L8.6,8.6 L7.2,9.6 L8.6,10.8 L6.4,10.4 L5.6,11.6 L4.8,9.8 L2,7.5 Z",
  // tail feathers
  "M0,8 L2.2,9 L3.6,13.5 L2.4,13 L2.6,16 L1.2,14.6 L0,17 Z",
].join(" ");
const ALBANIA = `<svg xmlns="http://www.w3.org/2000/svg" width="700" height="500" viewBox="0 0 70 50">
<rect width="70" height="50" fill="#E41E20"/>
<g transform="translate(35 25.5)" fill="#000">
<path d="${EAGLE_HALF}"/>
<path d="${EAGLE_HALF}" transform="scale(-1 1)"/>
</g>
</svg>`;

export interface Flag {
  id: "ch" | "xk" | "al";
  name: string;
  svg: string;
  /** width / height */
  aspect: number;
}

export const FLAGS: Flag[] = [
  { id: "ch", name: "Switzerland", svg: SWISS, aspect: 1 },
  { id: "xk", name: "Kosovo", svg: KOSOVO, aspect: 1.4 },
  { id: "al", name: "Albania", svg: ALBANIA, aspect: 1.4 },
];

export const flagDataUrl = (svg: string) => `data:image/svg+xml;charset=utf-8,${encodeURIComponent(svg)}`;
