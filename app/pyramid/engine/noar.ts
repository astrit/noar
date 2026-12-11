import * as THREE from "three";
import { FLAGS } from "../../flags";
import { svgTexture } from "./textures";

/** Noar's look: change these to fine-tune the likeness. */
export const NOAR_COLORS = {
  skin: "#f2c6a5",
  cheeks: "#f4a3a3",
  hair: "#a57c52",
  hairFade: "#d6ad8a",
  eyes: "#3b2618",
  brows: "#8a6440",
  lips: "#b85c5c",
  hoodie: "#1f1f22",
  emblem: "#d4af37",
  chain: "#d9dde3",
  pants: "#4b5563",
  shoes: "#ffffff",
  shoeSoles: "#e41e20",
  backpack: "#e41e20",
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
  const mat = (color: string, roughness = 0.7, metalness = 0) =>
    new THREE.MeshStandardMaterial({ color, roughness, metalness });
  const skin = mat(c.skin, 0.6);
  const hoodie = mat(c.hoodie, 0.95);

  const root = new THREE.Group(); // stands on the floor, faces +z
  const body = new THREE.Group(); // bobs while walking
  root.add(body);

  const shadowed = <T extends THREE.Mesh>(m: T) => {
    m.castShadow = true;
    return m;
  };

  // Legs: grey joggers and white sneakers with red soles
  const legs = [-1, 1].map((s) => {
    const hip = new THREE.Group();
    hip.position.set(s * 0.1, 0.6, 0);
    const leg = shadowed(new THREE.Mesh(new THREE.CapsuleGeometry(0.085, 0.36, 4, 12), mat(c.pants, 0.9)));
    leg.position.y = -0.26;
    const shoe = shadowed(new THREE.Mesh(new THREE.BoxGeometry(0.16, 0.09, 0.27), mat(c.shoes, 0.5)));
    shoe.position.set(0, -0.53, 0.04);
    const sole = new THREE.Mesh(new THREE.BoxGeometry(0.165, 0.03, 0.275), mat(c.shoeSoles));
    sole.position.set(0, -0.585, 0.04);
    hip.add(leg, shoe, sole);
    body.add(hip);
    return hip;
  });

  // Black hoodie with the hood around the neck and a gold emblem on the chest
  const torso = shadowed(new THREE.Mesh(new THREE.CapsuleGeometry(0.21, 0.28, 6, 16), hoodie));
  torso.position.y = 0.86;
  torso.scale.z = 0.82;
  const hood = shadowed(new THREE.Mesh(new THREE.TorusGeometry(0.14, 0.06, 10, 24), hoodie));
  hood.position.set(0, 1.12, -0.03);
  hood.rotation.x = Math.PI / 2 + 0.25;
  const emblem = new THREE.Mesh(new THREE.CircleGeometry(0.085, 32), mat(c.emblem, 0.3, 0.8));
  emblem.position.set(0, 0.8, 0.176);
  body.add(torso, hood, emblem);

  // Silver chain with a small pendant
  const silver = mat(c.chain, 0.25, 1);
  const chain = new THREE.Mesh(new THREE.TorusGeometry(0.15, 0.007, 6, 48), silver);
  chain.position.set(0, 1.06, 0.03);
  chain.rotation.x = Math.PI / 2 + 0.55;
  const pendant = new THREE.Group();
  pendant.position.set(0, 0.95, 0.182);
  const bar1 = new THREE.Mesh(new THREE.BoxGeometry(0.012, 0.05, 0.008), silver);
  const bar2 = new THREE.Mesh(new THREE.BoxGeometry(0.034, 0.012, 0.008), silver);
  bar2.position.y = 0.01;
  pendant.add(bar1, bar2);
  body.add(chain, pendant);

  // Red backpack with Swiss, Kosovo and Albanian flag patches
  const pack = shadowed(new THREE.Mesh(new THREE.BoxGeometry(0.32, 0.38, 0.16), mat(c.backpack, 0.8)));
  pack.position.set(0, 0.9, -0.22);
  body.add(pack);
  FLAGS.forEach((flag, i) => {
    const h = 0.075;
    const patch = new THREE.Mesh(
      new THREE.PlaneGeometry(h * flag.aspect, h),
      new THREE.MeshStandardMaterial({ map: svgTexture(flag.svg, 128, Math.round(128 / flag.aspect)), roughness: 0.8 }),
    );
    patch.position.set(0, 1.02 - i * 0.1, -0.301);
    patch.rotation.y = Math.PI;
    body.add(patch);
  });

  // Arms in hoodie sleeves (pivot at the shoulder)
  const arms = [-1, 1].map((s) => {
    const shoulder = new THREE.Group();
    shoulder.position.set(s * 0.27, 1.03, 0);
    const arm = shadowed(new THREE.Mesh(new THREE.CapsuleGeometry(0.065, 0.3, 4, 10), hoodie));
    arm.position.y = -0.18;
    const hand = shadowed(new THREE.Mesh(new THREE.SphereGeometry(0.07, 12, 10), skin));
    hand.position.y = -0.41;
    shoulder.add(arm, hand);
    body.add(shoulder);
    return shoulder;
  });

  // Head
  const head = new THREE.Group();
  head.position.y = 1.34;
  const face = shadowed(new THREE.Mesh(new THREE.SphereGeometry(0.27, 32, 24), skin));
  face.scale.set(1, 1.05, 0.97);
  head.add(face);

  // Light-brown crew cut on top, faded short on the sides and back
  const hair = new THREE.Mesh(
    new THREE.SphereGeometry(0.287, 32, 16, 0, Math.PI * 2, 0, Math.PI * 0.36),
    mat(c.hair, 1),
  );
  hair.scale.set(1, 1.05, 0.98);
  hair.rotation.x = -0.12;
  const fade = new THREE.Mesh(
    // Leave out the front of the head so the fade only covers the sides and back
    new THREE.SphereGeometry(0.279, 32, 16, Math.PI * (5 / 6), Math.PI * (4 / 3), Math.PI * 0.25, Math.PI * 0.22),
    mat(c.hairFade, 1),
  );
  fade.scale.set(1, 1.05, 0.98);
  head.add(hair, fade);

  // Ears
  for (const s of [-1, 1]) {
    const ear = shadowed(new THREE.Mesh(new THREE.SphereGeometry(0.065, 16, 12), skin));
    ear.scale.set(0.45, 1, 0.75);
    ear.position.set(s * 0.265, 0.0, -0.01);
    head.add(ear);
  }

  // Face: brows, brown eyes, rosy cheeks, small nose and a gentle smile
  const eyeMat = mat(c.eyes, 0.3);
  const white = mat("#ffffff", 0.3);
  const browMat = mat(c.brows, 0.9);
  const cheekMat = new THREE.MeshStandardMaterial({ color: c.cheeks, roughness: 0.8, transparent: true, opacity: 0.7 });
  for (const s of [-1, 1]) {
    const eye = new THREE.Mesh(new THREE.SphereGeometry(0.04, 12, 10), eyeMat);
    eye.scale.y = 0.85;
    eye.position.set(s * 0.095, 0.02, 0.245);
    const shine = new THREE.Mesh(new THREE.SphereGeometry(0.012, 8, 6), white);
    shine.position.set(s * 0.095 + 0.013, 0.035, 0.282);
    const brow = new THREE.Mesh(new THREE.BoxGeometry(0.085, 0.017, 0.02), browMat);
    brow.position.set(s * 0.097, 0.095, 0.245);
    brow.rotation.z = s * -0.12;
    const cheek = new THREE.Mesh(new THREE.SphereGeometry(0.045, 10, 8), cheekMat);
    cheek.scale.set(1.3, 0.65, 0.35);
    cheek.position.set(s * 0.155, -0.065, 0.215);
    head.add(eye, shine, brow, cheek);
  }
  const nose = new THREE.Mesh(new THREE.SphereGeometry(0.028, 12, 10), skin);
  nose.position.set(0, -0.025, 0.27);
  const smile = new THREE.Mesh(new THREE.TorusGeometry(0.055, 0.012, 8, 16, Math.PI * 0.8), mat(c.lips, 0.6));
  smile.rotation.z = Math.PI + Math.PI * 0.1;
  smile.position.set(0, -0.075, 0.25);
  head.add(nose, smile);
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
