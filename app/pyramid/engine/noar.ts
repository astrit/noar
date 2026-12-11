import * as THREE from "three";

/** Change these to make Noar look more like Noar. */
export const NOAR_COLORS = {
  skin: "#d9a06b",
  hair: "#2b1a12",
  shirt: "#2ec4b6",
  shorts: "#f4a261",
  shoes: "#e63946",
  hat: "#f1d48a",
  hatBand: "#e76f51",
  backpack: "#ff7b00",
};

function nameTag() {
  const canvas = document.createElement("canvas");
  canvas.width = 256;
  canvas.height = 96;
  const ctx = canvas.getContext("2d")!;
  ctx.fillStyle = "#ff6b6b";
  ctx.strokeStyle = "#3b2a1a";
  ctx.lineWidth = 8;
  ctx.beginPath();
  ctx.roundRect(6, 6, 244, 70, 35);
  ctx.fill();
  ctx.stroke();
  ctx.beginPath();
  ctx.moveTo(112, 74);
  ctx.lineTo(128, 92);
  ctx.lineTo(144, 74);
  ctx.fillStyle = "#3b2a1a";
  ctx.fill();
  ctx.fillStyle = "#ffffff";
  ctx.font = "bold 46px system-ui, sans-serif";
  ctx.textAlign = "center";
  ctx.textBaseline = "middle";
  ctx.fillText("NOAR", 128, 43);
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  const sprite = new THREE.Sprite(
    new THREE.SpriteMaterial({ map: tex, depthTest: false, sizeAttenuation: false, transparent: true }),
  );
  sprite.scale.set(0.1, 0.0375, 1);
  sprite.center.set(0.5, 0);
  sprite.renderOrder = 999;
  return sprite;
}

