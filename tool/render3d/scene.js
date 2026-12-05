// three.js scene for Floe Post's pre-rendered objects. Loaded by page.html,
// driven by render.mjs (see there for how to re-run). Units: 1 = one tile.
// Light from the upper left of the screen; camera orthographic, looking down
// at `elev` degrees, the tile centre placed at (anchor.x, anchor.y) of the
// image. Only DESIGN_LANGUAGE §1 colours (plus the Kennel's default tints,
// which the masks replace at runtime).
import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';

const C = {
  paper: 0xE9EFF0, paperShade: 0xD3DEE1, ink: 0x1E2E3C, inkSoft: 0x4C6172,
  sea: 0x14304A, seaSwell: 0x1C3F5E, iceTop: 0xF3F8FA, iceSide: 0xA9C7D4,
  iceLine: 0xC8DCE4, snow: 0xFFFFFF, snowShade: 0xDCE6EC, thinIce: 0x8FC1D4,
  rock: 0x5A5E66, rockShadow: 0x2E3238, survey: 0xE0662F, surveyDeep: 0xB24516,
  surveyInk: 0xFFF6EF, moss: 0x5F7F35, plum: 0x7A4877, ochre: 0xB98A1F,
  aurora: 0x6FD3C1,
  // Kennel defaults (lib/state/kennel_catalog.dart): replaced by mask tints.
  birch: 0xD8C3A0, canvas: 0xB9A27A,
};
const CSS = (h) => '#' + h.toString(16).padStart(6, '0');
const GROUND_CLIP = new THREE.Plane(new THREE.Vector3(0, 1, 0), 0);
const FLAG = { 1: C.moss, 2: C.plum, 3: C.ochre };
const SHAPE = { 1: 'circle', 2: 'triangle', 3: 'square' };

// ---------- helpers ----------
const mats = new Map();
function mat(color, opts = {}) {
  const key = color + JSON.stringify(opts);
  if (!mats.has(key)) {
    mats.set(key, new THREE.MeshStandardMaterial({ color, roughness: 0.9, metalness: 0, ...opts }));
  }
  return mats.get(key);
}
function mesh(geo, material, part) {
  const m = new THREE.Mesh(geo, material);
  m.castShadow = true;
  m.receiveShadow = true;
  if (part) m.userData.part = part;
  return m;
}
function at(obj, x, y, z) { obj.position.set(x, y, z); return obj; }
function ellipsoid(rx, ry, rz, color, part, seg = 24) {
  const m = mesh(new THREE.SphereGeometry(1, seg, Math.round(seg * 0.75)), mat(color), part);
  m.scale.set(rx, ry, rz);
  return m;
}
function capsuleX(r, len, color, part) {
  const m = mesh(new THREE.CapsuleGeometry(r, len, 6, 16), mat(color), part);
  m.rotation.z = Math.PI / 2;
  return m;
}
function cyl(a, b, r, color, part, seg = 10) {
  const va = new THREE.Vector3(...a), vb = new THREE.Vector3(...b);
  const len = va.distanceTo(vb);
  const m = mesh(new THREE.CylinderGeometry(r, r, len, seg), mat(color), part);
  m.position.copy(va).add(vb).multiplyScalar(0.5);
  m.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), vb.clone().sub(va).normalize());
  return m;
}
function box(w, h, d, color, part) { return mesh(new THREE.BoxGeometry(w, h, d), mat(color), part); }
// smooth deterministic pseudo-noise (same position -> same value, so
// displaced non-indexed geometry stays watertight)
function pnoise(x, y, z, s) {
  return (Math.sin(x * 3.1 + y * 1.7 + s) * Math.cos(z * 2.9 - x * 0.8 + s * 1.3)
    + 0.5 * Math.sin(x * 6.3 - z * 5.1 + s * 2.1) * Math.cos(y * 7.7 + s)
    + 0.25 * Math.sin(z * 11.0 + y * 9.0 - s));
}
function radialTexture(inner = 1, outer = 0) {
  const c = document.createElement('canvas');
  c.width = c.height = 128;
  const g = c.getContext('2d');
  const grd = g.createRadialGradient(64, 64, 0, 64, 64, 64);
  grd.addColorStop(0, `rgba(30,46,60,${inner})`);
  grd.addColorStop(0.55, `rgba(30,46,60,${inner * 0.45})`);
  grd.addColorStop(1, `rgba(30,46,60,${outer})`);
  g.fillStyle = grd;
  g.fillRect(0, 0, 128, 128);
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}
let blobTex;
function contactBlob(rx, rz, opacity = 0.42) {
  blobTex ??= radialTexture();
  const m = new THREE.Mesh(new THREE.PlaneGeometry(2, 2),
    new THREE.MeshBasicMaterial({ map: blobTex, transparent: true, opacity, depthWrite: false }));
  m.rotation.x = -Math.PI / 2;
  m.scale.set(rx, rz, 1);
  m.position.y = 0.002;
  m.userData.decor = true;
  m.renderOrder = -1;
  return m;
}
function drawShape(g, shape, cx, cy, r, fill) {
  g.fillStyle = fill;
  g.beginPath();
  if (shape === 'circle') g.arc(cx, cy, r, 0, Math.PI * 2);
  if (shape === 'square') g.rect(cx - r * 0.88, cy - r * 0.88, r * 1.76, r * 1.76);
  if (shape === 'triangle') {
    g.moveTo(cx, cy - r * 1.1);
    g.lineTo(cx + r * 1.08, cy + r * 0.78);
    g.lineTo(cx - r * 1.08, cy + r * 0.78);
    g.closePath();
  }
  g.fill();
}

