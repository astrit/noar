import * as THREE from "three";
import { FLAGS } from "../../flags";
import { svgTexture } from "./textures";

const POLE_HEIGHT = 7;
const FLAG_HEIGHT = 2.2;

/**
 * Noar's three flags on poles, waving in the desert wind.
 * Placed in a row along x; the flags face north (toward the start-of-tour camera).
 */
export function createFlagpoles(scene: THREE.Scene, origin: THREE.Vector3, spacing: number) {
  const poleMat = new THREE.MeshStandardMaterial({ color: "#e8e8e8", roughness: 0.4, metalness: 0.6 });
  const ballMat = new THREE.MeshStandardMaterial({ color: "#ffd23f", roughness: 0.3, metalness: 0.7 });
  const waving: { geo: THREE.BufferGeometry; base: Float32Array; width: number; seed: number }[] = [];

  FLAGS.forEach((flag, i) => {
    const group = new THREE.Group();
    // Left to right as seen from the north: Switzerland, Kosovo, Albania
    group.position.copy(origin).add(new THREE.Vector3(-i * spacing, 0, 0));
    group.rotation.y = Math.PI; // face north (-z)

    const pole = new THREE.Mesh(new THREE.CylinderGeometry(0.07, 0.1, POLE_HEIGHT, 12), poleMat);
    pole.position.y = POLE_HEIGHT / 2;
    pole.castShadow = true;
    const ball = new THREE.Mesh(new THREE.SphereGeometry(0.16, 16, 12), ballMat);
    ball.position.y = POLE_HEIGHT + 0.1;

    const width = FLAG_HEIGHT * flag.aspect;
    const geo = new THREE.PlaneGeometry(width, FLAG_HEIGHT, 24, 8);
    geo.translate(width / 2 + 0.08, 0, 0); // hang from the pole
    const flagMesh = new THREE.Mesh(
      geo,
      new THREE.MeshStandardMaterial({
        map: svgTexture(flag.svg, 512, Math.round(512 / flag.aspect)),
        side: THREE.DoubleSide,
        roughness: 0.85,
      }),
    );
    flagMesh.position.y = POLE_HEIGHT - FLAG_HEIGHT / 2 - 0.2;
    flagMesh.castShadow = true;

    group.add(pole, ball, flagMesh);
    scene.add(group);
    waving.push({ geo, base: Float32Array.from(geo.attributes.position.array), width, seed: i * 1.7 });
  });

  return {
    update(time: number) {
      for (const f of waving) {
        const pos = f.geo.attributes.position as THREE.BufferAttribute;
        for (let v = 0; v < pos.count; v++) {
          const x = f.base[v * 3];
          const y = f.base[v * 3 + 1];
          const t = x / f.width; // 0 at the pole, 1 at the free end
          const wave = Math.sin(x * 2.2 - time * 4 + f.seed) * 0.25 + Math.sin(y * 1.5 + x - time * 2.5) * 0.08;
          pos.setZ(v, wave * t);
          pos.setY(v, y - t * t * 0.15);
        }
        pos.needsUpdate = true;
        f.geo.computeVertexNormals();
      }
    },
  };
}
