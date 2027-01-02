/* Klaw — live 3D MacBook stage with a warm, moss-garden feel.
 * Hero: floating laptop flanked by procedural 3D moss stones.
 * Story: scroll-scrubbed turntable showing the v3.2 Sound / Tune / Quiet screens.
 */
import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { MeshoptDecoder } from 'three/addons/libs/meshopt_decoder.module.js';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';

const MODEL_URL = 'assets/models/macbook-pro-14-m5.glb';
// Index 0 = main dashboard, 1 = sound library, 2 = settings.
const SCREEN_URLS = [
  'assets/models/screen-play.webp',
  'assets/models/screen-sound.webp',
  'assets/models/screen-tune.webp'
];

const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const smooth = (a, b, v) => {
  const t = clamp((v - a) / (b - a), 0, 1);
  return t * t * (3 - 2 * t);
};
const lerp = (a, b, t) => a + (b - a) * t;

// Yaw keyframes in degrees for the pinned story. Unwrapped: the laptop makes
// one complete physical turn by the last act.
const YAW_KEYS = [
  [0.00, -30],
  [0.24, -22],
  [0.34, 20],
  [0.60, 26],
  [0.74, 340],
  [1.00, 352]
];

function yawAt(progress) {
  const p = clamp(progress, 0, 1);
  for (let i = 0; i < YAW_KEYS.length - 1; i++) {
    const [p0, y0] = YAW_KEYS[i];
    const [p1, y1] = YAW_KEYS[i + 1];
    if (p <= p1) return lerp(y0, y1, smooth(p0, p1, p));
  }
  return YAW_KEYS[YAW_KEYS.length - 1][1];
}

let initPromise = null;
let heroStage = null;
let storyStage = null;
let storyProgress = 0;
let stages = [];

/* ------------------------------------------------------------------ */
/* Procedural nature props (moss stones)                               */
/* ------------------------------------------------------------------ */

function hash3(x, y, z) {
  const s = Math.sin(x * 127.1 + y * 311.7 + z * 74.7) * 43758.5453123;
  return s - Math.floor(s);
}
function vnoise(x, y, z) {
  const xi = Math.floor(x), yi = Math.floor(y), zi = Math.floor(z);
  const xf = x - xi, yf = y - yi, zf = z - zi;
  const u = xf * xf * (3 - 2 * xf);
  const v = yf * yf * (3 - 2 * yf);
  const w = zf * zf * (3 - 2 * zf);
  const c000 = hash3(xi, yi, zi), c100 = hash3(xi + 1, yi, zi);
  const c010 = hash3(xi, yi + 1, zi), c110 = hash3(xi + 1, yi + 1, zi);
  const c001 = hash3(xi, yi, zi + 1), c101 = hash3(xi + 1, yi, zi + 1);
  const c011 = hash3(xi, yi + 1, zi + 1), c111 = hash3(xi + 1, yi + 1, zi + 1);
  const x00 = lerp(c000, c100, u), x10 = lerp(c010, c110, u);
  const x01 = lerp(c001, c101, u), x11 = lerp(c011, c111, u);
  return lerp(lerp(x00, x10, v), lerp(x01, x11, v), w);
}
function fbm(x, y, z) {
  return vnoise(x, y, z) * 0.56 + vnoise(x * 2.07, y * 2.07, z * 2.07) * 0.29 + vnoise(x * 4.3, y * 4.3, z * 4.3) * 0.15;
}

/* One moss-covered stone. The returned group's origin sits on the ground
 * (bottom of the stone) so it can be placed directly on a baseline. */