// ---------- husky ----------
// Built facing +x, standing on y = 0, body centred near x = 0.
const COATS = {
  pip: { coat: C.rock, saddle: C.rockShadow, white: C.snow, inner: C.paperShade },
  juno: { coat: C.birch, saddle: C.canvas, white: C.surveyInk, inner: C.surveyInk },
};
function husky(who) {
  const k = COATS[who];
  const g = new THREE.Group();
  // legs (white socks)
  for (const [x, z] of [[0.085, 0.052], [0.085, -0.052], [-0.075, 0.055], [-0.075, -0.055]]) {
    g.add(at(mesh(new THREE.CapsuleGeometry(0.03, 0.08, 4, 10), mat(k.white)), x, 0.07, z));
  }
  g.add(at(capsuleX(0.085, 0.15, k.coat), 0, 0.155, 0));            // body
  g.add(at(ellipsoid(0.125, 0.058, 0.09, k.saddle), -0.015, 0.195, 0)); // darker saddle
  g.add(at(ellipsoid(0.12, 0.055, 0.074, k.white), 0.0, 0.115, 0));   // belly
  g.add(at(ellipsoid(0.07, 0.085, 0.08, k.white), 0.1, 0.165, 0));   // chest ruff
  // tail curled over the back
  const tail = mesh(new THREE.TorusGeometry(0.055, 0.03, 10, 18, Math.PI * 1.35), mat(k.coat));
  tail.position.set(-0.13, 0.25, 0);
  tail.rotation.z = -0.4;
  g.add(tail);
  g.add(at(ellipsoid(0.032, 0.032, 0.032, k.white), -0.075, 0.27, 0)); // tail tip
  // head: big and round for a friendly read at small size
  const head = new THREE.Group();
  head.position.set(0.175, 0.285, 0);
  head.add(ellipsoid(0.1, 0.095, 0.1, k.coat));
  head.add(at(ellipsoid(0.085, 0.07, 0.088, k.white), 0.035, -0.03, 0)); // white face mask
  head.add(at(ellipsoid(0.03, 0.022, 0.03, k.white), 0.06, 0.035, 0.035));  // white brows
  head.add(at(ellipsoid(0.03, 0.022, 0.03, k.white), 0.06, 0.035, -0.035));
  head.add(at(capsuleX(0.042, 0.035, k.white), 0.105, -0.04, 0));          // muzzle
  head.add(at(ellipsoid(0.022, 0.017, 0.024, C.ink), 0.165, -0.03, 0));     // nose
  head.add(at(ellipsoid(0.014, 0.019, 0.014, C.ink), 0.088, 0.012, 0.045)); // eyes
  head.add(at(ellipsoid(0.014, 0.019, 0.014, C.ink), 0.088, 0.012, -0.045));
  for (const s of [1, -1]) {
    const ear = mesh(new THREE.ConeGeometry(0.042, 0.085, 10), mat(k.coat));
    ear.position.set(-0.015, 0.105, 0.055 * s);
    ear.rotation.set(0.32 * s, 0, 0.15);
    head.add(ear);
    const inner = mesh(new THREE.ConeGeometry(0.024, 0.055, 8), mat(k.inner));
    inner.position.set(0.006, 0.098, 0.057 * s);
    inner.rotation.set(0.32 * s, 0, 0.15);
    head.add(inner);
  }
  g.add(head);
  // harness (tintable): chest band, girth band, back strap
  for (const x of [0.075, -0.035]) {
    const band = mesh(new THREE.TorusGeometry(0.089, 0.016, 8, 28), mat(C.survey), 'harness');
    band.position.set(x, 0.158, 0);
    band.rotation.y = Math.PI / 2;
    g.add(band);
  }
  g.add(at(box(0.16, 0.022, 0.045, C.survey, 'harness'), 0.02, 0.243, 0));
  return g;
}

// ---------- sled ----------
// Built facing +x, front of the runners at about x = +0.27.
function sled() {
  const g = new THREE.Group();
  for (const z of [0.13, -0.13]) {
    const curve = new THREE.CatmullRomCurve3([
      new THREE.Vector3(-0.29, 0.012, z), new THREE.Vector3(0.0, 0.012, z),
      new THREE.Vector3(0.2, 0.014, z), new THREE.Vector3(0.275, 0.05, z),
      new THREE.Vector3(0.27, 0.105, z),
    ]);
    g.add(mesh(new THREE.TubeGeometry(curve, 40, 0.013, 8), mat(C.birch), 'paint'));
    for (const x of [-0.17, 0.0, 0.15]) g.add(cyl([x, 0.015, z], [x, 0.085, z], 0.011, C.birch, 'paint'));
  }
  // bed: survey-orange slats with deeper rails (the sled always reads orange)
  for (let i = 0; i < 6; i++) {
    g.add(at(box(0.062, 0.018, 0.3, C.survey), -0.2 + i * 0.076, 0.093, 0));
  }
  for (const z of [0.142, -0.142]) g.add(at(box(0.5, 0.03, 0.022, C.surveyDeep), -0.02, 0.108, z));
  g.add(at(box(0.022, 0.05, 0.3, C.surveyDeep), 0.235, 0.115, 0));
  // handlebar
  for (const z of [0.12, -0.12]) g.add(cyl([-0.245, 0.09, z], [-0.285, 0.29, z], 0.012, C.birch, 'paint'));
  g.add(cyl([-0.285, 0.29, 0.13], [-0.285, 0.29, -0.13], 0.014, C.birch, 'paint'));
  // mailbag (tintable) with an ink strap
  const bag = mesh(new RoundedBoxGeometry(0.26, 0.13, 0.22, 4, 0.05), mat(C.canvas), 'bag');
  bag.position.set(-0.05, 0.17, 0);
  g.add(bag);
  const flap = mesh(new RoundedBoxGeometry(0.12, 0.03, 0.224, 3, 0.012), mat(C.canvas), 'bag');
  flap.position.set(0.03, 0.225, 0);
  flap.rotation.z = -0.18;
  g.add(flap);
  g.add(at(box(0.03, 0.137, 0.226, C.ink), -0.1, 0.171, 0));
  return g;
}

