import * as THREE from "three";

/*
 * The Great Pyramid of Khufu, in metres.
 * Origin = centre of the base, +y = up, -z = north (the entrance side), +x = east.
 * Interior positions follow the published survey layout, simplified. Passages are
 * drawn a bit wider than in real life so Noar (and you) can see inside them.
 */

export const HALF_BASE = 115;
export const HEIGHT = 146.6; // when it was finished
export const HEIGHT_TODAY = 138.5; // the top ~8 m are gone

const B = HALF_BASE;
const H = HEIGHT;
const rad = THREE.MathUtils.degToRad;

/** Half-width of the pyramid at height y. */
export const faceInset = (y: number) => B * (1 - y / H);

const V = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z);
const along = (p: THREE.Vector3, dir: THREE.Vector3, t: number) => p.clone().addScaledVector(dir, t);

const DESC_DIR = V(0, -Math.sin(rad(26.5)), Math.cos(rad(26.5)));
const ASC_DIR = V(0, Math.sin(rad(26)), Math.cos(rad(26)));

/** Key interior points (floor level). */
export const P = (() => {
  const entrance = V(0, 17, -faceInset(17));
  const junction = along(entrance, DESC_DIR, 28);
  const descEnd = along(entrance, DESC_DIR, (17 + 30) / Math.sin(rad(26.5)));
  const galleryStart = along(junction, ASC_DIR, 39.3);
  const galleryEnd = along(galleryStart, ASC_DIR, 46.7);
  const kcFloor = galleryEnd.y + 0.8;
  const kcCeil = kcFloor + 5.82;
  const tunnelY = 7;
  return {
    entrance,
    junction,
    descEnd,
    scDoor: V(0, -30, 1),
    abovePlugs: along(junction, ASC_DIR, 9),
    galleryStart,
    galleryEnd,
    qcFloor: galleryStart.y,
    kcFloor,
    kcCeil,
    davisonFloor: kcCeil + 1.6,
    tunnelMouth: V(-2.5, tunnelY, -faceInset(tunnelY)),
    tunnelEnd: V(-2.5, tunnelY, -71),
  };
})();

/** The path Noar walks, and which points on it are tour stops (in tour order). */
export function buildRoute() {
  const points: THREE.Vector3[] = [];
  const stops: number[] = [];
  const go = (p: THREE.Vector3) => points.push(p.clone());
  const stop = (p: THREE.Vector3) => {
    go(p);
    stops.push(points.length - 1);
  };

  // 0 Hello
  stop(V(-20, 0, -245));
  // 1 Super-sized (north-east corner)
  go(V(60, 0, -200));
  stop(V(140, 0, -140));
  // 2 The entrance, up on the north face
  go(V(30, 0, -140));
  go(V(0, 0, -faceInset(0) - 1));
  stop(P.entrance);
  // 3 Descending passage
  stop(along(P.entrance, DESC_DIR, 55));
  // 4 Subterranean chamber
  go(P.descEnd);
  go(P.scDoor);
  stop(V(0, -30, 4.5));
  // 5 Granite plugs
  go(P.scDoor);
  go(P.descEnd);
  stop(P.junction);
  // 6 Queen's chamber (around the plugs through the robbers' tunnel)
  go(P.tunnelEnd);
  go(P.abovePlugs);
  go(P.galleryStart);
  go(V(0, P.qcFloor, -2.8));
  stop(V(0, P.qcFloor, 0));
  // 7 Grand Gallery
  go(V(0, P.qcFloor, -2.8));
  go(P.galleryStart);
  stop(along(P.galleryStart, ASC_DIR, 20));
  // 8 Hidden mystery
  stop(along(P.galleryStart, ASC_DIR, 34));
  // 9 King's chamber
  go(P.galleryEnd);
  go(V(0, P.kcFloor, 1.5));
  go(V(0, P.kcFloor, 4.6));
  stop(V(-1.2, P.kcFloor, 7.1));
  // 10 Relieving chambers (climb to Davison's hole at the top of the gallery)
  go(V(0, P.kcFloor, 4.6));
  go(V(0, P.kcFloor, 1.0));
  go(V(0, P.davisonFloor, 1.0));
  go(V(0, P.davisonFloor, 4.6));
  stop(V(0, P.davisonFloor, 7.1));
  // 11 Back outside
  go(V(0, P.davisonFloor, 4.6));
  go(V(0, P.davisonFloor, 1.0));
  go(V(0, P.kcFloor, 1.0));
  go(P.galleryEnd);
  go(P.galleryStart);
  go(P.abovePlugs);
  go(P.tunnelEnd);
  go(P.tunnelMouth);
  go(V(-2.5, 0, -faceInset(0) - 1));
  stop(V(-30, 0, -175));

  return { points, stops };
}