export function createNoar() {
  const c = NOAR_COLORS;
  const mat = (color: string, roughness = 0.7) => new THREE.MeshStandardMaterial({ color, roughness });
  const skin = mat(c.skin, 0.6);

  const root = new THREE.Group(); // stands on the floor, faces +z
  const body = new THREE.Group(); // bobs while walking
  root.add(body);

  const shadowed = (m: THREE.Mesh) => {
    m.castShadow = true;
    return m;
  };

  // Legs
  const legs = [-1, 1].map((s) => {
    const hip = new THREE.Group();
    hip.position.set(s * 0.1, 0.6, 0);
    const leg = shadowed(new THREE.Mesh(new THREE.CapsuleGeometry(0.075, 0.36, 4, 12), skin));
    leg.position.y = -0.27;
    const shorts = shadowed(new THREE.Mesh(new THREE.CylinderGeometry(0.1, 0.1, 0.2, 12), mat(c.shorts)));
    shorts.position.y = -0.06;
    const shoe = shadowed(new THREE.Mesh(new THREE.BoxGeometry(0.15, 0.1, 0.26), mat(c.shoes)));
    shoe.position.set(0, -0.55, 0.04);
    hip.add(leg, shorts, shoe);
    body.add(hip);
    return hip;
  });

  // Torso and backpack
  const torso = shadowed(new THREE.Mesh(new THREE.CapsuleGeometry(0.2, 0.28, 6, 16), mat(c.shirt)));
  torso.position.y = 0.86;
  torso.scale.z = 0.82;
  const pack = shadowed(new THREE.Mesh(new THREE.BoxGeometry(0.32, 0.36, 0.16), mat(c.backpack)));
  pack.position.set(0, 0.9, -0.21);
  body.add(torso, pack);

  // Arms (pivot at the shoulder)
  const arms = [-1, 1].map((s) => {
    const shoulder = new THREE.Group();
    shoulder.position.set(s * 0.26, 1.03, 0);
    const arm = shadowed(new THREE.Mesh(new THREE.CapsuleGeometry(0.058, 0.3, 4, 10), mat(c.shirt)));
    arm.position.y = -0.18;
    const hand = shadowed(new THREE.Mesh(new THREE.SphereGeometry(0.07, 12, 10), skin));
    hand.position.y = -0.4;
    shoulder.add(arm, hand);
    body.add(shoulder);
    return shoulder;
  });

  // Head
  const head = new THREE.Group();
  head.position.y = 1.33;
  const face = shadowed(new THREE.Mesh(new THREE.SphereGeometry(0.27, 24, 18), skin));
  const hair = new THREE.Mesh(new THREE.SphereGeometry(0.28, 24, 12, 0, Math.PI * 2, 0, Math.PI * 0.55), mat(c.hair));
  hair.rotation.x = -0.35;
  const eyeMat = mat("#1d1d1d", 0.3);
  const white = mat("#ffffff", 0.3);
  const cheekMat = mat("#ff8f8f", 0.8);
  for (const s of [-1, 1]) {
    const eye = new THREE.Mesh(new THREE.SphereGeometry(0.045, 12, 10), eyeMat);
    eye.position.set(s * 0.095, 0.03, 0.24);
    const shine = new THREE.Mesh(new THREE.SphereGeometry(0.014, 8, 6), white);
    shine.position.set(s * 0.095 + 0.015, 0.05, 0.28);
    const cheek = new THREE.Mesh(new THREE.SphereGeometry(0.04, 10, 8), cheekMat);
    cheek.scale.set(1.3, 0.7, 0.4);
    cheek.position.set(s * 0.16, -0.06, 0.21);
    head.add(eye, shine, cheek);
  }
  const smile = new THREE.Mesh(new THREE.TorusGeometry(0.065, 0.016, 8, 16, Math.PI), eyeMat);
  smile.rotation.z = Math.PI;
  smile.position.set(0, -0.07, 0.25);
  head.add(face, hair, smile);

  // Explorer hat
  const hatMat = mat(c.hat);
  const dome = shadowed(new THREE.Mesh(new THREE.SphereGeometry(0.29, 24, 12, 0, Math.PI * 2, 0, Math.PI / 2), hatMat));
  dome.position.y = 0.1;
  dome.scale.y = 0.8;
  const brim = shadowed(new THREE.Mesh(new THREE.CylinderGeometry(0.44, 0.44, 0.025, 32), hatMat));
  brim.position.y = 0.1;
  const band = new THREE.Mesh(new THREE.CylinderGeometry(0.295, 0.295, 0.06, 32), mat(c.hatBand));
  band.position.y = 0.14;
  head.add(dome, brim, band);
  body.add(head);

  const tag = nameTag();
  tag.position.y = 1.95;
  root.add(tag);

  let phase = 0;
  let talkTime = 0;

  return {
    root,
    /** Call after arriving somewhere: Noar waves while he starts talking. */
    startTalking() {
      talkTime = 2.4;
    },
    update(dt: number, speed: number, time: number) {
      const walking = speed > 0.01;
      if (walking) {
        phase += dt * Math.min(speed, 6) * 2.4;
        const swing = Math.sin(phase) * 0.7;
        legs[0].rotation.x = swing;
        legs[1].rotation.x = -swing;
        arms[0].rotation.x = -swing * 0.8;
        arms[1].rotation.x = swing * 0.8;
        arms[0].rotation.z = arms[1].rotation.z = 0;
        body.position.y = Math.abs(Math.sin(phase)) * 0.05;
        head.rotation.set(0, 0, 0);
        return;
      }
      // Idle: relax limbs, breathe, and wave while talking
      for (const l of legs) l.rotation.x *= 0.8;
      arms[0].rotation.x *= 0.8;
      arms[0].rotation.z = -0.08;
      body.position.y = Math.sin(time * 2) * 0.012;
      head.rotation.z = Math.sin(time * 1.3) * 0.05;
      if (talkTime > 0) {
        talkTime -= dt;
        arms[1].rotation.x = 0;
        arms[1].rotation.z = 2.5 + Math.sin(time * 10) * 0.35;
      } else {
        arms[1].rotation.x *= 0.8;
        arms[1].rotation.z += (0.08 - arms[1].rotation.z) * 0.15;
      }
    },
  };
}

export type Noar = ReturnType<typeof createNoar>;