function team(who) {
  const g = new THREE.Group();
  // the dog is drawn 1.3x large so Pip reads as a dog at ~40 px
  const dog = husky(who);
  dog.scale.setScalar(1.3);
  dog.position.x = 0.2;
  g.add(dog);
  const s = sled();
  s.position.x = -0.345;
  g.add(s);
  // traces from the harness to the sled's brushbow (tintable with the harness)
  for (const z of [0.06, -0.06]) {
    g.add(cyl([0.15, 0.2, z], [-0.08, 0.1, z * 2], 0.009, C.survey, 'harness', 6));
  }
  g.add(contactBlob(0.66, 0.26, 0.36));
  return g;
}

// ---------- igloo with flag ----------
let blockTex;
function snowBlockTexture() {
  if (blockTex) return blockTex;
  const c = document.createElement('canvas');
  c.width = 1024; c.height = 512;
  const g = c.getContext('2d');
  g.fillStyle = CSS(C.snow); g.fillRect(0, 0, 1024, 512);
  g.strokeStyle = CSS(C.iceLine); g.lineWidth = 7;
  const rows = 5, top = 0, bottom = 256; // v 0..0.5 is the upper hemisphere
  for (let r = 0; r <= rows; r++) {
    const y = top + (bottom - top) * (r / rows) ** 0.85;
    g.beginPath(); g.moveTo(0, y); g.lineTo(1024, y); g.stroke();
  }
  for (let r = 1; r < rows; r++) {
    const y0 = top + (bottom - top) * (r / rows) ** 0.85;
    const y1 = top + (bottom - top) * ((r + 1) / rows) ** 0.85;
    const n = 8 + r * 3;
    for (let i = 0; i < n; i++) {
      const x = (i + (r % 2) * 0.5) * 1024 / n;
      g.beginPath(); g.moveTo(x, y0); g.lineTo(x, y1); g.stroke();
    }
  }
  blockTex = new THREE.CanvasTexture(c);
  blockTex.colorSpace = THREE.SRGBColorSpace;
  blockTex.anisotropy = 8;
  return blockTex;
}
function flagTexture(n) {
  const c = document.createElement('canvas');
  c.width = 512; c.height = 352;
  const g = c.getContext('2d');
  g.fillStyle = CSS(FLAG[n]); g.fillRect(0, 0, 512, 352);
  drawShape(g, SHAPE[n], 256, n === 2 ? 190 : 176, 132, CSS(C.iceTop));
  g.fillStyle = CSS(FLAG[n]);
  g.font = `700 ${n === 2 ? 150 : 190}px Asap`;
  g.textAlign = 'center'; g.textBaseline = 'middle';
  g.fillText(String(n), 256, n === 2 ? 226 : 186);
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  t.anisotropy = 8;
  return t;
}
function igloo(n) {
  const g = new THREE.Group();
  const domeGeo = new THREE.SphereGeometry(0.36, 48, 24, 0, Math.PI * 2, 0, Math.PI / 2);
  const dome = mesh(domeGeo, new THREE.MeshStandardMaterial({ color: 0xffffff, map: snowBlockTexture(), roughness: 1 }));
  dome.scale.y = 0.86;
  g.add(dome);
  // entrance tunnel toward the camera (a cylinder clipped at the ground)
  const tunnel = mesh(new THREE.CylinderGeometry(0.135, 0.135, 0.2, 24, 1, true),
    new THREE.MeshStandardMaterial({ color: C.snow, roughness: 1, clippingPlanes: [GROUND_CLIP], side: THREE.DoubleSide }));
  tunnel.rotation.x = Math.PI / 2;
  tunnel.position.set(0, 0, 0.33);
  g.add(tunnel);
  const rim = mesh(new THREE.TorusGeometry(0.12, 0.02, 8, 24),
    new THREE.MeshStandardMaterial({ color: C.snow, roughness: 1, clippingPlanes: [GROUND_CLIP] }));
  rim.position.set(0, 0, 0.43);
  g.add(rim);
  const door = new THREE.Mesh(new THREE.CircleGeometry(0.115, 24),
    new THREE.MeshStandardMaterial({ color: C.ink, roughness: 1, clippingPlanes: [GROUND_CLIP] }));
  door.position.set(0, 0, 0.425);
  g.add(door);
  // flag on a pole planted at the crown, leaning back a little so the shape
  // and numeral face the camera
  const fg = new THREE.Group();
  fg.position.set(-0.02, 0.29, -0.02);
  fg.rotation.x = -0.42;
  fg.add(cyl([0, 0, 0], [0, 0.62, 0], 0.014, C.ink, null, 8));
  fg.add(at(ellipsoid(0.022, 0.022, 0.022, C.ink), 0, 0.63, 0));
  const fgeo = new THREE.PlaneGeometry(0.44, 0.3, 24, 4);
  const p = fgeo.attributes.position;
  for (let i = 0; i < p.count; i++) {
    const x = p.getX(i) + 0.22;
    p.setZ(i, Math.sin(x * 11) * 0.018 * (x / 0.44));
  }
  fgeo.computeVertexNormals();
  const flag = mesh(fgeo, new THREE.MeshStandardMaterial({ map: flagTexture(n), roughness: 1, side: THREE.DoubleSide }));
  flag.position.set(0.234, 0.46, 0);
  fg.add(flag);
  g.add(fg);
  g.add(contactBlob(0.48, 0.5, 0.4));
  return g;
}