function buildMossCluster(seed, size, mossAmount) {
  const group = new THREE.Group();
  const inner = new THREE.Group();
  const rand = (() => { let s = seed * 9301 + 49297; return () => { s = (s * 9301 + 49297) % 233280; return s / 233280; }; })();

  const cStoneA = new THREE.Color(0x645e50);
  const cStoneB = new THREE.Color(0x8a8371);
  const cStoneC = new THREE.Color(0x454135);
  const cMossDark = new THREE.Color(0x2c3a20);
  const cMossMid = new THREE.Color(0x40552c);
  const cMossLight = new THREE.Color(0x5e773c);
  const tmp = new THREE.Color();

  // --- Stone -----------------------------------------------------------
  const rockGeo = new THREE.IcosahedronGeometry(1, 4);
  const rp = rockGeo.attributes.position;
  const rockColors = new Float32Array(rp.count * 3);
  const wobble = seed * 1.7;
  for (let i = 0; i < rp.count; i++) {
    const dx = rp.getX(i), dy = rp.getY(i), dz = rp.getZ(i);
    const r = 1 + 0.26 * (fbm(dx * 1.35 + wobble, dy * 1.35 + 2.3, dz * 1.35 + seed) - 0.5) * 2;
    let y = dy * r;
    // Flat-ish bottom so the stone rests on the ground line.
    if (y < -0.42) y = -0.42 - (y + 0.42) * 0.14;
    rp.setXYZ(i, dx * r, y, dz * r);
    const n = fbm(dx * 2.4 + seed, dy * 2.4 + 7.0, dz * 2.4);
    const speck = vnoise(dx * 26 + seed, dy * 26, dz * 26);
    tmp.copy(cStoneA).lerp(cStoneB, smooth(0.36, 0.82, n)).lerp(cStoneC, speck * 0.38);
    rockColors[i * 3] = tmp.r; rockColors[i * 3 + 1] = tmp.g; rockColors[i * 3 + 2] = tmp.b;
  }
  rockGeo.setAttribute('color', new THREE.BufferAttribute(rockColors, 3));
  rockGeo.computeVertexNormals();
  const rock = new THREE.Mesh(rockGeo, new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.97, metalness: 0 }));
  rock.scale.set(1.04, 0.62, 0.9);
  rock.rotation.y = rand() * Math.PI * 2;
  inner.add(rock);

  // --- Moss blanket -------------------------------------------------------
  const mossGeo = new THREE.IcosahedronGeometry(1, 4);
  const mp = mossGeo.attributes.position;
  const mossColors = new Float32Array(mp.count * 3);
  for (let i = 0; i < mp.count; i++) {
    const dx = mp.getX(i), dy = mp.getY(i), dz = mp.getZ(i);
    const n = fbm(dx * 2.1 + seed * 5.0, dy * 2.1 + 1.1, dz * 2.1 + seed);
    const r = 1 + 0.15 * (n - 0.5) * 2 + 0.035 * (vnoise(dx * 9 + seed, dy * 9, dz * 9) - 0.5);
    mp.setXYZ(i, dx * r, dy * r, dz * r);
    tmp.copy(cMossDark).lerp(cMossMid, smooth(0.3, 0.64, n)).lerp(cMossLight, smooth(0.64, 0.95, n) * 0.85);
    mossColors[i * 3] = tmp.r; mossColors[i * 3 + 1] = tmp.g; mossColors[i * 3 + 2] = tmp.b;
  }
  mossGeo.setAttribute('color', new THREE.BufferAttribute(mossColors, 3));
  mossGeo.computeVertexNormals();
  const mossScale = [0.96 * (0.84 + 0.16 * mossAmount), 0.4, 0.82 * (0.84 + 0.16 * mossAmount)];
  const moss = new THREE.Mesh(mossGeo, new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 1, metalness: 0 }));
  moss.scale.set(mossScale[0], mossScale[1], mossScale[2]);
  moss.position.set(0.02 * (rand() - 0.5), 0.3, 0.02 * (rand() - 0.5));
  moss.rotation.y = rand() * Math.PI * 2;
  inner.add(moss);

  // --- Fuzzy tufts on the moss cap -----------------------------------------
  const tuftCount = Math.round(300 * mossAmount);
  const tuftGeo = new THREE.IcosahedronGeometry(1, 1);
  const tuftMat = new THREE.MeshStandardMaterial({ roughness: 1, metalness: 0 });
  const tufts = new THREE.InstancedMesh(tuftGeo, tuftMat, tuftCount);
  const m4 = new THREE.Matrix4();
  const q = new THREE.Quaternion();
  const s3 = new THREE.Vector3();
  const p3 = new THREE.Vector3();
  const euler = new THREE.Euler();
  const palette = [0x45602f, 0x354c25, 0x57733a, 0x2e4220, 0x4c6a36, 0x3c562a, 0x627f43];
  for (let i = 0; i < tuftCount; i++) {
    // Fibonacci-ish scatter over the upper part of the moss ellipsoid.
    const t = rand();
    const phi = Math.acos(1 - t * 0.72);
    const theta = i * 2.399963 + rand() * 0.9;
    const rr = 1.01 + rand() * 0.08;
    const x = Math.sin(phi) * Math.cos(theta) * rr * mossScale[0];
    const z = Math.sin(phi) * Math.sin(theta) * rr * mossScale[2];
    const y = Math.cos(phi) * rr * mossScale[1];
    p3.set(x + moss.position.x, y + moss.position.y, z + moss.position.z);
    const s = 0.038 + rand() * 0.052;
    s3.set(s * (1 + rand() * 0.55), s * (0.72 + rand() * 0.35), s * (1 + rand() * 0.55));
    euler.set(rand() * 3, rand() * 3, rand() * 3);
    q.setFromEuler(euler);
    m4.compose(p3, q, s3);
    tufts.setMatrixAt(i, m4);
    tmp.setHex(palette[Math.floor(rand() * palette.length)]);
    tmp.offsetHSL(0, (rand() - 0.5) * 0.06, (rand() - 0.5) * 0.05);
    tufts.setColorAt(i, tmp);
  }
  tufts.instanceMatrix.needsUpdate = true;
  if (tufts.instanceColor) tufts.instanceColor.needsUpdate = true;
  inner.add(tufts);

  // Drop the stone so its base rests at y = 0 inside the group.
  inner.position.y = 0.62;
  group.add(inner);
  group.scale.setScalar(size);
  return group;
}