/* ------------------------------------------------------------------ */
/* Textures                                                            */
/* ------------------------------------------------------------------ */

function seeded(seed: number) {
  return () => {
    seed = (seed + 0x6d2b79f5) | 0;
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function blockTexture(hue: number, sat: number, light: number, rows: number, cols: number, seed: number) {
  const size = 512;
  const canvas = document.createElement("canvas");
  canvas.width = canvas.height = size;
  const ctx = canvas.getContext("2d")!;
  const rand = seeded(seed);
  const rowH = size / rows;
  const colW = size / cols;
  for (let r = 0; r < rows; r++) {
    const offset = (r % 2) * colW * 0.5 + rand() * colW * 0.2;
    for (let c = -1; c <= cols; c++) {
      const w = colW * (0.8 + rand() * 0.4);
      const x = c * colW + offset;
      ctx.fillStyle = `hsl(${hue + rand() * 6 - 3}, ${sat}%, ${light + rand() * 10 - 5}%)`;
      ctx.fillRect(x, r * rowH, w, rowH);
      ctx.strokeStyle = "rgba(60, 38, 18, 0.55)";
      ctx.lineWidth = 3;
      ctx.strokeRect(x, r * rowH, w, rowH);
    }
  }
  for (let i = 0; i < 2500; i++) {
    ctx.fillStyle = `rgba(${rand() > 0.5 ? "255,255,255" : "70,45,20"}, ${rand() * 0.12})`;
    ctx.fillRect(rand() * size, rand() * size, 2, 2);
  }
  const tex = new THREE.CanvasTexture(canvas);
  tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function sandTexture() {
  const size = 256;
  const canvas = document.createElement("canvas");
  canvas.width = canvas.height = size;
  const ctx = canvas.getContext("2d")!;
  const rand = seeded(7);
  ctx.fillStyle = "#e9c27c";
  ctx.fillRect(0, 0, size, size);
  for (let i = 0; i < 4000; i++) {
    ctx.fillStyle = `rgba(${rand() > 0.5 ? "255,240,200" : "190,140,70"}, ${rand() * 0.25})`;
    ctx.fillRect(rand() * size, rand() * size, 2, 2);
  }
  const tex = new THREE.CanvasTexture(canvas);
  tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

/* ------------------------------------------------------------------ */
/* Pyramid shell                                                       */
/* ------------------------------------------------------------------ */

type Vec = [number, number, number];

/**
 * One half of the pyramid (east: side = 1, west: side = -1), cut down the middle
 * along the north–south line so the halves can slide apart for the exploded view.
 * Material group 0 = outer faces, group 1 = cut face and base.
 */
function halfPyramidGeometry(side: 1 | -1, topY: number) {
  const s = side;
  const t = faceInset(topY);
  const b0: Vec = [0, 0, -B], b1: Vec = [s * B, 0, -B], b2: Vec = [s * B, 0, B], b3: Vec = [0, 0, B];
  const t0: Vec = [0, topY, -t], t1: Vec = [s * t, topY, -t], t2: Vec = [s * t, topY, t], t3: Vec = [0, topY, t];

  const outer: number[] = [], outerUv: number[] = [];
  const core: number[] = [], coreUv: number[] = [];
  const tmpA = new THREE.Vector3(), tmpB = new THREE.Vector3(), tmpC = new THREE.Vector3();

  const uvFor = (p: Vec, out: THREE.Vector3): [number, number] => {
    if (Math.abs(out.y) > 0.9) return [p[0] / 8, p[2] / 8];
    if (Math.abs(out.x) > Math.abs(out.z)) return [p[2] / 8, p[1] / 5.6];
    return [p[0] / 8, p[1] / 5.6];
  };

  const tri = (pos: number[], uv: number[], a: Vec, b: Vec, c: Vec, outward: THREE.Vector3) => {
    tmpA.set(...a);
    tmpB.set(...b).sub(tmpA);
    tmpC.set(...c).sub(tmpA);
    const n = tmpB.cross(tmpC);
    const pts = n.dot(outward) >= 0 ? [a, b, c] : [a, c, b];
    for (const p of pts) {
      pos.push(...p);
      uv.push(...uvFor(p, outward));
    }
  };
  const quad = (pos: number[], uv: number[], a: Vec, b: Vec, c: Vec, d: Vec, outward: THREE.Vector3) => {
    tri(pos, uv, a, b, c, outward);
    tri(pos, uv, a, c, d, outward);
  };

  quad(outer, outerUv, b0, b1, t1, t0, V(0, 0.6, -1));
  quad(outer, outerUv, b1, b2, t2, t1, V(s, 0.6, 0));
  quad(outer, outerUv, b2, b3, t3, t2, V(0, 0.6, 1));
  quad(outer, outerUv, t0, t1, t2, t3, V(0, 1, 0));
  quad(core, coreUv, b3, b0, t0, t3, V(-s, 0, 0));
  quad(core, coreUv, b0, b3, b2, b1, V(0, -1, 0));

  const geo = new THREE.BufferGeometry();
  geo.setAttribute("position", new THREE.Float32BufferAttribute([...outer, ...core], 3));
  geo.setAttribute("uv", new THREE.Float32BufferAttribute([...outerUv, ...coreUv], 2));
  geo.addGroup(0, outer.length / 3, 0);
  geo.addGroup(outer.length / 3, core.length / 3, 1);
  geo.computeVertexNormals();
  return geo;
}

/* ------------------------------------------------------------------ */
/* Interior helpers                                                    */
/* ------------------------------------------------------------------ */

interface InteriorMats {
  wall: THREE.Material;
  floor: THREE.Material;
  edge: THREE.LineBasicMaterial;
}

/** A sloped or level tunnel from a to b (floor points), with see-through walls. */
function tunnel(a: THREE.Vector3, b: THREE.Vector3, w: number, h: number, m: InteriorMats) {
  const g = new THREE.Group();
  g.position.copy(a);
  g.lookAt(b);
  const len = a.distanceTo(b);
  const box = new THREE.BoxGeometry(w, h, len);
  const walls = new THREE.Mesh(box, m.wall);
  walls.position.set(0, h / 2, len / 2);
  const edges = new THREE.LineSegments(new THREE.EdgesGeometry(box), m.edge);
  edges.position.copy(walls.position);
  const floor = new THREE.Mesh(new THREE.BoxGeometry(w, 0.25, len), m.floor);
  floor.position.set(0, -0.125, len / 2);
  g.add(walls, edges, floor);
  return g;
}

/** A level room: centre x/z, floor height, size. */
function room(cx: number, floorY: number, cz: number, sx: number, sy: number, sz: number, m: InteriorMats) {
  const g = new THREE.Group();
  const box = new THREE.BoxGeometry(sx, sy, sz);
  const walls = new THREE.Mesh(box, m.wall);
  walls.position.set(cx, floorY + sy / 2, cz);
  const edges = new THREE.LineSegments(new THREE.EdgesGeometry(box), m.edge);
  edges.position.copy(walls.position);
  const floor = new THREE.Mesh(new THREE.BoxGeometry(sx, 0.3, sz), m.floor);
  floor.position.set(cx, floorY - 0.15, cz);
  g.add(walls, edges, floor);
  return g;
}

/** A thin solid bar from a to b (air shafts). */
function bar(a: THREE.Vector3, b: THREE.Vector3, size: number, mat: THREE.Material) {
  const len = a.distanceTo(b);
  const mesh = new THREE.Mesh(new THREE.BoxGeometry(size, size, len), mat);
  mesh.position.copy(a).lerp(b, 0.5);
  mesh.lookAt(b);
  return mesh;
}

/** Where a ray from inside the pyramid (moving north or south) comes out of the face. */
function exitPoint(start: THREE.Vector3, dir: THREE.Vector3) {
  const k = B / H;
  const t = dir.z < 0
    ? (-B + k * start.y - start.z) / (dir.z - k * dir.y)
    : (B - k * start.y - start.z) / (dir.z + k * dir.y);
  return along(start, dir, t);
}

function gableRoof(sx: number, sz: number, gh: number, baseY: number, cz: number, mat: THREE.Material, edge: THREE.LineBasicMaterial) {
  const shape = new THREE.Shape();
  shape.moveTo(-sz / 2, 0);
  shape.lineTo(sz / 2, 0);
  shape.lineTo(0, gh);
  shape.closePath();
  const geo = new THREE.ExtrudeGeometry(shape, { depth: sx, bevelEnabled: false });
  geo.rotateY(Math.PI / 2);
  geo.translate(-sx / 2, baseY, cz);
  const g = new THREE.Group();
  g.add(new THREE.Mesh(geo, mat), new THREE.LineSegments(new THREE.EdgesGeometry(geo), edge));
  return g;
}

/* ------------------------------------------------------------------ */
/* World                                                               */
/* ------------------------------------------------------------------ */

export interface World {
  halves: THREE.Mesh[]; // [east, west]
  bedrock: THREE.Mesh[]; // [east, west]
  capstone: THREE.Mesh;
  capstoneBaseY: number;
  entranceDetails: THREE.Group;
  interior: THREE.Group;
  /** Materials whose opacity changes in see-through mode. */
  shellMaterials: THREE.MeshStandardMaterial[];
  setEra: (era: "now" | "then") => void;
}

export function buildWorld(scene: THREE.Scene, maxAnisotropy: number): World {
  /* --- sky, light, ground --- */
  scene.background = new THREE.Color("#9fd6ff");
  scene.fog = new THREE.Fog("#cfe7f5", 700, 2600);

  scene.add(new THREE.HemisphereLight("#cfe9ff", "#d9a55a", 1.4));
  const sun = new THREE.DirectionalLight("#fff1d6", 2.6);
  sun.position.set(220, 300, -260);
  sun.castShadow = true;
  sun.shadow.mapSize.set(2048, 2048);
  Object.assign(sun.shadow.camera, { left: -280, right: 280, top: 280, bottom: -280, near: 10, far: 1000 });
  sun.shadow.bias = -0.0004;
  sun.shadow.normalBias = 0.6;
  scene.add(sun);

  const sandTex = sandTexture();
  sandTex.repeat.set(1 / 25, 1 / 25);
  const sandMat = new THREE.MeshStandardMaterial({ map: sandTex, roughness: 1 });
  const groundShape = new THREE.Shape();
  groundShape.moveTo(-3000, -3000);
  groundShape.lineTo(3000, -3000);
  groundShape.lineTo(3000, 3000);
  groundShape.lineTo(-3000, 3000);
  const hole = new THREE.Path();
  hole.moveTo(-125, -125);
  hole.lineTo(-125, 125);
  hole.lineTo(125, 125);
  hole.lineTo(125, -125);
  groundShape.holes.push(hole);
  const groundGeo = new THREE.ShapeGeometry(groundShape);
  groundGeo.rotateX(-Math.PI / 2);
  const ground = new THREE.Mesh(groundGeo, sandMat);
  ground.receiveShadow = true;
  scene.add(ground);

  // Underground: a dark dig site, seen when the pyramid and bedrock slide apart
  const earthMat = new THREE.MeshStandardMaterial({ color: "#6b4a2b", roughness: 1, side: THREE.BackSide });
  const pit = new THREE.Mesh(new THREE.BoxGeometry(700, 60, 700), [
    earthMat, earthMat, new THREE.MeshBasicMaterial({ visible: false }), earthMat, earthMat, earthMat,
  ]);
  pit.position.y = -30.05;
  const undersideGeo = groundGeo.clone();
  undersideGeo.rotateX(Math.PI);
  const underside = new THREE.Mesh(undersideGeo, new THREE.MeshStandardMaterial({ color: "#5a3d22", roughness: 1 }));
  underside.position.y = -0.05;
  scene.add(pit, underside);

  /* --- materials --- */
  const stoneTex = blockTexture(36, 48, 62, 8, 6, 1);
  const coreTex = blockTexture(30, 38, 52, 5, 4, 2);
  const rockTex = blockTexture(28, 25, 42, 3, 2, 3);
  for (const t of [stoneTex, coreTex, rockTex]) t.anisotropy = maxAnisotropy;

  const stoneMat = new THREE.MeshStandardMaterial({ map: stoneTex, roughness: 0.95 });
  const casingMat = new THREE.MeshStandardMaterial({ color: "#f6eedb", roughness: 0.35, metalness: 0.05 });
  const coreMat = new THREE.MeshStandardMaterial({ map: coreTex, roughness: 1 });
  const rockMat = new THREE.MeshStandardMaterial({ map: rockTex, roughness: 1 });
  const bedrockTopMat = new THREE.MeshStandardMaterial({ color: "#e4bd78", roughness: 1 });
  const capMat = new THREE.MeshStandardMaterial({ color: "#ffd86b", roughness: 0.25, metalness: 0.6 });

  /* --- pyramid halves --- */
  const halves = ([1, -1] as const).map((side) => {
    const mesh = new THREE.Mesh(halfPyramidGeometry(side, HEIGHT_TODAY), [stoneMat, coreMat]);
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    scene.add(mesh);
    return mesh;
  });

  const capH = HEIGHT - HEIGHT_TODAY;
  const capGeo = new THREE.ConeGeometry(faceInset(HEIGHT_TODAY) * Math.SQRT2, capH, 4, 1);
  capGeo.rotateY(Math.PI / 4);
  const capstone = new THREE.Mesh(capGeo, capMat);
  const capstoneBaseY = HEIGHT_TODAY + capH / 2;
  capstone.position.y = capstoneBaseY;
  capstone.castShadow = true;
  capstone.visible = false;
  scene.add(capstone);

  /* --- bedrock under the pyramid, so the underground chamber can be revealed --- */
  const bedrock = ([1, -1] as const).map((side) => {
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(125, 50, 250), [
      rockMat, rockMat, bedrockTopMat, rockMat, rockMat, rockMat,
    ]);
    mesh.position.set(side * 62.5, -25, 0);
    mesh.receiveShadow = true;
    scene.add(mesh);
    return mesh;
  });

  /* --- the entrance with its leaning "chevron" stones, and the robbers' tunnel hole --- */
  const entranceDetails = new THREE.Group();
  const faceUp = V(0, H, B).normalize(); // up the north face
  const faceOut = V(0, B / H, -1).normalize(); // out of the north face
  const basis = new THREE.Matrix4().makeBasis(V(1, 0, 0), faceUp, faceOut);
  const darkMat = new THREE.MeshStandardMaterial({ color: "#2b1a0c", roughness: 1 });
  const chevronMat = new THREE.MeshStandardMaterial({ map: coreTex, roughness: 1 });
  const onFace = (p: THREE.Vector3) => {
    const g = new THREE.Group();
    g.position.copy(p);
    g.quaternion.setFromRotationMatrix(basis);
    entranceDetails.add(g);
    return g;
  };
  const door = onFace(P.entrance);
  const doorway = new THREE.Mesh(new THREE.BoxGeometry(1.8, 2.2, 0.4), darkMat);
  doorway.position.set(0, 1.1, 0.05);
  door.add(doorway);
  for (let layer = 0; layer < 2; layer++) {
    for (const s of [1, -1]) {
      const beam = new THREE.Mesh(new THREE.BoxGeometry(1.1, 4.2, 1), chevronMat);
      beam.position.set(s * 1.25, 4.4 + layer * 1.9, 0.35);
      beam.rotation.z = s * 0.85;
      beam.castShadow = true;
      door.add(beam);
    }
  }
  const tunnelHole = onFace(P.tunnelMouth);
  const holeMesh = new THREE.Mesh(new THREE.BoxGeometry(2.6, 2.6, 0.4), darkMat);
  holeMesh.position.set(0, 1.3, 0.05);
  tunnelHole.add(holeMesh);
  scene.add(entranceDetails);

  /* --- interior --- */
  const interior = new THREE.Group();
  const glow = (color: string, emissive: string, opacity: number) =>
    new THREE.MeshStandardMaterial({
      color, emissive, emissiveIntensity: 0.55, transparent: true, opacity, depthWrite: false, side: THREE.DoubleSide,
    });
  const limestone: InteriorMats = {
    wall: glow("#ffd98a", "#ff9b2f", 0.22),
    floor: new THREE.MeshStandardMaterial({ color: "#f3d59a", emissive: "#a86a1f", emissiveIntensity: 0.4 }),
    edge: new THREE.LineBasicMaterial({ color: "#ffb347" }),
  };
  const granite: InteriorMats = {
    wall: glow("#ff8a7a", "#b0301f", 0.28),
    floor: new THREE.MeshStandardMaterial({ color: "#b4473c", emissive: "#4a120c", emissiveIntensity: 0.5 }),
    edge: new THREE.LineBasicMaterial({ color: "#ff6b5a" }),
  };
  const rough: InteriorMats = {
    wall: glow("#d7a56b", "#7a4b1f", 0.25),
    floor: new THREE.MeshStandardMaterial({ color: "#a77a4a", emissive: "#4a2a0c", emissiveIntensity: 0.4 }),
    edge: new THREE.LineBasicMaterial({ color: "#d79a55" }),
  };
  const mystery: InteriorMats = {
    wall: glow("#c9a8ff", "#7b4dff", 0.3),
    floor: new THREE.MeshBasicMaterial({ visible: false }),
    edge: new THREE.LineBasicMaterial({ color: "#b18cff" }),
  };
  const graniteSolid = new THREE.MeshStandardMaterial({ color: "#a8443a", emissive: "#3a0e08", emissiveIntensity: 0.5, roughness: 0.6 });
  const graniteBeams = new THREE.MeshStandardMaterial({
    color: "#a8443a", emissive: "#3a0e08", emissiveIntensity: 0.5, transparent: true, opacity: 0.45, depthWrite: false,
  });
  const shaftMat = new THREE.MeshStandardMaterial({ color: "#ffe08a", emissive: "#ffb347", emissiveIntensity: 0.9 });
  const copperMat = new THREE.MeshStandardMaterial({ color: "#c87533", emissive: "#5a2a0c", metalness: 0.6, roughness: 0.4 });

  const TW = 2.0; // tunnel width (real: ~1.05 m)
  const TH = 2.2; // tunnel height (real: ~1.2 m)
  const qcEnd = V(0, P.qcFloor, -2.6);

  interior.add(
    // Descending passage and the unfinished Subterranean Chamber
    tunnel(P.entrance, P.descEnd, TW, TH, limestone),
    tunnel(P.descEnd, P.scDoor, TW, TH, rough),
    room(0, -30, 5.15, 14, 4, 8.3, rough),
    // Ascending passage
    tunnel(P.junction, P.galleryStart, TW, TH, limestone),
    // Al-Ma'mun's robbers' tunnel
    tunnel(P.tunnelMouth, P.tunnelEnd, 2.6, 2.6, rough),
    tunnel(P.tunnelEnd, P.abovePlugs, 2.4, 2.4, rough),
    tunnel(P.junction, P.tunnelEnd, 2.4, 2.4, rough),
    // Queen's chamber with its pointed roof
    tunnel(P.galleryStart, qcEnd, TW, TH, limestone),
    room(0, P.qcFloor, 0, 5.75, 4.7, 5.23, limestone),
    gableRoof(5.75, 5.23, 1.5, P.qcFloor + 4.7, 0, limestone.wall, limestone.edge),
    // Antechamber, King's chamber, Davison's crawlway
    tunnel(P.galleryEnd, V(0, P.kcFloor, 1.5), TW, TH, limestone),
    room(0, P.kcFloor, 3.05, 1.65, 3.8, 3.1, granite),
    room(0, P.kcFloor, 7.1, 10.47, 5.82, 5.23, granite),
    tunnel(V(0, P.davisonFloor, 1.0), V(0, P.davisonFloor, 4.5), 1.4, 1.8, rough),
    // 2023: the hidden corridor behind the entrance chevrons
    room(0, 22.5, -92, 2.1, 2.1, 9, mystery),
  );

  // Granite plugs at the bottom of the ascending passage
  const plugs = new THREE.Group();
  plugs.position.copy(P.junction);
  plugs.lookAt(along(P.junction, ASC_DIR, 1));
  for (let i = 0; i < 3; i++) {
    const plug = new THREE.Mesh(new THREE.BoxGeometry(TW - 0.1, TH - 0.1, 1.6), graniteSolid);
    plug.position.set(0, (TH - 0.1) / 2, 2.2 + i * 1.7);
    plugs.add(plug);
  }
  interior.add(plugs);

  // Grand Gallery: seven stepped (corbelled) layers that lean inward
  const gallery = new THREE.Group();
  gallery.position.copy(P.galleryStart);
  gallery.lookAt(P.galleryEnd);
  const galLen = P.galleryStart.distanceTo(P.galleryEnd);
  const layerH = 8.6 / 7;
  for (let i = 0; i < 7; i++) {
    const w = 2.06 - (i * (2.06 - 1.04)) / 6;
    const geo = new THREE.BoxGeometry(w + 0.6, layerH, galLen);
    const layer = new THREE.Mesh(geo, limestone.wall);
    layer.position.set(0, layerH * i + layerH / 2, galLen / 2);
    const edges = new THREE.LineSegments(new THREE.EdgesGeometry(geo), limestone.edge);
    edges.position.copy(layer.position);
    gallery.add(layer, edges);
  }
  const galFloor = new THREE.Mesh(new THREE.BoxGeometry(2.6, 0.25, galLen), limestone.floor);
  galFloor.position.set(0, -0.125, galLen / 2);
  gallery.add(galFloor);
  interior.add(gallery);

  // 2017: the "Big Void" found with muons, above the Grand Gallery
  const voidGroup = new THREE.Group();
  const galUp = V(0, Math.cos(rad(26)), -Math.sin(rad(26)));
  voidGroup.position.copy(along(P.galleryStart, ASC_DIR, galLen / 2)).addScaledVector(galUp, 22);
  voidGroup.lookAt(voidGroup.position.clone().add(ASC_DIR));
  const voidGeo = new THREE.BoxGeometry(3, 6, 30);
  voidGroup.add(new THREE.Mesh(voidGeo, mystery.wall), new THREE.LineSegments(new THREE.EdgesGeometry(voidGeo), mystery.edge));
  interior.add(voidGroup);

  // Sarcophagus at the west end of the King's chamber
  const sarcophagus = new THREE.Mesh(new THREE.BoxGeometry(1.05, 1.05, 2.28), graniteSolid);
  sarcophagus.position.set(-3.6, P.kcFloor + 0.525, 7.1);
  interior.add(sarcophagus);

  // Five relieving chambers above the King's chamber, capped by a pointed limestone roof
  const beamT = 1.6;
  const voidH = 1.8;
  for (let i = 0; i < 5; i++) {
    const beamY = P.kcCeil + i * (beamT + voidH);
    const beams = new THREE.Mesh(new THREE.BoxGeometry(11.5, beamT, 5.8), graniteBeams);
    beams.position.set(0, beamY + beamT / 2, 7.1);
    interior.add(beams, room(0, beamY + beamT, 7.1, 10.47, voidH, 5.23, rough));
  }
  interior.add(gableRoof(12, 7.5, 3.5, P.kcCeil + 5 * (beamT + voidH), 7.1, limestone.wall, limestone.edge));

  // Air shafts: King's chamber shafts reach the outside, Queen's chamber shafts end at little doors
  const kcN = V(0, P.kcFloor + 1, 4.5);
  const kcS = V(0, P.kcFloor + 1, 9.7);
  interior.add(
    bar(kcN, exitPoint(kcN, V(0, Math.sin(rad(32.5)), -Math.cos(rad(32.5)))), 0.5, shaftMat),
    bar(kcS, exitPoint(kcS, V(0, Math.sin(rad(45)), Math.cos(rad(45)))), 0.5, shaftMat),
  );
  for (const dir of [-1, 1]) {
    const start = V(0, P.qcFloor + 0.8, dir * 2.6);
    const bend = V(0, P.qcFloor + 0.8, dir * 4.6);
    const end = along(bend, V(0, Math.sin(rad(39.6)), dir * Math.cos(rad(39.6))), 60);
    const doorMesh = new THREE.Mesh(new THREE.BoxGeometry(0.9, 0.9, 0.3), copperMat);
    doorMesh.position.copy(end);
    interior.add(bar(start, bend, 0.5, shaftMat), bar(bend, end, 0.5, shaftMat), doorMesh);
  }
  scene.add(interior);

  /* --- Khafre's and Menkaure's pyramids in the distance --- */
  const neighbour = (half: number, height: number, x: number, z: number) => {
    const geo = new THREE.ConeGeometry(half * Math.SQRT2, height, 4, 1);
    geo.rotateY(Math.PI / 4);
    const tex = stoneTex.clone();
    tex.repeat.set(10, 12);
    const mesh = new THREE.Mesh(geo, new THREE.MeshStandardMaterial({ map: tex, roughness: 0.95 }));
    mesh.position.set(x, height / 2, z);
    mesh.castShadow = true;
    scene.add(mesh);
  };
  neighbour(107.5, 136.4, -330, 360);
  neighbour(51.5, 61, -560, 760);

  /* --- era switch: today's stepped stone vs. the smooth white casing of long ago --- */
  const setEra = (era: "now" | "then") => {
    for (const h of halves) (h.material as THREE.Material[])[0] = era === "then" ? casingMat : stoneMat;
    capstone.visible = era === "then";
    // Long ago the doorway and its chevron stones were hidden behind the casing
    entranceDetails.children.forEach((g) => (g.visible = era === "now"));
  };

  return {
    halves,
    bedrock,
    capstone,
    capstoneBaseY,
    entranceDetails,
    interior,
    shellMaterials: [stoneMat, casingMat, coreMat, capMat, rockMat, bedrockTopMat],
    setEra,
  };
}