// ---------- rocks ----------
function boulder(r, sy, seed) {
  const geo = new THREE.IcosahedronGeometry(r, 2);
  const p = geo.attributes.position;
  const v = new THREE.Vector3();
  for (let i = 0; i < p.count; i++) {
    v.fromBufferAttribute(p, i);
    const k = 1 + 0.16 * pnoise(v.x / r, v.y / r, v.z / r, seed);
    v.multiplyScalar(k);
    v.y = v.y * sy;
    p.setXYZ(i, v.x, v.y, v.z);
  }
  geo.computeVertexNormals();
  const n = geo.attributes.normal;
  const col = new Float32Array(p.count * 3);
  const cRock = new THREE.Color(C.rock), cDark = new THREE.Color(C.rockShadow), cSnow = new THREE.Color(C.snow);
  for (let i = 0; i < p.count; i += 3) {
    const ny = (n.getY(i) + n.getY(i + 1) + n.getY(i + 2)) / 3;
    const y = (p.getY(i) + p.getY(i + 1) + p.getY(i + 2)) / 3;
    const c = ny > 0.93 && y > r * sy * 0.7 ? cSnow : (y < -r * sy * 0.15 ? cDark : cRock);
    for (let j = 0; j < 3; j++) col.set([c.r, c.g, c.b], (i + j) * 3);
  }
  geo.setAttribute('color', new THREE.BufferAttribute(col, 3));
  const m = mesh(geo, new THREE.MeshStandardMaterial({ vertexColors: true, flatShading: true, roughness: 0.95 }));
  m.position.y = r * sy * 0.62;
  return m;
}
function basaltColumns() {
  const g = new THREE.Group();
  const cols = [[0, 0, 0.5], [0.17, 0.05, 0.36], [-0.15, 0.07, 0.3], [0.05, 0.17, 0.24], [-0.06, -0.15, 0.42], [0.14, -0.13, 0.28]];
  for (const [x, z, h] of cols) {
    const c = mesh(new THREE.CylinderGeometry(0.095, 0.1, h, 6), new THREE.MeshStandardMaterial({ color: C.rock, flatShading: true, roughness: 0.95 }));
    c.position.set(x, h / 2, z);
    c.rotation.y = 0.3;
    g.add(c);
    const cap = mesh(new THREE.CylinderGeometry(0.085, 0.095, 0.03, 6), mat(C.snow, { flatShading: true }));
    cap.position.set(x, h + 0.012, z);
    cap.rotation.y = 0.3;
    g.add(cap);
  }
  return g;
}
function rock(v) {
  const g = new THREE.Group();
  if (v === 'a') {
    g.add(boulder(0.33, 0.72, 1.3));
    g.add(contactBlob(0.44, 0.4, 0.45));
  } else if (v === 'b') {
    const a = boulder(0.25, 0.8, 4.1); a.position.x -= 0.11; a.position.z -= 0.06; g.add(a);
    const b = boulder(0.17, 0.75, 7.7); b.position.x += 0.19; b.position.z += 0.1; g.add(b);
    g.add(contactBlob(0.48, 0.38, 0.45));
  } else {
    g.add(basaltColumns());
    g.add(contactBlob(0.4, 0.38, 0.45));
  }
  return g;
}

// ---------- loose ice block ----------
function iceBlock() {
  const g = new THREE.Group();
  const geo = new RoundedBoxGeometry(0.74, 0.46, 0.74, 3, 0.06);
  const n = geo.attributes.normal;
  const col = new Float32Array(n.count * 3);
  const top = new THREE.Color(C.iceTop), side = new THREE.Color(C.iceSide);
  for (let i = 0; i < n.count; i++) {
    const c = top.clone().lerp(side, THREE.MathUtils.clamp((0.75 - n.getY(i)) / 0.5, 0, 1));
    col.set([c.r, c.g, c.b], i * 3);
  }
  geo.setAttribute('color', new THREE.BufferAttribute(col, 3));
  const m = mesh(geo, new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.35 }));
  m.position.y = 0.23;
  g.add(m);
  // frost seams on the top face (iceLine)
  const c = document.createElement('canvas');
  c.width = c.height = 256;
  const t = c.getContext('2d');
  t.strokeStyle = CSS(C.iceLine); t.lineWidth = 5; t.lineCap = 'round';
  t.beginPath(); t.moveTo(30, 70); t.lineTo(110, 120); t.lineTo(150, 200); t.stroke();
  t.beginPath(); t.moveTo(110, 120); t.lineTo(220, 96); t.stroke();
  const tex = new THREE.CanvasTexture(c); tex.colorSpace = THREE.SRGBColorSpace;
  const seams = new THREE.Mesh(new THREE.PlaneGeometry(0.62, 0.62), new THREE.MeshStandardMaterial({ map: tex, transparent: true, roughness: 0.4 }));
  seams.rotation.x = -Math.PI / 2;
  seams.position.y = 0.4605;
  g.add(seams);
  g.add(contactBlob(0.5, 0.5, 0.45));
  return g;
}

