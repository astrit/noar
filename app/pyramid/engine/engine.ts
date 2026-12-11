import * as THREE from "three";
import { OrbitControls } from "three/examples/jsm/controls/OrbitControls.js";
import { buildRoute, buildWorld, type World } from "./world";
import { createFlagpoles } from "./flagpoles";
import { createNoar, type Noar } from "./noar";
import { STOPS, type Era, type ViewMode } from "./tour";

export interface EngineEvents {
  onWalkStart: (stop: number) => void;
  onArrive: (stop: number) => void;
  onViewChange: (view: ViewMode) => void;
  onEraChange: (era: Era) => void;
  onFollowChange: (follow: boolean) => void;
}

const EXPLODE_DISTANCE = 75;
const OVERVIEW = { target: new THREE.Vector3(0, 55, 0), camera: new THREE.Vector3(-250, 170, -330) };

function markerTexture(n: number) {
  const canvas = document.createElement("canvas");
  canvas.width = canvas.height = 128;
  const ctx = canvas.getContext("2d")!;
  ctx.fillStyle = "#ffd23f";
  ctx.strokeStyle = "#3b2a1a";
  ctx.lineWidth = 10;
  ctx.beginPath();
  ctx.arc(64, 64, 52, 0, Math.PI * 2);
  ctx.fill();
  ctx.stroke();
  ctx.fillStyle = "#3b2a1a";
  ctx.font = "bold 60px system-ui, sans-serif";
  ctx.textAlign = "center";
  ctx.textBaseline = "middle";
  ctx.fillText(String(n), 64, 68);
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

export class PyramidEngine {
  private renderer: THREE.WebGLRenderer;
  private scene = new THREE.Scene();
  private camera: THREE.PerspectiveCamera;
  private controls: OrbitControls;
  private world: World;
  private noar: Noar;
  private flagpoles: ReturnType<typeof createFlagpoles>;
  private route = buildRoute();
  private markers: THREE.Sprite[] = [];
  private clock = new THREE.Clock();
  private resizeObserver: ResizeObserver;

  // Walking
  private lastPoint: number;
  private queue: number[] = [];
  private speed = 0;
  private stop = 0;
  private walkingToStop: number | null = null;
  private yawGoal = 0;

  // Camera
  private follow = true;
  private camBlend = true; // easing the camera toward the stop's preferred angle
  private flyingToOverview = false;
  private camOffset = new THREE.Vector3();

  // View
  private explode = 0;
  private explodeGoal = 0;
  private opacity = 1;
  private opacityGoal = 1;

  private insets = { left: 0, bottom: 0 };
  private pointerDown = { x: 0, y: 0 };
  private raycaster = new THREE.Raycaster();

  constructor(private container: HTMLElement, private events: EngineEvents) {
    this.renderer = new THREE.WebGLRenderer({ antialias: true });
    this.renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
    this.renderer.shadowMap.enabled = true;
    this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
    container.appendChild(this.renderer.domElement);

    this.camera = new THREE.PerspectiveCamera(50, 1, 0.1, 6000);
    this.controls = new OrbitControls(this.camera, this.renderer.domElement);
    this.controls.enableDamping = true;
    this.controls.minDistance = 2;
    this.controls.maxDistance = 1100;
    this.controls.addEventListener("start", () => {
      this.camBlend = false;
      this.flyingToOverview = false;
    });

    this.world = buildWorld(this.scene, this.renderer.capabilities.getMaxAnisotropy());
    this.noar = createNoar();
    // Noar's flags fly behind the spot where the tour starts
    this.flagpoles = createFlagpoles(this.scene, new THREE.Vector3(-8, 0, -236), 6);
    this.scene.add(this.noar.root);

    this.route.stops.forEach((pointIndex, i) => {
      const sprite = new THREE.Sprite(
        new THREE.SpriteMaterial({ map: markerTexture(i + 1), sizeAttenuation: false, transparent: true }),
      );
      sprite.scale.set(0.045, 0.045, 1);
      sprite.position.copy(this.route.points[pointIndex]).add(new THREE.Vector3(0, 2.6, 0));
      sprite.userData.stop = i;
      this.markers.push(sprite);
      this.scene.add(sprite);
    });

    // Start at the first stop, already arrived
    this.lastPoint = this.route.stops[0];
    this.noar.root.position.copy(this.route.points[this.lastPoint]);
    const first = STOPS[0];
    this.controls.target.copy(this.noar.root.position).add(new THREE.Vector3(...first.look));
    this.camera.position.copy(this.controls.target).add(new THREE.Vector3(...first.cam));
    this.applyStopSettings(0);
    this.explode = this.explodeGoal;
    this.opacity = this.opacityGoal;
    this.faceCamera();
    this.noar.root.rotation.y = this.yawGoal;
    this.noar.startTalking();
    this.updateMarkers();

    this.resizeObserver = new ResizeObserver(() => this.resize());
    this.resizeObserver.observe(container);
    this.resize();

    const canvas = this.renderer.domElement;
    canvas.addEventListener("pointerdown", this.onPointerDown);
    canvas.addEventListener("pointerup", this.onPointerUp);
    this.renderer.setAnimationLoop(this.tick);
  }

  /* ---------------- public API ---------------- */

  goToStop(i: number) {
    if (i < 0 || i >= STOPS.length) return;
    const target = this.route.stops[i];
    const k = this.lastPoint;
    const queue: number[] = [];
    if (target > k) for (let p = k + 1; p <= target; p++) queue.push(p);
    else for (let p = k; p >= target; p--) queue.push(p);
    this.queue = queue;
    this.stop = i;
    this.walkingToStop = i;
    this.applyStopSettings(i);
    this.setFollow(true);
    this.updateMarkers();
    this.events.onWalkStart(i);

    let length = 0;
    let prev = this.noar.root.position;
    for (const p of queue) {
      length += prev.distanceTo(this.route.points[p]);
      prev = this.route.points[p];
    }
    // Short walks at a stroll, long walks sped up so they never take more than ~7 seconds
    this.speed = Math.max(4, length / 7);
  }

  setView(view: ViewMode) {
    this.explodeGoal = view === "exploded" ? 1 : 0;
    this.opacityGoal = view === "xray" ? 0.16 : 1;
    this.events.onViewChange(view);
  }

  setEra(era: Era) {
    this.world.setEra(era);
    this.events.onEraChange(era);
  }

  showWholePyramid() {
    this.setFollow(false);
    this.flyingToOverview = true;
  }

  /** Space (px) covered by the speech panel, so the scene is centred in the free area. */
  setInsets(left: number, bottom: number) {
    this.insets = { left, bottom };
    this.resize();
  }

  setFollow(follow: boolean) {
    this.follow = follow;
    if (follow) {
      this.camBlend = true;
      this.flyingToOverview = false;
    }
    this.events.onFollowChange(follow);
  }

  dispose() {
    this.renderer.setAnimationLoop(null);
    this.resizeObserver.disconnect();
    const canvas = this.renderer.domElement;
    canvas.removeEventListener("pointerdown", this.onPointerDown);
    canvas.removeEventListener("pointerup", this.onPointerUp);
    this.controls.dispose();
    this.scene.traverse((obj) => {
      const mesh = obj as THREE.Mesh;
      mesh.geometry?.dispose();
      const mats = mesh.material ? (Array.isArray(mesh.material) ? mesh.material : [mesh.material]) : [];
      for (const m of mats) {
        (m as THREE.MeshStandardMaterial).map?.dispose();
        m.dispose();
      }
    });
    this.renderer.dispose();
    canvas.remove();
  }

  /* ---------------- internals ---------------- */

  private applyStopSettings(i: number) {
    const s = STOPS[i];
    this.setView(s.view);
    if (s.era) this.setEra(s.era);
  }

  private updateMarkers() {
    this.markers.forEach((m, i) => (m.visible = i !== this.stop));
  }

  private faceCamera() {
    const d = this.camera.position.clone().sub(this.noar.root.position);
    this.yawGoal = Math.atan2(d.x, d.z);
  }

  private resize = () => {
    const { clientWidth: w, clientHeight: h } = this.container;
    if (!w || !h) return;
    this.renderer.setSize(w, h);
    this.camera.aspect = w / h;
    // Centre the scene in the part of the screen the speech panel doesn't cover
    this.camera.setViewOffset(w, h, -this.insets.left / 2, this.insets.bottom / 2, w, h);
    this.camera.updateProjectionMatrix();
  };

  private onPointerDown = (e: PointerEvent) => {
    this.pointerDown = { x: e.clientX, y: e.clientY };
  };

  private onPointerUp = (e: PointerEvent) => {
    if (Math.hypot(e.clientX - this.pointerDown.x, e.clientY - this.pointerDown.y) > 6) return;
    const rect = this.renderer.domElement.getBoundingClientRect();
    const ndc = new THREE.Vector2(
      ((e.clientX - rect.left) / rect.width) * 2 - 1,
      -((e.clientY - rect.top) / rect.height) * 2 + 1,
    );
    this.raycaster.setFromCamera(ndc, this.camera);
    const hit = this.raycaster.intersectObjects(this.markers.filter((m) => m.visible))[0];
    if (hit) this.goToStop(hit.object.userData.stop as number);
  };

  private tick = () => {
    const dt = Math.min(this.clock.getDelta(), 0.05);
    const time = this.clock.elapsedTime;
    const ease = (rate: number) => 1 - Math.exp(-dt * rate);

    /* Walk along the route */
    let moving = 0;
    if (this.queue.length) {
      const pos = this.noar.root.position;
      let budget = this.speed * dt;
      while (budget > 0 && this.queue.length) {
        const next = this.route.points[this.queue[0]];
        const d = pos.distanceTo(next);
        const dx = next.x - pos.x;
        const dz = next.z - pos.z;
        if (Math.hypot(dx, dz) > 0.05) this.yawGoal = Math.atan2(dx, dz);
        if (d <= budget) {
          pos.copy(next);
          budget -= d;
          this.lastPoint = this.queue.shift()!;
        } else {
          pos.lerp(next, budget / d);
          budget = 0;
        }
      }
      moving = this.speed;
      if (!this.queue.length && this.walkingToStop !== null) {
        const arrived = this.walkingToStop;
        this.walkingToStop = null;
        this.faceCamera();
        this.noar.startTalking();
        this.events.onArrive(arrived);
      }
    }
    // Turn smoothly toward the goal heading
    const r = this.noar.root.rotation;
    const diff = Math.atan2(Math.sin(this.yawGoal - r.y), Math.cos(this.yawGoal - r.y));
    r.y += diff * ease(10);
    this.noar.update(dt, moving, time);
    this.flagpoles.update(time);

    /* Explode / see-through */
    this.explode += (this.explodeGoal - this.explode) * ease(3);
    this.opacity += (this.opacityGoal - this.opacity) * ease(4);
    const e = this.explode;
    const [east, west] = this.world.halves;
    const [rockE, rockW] = this.world.bedrock;
    east.position.x = e * EXPLODE_DISTANCE;
    west.position.x = -e * EXPLODE_DISTANCE;
    rockE.position.x = 62.5 + e * EXPLODE_DISTANCE;
    rockW.position.x = -62.5 - e * EXPLODE_DISTANCE;
    this.world.capstone.position.y = this.world.capstoneBaseY + e * 30;
    this.world.entranceDetails.visible = e < 0.02;
    const solid = this.opacity > 0.98;
    for (const m of this.world.shellMaterials) {
      m.opacity = solid ? 1 : this.opacity;
      if (m.transparent === solid) {
        // Switching between solid and see-through needs a shader recompile
        m.transparent = !solid;
        m.depthWrite = solid;
        m.needsUpdate = true;
      }
    }

    /* Markers gently bob */
    this.markers.forEach((m, i) => {
      const base = this.route.points[this.route.stops[i]];
      m.position.y = base.y + 2.6 + Math.sin(time * 2 + i) * 0.25;
    });

    /* Camera */
    const target = this.controls.target;
    if (this.follow) {
      const s = STOPS[this.stop];
      this.camOffset.copy(this.camera.position).sub(target);
      if (this.camBlend) this.camOffset.lerp(new THREE.Vector3(...s.cam), ease(2.2));
      const aim = this.noar.root.position.clone().add(new THREE.Vector3(...s.look));
      target.lerp(aim, ease(this.queue.length ? 6 : 3));
      this.camera.position.copy(target).add(this.camOffset);
    } else if (this.flyingToOverview) {
      target.lerp(OVERVIEW.target, ease(2));
      this.camera.position.lerp(OVERVIEW.camera, ease(2));
      if (this.camera.position.distanceTo(OVERVIEW.camera) < 1) this.flyingToOverview = false;
    }
    this.controls.update();
    this.renderer.render(this.scene, this.camera);
  };
}