function addGardenProps(stage, groundY) {
  const garden = new THREE.Group();
  stage.scene.add(garden);

  const left = buildMossCluster(1.3, 0.074, 1.0);
  const right = buildMossCluster(4.7, 0.061, 0.95);
  const pebble = buildMossCluster(9.1, 0.044, 0.85);
  const pebble2 = buildMossCluster(6.3, 0.033, 0.75);
  const pebble3 = buildMossCluster(2.9, 0.026, 0.7);
  garden.add(left, right, pebble, pebble2, pebble3);

  stage.garden = { group: garden, groundY, items: { left, right, pebble, pebble2, pebble3 } };

  function layout() {
    const narrow = (stage.visibleW || 0.6) < 0.57;
    const k = narrow ? 0.78 : 1;
    const s = narrow ? 0.88 : 1;
    // Flank the laptop's lower corners, leaving the keyboard and screen clear.
    left.position.set(-0.21 * k, groundY, 0.03);
    right.position.set(0.214 * k, groundY, 0.015);
    pebble.position.set(-0.112 * k, groundY + 0.004, 0.12);
    pebble2.position.set(0.132 * k, groundY + 0.002, 0.13);
    pebble3.position.set(0.062 * k, groundY - 0.004, 0.145);
    left.scale.setScalar(0.074 * s);
    right.scale.setScalar(0.061 * s);
    pebble.scale.setScalar(0.044 * s);
    pebble2.scale.setScalar(0.033 * s);
    pebble3.scale.setScalar(0.026 * s);
  }
  stage.layoutGarden = layout;
  layout();
}

/* ------------------------------------------------------------------ */
/* Three.js stage                                                      */
/* ------------------------------------------------------------------ */

function loadTexture(loader, url) {
  return loader.loadAsync(url).then((texture) => {
    texture.colorSpace = THREE.SRGBColorSpace;
    texture.flipY = false;
    texture.generateMipmaps = true;
    texture.minFilter = THREE.LinearMipmapLinearFilter;
    texture.magFilter = THREE.LinearFilter;
    texture.wrapS = THREE.ClampToEdgeWrapping;
    texture.wrapT = THREE.ClampToEdgeWrapping;
    texture.anisotropy = 4;
    return texture;
  });
}