// ---------- parcel ----------
function tagTexture(n) {
  const c = document.createElement('canvas');
  c.width = c.height = 256;
  const g = c.getContext('2d');
  drawShape(g, SHAPE[n], 128, n === 2 ? 140 : 128, 112, CSS(FLAG[n]));
  g.fillStyle = CSS(C.surveyInk);
  g.font = `700 ${n === 2 ? 120 : 160}px Asap`;
  g.textAlign = 'center'; g.textBaseline = 'middle';
  g.fillText(String(n), 128, n === 2 ? 178 : 140);
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  t.anisotropy = 8;
  return t;
}
function parcel(n) {
  const g = new THREE.Group();
  const W = 0.44, H = 0.26, D = 0.36;
  const b = mesh(new RoundedBoxGeometry(W, H, D, 2, 0.02), mat(C.canvas, { roughness: 1 }));
  b.position.y = H / 2;
  g.add(b);
  const s = C.surveyInk;
  g.add(at(box(W + 0.008, H + 0.008, 0.022, s), 0, H / 2, 0));
  g.add(at(box(0.022, H + 0.008, D + 0.008, s), 0, H / 2, 0));
  const tag = new THREE.Mesh(new THREE.PlaneGeometry(0.27, 0.27),
    new THREE.MeshStandardMaterial({ map: tagTexture(n), transparent: true, roughness: 1, alphaTest: 0.02 }));
  tag.rotation.x = -Math.PI / 2;
  tag.position.set(0, H + 0.006, 0.0);
  tag.castShadow = false;
  g.add(tag);
  g.rotation.y = 0.18;
  g.add(contactBlob(0.32, 0.28, 0.4));
  return g;
}

// ---------- snow mound ----------
function mound() {
  const g = new THREE.Group();
  const lumps = [[0, 0, 0.4, 0.2, 0.26, 2.2], [-0.2, 0.06, 0.22, 0.13, 0.18, 5.0], [0.22, 0.05, 0.2, 0.11, 0.17, 8.4]];
  for (const [x, z, rx, ry, rz, seed] of lumps) {
    const geo = new THREE.SphereGeometry(1, 40, 16, 0, Math.PI * 2, 0, Math.PI / 2);
    const p = geo.attributes.position;
    for (let i = 0; i < p.count; i++) {
      const k = 1 + 0.06 * pnoise(p.getX(i) * 2, p.getY(i) * 2, p.getZ(i) * 2, seed);
      p.setXYZ(i, p.getX(i) * rx * k, p.getY(i) * ry * k, p.getZ(i) * rz * k);
    }
    geo.computeVertexNormals();
    g.add(at(mesh(geo, mat(C.snow, { roughness: 1 })), x, 0, z));
  }
  g.add(contactBlob(0.5, 0.32, 0.28));
  return g;
}

