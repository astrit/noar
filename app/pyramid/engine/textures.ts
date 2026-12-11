import * as THREE from "three";
import { flagDataUrl } from "../../flags";

/** Turn an SVG string into a texture (drawn as soon as the image has loaded). */
export function svgTexture(svg: string, width: number, height: number, fallback = "#cccccc") {
  const canvas = document.createElement("canvas");
  canvas.width = width;
  canvas.height = height;
  const ctx = canvas.getContext("2d")!;
  ctx.fillStyle = fallback;
  ctx.fillRect(0, 0, width, height);
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  const img = new Image();
  img.onload = () => {
    ctx.drawImage(img, 0, 0, width, height);
    tex.needsUpdate = true;
  };
  img.src = flagDataUrl(svg);
  return tex;
}