function makeScreenMaterial(screens) {
  return new THREE.ShaderMaterial({
    uniforms: {
      uTexA: { value: screens[0] },
      uTexB: { value: screens[1] },
      uMix: { value: 0 }
    },
    vertexShader: `
      varying vec2 vUv;
      void main() {
        vUv = uv;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
      }
    `,
    fragmentShader: `
      uniform sampler2D uTexA;
      uniform sampler2D uTexB;
      uniform float uMix;
      varying vec2 vUv;
      void main() {
        vec3 a = texture2D(uTexA, vUv).rgb;
        vec3 b = texture2D(uTexB, vUv).rgb;
        vec3 col = mix(a, b, uMix);
        // A very soft glass sheen keeps the UI from looking pasted onto the lid.
        float sheen = smoothstep(1.05, 0.15, vUv.x + (1.0 - vUv.y) * 0.38) * 0.016;
        col += sheen;
        gl_FragColor = vec4(col, 1.0);
        #include <tonemapping_fragment>
        #include <colorspace_fragment>
      }
    `,
    side: THREE.DoubleSide,
    toneMapped: false
  });
}

function createStage({ canvas, wrapper, mode, model, screens, modelInfo }) {
  const renderer = new THREE.WebGLRenderer({
    canvas,
    antialias: true,
    alpha: true,
    powerPreference: 'high-performance'
  });
  const isMobile = window.matchMedia('(max-width: 767px)').matches;
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, isMobile ? 1.6 : 1.9));
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 0.98;
  renderer.setClearColor(0x000000, 0);

  const scene = new THREE.Scene();
  const pmrem = new THREE.PMREMGenerator(renderer);
  const room = new RoomEnvironment();
  const envTarget = pmrem.fromScene(room, 0.035);
  scene.environment = envTarget.texture;
  scene.environmentIntensity = 0.62;
  if (room.dispose) room.dispose();
  pmrem.dispose();

  // Warm garden studio: honey key from the front-left, a soft moss-green
  // rim from behind and a faint amber fill to echo the cream page.
  const key = new THREE.DirectionalLight(0xfff0da, 1.95);
  key.position.set(-0.58, 0.72, 0.78);
  const rim = new THREE.DirectionalLight(0xbcd4a6, 0.75);
  rim.position.set(0.58, 0.4, -0.46);
  const warm = new THREE.PointLight(0xffc98f, 0.26, 2.4, 2);
  warm.position.set(0.44, -0.12, 0.42);
  const top = new THREE.DirectionalLight(0xfffaf0, 0.22);
  top.position.set(0.1, 0.9, 0.15);
  const mossFill = new THREE.PointLight(0x9fbf7f, 0.2, 1.6, 2);
  mossFill.position.set(-0.34, -0.24, 0.28);
  scene.add(key, rim, warm, top, mossFill);

  const group = new THREE.Group();
  scene.add(group);

  // Centre the model on its vertical axis so it spins like a real turntable.
  model.position.x -= modelInfo.center.x;
  model.position.z -= modelInfo.center.z;
  group.add(model);

  // Replace the stock wallpaper panel with our own live, two-layer UI screen.
  const screenMat = makeScreenMaterial(screens);
  let screenMesh = null;
  model.traverse((obj) => {
    if (obj.isMesh && obj.material && obj.material.name === 'HlQwFCAPWzetDQy') {
      obj.material = screenMat;
      screenMesh = obj;
    }
  });

  const camera = new THREE.PerspectiveCamera(30, 1, 0.01, 20);
  // Hero framing sits a little higher so the moss stones have room below.
  const target = new THREE.Vector3(0, modelInfo.center.y - modelInfo.size.y * 0.09 - (mode === 'hero' ? 0.034 : 0), 0);
  const pitch = THREE.MathUtils.degToRad(mode === 'hero' ? 7.5 : 6.5);
  let viewWidth = 1;
  let viewHeight = 1;
  const modelBottom = modelInfo.center.y - modelInfo.size.y / 2;

  function fitCamera() {
    const aspect = viewWidth / Math.max(viewHeight, 1);
    camera.aspect = aspect;
    const tanV = Math.tan(THREE.MathUtils.degToRad(camera.fov / 2));
    let spanW;
    if (mode === 'hero') {
      spanW = aspect < 1.15 ? 0.52 : 0.6;
    } else {
      spanW = 0.47;
    }
    const distW = spanW / (2 * tanV * Math.max(aspect, 0.42));
    const distH = 0.245 / (2 * tanV);
    const dist = Math.max(distW, distH);
    camera.position.set(0, target.y + Math.sin(pitch) * dist, Math.cos(pitch) * dist);
    camera.lookAt(target);
    camera.updateProjectionMatrix();
    stage.visibleW = 2 * dist * tanV * aspect;
    stage.visibleH = 2 * dist * tanV;
    if (typeof stage.layoutGarden === 'function') stage.layoutGarden();
  }

  function resize() {
    const rect = canvas.getBoundingClientRect();
    const w = Math.max(1, Math.round(rect.width));
    const h = Math.max(1, Math.round(rect.height));
    if (w === viewWidth && h === viewHeight) return;
    viewWidth = w;
    viewHeight = h;
    renderer.setSize(w, h, false);
    fitCamera();
  }

  function setScreen(progress) {
    // 0 = main dashboard, 1 = sound library, 2 = settings.
    let a = 0, b = 1, mix = 0;
    if (mode === 'hero') {
      a = 0; b = 1; mix = 0;
    } else {
      const m1 = smooth(0.265, 0.325, progress);
      const m2 = smooth(0.675, 0.697, progress);
      if (progress < 0.50) {
        a = 1; b = 0; mix = m1; // Sound library -> main dashboard (Tune)
      } else {
        a = 0; b = 2; mix = m2; // Main dashboard -> Settings (Quiet)
      }
    }
    screenMat.uniforms.uTexA.value = screens[a];
    screenMat.uniforms.uTexB.value = screens[b];
    screenMat.uniforms.uMix.value = mix;
  }

  const stage = {
    mode,
    wrapper,
    canvas,
    renderer,
    scene,
    camera,
    group,
    screenMat,
    screenMesh,
    visible: true,
    ready: false,
    lastTime: 0,
    yaw: mode === 'hero' ? 22 : yawAt(storyProgress),
    targetYaw: mode === 'hero' ? 22 : yawAt(storyProgress),
    tilt: 0,
    targetTilt: 0,
    pointerX: 0,
    pointerY: 0,
    hover: false,
    progress: clamp(storyProgress, 0, 1),
    setProgress(p) {
      stage.progress = clamp(Number(p) || 0, 0, 1);
      stage.targetYaw = yawAt(stage.progress);
      setScreen(stage.progress);
    },
    resize
  };

  if (mode === 'hero') setScreen(0); else setScreen(stage.progress);
  stage.yaw = stage.targetYaw;
  group.rotation.y = THREE.MathUtils.degToRad(stage.yaw);

  resize();

  if (mode === 'hero') {
    // Grounded 3D moss stones flank the floating laptop.
    addGardenProps(stage, modelBottom - 0.02);

    const finePointer = window.matchMedia('(pointer: fine)').matches;
    if (finePointer) {
      wrapper.addEventListener('pointermove', (e) => {
        const r = wrapper.getBoundingClientRect();
        stage.pointerX = clamp((e.clientX - r.left) / r.width - 0.5, -0.5, 0.5);
        stage.pointerY = clamp((e.clientY - r.top) / r.height - 0.5, -0.5, 0.5);
        stage.hover = true;
      });
      wrapper.addEventListener('pointerleave', () => {
        stage.pointerX = 0;
        stage.pointerY = 0;
        stage.hover = false;
      });
    }
  }

  // Only render while the stage is actually on screen.
  if ('IntersectionObserver' in window) {
    const io = new IntersectionObserver((entries) => {
      entries.forEach((entry) => { stage.visible = entry.isIntersecting; });
    }, { rootMargin: '140px 0px', threshold: 0.01 });
    io.observe(wrapper);
    stage.io = io;
  }

  if ('ResizeObserver' in window) {
    const ro = new ResizeObserver(() => resize());
    ro.observe(canvas);
    stage.ro = ro;
  } else {
    window.addEventListener('resize', resize, { passive: true });
  }

  stage.ready = true;
  stage.visible = true;
  wrapper.classList.add('is-ready');
  return stage;
}