// ---------- floe diorama for the route art ----------
function floeSlab(outline, thick, topColor = C.iceTop) {
  const shape = new THREE.Shape(outline.map(([x, z]) => new THREE.Vector2(x, -z)));
  const geo = new THREE.ExtrudeGeometry(shape, { depth: thick, bevelEnabled: true, bevelSize: 0.05, bevelThickness: 0.05, bevelSegments: 3, curveSegments: 4 });
  geo.rotateX(-Math.PI / 2); // extrude upward: y from 0 to thick
  geo.translate(0, -thick - 0.05, 0); // top face (after bevel) at y = 0
  geo.computeVertexNormals();
  const n = geo.attributes.normal;
  const col = new Float32Array(n.count * 3);
  const top = new THREE.Color(topColor), side = new THREE.Color(C.iceSide);
  for (let i = 0; i < n.count; i++) {
    const c = top.clone().lerp(side, THREE.MathUtils.clamp((0.8 - n.getY(i)) / 0.4, 0, 1));
    col.set([c.r, c.g, c.b], i * 3);
  }
  geo.setAttribute('color', new THREE.BufferAttribute(col, 3));
  const slab = mesh(geo, new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.5 }));
  const g = new THREE.Group();
  g.add(slab);
  g.add(gridPatch(outline));
  return g;
}
// faint tile seams (iceLine) across the top face, like the board
function gridPatch(outline) {
  const xs = outline.map((p) => p[0]), zs = outline.map((p) => p[1]);
  const x0 = Math.floor(Math.min(...xs)), x1 = Math.ceil(Math.max(...xs));
  const z0 = Math.floor(Math.min(...zs)), z1 = Math.ceil(Math.max(...zs));
  const px = 128, c = document.createElement('canvas');
  c.width = (x1 - x0) * px; c.height = (z1 - z0) * px;
  const g = c.getContext('2d');
  g.strokeStyle = CSS(C.iceLine); g.lineWidth = 3;
  for (let x = 0; x <= x1 - x0; x++) { g.beginPath(); g.moveTo(x * px + 64, 0); g.lineTo(x * px + 64, c.height); g.stroke(); }
  for (let z = 0; z <= z1 - z0; z++) { g.beginPath(); g.moveTo(0, z * px + 64); g.lineTo(c.width, z * px + 64); g.stroke(); }
  const tex = new THREE.CanvasTexture(c); tex.colorSpace = THREE.SRGBColorSpace; tex.anisotropy = 8;
  const inset = outline.map(([x, z]) => {
    const cx = xs.reduce((a, b) => a + b) / xs.length, cz = zs.reduce((a, b) => a + b) / zs.length;
    const d = Math.hypot(x - cx, z - cz);
    return [x - (x - cx) / d * 0.08, z - (z - cz) / d * 0.08];
  });
  const shape = new THREE.Shape(inset.map(([x, z]) => new THREE.Vector2(x, -z)));
  const geo = new THREE.ShapeGeometry(shape, 6);
  const uv = geo.attributes.uv, p = geo.attributes.position;
  for (let i = 0; i < p.count; i++) uv.setXY(i, (p.getX(i) - x0) / (x1 - x0), 1 - (-p.getY(i) - z0) / (z1 - z0));
  geo.rotateX(-Math.PI / 2);
  const m = new THREE.Mesh(geo, new THREE.MeshStandardMaterial({ map: tex, transparent: true, roughness: 0.5, depthWrite: false }));
  m.position.y = 0.002;
  m.receiveShadow = true;
  m.userData.decor = true;
  return m;
}
function blobOutline(cx, cz, rx, rz, seed, k = 0.12, n = 28) {
  const pts = [];
  for (let i = 0; i < n; i++) {
    const a = (i / n) * Math.PI * 2;
    const rr = 1 + k * pnoise(Math.cos(a), Math.sin(a), 0.3, seed);
    // superellipse so floes read as slabs, not puddles
    const ca = Math.cos(a), sa = Math.sin(a);
    const sx = Math.sign(ca) * Math.abs(ca) ** 0.6, sz = Math.sign(sa) * Math.abs(sa) ** 0.6;
    pts.push([cx + sx * rx * rr, cz + sz * rz * rr]);
  }
  return pts;
}
function flatPatch(outline, color, y, opacity = 1) {
  const shape = new THREE.Shape(outline.map(([x, z]) => new THREE.Vector2(x, -z)));
  const geo = new THREE.ShapeGeometry(shape, 6);
  geo.rotateX(-Math.PI / 2);
  const m = new THREE.Mesh(geo, new THREE.MeshStandardMaterial({ color, roughness: 0.3, transparent: opacity < 1, opacity }));
  m.position.y = y;
  m.receiveShadow = true;
  return m;
}
function crackPatch(outline, y, seed) {
  // thin ice: thinIce top, ink cracks at 30% and a fine 45° hatch
  const xs = outline.map((p) => p[0]), zs = outline.map((p) => p[1]);
  const x0 = Math.min(...xs), x1 = Math.max(...xs), z0 = Math.min(...zs), z1 = Math.max(...zs);
  const c = document.createElement('canvas');
  c.width = c.height = 512;
  const g = c.getContext('2d');
  g.fillStyle = CSS(C.thinIce); g.fillRect(0, 0, 512, 512);
  g.strokeStyle = 'rgba(30,46,60,0.12)'; g.lineWidth = 2;
  for (let i = -512; i < 1024; i += 18) { g.beginPath(); g.moveTo(i, 0); g.lineTo(i + 512, 512); g.stroke(); }
  g.strokeStyle = 'rgba(30,46,60,0.32)'; g.lineWidth = 5; g.lineCap = 'round'; g.lineJoin = 'round';
  let r = seed;
  const rnd = () => ((r = (r * 9301 + 49297) % 233280) / 233280);
  for (let k = 0; k < 5; k++) {
    let x = 256, yy = 256, a = rnd() * Math.PI * 2;
    g.beginPath(); g.moveTo(x, yy);
    for (let s = 0; s < 7; s++) { a += (rnd() - 0.5) * 1.1; x += Math.cos(a) * 42; yy += Math.sin(a) * 42; g.lineTo(x, yy); }
    g.stroke();
  }
  const tex = new THREE.CanvasTexture(c); tex.colorSpace = THREE.SRGBColorSpace;
  const shape = new THREE.Shape(outline.map(([x, z]) => new THREE.Vector2(x, -z)));
  const geo = new THREE.ShapeGeometry(shape, 6);
  const uv = geo.attributes.uv, p = geo.attributes.position;
  for (let i = 0; i < p.count; i++) uv.setXY(i, (p.getX(i) - x0) / (x1 - x0), (p.getY(i) + z1) / (z1 - z0));
  geo.rotateX(-Math.PI / 2);
  const m = new THREE.Mesh(geo, new THREE.MeshStandardMaterial({ map: tex, roughness: 0.25 }));
  m.position.y = y;
  m.receiveShadow = true;
  return m;
}
function hole(outline, y) {
  const g = new THREE.Group();
  g.add(flatPatch(outline, C.sea, y + 0.002));
  const inner = outline.map(([x, z], i, a) => {
    const cx = a.reduce((s, p) => s + p[0], 0) / a.length, cz = a.reduce((s, p) => s + p[1], 0) / a.length;
    return [cx + (x - cx) * 0.72, cz + (z - cz) * 0.72];
  });
  g.add(flatPatch(inner, C.seaSwell, y + 0.004));
  return g;
}
function place(obj, x, z, yaw = 0, s = 1) { obj.position.x += x; obj.position.z += z; obj.rotation.y += yaw; obj.scale.multiplyScalar(s); return obj; }
const DIR_YAW = [Math.PI / 2, 0, -Math.PI / 2, Math.PI]; // up, right, down, left

