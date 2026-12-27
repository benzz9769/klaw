import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { MeshoptDecoder } from 'three/addons/libs/meshopt_decoder.module.js';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';

const MODEL_URL = 'assets/models/macbook-pro-14-m5.glb';
const SCREEN_URLS = [
  'assets/models/screen-play.webp',
  'assets/models/screen-sound.webp',
  'assets/models/screen-tune.webp',
  'assets/models/screen-quiet.webp'
];

const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const smooth = (a, b, v) => {
  const t = clamp((v - a) / (b - a), 0, 1);
  return t * t * (3 - 2 * t);
};
const lerp = (a, b, t) => a + (b - a) * t;

// Yaw keyframes in degrees for the pinned story. The value is intentionally
// unwrapped: the laptop makes one complete physical turn by the last act.
const YAW_KEYS = [
  [0.00, -28],
  [0.24, -21],
  [0.34, 19],
  [0.60, 24],
  [0.74, 342],
  [1.00, 354]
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

function loadTexture(loader, url) {
  return loader.loadAsync(url).then((texture) => {
    texture.colorSpace = THREE.SRGBColorSpace;
    texture.flipY = false;
    texture.generateMipmaps = true;
    texture.minFilter = THREE.LinearMipmapLinearFilter;
    texture.magFilter = THREE.LinearFilter;
    texture.wrapS = THREE.ClampToEdgeWrapping;
    texture.wrapT = THREE.ClampToEdgeWrapping;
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
        float sheen = smoothstep(1.05, 0.15, vUv.x + (1.0 - vUv.y) * 0.38) * 0.018;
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
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, isMobile ? 1.6 : 1.85));
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.18;
  renderer.setClearColor(0x000000, 0);

  const scene = new THREE.Scene();
  const pmrem = new THREE.PMREMGenerator(renderer);
  const room = new RoomEnvironment();
  const envTarget = pmrem.fromScene(room, 0.035);
  scene.environment = envTarget.texture;
  scene.environmentIntensity = 1.06;
  if (room.dispose) room.dispose();
  pmrem.dispose();

  // Studio lighting: warm key from the front-left, a cool jade rim from behind,
  // and a faint vermilion bounce to echo Klaw's palette.
  const key = new THREE.DirectionalLight(0xfff7ea, 3.0);
  key.position.set(-0.52, 0.64, 0.7);
  const rim = new THREE.DirectionalLight(0x95efcf, 2.6);
  rim.position.set(0.56, 0.42, -0.44);
  const warm = new THREE.PointLight(0xff9a7a, 0.48, 2.2, 2);
  warm.position.set(-0.42, 0.18, 0.32);
  const top = new THREE.DirectionalLight(0xffffff, 1.0);
  top.position.set(0.1, 0.9, 0.15);
  scene.add(key, rim, warm, top);

  const group = new THREE.Group();
  scene.add(group);

  // Centre the model on its vertical axis so it spins like a real turntable.
  model.position.x -= modelInfo.center.x;
  model.position.z -= modelInfo.center.z;
  // The hero rests at a three-quarter yaw; nudge it optically back to centre.
  if (mode === 'hero') group.position.x = -0.0105;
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
  const target = new THREE.Vector3(0, modelInfo.center.y - modelInfo.size.y * 0.09, 0);
  const pitch = THREE.MathUtils.degToRad(mode === 'hero' ? 6.5 : 6.5);
  let viewWidth = 1;
  let viewHeight = 1;

  function fitCamera() {
    const aspect = viewWidth / Math.max(viewHeight, 1);
    camera.aspect = aspect;
    const tanV = Math.tan(THREE.MathUtils.degToRad(camera.fov / 2));
    // Sized for the widest silhouette of the laptop during its full turn.
    const spanW = mode === 'hero' ? 0.488 : 0.49;
    const spanH = 0.245;
    const distW = spanW / (2 * tanV * Math.max(aspect, 0.55));
    const distH = spanH / (2 * tanV);
    const dist = Math.max(distW, distH);
    camera.position.set(0, target.y + Math.sin(pitch) * dist, Math.cos(pitch) * dist);
    camera.lookAt(target);
    camera.updateProjectionMatrix();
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
    // 0 = Play, 1 = Sound library, 2 = Tune, 3 = Quiet.
    let a = 0, b = 1, mix = 0;
    if (mode === 'hero') {
      a = 0; b = 1; mix = 0;
    } else {
      const m1 = smooth(0.265, 0.325, progress);
      const m2 = smooth(0.675, 0.697, progress);
      // Story textures are [sound, tune, quiet] (Play is hero-only).
      if (progress < 0.50) {
        a = 1; b = 2; mix = m1;
      } else {
        a = 2; b = 3; mix = m2;
      }
    }
    // The array is [play, sound, tune, quiet]; indices offset play.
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
    yaw: mode === 'hero' ? 23 : yawAt(storyProgress),
    targetYaw: mode === 'hero' ? 23 : yawAt(storyProgress),
    tilt: 0,
    targetTilt: 0,
    pointerX: 0,
    pointerY: 0,
    hover: false,
    progress: methodStoryProgress(),
    setProgress(p) {
      stage.progress = clamp(Number(p) || 0, 0, 1);
      stage.targetYaw = yawAt(stage.progress);
      setScreen(stage.progress);
    },
    resize
  };

  function methodStoryProgress() { return clamp(storyProgress, 0, 1); }

  // Initial screen for the mode.
  if (mode === 'hero') setScreen(0); else setScreen(stage.progress);
  stage.yaw = stage.targetYaw;
  group.rotation.y = THREE.MathUtils.degToRad(stage.yaw);

  resize();
  if (!heroStage) {
    // nothing shared to do; kept for clarity
  }

  // Hero pointer parallax / gentle presence.
  if (mode === 'hero') {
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
    }, { rootMargin: '120px 0px', threshold: 0.01 });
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
      const baseYaw = 23.0;
      // While the model is already turning on its anchor side, pointer input
      // lets the user peek a little further around it.
      stage.targetYaw = baseYaw + idleYaw + stage.pointerX * 14.0;
      stage.targetTilt = stage.pointerY * 4.5;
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

    // The hero starts as the "presenter"; it slowly floats and eases toward
    // the pointer. Both scenes share the same high-quality model geometry.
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