function tick(now) {
  const dt = stages[0] && stages[0].lastTime ? Math.min((now - stages[0].lastTime) / 1000, 0.05) : 0.016;
  stages.forEach((s) => { s.lastTime = now; });
  if (document.hidden) return;

  stages.forEach((stage) => {
    if (!stage.visible || !stage.ready) return;
    const t = now / 1000;

    if (stage.mode === 'hero') {
      const idleYaw = Math.sin(t * 0.34) * 1.8;
      const baseYaw = 22.0;
      stage.targetYaw = baseYaw + idleYaw + stage.pointerX * 13.0;
      stage.targetTilt = stage.pointerY * 4.0;
      stage.group.position.y = Math.sin(t * 0.62) * 0.0018;
    }

    const rate = stage.mode === 'hero' ? 5.5 : 11.5;
    const k = 1 - Math.exp(-dt * rate);
    stage.yaw += (stage.targetYaw - stage.yaw) * k;
    stage.tilt += (stage.targetTilt - stage.tilt) * (1 - Math.exp(-dt * 6));
    stage.group.rotation.y = THREE.MathUtils.degToRad(stage.yaw);
    if (stage.mode === 'hero') {
      stage.group.rotation.x = THREE.MathUtils.degToRad(stage.tilt);
      stage.group.rotation.z = THREE.MathUtils.degToRad(stage.pointerX * -0.9);
    }
    stage.renderer.render(stage.scene, stage.camera);
  });
}