function route(n) {
  const g = new THREE.Group();
  const T = 0.22; // slab thickness above water
  if (n === 1) {
    g.add(floeSlab(blobOutline(0.2, 0.2, 2.6, 2.2, 1.1), T));
    // harbour quay: timber deck on dark posts along the back edge
    const quay = new THREE.Group();
    for (let i = 0; i < 9; i++) quay.add(at(box(0.32, 0.05, 1.1, C.canvas), -2.2 + i * 0.36, 0.33, -2.35));
    for (let i = 0; i < 5; i++) {
      quay.add(cyl([-2.25 + i * 0.75, -0.5, -1.85], [-2.25 + i * 0.75, 0.42, -1.85], 0.07, C.rockShadow));
      quay.add(cyl([-2.25 + i * 0.75, -0.5, -2.85], [-2.25 + i * 0.75, 0.42, -2.85], 0.07, C.rockShadow));
    }
    g.add(quay);
    g.add(place(igloo(1), 1.1, -0.8));
    g.add(place(rock('a'), -1.4, 0.9));
    g.add(place(rock('b'), 1.9, 1.3));
    g.add(place(parcel(1), -0.4, -0.6));
    g.add(place(parcel(1), 0.6, 1.3, 0.6));
    g.add(place(team('pip'), -0.5, 0.6, DIR_YAW[1] + 0.2));
  } else if (n === 2) {
    g.add(floeSlab(blobOutline(0, 0.1, 2.7, 2.3, 2.3), T));
    for (const [x, z, s] of [[-1.6, -1.2, 1.3], [-0.8, -1.5, 1], [1.5, 0.4, 1.4], [0.9, 1.4, 1.1], [-1.8, 1.2, 1.2], [-0.2, 0.2, 0.9]]) {
      g.add(place(mound(), x, z, 0, s));
    }
    g.add(place(igloo(2), 0.9, -1.0));
    g.add(place(rock('c'), -1.0, -0.2));
    g.add(place(parcel(2), 0.2, 1.0, 0.4));
    g.add(place(team('pip'), -0.6, 1.2, DIR_YAW[0] - 0.3));
  } else if (n === 3) {
    g.add(floeSlab(blobOutline(0, 0.1, 2.8, 2.3, 3.7), T));
    g.add(crackPatch(blobOutline(-0.6, 0.1, 1.2, 0.9, 6.2, 0.2), 0.006, 17));
    g.add(crackPatch(blobOutline(1.4, 1.2, 0.8, 0.6, 9.1, 0.2), 0.006, 91));
    g.add(hole(blobOutline(0.5, -0.6, 0.45, 0.35, 3.3, 0.25), 0.003));
    g.add(hole(blobOutline(-1.7, 1.4, 0.35, 0.28, 5.3, 0.25), 0.003));
    g.add(place(igloo(3), 1.4, -1.2));
    g.add(place(rock('a'), -1.8, -1.1, 0, 0.9));
    g.add(place(parcel(3), -0.6, 0.1, 0.3));
    g.add(place(team('pip'), 0.6, 0.9, DIR_YAW[3] + 0.25));
  } else if (n === 4) {
    g.add(floeSlab(blobOutline(-1.3, 0.1, 1.4, 2.2, 4.4, 0.1), T));
    g.add(floeSlab(blobOutline(1.6, -0.6, 1.1, 1.4, 6.6, 0.1), T));
    g.add(floeSlab(blobOutline(1.5, 1.8, 0.9, 0.6, 8.8, 0.1), T));
    g.add(place(iceBlock(), -0.85, -0.6));
    g.add(place(iceBlock(), 1.4, -1.2, 0.3));
    const sunk = iceBlock(); sunk.position.y = -0.3; g.add(place(sunk, 0.15, 0.9, 0.5));
    g.add(place(igloo(1), 1.6, -0.2, 0, 0.9));
    g.add(place(rock('b'), -1.9, -1.4));
    g.add(place(parcel(2), -1.4, 1.2, 0.5));
    g.add(place(team('pip'), -1.2, 0.5, DIR_YAW[2] + 0.2));
  } else {
    g.add(floeSlab(blobOutline(0, 0.1, 2.8, 2.3, 5.5), T));
    g.add(place(igloo(1), -1.5, -1.1, 0, 0.9));
    g.add(place(igloo(2), 0.2, -1.5, 0, 0.9));
    g.add(place(igloo(3), 1.8, -0.9, 0, 0.9));
    g.add(place(mound(), -1.6, 1.2));
    g.add(place(rock('a'), 2.0, 1.2, 0, 0.9));
    g.add(place(team('pip'), -0.4, 0.7, DIR_YAW[1] + 0.3));
    g.add(place(team('juno'), 0.9, 1.4, DIR_YAW[3] - 0.2));
  }
  // water line: a translucent sea sheet hides the slab's lower edge
  const water = new THREE.Mesh(new THREE.PlaneGeometry(20, 20), new THREE.MeshBasicMaterial({ color: C.sea, transparent: true, opacity: 0.55, depthWrite: false }));
  water.rotation.x = -Math.PI / 2;
  water.position.y = -0.12;
  water.userData.decor = true;
  g.add(water);
  return g;
}