function loop(now) {
  tick(now);
  requestAnimationFrame(loop);
}

export function setStoryProgress(progress) {
  storyProgress = clamp(Number(progress) || 0, 0, 1);
  if (storyStage) storyStage.setProgress(storyProgress);
}

export function init(options = {}) {
  if (initPromise) return initPromise;
  initPromise = (async () => {
    const heroWrapper = document.getElementById('heroModel');
    const storyWrapper = document.getElementById('storyModel');
    const heroCanvas = document.getElementById('heroCanvas');
    const storyCanvas = document.getElementById('storyCanvas');
    if (!heroWrapper || !storyWrapper || !heroCanvas || !storyCanvas) {
      throw new Error('Klaw 3D canvases are missing');
    }
    if (!window.WebGL2RenderingContext) throw new Error('WebGL2 unavailable');

    const textureLoader = new THREE.TextureLoader();
    const gltfLoader = new GLTFLoader();
    gltfLoader.setMeshoptDecoder(MeshoptDecoder);

    const [screens, gltf] = await Promise.all([
      Promise.all(SCREEN_URLS.map((url) => loadTexture(textureLoader, url))),
      gltfLoader.loadAsync(MODEL_URL)
    ]);

    const sourceScene = gltf.scene;
    sourceScene.updateMatrixWorld(true);
    const box = new THREE.Box3().setFromObject(sourceScene);
    const modelInfo = {
      center: box.getCenter(new THREE.Vector3()),
      size: box.getSize(new THREE.Vector3())
    };

    const heroModel = sourceScene;
    const storyModel = sourceScene.clone(true);

    heroStage = createStage({
      canvas: heroCanvas, wrapper: heroWrapper, mode: 'hero',
      model: heroModel, screens, modelInfo
    });
    storyStage = createStage({
      canvas: storyCanvas, wrapper: storyWrapper, mode: 'story',
      model: storyModel, screens, modelInfo
    });
    stages = [heroStage, storyStage];
    storyStage.setProgress(storyProgress);

    document.documentElement.classList.add('model3d-ready');
    requestAnimationFrame(loop);
    return { ready: true };
  })();
  return initPromise;
}