// ---------- launcher icon: one ice slab, the orange sled, a white parcel ----------
function iconScene() {
  const g = new THREE.Group();
  const geo = new RoundedBoxGeometry(1.42, 0.3, 0.84, 4, 0.07);
  const n = geo.attributes.normal;
  const col = new Float32Array(n.count * 3);
  const top = new THREE.Color(C.iceTop), side = new THREE.Color(C.iceSide);
  for (let i = 0; i < n.count; i++) {
    const c = top.clone().lerp(side, THREE.MathUtils.clamp((0.8 - n.getY(i)) / 0.4, 0, 1));
    col.set([c.r, c.g, c.b], i * 3);
  }
  geo.setAttribute('color', new THREE.BufferAttribute(col, 3));
  g.add(at(mesh(geo, new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.45 })), 0, -0.15, 0));
  const t = team('pip');
  t.position.set(-0.08, 0, 0.02);
  g.add(t);
  const pc = new THREE.Group();
  pc.add(at(mesh(new RoundedBoxGeometry(0.24, 0.16, 0.2, 2, 0.015), mat(C.snow, { roughness: 1 })), 0, 0.08, 0));
  pc.add(at(box(0.248, 0.168, 0.02, C.ink), 0, 0.08, 0));
  pc.add(at(box(0.02, 0.168, 0.208, C.ink), 0, 0.08, 0));
  pc.add(contactBlob(0.18, 0.15, 0.4));
  pc.position.set(0.5, 0, 0.26);
  pc.rotation.y = 0.35;
  g.add(pc);
  g.rotation.y = 0.32;
  return g;
}

// ---------- jobs ----------
function build(o) {
  switch (o.kind) {
    case 'team': return team(o.who);
    case 'igloo': return igloo(o.n);
    case 'rock': return rock(o.v);
    case 'block': return iceBlock();
    case 'parcel': return parcel(o.n);
    case 'mound': return mound();
    case 'route': return route(o.n);
    case 'icon': return iconScene();
  }
  throw new Error('unknown kind ' + o.kind);
}

const canvas = document.createElement('canvas');
document.body.appendChild(canvas);
const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: true, preserveDrawingBuffer: true });
renderer.setClearColor(0x000000, 0);
renderer.shadowMap.enabled = true;
renderer.localClippingEnabled = true;
renderer.shadowMap.type = THREE.PCFShadowMap;

function lights(scene, night, span) {
  const hemi = new THREE.HemisphereLight(night ? C.iceSide : C.iceTop, night ? C.sea : C.seaSwell, night ? 1.5 : 2.3);
  scene.add(hemi);
  const sun = new THREE.DirectionalLight(night ? 0x6FD3C1 : 0xffffff, night ? 0.8 : 3.0);
  sun.position.set(-2.4, 4.0, -1.6);
  sun.castShadow = true;
  sun.shadow.mapSize.set(2048, 2048);
  const s = span;
  Object.assign(sun.shadow.camera, { left: -s, right: s, top: s, bottom: -s, near: 0.1, far: 20 });
  sun.shadow.bias = -0.0004;
  sun.shadow.normalBias = 0.01;
  sun.shadow.radius = 3;
  scene.add(sun);
  scene.add(sun.target);
}

window.renderJob = function (job) {
  const { w, h, ss = 2, elev = 58, ppt = 128, anchor = [0.5, 0.72], night = false, shadow = 0.3 } = job;
  renderer.setPixelRatio(1);
  renderer.setSize(w * ss, h * ss, false);
  const scene = new THREE.Scene();
  const span = job.objects.some((o) => o.kind === 'route') ? 4 : 1.5;
  lights(scene, night, span);
  const ground = new THREE.Mesh(new THREE.PlaneGeometry(12, 12), new THREE.ShadowMaterial({ color: C.ink, opacity: shadow }));
  ground.rotation.x = -Math.PI / 2;
  ground.position.y = job.groundY ?? 0;
  ground.receiveShadow = true;
  ground.userData.decor = true;
  scene.add(ground);
  for (const o of job.objects) {
    const obj = build(o);
    obj.rotation.y += o.yaw ?? 0;
    obj.position.x += o.x ?? 0;
    obj.position.z += o.z ?? 0;
    if (o.scale) obj.scale.multiplyScalar(o.scale);
    scene.add(obj);
  }
  const vw = w / ppt, vh = h / ppt;
  const cam = new THREE.OrthographicCamera(-anchor[0] * vw, (1 - anchor[0]) * vw, anchor[1] * vh, -(1 - anchor[1]) * vh, 0.1, 50);
  const e = THREE.MathUtils.degToRad(elev);
  cam.position.set(0, Math.sin(e) * 10, Math.cos(e) * 10);
  cam.lookAt(0, 0, 0);
  const out = {};
  renderer.render(scene, cam);
  out[''] = canvas.toDataURL('image/png');
  // id passes: only `part` white, every other solid black, decor hidden
  const white = new THREE.MeshBasicMaterial({ color: 0xffffff });
  const black = new THREE.MeshBasicMaterial({ color: 0x000000 });
  for (const part of job.parts ?? []) {
    const saved = [];
    scene.traverse((m) => {
      if (!m.isMesh) return;
      saved.push([m, m.material, m.visible]);
      if (m.userData.decor) m.visible = false;
      else m.material = m.userData.part === part ? white : black;
    });
    renderer.render(scene, cam);
    out['__id_' + part] = canvas.toDataURL('image/png');
    for (const [m, mt, v] of saved) { m.material = mt; m.visible = v; }
  }
  scene.traverse((m) => { if (m.isMesh) m.geometry.dispose(); });
  return out;
};

const font = new FontFace('Asap', 'url(/font.ttf)', { weight: '700' });
font.load().then((f) => { document.fonts.add(f); window.ready = true; });
