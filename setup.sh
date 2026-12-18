#!/usr/bin/env bash
set -e

echo "=== Создание структуры Horizon Mobile (Шаг 1 MVP) ==="

mkdir -p public/models public/icons scripts .github/workflows
mkdir -p src/types src/config src/core src/visuals src/physics src/world src/camera src/input src/ui src/styles
touch public/models/.gitkeep

cat > .gitignore << 'EOF'
node_modules
dist
.DS_Store
EOF

cat > package.json << 'EOF'
{
  "name": "horizon-mobile",
  "private": true,
  "version": "0.1.0",
  "type": "module",
  "scripts": {
    "dev": "vite --host",
    "build": "tsc && vite build",
    "preview": "vite preview --host"
  },
  "dependencies": {
    "three": "^0.170.0"
  },
  "devDependencies": {
    "@types/three": "^0.170.0",
    "typescript": "^5.6.3",
    "vite": "^5.4.10"
  }
}
EOF

cat > tsconfig.json << 'EOF'
{
  "compilerOptions": {
    "target": "ES2022",
    "useDefineForClassFields": true,
    "module": "ESNext",
    "lib": ["ES2022", "DOM", "DOM.Iterable"],
    "skipLibCheck": true,
    "moduleResolution": "bundler",
    "allowImportingTsExtensions": true,
    "isolatedModules": true,
    "moduleDetection": "force",
    "noEmit": true,
    "strict": true,
    "noUnusedLocals": false,
    "noUnusedParameters": false,
    "noFallthroughCasesInSwitch": true
  },
  "include": ["src"]
}
EOF

cat > vite.config.ts << 'EOF'
import { defineConfig } from 'vite';

export default defineConfig({
  base: './',
  server: {
    host: true,
    port: 5173
  },
  build: {
    target: 'es2022',
    sourcemap: false
  }
});
EOF

cat > index.html << 'EOF'
<!doctype html>
<html lang="ru">
  <head>
    <meta charset="UTF-8" />
    <meta
      name="viewport"
      content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover"
    />
    <meta name="apple-mobile-web-app-capable" content="yes" />
    <meta name="apple-mobile-web-app-status-bar-style" content="black-translucent" />
    <meta name="apple-mobile-web-app-title" content="Horizon Mobile" />
    <meta name="theme-color" content="#0b0f1a" />
    <link rel="manifest" href="./manifest.webmanifest" />
    <link rel="apple-touch-icon" sizes="180x180" href="./icons/apple-touch-icon.png" />
    <title>Horizon Mobile</title>
  </head>
  <body>
    <div id="app">
      <canvas id="game-canvas"></canvas>
      <div id="ui-root"></div>
    </div>
    <script type="module" src="/src/main.ts"></script>
  </body>
</html>
EOF

cat > public/manifest.webmanifest << 'EOF'
{
  "name": "Horizon Mobile",
  "short_name": "Horizon",
  "description": "Мобильная гоночная игра с открытым миром",
  "start_url": "./",
  "display": "standalone",
  "orientation": "landscape",
  "background_color": "#0b0f1a",
  "theme_color": "#0b0f1a",
  "icons": [
    { "src": "./icons/icon-192.png", "sizes": "192x192", "type": "image/png" },
    { "src": "./icons/icon-512.png", "sizes": "512x512", "type": "image/png", "purpose": "any maskable" }
  ]
}
EOF

cat > scripts/generate-icons.mjs << 'EOF'
import { mkdirSync, writeFileSync } from 'node:fs';
import { deflateSync } from 'node:zlib';

const CRC_TABLE = new Uint32Array(256);
for (let n = 0; n < 256; n++) {
  let c = n;
  for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
  CRC_TABLE[n] = c >>> 0;
}

function crc32(buf) {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i++) c = CRC_TABLE[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

function chunk(type, data) {
  const len = Buffer.alloc(4);
  len.writeUInt32BE(data.length, 0);
  const typeBuf = Buffer.from(type, 'ascii');
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(Buffer.concat([typeBuf, data])), 0);
  return Buffer.concat([len, typeBuf, data, crc]);
}

function createIconPng(size) {
  const raw = Buffer.alloc((size * 4 + 1) * size);
  for (let y = 0; y < size; y++) {
    const rowStart = y * (size * 4 + 1);
    raw[rowStart] = 0;
    const ny = y / size;
    for (let x = 0; x < size; x++) {
      const nx = x / size;
      let r = Math.round(14 + nx * 16);
      let g = Math.round(20 + ny * 22);
      let b = Math.round(40 + (1 - ny) * 38);

      const diag = nx + ny * 0.45;
      if (diag > 0.88 && diag < 0.98) {
        r = 230; g = 57; b = 70;
      }

      const inLeftBar = nx >= 0.27 && nx <= 0.38 && ny >= 0.24 && ny <= 0.76;
      const inRightBar = nx >= 0.62 && nx <= 0.73 && ny >= 0.24 && ny <= 0.76;
      const inCrossBar = nx >= 0.36 && nx <= 0.64 && ny >= 0.44 && ny <= 0.56;
      if (inLeftBar || inRightBar || inCrossBar) {
        r = 248; g = 250; b = 252;
      }

      const idx = rowStart + 1 + x * 4;
      raw[idx] = r;
      raw[idx + 1] = g;
      raw[idx + 2] = b;
      raw[idx + 3] = 255;
    }
  }

  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(size, 0);
  ihdr.writeUInt32BE(size, 4);
  ihdr[8] = 8;
  ihdr[9] = 6;

  return Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk('IHDR', ihdr),
    chunk('IDAT', deflateSync(raw, { level: 9 })),
    chunk('IEND', Buffer.alloc(0))
  ]);
}

mkdirSync('public/icons', { recursive: true });
writeFileSync('public/icons/apple-touch-icon.png', createIconPng(180));
writeFileSync('public/icons/icon-192.png', createIconPng(192));
writeFileSync('public/icons/icon-512.png', createIconPng(512));
console.log('Иконки PWA созданы в public/icons/');
EOF

cat > .github/workflows/deploy.yml << 'EOF'
name: Deploy Horizon Mobile to GitHub Pages

on:
  push:
    branches: [main]
  workflow_dispatch:

permissions:
  contents: read
  pages: write
  id-token: write

concurrency:
  group: pages
  cancel-in-progress: true

jobs:
  build-and-deploy:
    environment:
      name: github-pages
      url: ${{ steps.deployment.outputs.page_url }}
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with:
          node-version: 20
      - run: npm install
      - run: node scripts/generate-icons.mjs
      - run: npm run build
      - uses: actions/upload-pages-artifact@v3
        with:
          path: ./dist
      - id: deployment
        uses: actions/deploy-pages@v4
EOF

cat > src/types/index.ts << 'EOF'
export type PaintFinish = 'gloss' | 'metallic' | 'matte' | 'pearl';

export interface PaintConfig {
  color: string;
  finish: PaintFinish;
}

export type QualityLevel = 'low' | 'medium' | 'high';

export interface QualitySettings {
  level: QualityLevel;
  autoDowngrade: boolean;
}

export interface QualityPreset {
  level: QualityLevel;
  label: string;
  pixelRatioCap: number;
  shadows: boolean;
  shadowMapSize: number;
  bloom: boolean;
  bloomStrength: number;
  reflections: boolean;
  drawDistance: number;
}

export type DriveCameraMode = 'chase' | 'hood';
export type CameraMode = DriveCameraMode | 'garage';
export type TimeMode = 'day' | 'night';

export type BodyStyle = 'coupe' | 'sedan' | 'supercar' | 'hatch' | 'suv';
export type VisualSourceType = 'procedural' | 'glb';

export interface VehicleBodyDimensions {
  length: number;
  width: number;
  height: number;
  wheelbase: number;
  trackWidth: number;
  wheelRadius: number;
  wheelWidth: number;
  hasSpoiler: boolean;
  bodyStyle: BodyStyle;
}

export interface VehiclePhysicsSpec {
  massKg: number;
  engineForce: number;             // м/с² (пиковое ускорение на 1-й передаче)
  topSpeedKmh: number;
  brakeForce: number;              // м/с²
  lateralGrip: number;             // м/с² (боковое сцепление в держаке)
  driftGrip: number;               // м/с² (боковое сцепление в заносе)
  handbrakeGripMultiplier: number; // множитель сцепления задней оси при ручнике
  steerSpeed: number;              // рад/с
  maxSteerAngle: number;           // рад
  weightTransferFactor: number;
  gearRatios: number[];
}

export interface VehicleConfig {
  id: string;
  brandId: string;
  modelName: string;
  fictionalModelName: string;
  year: number;
  price: number;
  unlockedByDefault?: boolean;
  visualType: VisualSourceType;
  modelUrl?: string;
  glbScale?: number;
  defaultColor: string;
  dimensions: VehicleBodyDimensions;
  physics: VehiclePhysicsSpec;
}

export interface VehicleState {
  x: number;
  y: number;
  z: number;
  heading: number;
  vx: number;
  vz: number;
  speedMs: number;
  speedKmh: number;
  rpm: number;
  gear: number; // -1 = R, 0 = N (зарезервировано), 1..6 = передачи
  steerAngle: number;
  wheelSpin: number;
  slipAngle: number;
  isDrifting: boolean;
  isBraking: boolean;
  isReversing: boolean;
  pitch: number;
  roll: number;
}

export interface InputState {
  throttle: number; // 0..1
  brake: number;    // 0..1
  steer: number;    // -1 (влево) .. +1 (вправо)
  handbrake: boolean;
}

export interface SaveData {
  version: number;
  money: number;
  selectedCarId: string;
  ownedCarIds: string[];
  carPaints: Record<string, PaintConfig>;
  quality: QualitySettings;
  timeMode: TimeMode;
  cameraMode: DriveCameraMode;
  soundEnabled: boolean;
}

export interface RoadAnchor {
  x: number;
  z: number;
  heading: number;
}
EOF

cat > src/config/brands.ts << 'EOF'
export const USE_REAL_NAMES = true;

export interface BrandDefinition {
  id: string;
  real: string;
  fictional: string;
  country: string;
}

export const BRANDS: Record<string, BrandDefinition> = {
  toyota: { id: 'toyota', real: 'Toyota', fictional: 'Kuroda', country: 'JP' },
  nissan: { id: 'nissan', real: 'Nissan', fictional: 'Hayashi', country: 'JP' },
  bmw: { id: 'bmw', real: 'BMW', fictional: 'Bavaria', country: 'DE' },
  mercedes: { id: 'mercedes', real: 'Mercedes-AMG', fictional: 'Stuttgart-S', country: 'DE' },
  porsche: { id: 'porsche', real: 'Porsche', fictional: 'Zuffen', country: 'DE' },
  mazda: { id: 'mazda', real: 'Mazda', fictional: 'Hirota', country: 'JP' },
  honda: { id: 'honda', real: 'Honda', fictional: 'Aoyama', country: 'JP' },
  subaru: { id: 'subaru', real: 'Subaru', fictional: 'Fujiwara', country: 'JP' },
  mitsubishi: { id: 'mitsubishi', real: 'Mitsubishi', fictional: 'Sanbishi', country: 'JP' },
  ferrari: { id: 'ferrari', real: 'Ferrari', fictional: 'Maranello', country: 'IT' },
  lamborghini: { id: 'lamborghini', real: 'Lamborghini', fictional: 'Toro', country: 'IT' },
  ford: { id: 'ford', real: 'Ford', fictional: 'Dearborn', country: 'US' },
  chevrolet: { id: 'chevrolet', real: 'Chevrolet', fictional: 'Detroit', country: 'US' },
  audi: { id: 'audi', real: 'Audi', fictional: 'Ingol', country: 'DE' }
};

export function getBrandName(brandId: string): string {
  const brand = BRANDS[brandId];
  if (!brand) return brandId;
  return USE_REAL_NAMES ? brand.real : brand.fictional;
}
EOF

cat > src/config/cars.ts << 'EOF'
import { VehicleConfig } from '../types';
import { getBrandName, USE_REAL_NAMES } from './brands';

export const CARS: VehicleConfig[] = [
  {
    id: 'toyota_supra_mk4',
    brandId: 'toyota',
    modelName: 'Supra RZ (MK4)',
    fictionalModelName: 'Sakura GT (MK4)',
    year: 1998,
    price: 0,
    unlockedByDefault: true,
    visualType: 'procedural',
    modelUrl: './models/supra_mk4.glb',
    glbScale: 1.0,
    defaultColor: '#e63946',
    dimensions: {
      length: 4.52,
      width: 1.84,
      height: 1.27,
      wheelbase: 2.55,
      trackWidth: 1.56,
      wheelRadius: 0.34,
      wheelWidth: 0.27,
      hasSpoiler: true,
      bodyStyle: 'coupe'
    },
    physics: {
      massKg: 1510,
      engineForce: 7.4,          // м/с² (сток ~5.2 с до 100 км/ч)
      topSpeedKmh: 255,
      brakeForce: 11.5,          // м/с² (~1.17 G)
      lateralGrip: 11.2,         // м/с² (~1.14 G)
      driftGrip: 4.6,            // м/с²
      handbrakeGripMultiplier: 0.36,
      steerSpeed: 4.8,
      maxSteerAngle: 0.56,
      weightTransferFactor: 1.0,
      gearRatios: [3.2, 2.15, 1.55, 1.18, 0.94, 0.78]
    }
  }
];

export function getCarById(id: string): VehicleConfig {
  return CARS.find((c) => c.id === id) ?? CARS[0];
}

export function getCarDisplayName(car: VehicleConfig): string {
  const brand = getBrandName(car.brandId);
  const model = USE_REAL_NAMES ? car.modelName : car.fictionalModelName;
  return `${brand} ${model}`;
}
EOF

cat > src/config/quality.ts << 'EOF'
import { QualityLevel, QualityPreset } from '../types';

export const QUALITY_PRESETS: Record<QualityLevel, QualityPreset> = {
  low: {
    level: 'low',
    label: 'Низкие',
    pixelRatioCap: 1.0,
    shadows: false,
    shadowMapSize: 512,
    bloom: false,
    bloomStrength: 0,
    reflections: false,
    drawDistance: 300
  },
  medium: {
    level: 'medium',
    label: 'Средние',
    pixelRatioCap: 1.5,
    shadows: true,
    shadowMapSize: 1024,
    bloom: false,
    bloomStrength: 0,
    reflections: true,
    drawDistance: 450
  },
  high: {
    level: 'high',
    label: 'Высокие',
    pixelRatioCap: 2.0,
    shadows: true,
    shadowMapSize: 2048,
    bloom: true,
    bloomStrength: 0.42,
    reflections: true,
    drawDistance: 620
  }
};

export const QUALITY_ORDER: QualityLevel[] = ['low', 'medium', 'high'];
EOF

cat > src/core/SaveManager.ts << 'EOF'
import { CARS } from '../config/cars';
import {
  DriveCameraMode,
  PaintConfig,
  QualitySettings,
  SaveData,
  TimeMode
} from '../types';

const STORAGE_KEY = 'horizon_mobile_save_v1';
const SAVE_VERSION = 1;

function createDefaultSave(): SaveData {
  const starterCar = CARS[0];
  return {
    version: SAVE_VERSION,
    money: 25000,
    selectedCarId: starterCar.id,
    ownedCarIds: [starterCar.id],
    carPaints: {
      [starterCar.id]: { color: starterCar.defaultColor, finish: 'metallic' }
    },
    quality: { level: 'high', autoDowngrade: true },
    timeMode: 'day',
    cameraMode: 'chase',
    soundEnabled: true
  };
}

export class SaveManager {
  private data: SaveData;
  private saveTimer: number | null = null;
  private dirty = false;

  constructor() {
    this.data = this.load();
    window.addEventListener('pagehide', () => this.flush());
    document.addEventListener('visibilitychange', () => {
      if (document.visibilityState === 'hidden') this.flush();
    });
  }

  private load(): SaveData {
    const defaults = createDefaultSave();
    try {
      const raw = window.localStorage.getItem(STORAGE_KEY);
      if (!raw) return defaults;
      const parsed = JSON.parse(raw) as Partial<SaveData>;
      return {
        ...defaults,
        ...parsed,
        quality: { ...defaults.quality, ...(parsed.quality ?? {}) },
        carPaints: { ...defaults.carPaints, ...(parsed.carPaints ?? {}) },
        ownedCarIds:
          Array.isArray(parsed.ownedCarIds) && parsed.ownedCarIds.length > 0
            ? parsed.ownedCarIds
            : defaults.ownedCarIds
      };
    } catch {
      return defaults;
    }
  }

  public scheduleSave(delayMs = 250): void {
    this.dirty = true;
    if (this.saveTimer !== null) window.clearTimeout(this.saveTimer);
    this.saveTimer = window.setTimeout(() => {
      this.saveTimer = null;
      this.writeNow();
    }, delayMs);
  }

  public flush(): void {
    if (this.saveTimer !== null) {
      window.clearTimeout(this.saveTimer);
      this.saveTimer = null;
    }
    if (this.dirty) this.writeNow();
  }

  private writeNow(): void {
    this.dirty = false;
    try {
      window.localStorage.setItem(STORAGE_KEY, JSON.stringify(this.data));
    } catch {
      // Игнорируем переполнение / приватный режим Safari
    }
  }

  public getData(): SaveData {
    return this.data;
  }

  public getCarPaint(carId: string, fallbackColor: string): PaintConfig {
    return this.data.carPaints[carId] ?? { color: fallbackColor, finish: 'metallic' };
  }

  public setCarPaint(carId: string, paint: PaintConfig, immediate = false): void {
    this.data.carPaints[carId] = { ...paint };
    if (immediate) {
      this.dirty = true;
      this.flush();
    } else {
      this.scheduleSave(250);
    }
  }

  public setQuality(quality: QualitySettings): void {
    this.data.quality = { ...quality };
    this.scheduleSave(150);
  }

  public setTimeMode(mode: TimeMode): void {
    this.data.timeMode = mode;
    this.scheduleSave(150);
  }

  public setCameraMode(mode: DriveCameraMode): void {
    this.data.cameraMode = mode;
    this.scheduleSave(150);
  }

  public setSoundEnabled(enabled: boolean): void {
    this.data.soundEnabled = enabled;
    this.scheduleSave(150);
  }

  public reset(): SaveData {
    this.data = createDefaultSave();
    this.dirty = true;
    this.flush();
    return this.data;
  }
}
EOF

cat > src/core/QualityManager.ts << 'EOF'
import * as THREE from 'three';
import { EffectComposer } from 'three/examples/jsm/postprocessing/EffectComposer.js';
import { UnrealBloomPass } from 'three/examples/jsm/postprocessing/UnrealBloomPass.js';
import { QUALITY_ORDER, QUALITY_PRESETS } from '../config/quality';
import { QualityLevel, QualityPreset, QualitySettings } from '../types';

export interface QualitySceneBinding {
  renderer: THREE.WebGLRenderer;
  scene: THREE.Scene;
  camera: THREE.PerspectiveCamera;
  sunLight: THREE.DirectionalLight;
  composer: EffectComposer;
  bloomPass: UnrealBloomPass;
  onReflectionsChanged: (enabled: boolean) => void;
  onDrawDistanceChanged: (distance: number) => void;
}

export interface QualityCallbacks {
  onLevelChanged?: (level: QualityLevel, reason: 'manual' | 'auto-down' | 'auto-up') => void;
}

export class QualityManager {
  private settings: QualitySettings;
  private preferredLevel: QualityLevel;
  private activeLevel: QualityLevel;
  private binding: QualitySceneBinding | null = null;
  private callbacks: QualityCallbacks;

  private emaFps = 60;
  private displayFps = 60;
  private displayTimer = 0;
  private lowFpsDuration = 0;
  private highFpsDuration = 0;
  private graceTimer = 4.0;
  private cooldownTimer = 0;
  private lastShadowsEnabled: boolean | null = null;

  private readonly DOWNGRADE_FPS = 55.0;
  private readonly DOWNGRADE_HOLD_SEC = 3.0;
  private readonly UPGRADE_FPS = 58.5;
  private readonly UPGRADE_HOLD_SEC = 15.0;
  private readonly CHANGE_COOLDOWN_SEC = 8.0;

  constructor(initialSettings: QualitySettings, callbacks: QualityCallbacks = {}) {
    this.settings = { ...initialSettings };
    this.preferredLevel = initialSettings.level;
    this.activeLevel = initialSettings.level;
    this.callbacks = callbacks;
  }

  public bind(binding: QualitySceneBinding): void {
    this.binding = binding;
    this.applyPreset(this.activeLevel);
  }

  public getActiveLevel(): QualityLevel {
    return this.activeLevel;
  }

  public getActivePreset(): QualityPreset {
    return QUALITY_PRESETS[this.activeLevel];
  }

  public getSettings(): QualitySettings {
    return { level: this.preferredLevel, autoDowngrade: this.settings.autoDowngrade };
  }

  public getDisplayFps(): number {
    return this.displayFps;
  }

  public isBloomActive(): boolean {
    return QUALITY_PRESETS[this.activeLevel].bloom;
  }

  public setManualLevel(level: QualityLevel): void {
    this.preferredLevel = level;
    this.settings.level = level;
    this.activeLevel = level;
    this.lowFpsDuration = 0;
    this.highFpsDuration = 0;
    this.graceTimer = 3.0;
    this.applyPreset(level);
    this.callbacks.onLevelChanged?.(level, 'manual');
  }

  public setAutoDowngrade(enabled: boolean): void {
    this.settings.autoDowngrade = enabled;
    this.lowFpsDuration = 0;
    this.highFpsDuration = 0;
    if (!enabled && this.activeLevel !== this.preferredLevel) {
      this.activeLevel = this.preferredLevel;
      this.applyPreset(this.activeLevel);
      this.callbacks.onLevelChanged?.(this.activeLevel, 'manual');
    }
  }

  public onResize(width: number, height: number): void {
    if (!this.binding) return;
    const preset = QUALITY_PRESETS[this.activeLevel];
    const dpr = Math.min(window.devicePixelRatio || 1, preset.pixelRatioCap);

    this.binding.renderer.setPixelRatio(dpr);
    this.binding.renderer.setSize(width, height, false);
    this.binding.composer.setPixelRatio(dpr);
    // composer.setSize сам передаёт всем проходам (width * dpr, height * dpr)
    this.binding.composer.setSize(width, height);
  }

  public applyPreset(level: QualityLevel): void {
    if (!this.binding) return;
    const preset = QUALITY_PRESETS[level];
    const {
      renderer,
      scene,
      camera,
      sunLight,
      composer,
      bloomPass,
      onReflectionsChanged,
      onDrawDistanceChanged
    } = this.binding;

    const dpr = Math.min(window.devicePixelRatio || 1, preset.pixelRatioCap);
    renderer.setPixelRatio(dpr);
    composer.setPixelRatio(dpr);

    camera.far = preset.drawDistance;
    camera.updateProjectionMatrix();

    const shadowsToggled =
      this.lastShadowsEnabled !== null && this.lastShadowsEnabled !== preset.shadows;
    this.lastShadowsEnabled = preset.shadows;

    renderer.shadowMap.enabled = preset.shadows;
    sunLight.castShadow = preset.shadows;

    if (
      preset.shadows &&
      (sunLight.shadow.mapSize.width !== preset.shadowMapSize ||
        sunLight.shadow.mapSize.height !== preset.shadowMapSize)
    ) {
      sunLight.shadow.map?.dispose();
      sunLight.shadow.map = null;
      sunLight.shadow.mapSize.set(preset.shadowMapSize, preset.shadowMapSize);
      sunLight.shadow.needsUpdate = true;
    }

    if (shadowsToggled) {
      scene.traverse((obj) => {
        if ((obj as THREE.Mesh).isMesh) {
          const mat = (obj as THREE.Mesh).material;
          if (Array.isArray(mat)) mat.forEach((m) => (m.needsUpdate = true));
          else if (mat) mat.needsUpdate = true;
        }
      });
    }

    bloomPass.enabled = preset.bloom;
    bloomPass.strength = preset.bloomStrength;

    onReflectionsChanged(preset.reflections);
    onDrawDistanceChanged(preset.drawDistance);
  }

  public update(rawDt: number): void {
    if (rawDt <= 0.0005 || rawDt > 0.25) return;

    const instantFps = 1 / rawDt;
    this.emaFps = this.emaFps * 0.92 + Math.min(instantFps, 120) * 0.08;

    this.displayTimer += rawDt;
    if (this.displayTimer >= 0.25) {
      this.displayFps = Math.round(this.emaFps);
      this.displayTimer = 0;
    }

    if (this.graceTimer > 0) { this.graceTimer -= rawDt; return; }
    if (this.cooldownTimer > 0) { this.cooldownTimer -= rawDt; return; }
    if (!this.settings.autoDowngrade) return;

    const currentIdx = QUALITY_ORDER.indexOf(this.activeLevel);
    const preferredIdx = QUALITY_ORDER.indexOf(this.preferredLevel);

    if (this.emaFps < this.DOWNGRADE_FPS && currentIdx > 0) {
      this.lowFpsDuration += rawDt;
      this.highFpsDuration = 0;
      if (this.lowFpsDuration >= this.DOWNGRADE_HOLD_SEC) {
        this.activeLevel = QUALITY_ORDER[currentIdx - 1];
        this.lowFpsDuration = 0;
        this.cooldownTimer = this.CHANGE_COOLDOWN_SEC;
        this.applyPreset(this.activeLevel);
        this.callbacks.onLevelChanged?.(this.activeLevel, 'auto-down');
      }
      return;
    }

    this.lowFpsDuration = Math.max(0, this.lowFpsDuration - rawDt * 2);

    if (this.emaFps >= this.UPGRADE_FPS && currentIdx < preferredIdx) {
      this.highFpsDuration += rawDt;
      if (this.highFpsDuration >= this.UPGRADE_HOLD_SEC) {
        this.activeLevel = QUALITY_ORDER[currentIdx + 1];
        this.highFpsDuration = 0;
        this.cooldownTimer = this.CHANGE_COOLDOWN_SEC * 2;
        this.applyPreset(this.activeLevel);
        this.callbacks.onLevelChanged?.(this.activeLevel, 'auto-up');
      }
    } else {
      this.highFpsDuration = 0;
    }
  }
}
EOF

cat > src/core/AudioEngine.ts << 'EOF'
import { VehicleState } from '../types';

type SafariWindow = Window & { webkitAudioContext?: typeof AudioContext };

export class AudioEngine {
  private ctx: AudioContext | null = null;
  private masterGain: GainNode | null = null;
  private engineOscMain: OscillatorNode | null = null;
  private engineOscSub: OscillatorNode | null = null;
  private engineFilter: BiquadFilterNode | null = null;
  private engineGain: GainNode | null = null;
  private screechFilter: BiquadFilterNode | null = null;
  private screechGain: GainNode | null = null;

  private enabled: boolean;
  private initialized = false;

  constructor(enabled: boolean) {
    this.enabled = enabled;
  }

  public unlock(): void {
    if (!this.initialized) this.initGraph();
    if (this.ctx && this.ctx.state === 'suspended') void this.ctx.resume();
  }

  public setEnabled(enabled: boolean): void {
    this.enabled = enabled;
    if (this.masterGain && this.ctx) {
      this.masterGain.gain.setTargetAtTime(enabled ? 0.28 : 0, this.ctx.currentTime, 0.05);
    }
  }

  public isEnabled(): boolean {
    return this.enabled;
  }

  private initGraph(): void {
    const AudioCtx = window.AudioContext ?? (window as SafariWindow).webkitAudioContext;
    if (!AudioCtx) return;

    const ctx = new AudioCtx();
    this.ctx = ctx;

    const master = ctx.createGain();
    master.gain.value = this.enabled ? 0.28 : 0;
    master.connect(ctx.destination);
    this.masterGain = master;

    const oscMain = ctx.createOscillator();
    oscMain.type = 'sawtooth';
    oscMain.frequency.value = 55;

    const oscSub = ctx.createOscillator();
    oscSub.type = 'triangle';
    oscSub.frequency.value = 110;

    const subGain = ctx.createGain();
    subGain.gain.value = 0.45;

    const filter = ctx.createBiquadFilter();
    filter.type = 'lowpass';
    filter.frequency.value = 280;
    filter.Q.value = 3.2;

    const engGain = ctx.createGain();
    engGain.gain.value = 0.18;

    oscMain.connect(filter);
    oscSub.connect(subGain);
    subGain.connect(filter);
    filter.connect(engGain);
    engGain.connect(master);

    oscMain.start();
    oscSub.start();

    this.engineOscMain = oscMain;
    this.engineOscSub = oscSub;
    this.engineFilter = filter;
    this.engineGain = engGain;

    const bufferSize = ctx.sampleRate * 2;
    const noiseBuffer = ctx.createBuffer(1, bufferSize, ctx.sampleRate);
    const channel = noiseBuffer.getChannelData(0);
    for (let i = 0; i < bufferSize; i++) channel[i] = Math.random() * 2 - 1;

    const noiseSource = ctx.createBufferSource();
    noiseSource.buffer = noiseBuffer;
    noiseSource.loop = true;

    const screechFilter = ctx.createBiquadFilter();
    screechFilter.type = 'bandpass';
    screechFilter.frequency.value = 1150;
    screechFilter.Q.value = 5.0;

    const screechGain = ctx.createGain();
    screechGain.gain.value = 0;

    noiseSource.connect(screechFilter);
    screechFilter.connect(screechGain);
    screechGain.connect(master);
    noiseSource.start();

    this.screechFilter = screechFilter;
    this.screechGain = screechGain;
    this.initialized = true;
  }

  public update(state: VehicleState, throttle: number, isGarage: boolean): void {
    if (!this.initialized || !this.ctx || !this.enabled) return;
    const now = this.ctx.currentTime;

    if (isGarage) {
      this.engineOscMain?.frequency.setTargetAtTime(42, now, 0.12);
      this.engineOscSub?.frequency.setTargetAtTime(84, now, 0.12);
      this.engineFilter?.frequency.setTargetAtTime(190, now, 0.12);
      this.engineGain?.gain.setTargetAtTime(0.08, now, 0.12);
      this.screechGain?.gain.setTargetAtTime(0, now, 0.08);
      return;
    }

    const rpmNorm = Math.max(0, Math.min(1, (state.rpm - 900) / 6900));
    const baseFreq = 42 + rpmNorm * 183;
    const filterFreq = 220 + rpmNorm * 1350 + throttle * 450;
    const targetEngGain = 0.16 + throttle * 0.18 + rpmNorm * 0.12;

    this.engineOscMain?.frequency.setTargetAtTime(baseFreq, now, 0.04);
    this.engineOscSub?.frequency.setTargetAtTime(baseFreq * 1.5, now, 0.04);
    this.engineFilter?.frequency.setTargetAtTime(filterFreq, now, 0.05);
    this.engineGain?.gain.setTargetAtTime(targetEngGain, now, 0.05);

    const slipIntensity =
      state.speedKmh > 18 ? Math.max(0, Math.min(1, (Math.abs(state.slipAngle) - 0.18) * 1.8)) : 0;
    const screechTarget = state.isDrifting ? slipIntensity * 0.24 : slipIntensity * 0.08;

    this.screechGain?.gain.setTargetAtTime(screechTarget, now, 0.06);
    this.screechFilter?.frequency.setTargetAtTime(980 + Math.min(state.speedKmh, 140) * 2.5, now, 0.08);
  }

  public dispose(): void {
    if (this.ctx) {
      void this.ctx.close();
      this.ctx = null;
      this.initialized = false;
    }
  }
}
EOF

cat > src/visuals/interfaces.ts << 'EOF'
import * as THREE from 'three';
import { PaintConfig, VehicleState, VisualSourceType } from '../types';

export interface VehicleVisual {
  readonly root: THREE.Group;
  readonly sourceType: VisualSourceType;
  applyPaint(paint: PaintConfig): void;
  updateFromState(state: VehicleState, dt: number): void;
  setHeadlights(enabled: boolean): void;
  getHoodCameraLocalPosition(): THREE.Vector3;
  dispose(): void;
}

export type CharacterGender = 'male' | 'female';
export type CharacterPose = 'idle' | 'driving' | 'garage_inspect';

export interface CharacterOutfitConfig {
  topId: string;
  topColor: string;
  bottomId: string;
  bottomColor: string;
  shoesId: string;
  shoesColor: string;
  accessoryId: string | null;
}

export interface CharacterVisual {
  readonly root: THREE.Group;
  readonly sourceType: VisualSourceType;
  setGender(gender: CharacterGender): void;
  applyOutfit(outfit: CharacterOutfitConfig): void;
  setPose(pose: CharacterPose): void;
  dispose(): void;
}
EOF

cat > src/visuals/ProceduralVehicleVisual.ts << 'EOF'
import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import { PaintConfig, PaintFinish, VehicleConfig, VehicleState } from '../types';
import { VehicleVisual } from './interfaces';

export class ProceduralVehicleVisual implements VehicleVisual {
  public readonly root = new THREE.Group();
  public readonly sourceType = 'procedural' as const;

  private readonly chassisGroup = new THREE.Group();
  private readonly bodyMaterial: THREE.MeshPhysicalMaterial;
  private readonly headlightMat: THREE.MeshStandardMaterial;
  private readonly taillightMat: THREE.MeshStandardMaterial;
  private readonly reverseLightMat: THREE.MeshStandardMaterial;

  private readonly frontWheelPivots: THREE.Group[] = [];
  private readonly wheelSpinGroups: THREE.Group[] = [];
  private readonly headSpotLights: THREE.SpotLight[] = [];

  private readonly hoodAnchor: THREE.Vector3;
  private headlightsOn = false;
  private lastFinish: PaintFinish | null = null;

  constructor(config: VehicleConfig, initialPaint: PaintConfig) {
    const d = config.dimensions;
    this.root.name = `vehicle_procedural_${config.id}`;
    this.root.add(this.chassisGroup);

    this.bodyMaterial = new THREE.MeshPhysicalMaterial({
      color: new THREE.Color(initialPaint.color),
      metalness: 0.65,
      roughness: 0.24,
      clearcoat: 0.9,
      clearcoatRoughness: 0.1
    });

    this.headlightMat = new THREE.MeshStandardMaterial({
      color: 0xe8f4ff,
      emissive: new THREE.Color(0xdbeeff),
      emissiveIntensity: 0.2,
      roughness: 0.15,
      metalness: 0.1
    });

    this.taillightMat = new THREE.MeshStandardMaterial({
      color: 0x8b0000,
      emissive: new THREE.Color(0xff1a1a),
      emissiveIntensity: 0.25,
      roughness: 0.2
    });

    this.reverseLightMat = new THREE.MeshStandardMaterial({
      color: 0xd9dee6,
      emissive: new THREE.Color(0xffffff),
      emissiveIntensity: 0,
      roughness: 0.2
    });

    this.buildChassis(d);
    this.buildWheels(d);
    this.buildHeadlightBeams(d);
    this.applyPaint(initialPaint);

    this.hoodAnchor = new THREE.Vector3(0, d.wheelRadius + d.height * 0.64, d.length * 0.12);
  }

  private buildChassis(d: VehicleConfig['dimensions']): void {
    const darkTrimMat = new THREE.MeshStandardMaterial({ color: 0x161922, roughness: 0.72, metalness: 0.25 });
    const glassMat = new THREE.MeshPhysicalMaterial({
      color: 0x0d1522, roughness: 0.06, metalness: 0.15, clearcoat: 1.0, clearcoatRoughness: 0.04
    });
    const chromeMat = new THREE.MeshStandardMaterial({ color: 0xd4dbe3, roughness: 0.18, metalness: 0.92 });

    const groundClearance = d.wheelRadius * 0.52;
    const lowerHeight = d.height * 0.42;
    const upperHeight = d.height * 0.36;

    const lowerBody = new THREE.Mesh(
      new RoundedBoxGeometry(d.width, lowerHeight, d.length, 3, 0.08),
      this.bodyMaterial
    );
    lowerBody.position.set(0, groundClearance + lowerHeight * 0.5, 0);
    lowerBody.castShadow = true;
    lowerBody.receiveShadow = true;
    this.chassisGroup.add(lowerBody);

    const hood = new THREE.Mesh(
      new RoundedBoxGeometry(d.width * 0.92, lowerHeight * 0.3, d.length * 0.39, 3, 0.06),
      this.bodyMaterial
    );
    hood.position.set(0, groundClearance + lowerHeight + lowerHeight * 0.05, d.length * 0.25);
    hood.rotation.x = 0.085;
    hood.castShadow = true;
    this.chassisGroup.add(hood);

    const cabinLength = d.bodyStyle === 'sedan' ? d.length * 0.5 : d.length * 0.43;
    const cabinZ = d.bodyStyle === 'supercar' ? -d.length * 0.03 : -d.length * 0.09;

    const cabin = new THREE.Mesh(
      new RoundedBoxGeometry(d.width * 0.81, upperHeight, cabinLength, 3, 0.07),
      glassMat
    );
    cabin.position.set(0, groundClearance + lowerHeight + upperHeight * 0.44, cabinZ);
    cabin.castShadow = true;
    this.chassisGroup.add(cabin);

    const roof = new THREE.Mesh(
      new RoundedBoxGeometry(d.width * 0.77, 0.09, cabinLength * 0.72, 2, 0.03),
      this.bodyMaterial
    );
    roof.position.set(0, groundClearance + lowerHeight + upperHeight * 0.9, cabinZ - 0.05);
    roof.castShadow = true;
    this.chassisGroup.add(roof);

    const fenderGeo = new RoundedBoxGeometry(0.11, lowerHeight * 0.75, 0.92, 2, 0.04);
    for (const side of [-1, 1]) {
      for (const zPos of [d.wheelbase * 0.5, -d.wheelbase * 0.5]) {
        const fender = new THREE.Mesh(fenderGeo, this.bodyMaterial);
        fender.position.set(side * (d.width * 0.5 - 0.01), groundClearance + lowerHeight * 0.44, zPos);
        this.chassisGroup.add(fender);
      }
    }

    const splitter = new THREE.Mesh(new RoundedBoxGeometry(d.width * 1.02, 0.08, 0.52, 2, 0.02), darkTrimMat);
    splitter.position.set(0, groundClearance + 0.03, d.length * 0.46);
    this.chassisGroup.add(splitter);

    const intercooler = new THREE.Mesh(new THREE.BoxGeometry(d.width * 0.54, 0.19, 0.08), chromeMat);
    intercooler.position.set(0, groundClearance + 0.17, d.length * 0.5 - 0.01);
    this.chassisGroup.add(intercooler);

    const diffuser = new THREE.Mesh(new RoundedBoxGeometry(d.width * 0.94, 0.16, 0.24, 2, 0.03), darkTrimMat);
    diffuser.position.set(0, groundClearance + 0.08, -d.length * 0.47);
    this.chassisGroup.add(diffuser);

    const exhaust = new THREE.Mesh(new THREE.CylinderGeometry(0.065, 0.065, 0.22, 12), chromeMat);
    exhaust.rotation.x = Math.PI / 2;
    exhaust.position.set(-d.width * 0.3, groundClearance + 0.11, -d.length * 0.5 - 0.02);
    this.chassisGroup.add(exhaust);

    for (const side of [-1, 1]) {
      const mirror = new THREE.Mesh(new RoundedBoxGeometry(0.18, 0.09, 0.13, 2, 0.02), this.bodyMaterial);
      mirror.position.set(side * (d.width * 0.5 + 0.06), groundClearance + lowerHeight + 0.12, cabinZ + cabinLength * 0.3);
      this.chassisGroup.add(mirror);
    }

    if (d.hasSpoiler) {
      const wingY = groundClearance + lowerHeight + 0.32;
      const wingZ = -d.length * 0.44;
      const blade = new THREE.Mesh(new RoundedBoxGeometry(d.width * 0.95, 0.065, 0.24, 2, 0.02), this.bodyMaterial);
      blade.position.set(0, wingY, wingZ);
      blade.rotation.x = -0.08;
      blade.castShadow = true;
      this.chassisGroup.add(blade);

      for (const side of [-1, 1]) {
        const pillar = new THREE.Mesh(new RoundedBoxGeometry(0.08, 0.34, 0.22, 2, 0.02), this.bodyMaterial);
        pillar.position.set(side * (d.width * 0.43), wingY - 0.17, wingZ);
        pillar.castShadow = true;
        this.chassisGroup.add(pillar);
      }
    }

    const headlightY = groundClearance + lowerHeight * 0.72;
    for (const side of [-1, 1]) {
      const hl = new THREE.Mesh(new RoundedBoxGeometry(0.4, 0.13, 0.12, 2, 0.03), this.headlightMat);
      hl.position.set(side * (d.width * 0.33), headlightY, d.length * 0.485);
      this.chassisGroup.add(hl);
    }

    const tailY = groundClearance + lowerHeight * 0.68;
    const tailBar = new THREE.Mesh(new THREE.BoxGeometry(d.width * 0.86, 0.18, 0.06), darkTrimMat);
    tailBar.position.set(0, tailY, -d.length * 0.485);
    this.chassisGroup.add(tailBar);

    const lampGeo = new THREE.CylinderGeometry(0.062, 0.062, 0.05, 14);
    lampGeo.rotateX(Math.PI / 2);
    for (const factor of [-0.35, -0.23, 0.23, 0.35]) {
      const lamp = new THREE.Mesh(lampGeo, this.taillightMat);
      lamp.position.set(d.width * factor, tailY, -d.length * 0.495);
      this.chassisGroup.add(lamp);
    }
    for (const factor of [-0.11, 0.11]) {
      const rev = new THREE.Mesh(new THREE.BoxGeometry(0.11, 0.06, 0.04), this.reverseLightMat);
      rev.position.set(d.width * factor, tailY, -d.length * 0.495);
      this.chassisGroup.add(rev);
    }
  }

  private buildWheels(d: VehicleConfig['dimensions']): void {
    const tireMat = new THREE.MeshStandardMaterial({ color: 0x14161b, roughness: 0.9, metalness: 0.04 });
    const outerLipMat = new THREE.MeshStandardMaterial({ color: 0x262b36, roughness: 0.35, metalness: 0.7 });
    const rimMat = new THREE.MeshStandardMaterial({ color: 0xd9dfe8, roughness: 0.2, metalness: 0.9 });
    const hubMat = new THREE.MeshStandardMaterial({ color: 0x1b1e26, roughness: 0.4, metalness: 0.6 });
    const caliperMat = new THREE.MeshStandardMaterial({ color: 0xd92626, roughness: 0.35, metalness: 0.4 });

    const halfTrack = d.trackWidth * 0.5;
    const halfBase = d.wheelbase * 0.5;
    const positions = [
      { x: halfTrack, z: halfBase, isFront: true, side: 1 },
      { x: -halfTrack, z: halfBase, isFront: true, side: -1 },
      { x: halfTrack, z: -halfBase, isFront: false, side: 1 },
      { x: -halfTrack, z: -halfBase, isFront: false, side: -1 }
    ];

    for (const pos of positions) {
      const w = pos.isFront ? d.wheelWidth * 1.04 : d.wheelWidth * 1.18;
      const pivot = new THREE.Group();
      pivot.position.set(pos.x, d.wheelRadius, pos.z);
      this.root.add(pivot);

      const caliper = new THREE.Mesh(new THREE.BoxGeometry(w * 0.38, 0.16, 0.1), caliperMat);
      caliper.position.set(0, 0.02, pos.isFront ? -d.wheelRadius * 0.42 : d.wheelRadius * 0.42);
      pivot.add(caliper);

      const spinGroup = new THREE.Group();
      pivot.add(spinGroup);

      const tireGeo = new THREE.CylinderGeometry(d.wheelRadius, d.wheelRadius, w, 24);
      tireGeo.rotateZ(Math.PI / 2);
      const tire = new THREE.Mesh(tireGeo, tireMat);
      tire.castShadow = true;
      spinGroup.add(tire);

      const lipGeo = new THREE.TorusGeometry(d.wheelRadius * 0.72, 0.028, 8, 24);
      lipGeo.rotateY(Math.PI / 2);
      const lip = new THREE.Mesh(lipGeo, outerLipMat);
      lip.position.x = pos.side * (w * 0.48);
      spinGroup.add(lip);

      const barrelGeo = new THREE.CylinderGeometry(d.wheelRadius * 0.68, d.wheelRadius * 0.68, w * 0.88, 18);
      barrelGeo.rotateZ(Math.PI / 2);
      spinGroup.add(new THREE.Mesh(barrelGeo, outerLipMat));

      const spokeGeo = new THREE.BoxGeometry(0.032, d.wheelRadius * 0.66, 0.048);
      for (let i = 0; i < 5; i++) {
        const angle = (i / 5) * Math.PI * 2;
        const spoke = new THREE.Mesh(spokeGeo, rimMat);
        spoke.position.set(
          pos.side * (w * 0.43),
          Math.cos(angle) * d.wheelRadius * 0.33,
          Math.sin(angle) * d.wheelRadius * 0.33
        );
        spoke.rotation.x = angle;
        spinGroup.add(spoke);
      }

      const hubGeo = new THREE.CylinderGeometry(0.065, 0.065, 0.05, 12);
      hubGeo.rotateZ(Math.PI / 2);
      const hub = new THREE.Mesh(hubGeo, hubMat);
      hub.position.x = pos.side * (w * 0.45);
      spinGroup.add(hub);

      if (pos.isFront) this.frontWheelPivots.push(pivot);
      this.wheelSpinGroups.push(spinGroup);
    }
  }

  private buildHeadlightBeams(d: VehicleConfig['dimensions']): void {
    // Калибровка Three.js r170 (физический свет, ACESFilmic, exposure=1.12 ночью):
    // intensity=140, decay=1.45, distance=58 даёт ~18–22 м читаемого пятна без пересвета.
    for (const side of [-1, 1]) {
      const spot = new THREE.SpotLight(0xfff4dd, 0, 58, Math.PI * 0.23, 0.6, 1.45);
      spot.position.set(side * (d.width * 0.32), d.wheelRadius + 0.38, d.length * 0.49);
      spot.castShadow = false;

      const target = new THREE.Object3D();
      target.position.set(side * (d.width * 0.25), 0.05, d.length * 0.5 + 18);
      this.chassisGroup.add(target);
      spot.target = target;

      this.chassisGroup.add(spot);
      this.headSpotLights.push(spot);
    }
  }

  public applyPaint(paint: PaintConfig): void {
    this.bodyMaterial.color.set(paint.color);
    if (this.lastFinish === paint.finish) return;
    this.lastFinish = paint.finish;

    switch (paint.finish) {
      case 'gloss':
        this.bodyMaterial.metalness = 0.15; this.bodyMaterial.roughness = 0.14;
        this.bodyMaterial.clearcoat = 1.0; this.bodyMaterial.clearcoatRoughness = 0.06;
        this.bodyMaterial.sheen = 0;
        break;
      case 'metallic':
        this.bodyMaterial.metalness = 0.65; this.bodyMaterial.roughness = 0.24;
        this.bodyMaterial.clearcoat = 0.9; this.bodyMaterial.clearcoatRoughness = 0.1;
        this.bodyMaterial.sheen = 0;
        break;
      case 'matte':
        this.bodyMaterial.metalness = 0.12; this.bodyMaterial.roughness = 0.72;
        this.bodyMaterial.clearcoat = 0.0; this.bodyMaterial.clearcoatRoughness = 0.6;
        this.bodyMaterial.sheen = 0;
        break;
      case 'pearl':
        this.bodyMaterial.metalness = 0.52; this.bodyMaterial.roughness = 0.18;
        this.bodyMaterial.clearcoat = 1.0; this.bodyMaterial.clearcoatRoughness = 0.05;
        this.bodyMaterial.sheen = 0.85; this.bodyMaterial.sheenColor = new THREE.Color('#9be7ff');
        this.bodyMaterial.sheenRoughness = 0.35;
        break;
    }
    this.bodyMaterial.needsUpdate = true;
  }

  public setHeadlights(enabled: boolean): void {
    this.headlightsOn = enabled;
    this.headlightMat.emissiveIntensity = enabled ? 3.2 : 0.2;
    for (const light of this.headSpotLights) light.intensity = enabled ? 140 : 0;
  }

  public updateFromState(state: VehicleState, _dt: number): void {
    this.root.position.set(state.x, state.y, state.z);
    this.root.rotation.y = state.heading;
    this.chassisGroup.rotation.x = state.pitch;
    this.chassisGroup.rotation.z = state.roll;

    for (const pivot of this.frontWheelPivots) pivot.rotation.y = -state.steerAngle;
    for (const wheel of this.wheelSpinGroups) wheel.rotation.x = state.wheelSpin;

    const baseTail = this.headlightsOn ? 1.1 : 0.2;
    this.taillightMat.emissiveIntensity = state.isBraking ? 4.2 : baseTail;
    this.reverseLightMat.emissiveIntensity = state.isReversing ? 2.5 : 0;
  }

  public getHoodCameraLocalPosition(): THREE.Vector3 {
    return this.hoodAnchor.clone();
  }

  public dispose(): void {
    const geometries = new Set<THREE.BufferGeometry>();
    const materials = new Set<THREE.Material>();
    this.root.traverse((obj) => {
      if ((obj as THREE.Mesh).isMesh) {
        const mesh = obj as THREE.Mesh;
        geometries.add(mesh.geometry);
        if (Array.isArray(mesh.material)) mesh.material.forEach((m) => materials.add(m));
        else materials.add(mesh.material);
      }
    });
    geometries.forEach((g) => g.dispose());
    materials.forEach((m) => m.dispose());
  }
}
EOF

cat > src/visuals/GlbVehicleVisual.ts << 'EOF'
import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { PaintConfig, PaintFinish, VehicleConfig, VehicleState } from '../types';
import { VehicleVisual } from './interfaces';

/**
 * КОНТРАКТ ДЛЯ ВНЕШНИХ .GLB-МОДЕЛЕЙ:
 * - Ориентация: перед вдоль +Z, верх +Y, левый борт +X.
 * - Колёса (отдельные ноды): Wheel_FL, Wheel_FR, Wheel_RL, Wheel_RR.
 *   Опционально родительские пивоты руления: Steer_FL, Steer_FR.
 *   Исходные повороты сохраняются в userData (initialRotX / initialRotY).
 * - Материалы: Paint/Body/CarPaint/Chassis/Exterior (кузов),
 *   Tail/Brake/RearLight (стопы), Headlight/FrontLight (фары).
 */
const sharedLoader = new GLTFLoader();

export class GlbVehicleVisual implements VehicleVisual {
  public readonly root = new THREE.Group();
  public readonly sourceType = 'glb' as const;

  private readonly modelGroup = new THREE.Group();
  private readonly bodyMaterials: THREE.MeshStandardMaterial[] = [];
  private readonly taillightMaterials: THREE.MeshStandardMaterial[] = [];
  private readonly headlightMaterials: THREE.MeshStandardMaterial[] = [];
  private readonly frontSteerNodes: THREE.Object3D[] = [];
  private readonly wheelSpinNodes: THREE.Object3D[] = [];
  private readonly headSpotLights: THREE.SpotLight[] = [];

  private readonly hoodAnchor: THREE.Vector3;
  private headlightsOn = false;
  private lastFinish: PaintFinish | null = null;

  private constructor(config: VehicleConfig, loadedScene: THREE.Group, initialPaint: PaintConfig) {
    const d = config.dimensions;
    this.root.name = `vehicle_glb_${config.id}`;
    this.root.add(this.modelGroup);
    this.modelGroup.add(loadedScene);

    const box = new THREE.Box3().setFromObject(loadedScene);
    const size = new THREE.Vector3();
    box.getSize(size);

    const autoScale = d.length / Math.max(size.z, size.x, 0.001);
    loadedScene.scale.setScalar(config.glbScale ? autoScale * config.glbScale : autoScale);

    const scaledBox = new THREE.Box3().setFromObject(loadedScene);
    const center = new THREE.Vector3();
    scaledBox.getCenter(center);
    loadedScene.position.set(-center.x, -scaledBox.min.y, -center.z);

    this.discoverParts(loadedScene);
    this.buildHeadlightBeams(d);
    this.applyPaint(initialPaint);
    this.hoodAnchor = new THREE.Vector3(0, d.wheelRadius + d.height * 0.64, d.length * 0.12);
  }

  public static async load(config: VehicleConfig, initialPaint: PaintConfig): Promise<GlbVehicleVisual> {
    if (!config.modelUrl) throw new Error(`Не указан modelUrl для ${config.id}`);
    const gltf = await sharedLoader.loadAsync(config.modelUrl);
    return new GlbVehicleVisual(config, gltf.scene, initialPaint);
  }

  private discoverParts(scene: THREE.Object3D): void {
    const addedWheels = new Set<THREE.Object3D>();
    const addedSteers = new Set<THREE.Object3D>();

    scene.traverse((obj) => {
      const name = obj.name.toLowerCase();

      if (/^steer_(fl|fr)$/.test(name) && !addedSteers.has(obj)) {
        obj.userData.initialRotY = obj.rotation.y;
        this.frontSteerNodes.push(obj);
        addedSteers.add(obj);
      }

      const isWheelNode =
        /^wheel_(fl|fr|rl|rr)$/.test(name) ||
        (/wheel|tyre|tire/.test(name) && !obj.parent?.name.toLowerCase().includes('wheel'));

      if (isWheelNode && !addedWheels.has(obj)) {
        obj.userData.initialRotX = obj.rotation.x;
        obj.userData.initialRotY = obj.rotation.y;
        this.wheelSpinNodes.push(obj);
        addedWheels.add(obj);

        const isFront = /_(fl|fr)$|front/.test(name);
        const parentIsSteer = !!obj.parent && /^steer_(fl|fr)$/.test(obj.parent.name.toLowerCase());
        if (isFront && !parentIsSteer && !addedSteers.has(obj)) {
          obj.rotation.order = 'YXZ';
          this.frontSteerNodes.push(obj);
          addedSteers.add(obj);
        }
      }

      if ((obj as THREE.Mesh).isMesh) {
        const mesh = obj as THREE.Mesh;
        mesh.castShadow = true;
        mesh.receiveShadow = true;
        const mats = Array.isArray(mesh.material) ? mesh.material : [mesh.material];
        for (const mat of mats) {
          if (!(mat instanceof THREE.MeshStandardMaterial)) continue;
          const mName = `${name}_${mat.name.toLowerCase()}`;
          if (/paint|body|carpaint|chassis|exterior/.test(mName)) this.bodyMaterials.push(mat);
          else if (/tail|brake|rearlight/.test(mName)) this.taillightMaterials.push(mat);
          else if (/headlight|frontlight/.test(mName)) this.headlightMaterials.push(mat);
        }
      }
    });
  }

  private buildHeadlightBeams(d: VehicleConfig['dimensions']): void {
    for (const side of [-1, 1]) {
      const spot = new THREE.SpotLight(0xfff4dd, 0, 58, Math.PI * 0.23, 0.6, 1.45);
      spot.position.set(side * (d.width * 0.32), d.wheelRadius + 0.38, d.length * 0.49);
      spot.castShadow = false;
      const target = new THREE.Object3D();
      target.position.set(side * (d.width * 0.25), 0.05, d.length * 0.5 + 18);
      this.modelGroup.add(target);
      spot.target = target;
      this.modelGroup.add(spot);
      this.headSpotLights.push(spot);
    }
  }

  public applyPaint(paint: PaintConfig): void {
    const finishChanged = this.lastFinish !== paint.finish;
    this.lastFinish = paint.finish;
    for (const mat of this.bodyMaterials) {
      mat.color.set(paint.color);
      if (!finishChanged) continue;
      if (paint.finish === 'gloss') { mat.metalness = 0.15; mat.roughness = 0.15; }
      else if (paint.finish === 'metallic') { mat.metalness = 0.65; mat.roughness = 0.24; }
      else if (paint.finish === 'matte') { mat.metalness = 0.12; mat.roughness = 0.72; }
      else { mat.metalness = 0.55; mat.roughness = 0.18; }
      mat.needsUpdate = true;
    }
  }

  public setHeadlights(enabled: boolean): void {
    this.headlightsOn = enabled;
    for (const mat of this.headlightMaterials) {
      mat.emissive.set(0xdbeeff);
      mat.emissiveIntensity = enabled ? 3.0 : 0.15;
    }
    for (const light of this.headSpotLights) light.intensity = enabled ? 140 : 0;
  }

  public updateFromState(state: VehicleState, _dt: number): void {
    this.root.position.set(state.x, state.y, state.z);
    this.root.rotation.y = state.heading;
    this.modelGroup.rotation.x = state.pitch;
    this.modelGroup.rotation.z = state.roll;

    for (const wheel of this.wheelSpinNodes) {
      const baseX = (wheel.userData.initialRotX as number | undefined) ?? 0;
      wheel.rotation.x = baseX + state.wheelSpin;
    }
    for (const front of this.frontSteerNodes) {
      const baseY = (front.userData.initialRotY as number | undefined) ?? 0;
      front.rotation.y = baseY - state.steerAngle;
    }

    const tailIntensity = state.isBraking ? 4.0 : this.headlightsOn ? 1.0 : 0.2;
    for (const mat of this.taillightMaterials) {
      mat.emissive.set(0xff1a1a);
      mat.emissiveIntensity = tailIntensity;
    }
  }

  public getHoodCameraLocalPosition(): THREE.Vector3 {
    return this.hoodAnchor.clone();
  }

  public dispose(): void {
    this.root.traverse((obj) => {
      if ((obj as THREE.Mesh).isMesh) {
        const mesh = obj as THREE.Mesh;
        mesh.geometry.dispose();
        const mats = Array.isArray(mesh.material) ? mesh.material : [mesh.material];
        mats.forEach((m) => m.dispose());
      }
    });
  }
}
EOF

cat > src/visuals/VehicleVisualFactory.ts << 'EOF'
import { PaintConfig, VehicleConfig } from '../types';
import { GlbVehicleVisual } from './GlbVehicleVisual';
import { VehicleVisual } from './interfaces';
import { ProceduralVehicleVisual } from './ProceduralVehicleVisual';

export async function createVehicleVisual(
  config: VehicleConfig,
  paint: PaintConfig
): Promise<VehicleVisual> {
  if (config.visualType === 'glb' && config.modelUrl) {
    try {
      return await GlbVehicleVisual.load(config, paint);
    } catch (err) {
      console.warn(`[VehicleVisualFactory] Fallback к процедурной модели (${config.modelUrl}):`, err);
    }
  }
  return new ProceduralVehicleVisual(config, paint);
}
EOF

cat > src/physics/VehiclePhysics.ts << 'EOF'
import { MathUtils } from 'three';
import { InputState, RoadAnchor, VehicleConfig, VehicleState } from '../types';

/**
 * КОНВЕНЦИИ:
 * - heading = 0 => перед вдоль +Z; forward = (sin(h), 0, cos(h)); right = (-cos(h), 0, sin(h)).
 * - Рост heading (+) = поворот ВЛЕВО (совпадает с root.rotation.y = state.heading).
 * - input.steer: -1 (влево) .. +1 (вправо). steerAngle > 0 = поворот колёс ВПРАВО (pivot.rotation.y = -steerAngle).
 * - engineForce / brakeForce / lateralGrip / driftGrip заданы в м/с².
 */
export interface CollisionResult {
  x: number;
  z: number;
  vx: number;
  vz: number;
  hitSpeed: number;
}

export type WorldCollisionResolver = (
  x: number,
  z: number,
  vx: number,
  vz: number,
  radius: number
) => CollisionResult;

export class VehiclePhysics {
  private config: VehicleConfig;
  private state: VehicleState;

  private driftFactor = 0;
  private reverseHoldTimer = 0;
  private shiftCooldown = 0;
  private prevThrottle = 0;
  private weightShiftFront = 0;
  private smoothAccelFwd = 0;
  private smoothAccelRight = 0;

  private readonly IDLE_RPM = 900;
  private readonly MAX_RPM = 7800;
  private readonly UPSHIFT_RPM = 7350;
  private readonly DOWNSHIFT_RPM = 3250;
  private readonly REVERSE_FORCE_MULT = 0.5;
  private readonly REVERSE_MAX_MS = 15.5;

  constructor(config: VehicleConfig, spawn: RoadAnchor) {
    this.config = config;
    this.state = this.createInitialState(spawn);
  }

  private createInitialState(spawn: RoadAnchor): VehicleState {
    return {
      x: spawn.x, y: 0, z: spawn.z, heading: spawn.heading,
      vx: 0, vz: 0, speedMs: 0, speedKmh: 0,
      rpm: this.IDLE_RPM, gear: 1, steerAngle: 0, wheelSpin: 0, slipAngle: 0,
      isDrifting: false, isBraking: false, isReversing: false, pitch: 0, roll: 0
    };
  }

  public setConfig(config: VehicleConfig): void {
    this.config = config;
  }

  public getState(): VehicleState {
    return this.state;
  }

  public resetTo(anchor: RoadAnchor): void {
    this.state = this.createInitialState(anchor);
    this.driftFactor = 0;
    this.reverseHoldTimer = 0;
    this.shiftCooldown = 0;
    this.weightShiftFront = 0;
    this.smoothAccelFwd = 0;
    this.smoothAccelRight = 0;
  }

  public step(dt: number, input: InputState, resolveCollision?: WorldCollisionResolver): VehicleState {
    const h = Math.min(dt, 0.05);
    if (h <= 0) return this.state;

    const p = this.config.physics;
    const d = this.config.dimensions;
    const s = this.state;

    const sinH = Math.sin(s.heading);
    const cosH = Math.cos(s.heading);
    const fwdX = sinH, fwdZ = cosH;
    const rightX = -cosH, rightZ = sinH;

    let vFwd = s.vx * fwdX + s.vz * fwdZ;
    let vRight = s.vx * rightX + s.vz * rightZ;
    const absSpeed = Math.hypot(vFwd, vRight);

    // Скоростно-зависимый руль
    const speedNorm = Math.min(1, absSpeed / (p.topSpeedKmh / 3.6));
    const speedSteerScale = 1 - 0.72 * Math.pow(speedNorm, 0.85);
    const targetSteer = input.steer * p.maxSteerAngle * speedSteerScale;
    const steerRate = input.steer === 0 ? p.steerSpeed * 1.45 : p.steerSpeed;
    s.steerAngle += (targetSteer - s.steerAngle) * Math.min(1, steerRate * h);

    // Газ / тормоз / задний ход (gear = -1)
    let driveAccel = 0;
    let braking = false;
    let reversing = false;
    const topSpeedMs = p.topSpeedKmh / 3.6;

    if (vFwd > 0.5) {
      this.reverseHoldTimer = 0;
      if (s.gear < 1) s.gear = 1;
      if (input.throttle > 0.01) driveAccel += this.computeEngineAccel(vFwd, topSpeedMs) * input.throttle;
      if (input.brake > 0.01) { driveAccel -= p.brakeForce * input.brake; braking = true; }
    } else if (vFwd < -0.5) {
      s.gear = -1;
      reversing = true;
      if (input.throttle > 0.01) { driveAccel += p.brakeForce * input.throttle; braking = true; }
      else if (input.brake > 0.01 && Math.abs(vFwd) < this.REVERSE_MAX_MS) {
        driveAccel -= p.engineForce * this.REVERSE_FORCE_MULT * input.brake;
      }
    } else {
      if (input.throttle > 0.01) {
        this.reverseHoldTimer = 0;
        if (s.gear < 1) s.gear = 1;
        driveAccel += this.computeEngineAccel(0, topSpeedMs) * input.throttle;
      } else if (input.brake > 0.01) {
        this.reverseHoldTimer += h;
        if (this.reverseHoldTimer >= 0.16) {
          s.gear = -1;
          reversing = true;
          driveAccel -= p.engineForce * this.REVERSE_FORCE_MULT * input.brake;
        } else {
          braking = true;
          vFwd *= Math.max(0, 1 - 12 * h);
        }
      } else {
        this.reverseHoldTimer = 0;
      }
    }

    if (input.handbrake && Math.abs(vFwd) > 0.3) {
      driveAccel -= Math.sign(vFwd) * p.brakeForce * 0.38;
      braking = true;
    }

    const dragCoeff = (p.engineForce * 0.24) / (topSpeedMs * topSpeedMs);
    const aeroDrag = -Math.sign(vFwd) * dragCoeff * vFwd * vFwd;
    const rollingRes = Math.abs(vFwd) > 0.05 ? -Math.sign(vFwd) * (0.45 + 0.012 * Math.abs(vFwd)) : 0;

    const totalFwdAccel = driveAccel + aeroDrag + rollingRes;
    const prevVFwd = vFwd;
    vFwd += totalFwdAccel * h;

    if (braking && !reversing && prevVFwd > 0 && vFwd < 0) vFwd = 0;
    if (braking && reversing && prevVFwd < 0 && vFwd > 0) vFwd = 0;
    if (Math.abs(vFwd) < 0.06 && input.throttle < 0.01 && input.brake < 0.01) vFwd = 0;

    // Перенос веса и срыв задней оси (ручник снижает сцепление задней оси)
    const throttleDrop = Math.max(0, this.prevThrottle - input.throttle);
    this.prevThrottle = input.throttle;
    const targetWeightFront = (braking ? 0.85 : 0) + (throttleDrop > 0.25 ? 0.55 : 0);
    this.weightShiftFront += (targetWeightFront - this.weightShiftFront) * Math.min(1, 6 * h);

    const rawSlip = absSpeed > 2.2 ? Math.atan2(vRight, Math.max(Math.abs(vFwd), 1.0)) : 0;
    const rearUnloaded = this.weightShiftFront > 0.45 && Math.abs(input.steer) > 0.65 && absSpeed > 16;
    const powerOversteer =
      this.driftFactor > 0.25 && input.throttle > 0.65 && Math.abs(rawSlip) > 0.16 && vFwd > 8;

    if (input.handbrake && absSpeed > 6) this.driftFactor = Math.min(1, this.driftFactor + 4.8 * h);
    else if (rearUnloaded) this.driftFactor = Math.min(0.75, this.driftFactor + 1.8 * h);
    else if (powerOversteer) this.driftFactor = Math.min(0.95, this.driftFactor + 0.55 * h);
    else this.driftFactor = Math.max(0, this.driftFactor - 2.4 * h);

    const frontGrip = p.lateralGrip * (input.handbrake ? 0.85 : 1.0);
    const rearBaseGrip = p.lateralGrip + (p.driftGrip - p.lateralGrip) * this.driftFactor;
    const rearGrip = input.handbrake ? rearBaseGrip * p.handbrakeGripMultiplier : rearBaseGrip;
    const effectiveLatGrip = frontGrip * 0.42 + rearGrip * 0.58;

    const baseYawRate = -(vFwd / d.wheelbase) * Math.tan(s.steerAngle);
    const rearSlipRatio = Math.max(0, 1 - rearGrip / frontGrip);
    const driftYawBoost =
      absSpeed > 5 ? -Math.sign(s.steerAngle || -vRight) * Math.abs(s.steerAngle) * rearSlipRatio * 1.45 : 0;
    const yawDamping = -Math.sign(vRight) * Math.min(Math.abs(vRight), 12) * 0.055 * this.driftFactor;
    const yawRate = baseYawRate + driftYawBoost + yawDamping;

    s.heading += yawRate * h;
    s.heading = (((s.heading + Math.PI) % (Math.PI * 2)) + Math.PI * 2) % (Math.PI * 2) - Math.PI;

    vRight += vFwd * yawRate * h;

    const maxLatDelta = effectiveLatGrip * h;
    let appliedLatAccel = 0;
    if (Math.abs(vRight) <= maxLatDelta) {
      appliedLatAccel = -vRight / h;
      vRight = 0;
    } else {
      const signR = Math.sign(vRight);
      vRight -= signR * maxLatDelta;
      appliedLatAccel = -signR * effectiveLatGrip;
    }

    const newSin = Math.sin(s.heading);
    const newCos = Math.cos(s.heading);
    s.vx = vFwd * newSin + vRight * -newCos;
    s.vz = vFwd * newCos + vRight * newSin;

    s.x += s.vx * h;
    s.z += s.vz * h;

    if (resolveCollision) {
      const hit = resolveCollision(s.x, s.z, s.vx, s.vz, Math.max(d.width, d.length) * 0.42);
      s.x = hit.x; s.z = hit.z; s.vx = hit.vx; s.vz = hit.vz;
    }

    s.speedMs = Math.hypot(s.vx, s.vz);
    s.speedKmh = s.speedMs * 3.6;
    s.isBraking = braking;
    s.isReversing = reversing;

    this.updateGearboxAndRpm(vFwd, input.throttle, h);

    s.slipAngle = s.speedMs > 2.5 ? Math.atan2(vRight, Math.max(Math.abs(vFwd), 1.0)) : 0;
    s.isDrifting = s.speedKmh > 22 && (Math.abs(s.slipAngle) > 0.22 || this.driftFactor > 0.35);
    s.wheelSpin = (s.wheelSpin + (vFwd / d.wheelRadius) * h) % (Math.PI * 200);

    this.smoothAccelFwd += (totalFwdAccel - this.smoothAccelFwd) * Math.min(1, 9 * h);
    this.smoothAccelRight += (appliedLatAccel - this.smoothAccelRight) * Math.min(1, 9 * h);

    const wtf = p.weightTransferFactor;
    const targetPitch = MathUtils.clamp(-this.smoothAccelFwd * 0.0042 * wtf, -0.055, 0.065);
    const targetRoll = MathUtils.clamp(-this.smoothAccelRight * 0.0055 * wtf, -0.085, 0.085);
    s.pitch += (targetPitch - s.pitch) * Math.min(1, 10 * h);
    s.roll += (targetRoll - s.roll) * Math.min(1, 10 * h);

    return s;
  }

  private computeEngineAccel(vFwd: number, topSpeedMs: number): number {
    const p = this.config.physics;
    const gearIdx = Math.max(0, Math.min(p.gearRatios.length - 1, this.state.gear - 1));
    const ratioNorm = p.gearRatios[gearIdx] / p.gearRatios[0];
    const speedFactor = Math.max(0.18, 1 - Math.pow(Math.max(0, vFwd) / topSpeedMs, 1.7) * 0.78);
    return p.engineForce * (0.42 + 0.58 * ratioNorm) * speedFactor;
  }

  private updateGearboxAndRpm(vFwd: number, throttle: number, dt: number): void {
    const p = this.config.physics;
    const d = this.config.dimensions;
    const s = this.state;

    if (this.shiftCooldown > 0) this.shiftCooldown -= dt;

    const topSpeedMs = p.topSpeedKmh / 3.6;
    const topGearRatio = p.gearRatios[p.gearRatios.length - 1];
    const wheelRpmAtTop = (topSpeedMs / (2 * Math.PI * d.wheelRadius)) * 60;
    const finalDrive = 7400 / Math.max(1, wheelRpmAtTop * topGearRatio);
    const absWheelRpm = (Math.abs(vFwd) / (2 * Math.PI * d.wheelRadius)) * 60;

    if (s.gear === -1) {
      const targetRpm = Math.min(
        this.MAX_RPM,
        Math.max(this.IDLE_RPM, absWheelRpm * p.gearRatios[0] * 0.95 * finalDrive + throttle * 650)
      );
      s.rpm += (targetRpm - s.rpm) * Math.min(1, 10 * dt);
      return;
    }

    const gearIdx = Math.max(0, Math.min(p.gearRatios.length - 1, s.gear - 1));
    const mechanicalRpm = absWheelRpm * p.gearRatios[gearIdx] * finalDrive;
    const targetRpm = Math.min(this.MAX_RPM, Math.max(this.IDLE_RPM + throttle * 1650, mechanicalRpm));
    s.rpm += (targetRpm - s.rpm) * Math.min(1, (targetRpm > s.rpm ? 14 : 6.5) * dt);

    if (this.shiftCooldown <= 0) {
      if (s.rpm >= this.UPSHIFT_RPM && s.gear < p.gearRatios.length) {
        s.gear += 1;
        this.shiftCooldown = 0.28;
      } else if (s.rpm <= this.DOWNSHIFT_RPM && s.gear > 1) {
        s.gear -= 1;
        this.shiftCooldown = 0.28;
      }
    }
  }
}
EOF

cat > src/world/CityWorld.ts << 'EOF'
import * as THREE from 'three';
import { CollisionResult } from '../physics/VehiclePhysics';
import { RoadAnchor } from '../types';

interface BuildingCollider {
  minX: number;
  maxX: number;
  minZ: number;
  maxZ: number;
}

export class CityWorld {
  public readonly root = new THREE.Group();

  private readonly WORLD_HALF = 300;
  private readonly GRID_STEP = 120;
  private readonly ROAD_WIDTH = 18;
  private readonly SIDEWALK_WIDTH = 3;
  private readonly ROAD_LINES = [-240, -120, 0, 120, 240];

  private readonly colliders: BuildingCollider[] = [];
  private windowMat!: THREE.MeshStandardMaterial;
  private lampHeadMat!: THREE.MeshStandardMaterial;
  private neonCyanMat!: THREE.MeshStandardMaterial;
  private neonPinkMat!: THREE.MeshStandardMaterial;

  constructor() {
    this.root.name = 'city_world';
    this.buildGroundAndRoads();
    this.buildBlocksAndBuildings();
    this.buildStreetLamps();
    this.buildPerimeterWalls();
  }

  public getDefaultSpawn(): RoadAnchor {
    return { x: -4.2, z: -20, heading: 0 };
  }

  private buildGroundAndRoads(): void {
    const baseGeo = new THREE.PlaneGeometry(this.WORLD_HALF * 2 + 80, this.WORLD_HALF * 2 + 80);
    baseGeo.rotateX(-Math.PI / 2);
    const baseMesh = new THREE.Mesh(
      baseGeo,
      new THREE.MeshStandardMaterial({ color: 0x3b4048, roughness: 0.92, metalness: 0.05 })
    );
    baseMesh.position.y = -0.04;
    baseMesh.receiveShadow = true;
    this.root.add(baseMesh);

    const roadTex = this.createRoadTexture();
    const roadLength = this.WORLD_HALF * 2;

    const makeRoadMat = () => {
      const m = new THREE.MeshStandardMaterial({ map: roadTex.clone(), roughness: 0.86, metalness: 0.06 });
      m.map!.wrapS = THREE.RepeatWrapping;
      m.map!.wrapT = THREE.RepeatWrapping;
      m.map!.repeat.set(1, 34);
      m.map!.needsUpdate = true;
      return m;
    };

    const matNS = makeRoadMat();
    const matEW = makeRoadMat();

    const roadGeoNS = new THREE.PlaneGeometry(this.ROAD_WIDTH, roadLength);
    roadGeoNS.rotateX(-Math.PI / 2);
    for (const x of this.ROAD_LINES) {
      const road = new THREE.Mesh(roadGeoNS, matNS);
      road.position.set(x, 0.0, 0);
      road.receiveShadow = true;
      this.root.add(road);
    }

    const roadGeoEW = new THREE.PlaneGeometry(this.ROAD_WIDTH, roadLength);
    roadGeoEW.rotateX(-Math.PI / 2);
    roadGeoEW.rotateY(Math.PI / 2);
    for (const z of this.ROAD_LINES) {
      const road = new THREE.Mesh(roadGeoEW, matEW);
      road.position.set(0, 0.006, z);
      road.receiveShadow = true;
      this.root.add(road);
    }

    const crossGeo = new THREE.PlaneGeometry(this.ROAD_WIDTH + 0.4, this.ROAD_WIDTH + 0.4);
    crossGeo.rotateX(-Math.PI / 2);
    const intersections = new THREE.InstancedMesh(
      crossGeo,
      new THREE.MeshStandardMaterial({ color: 0x262a31, roughness: 0.88, metalness: 0.06 }),
      this.ROAD_LINES.length * this.ROAD_LINES.length
    );
    intersections.receiveShadow = true;
    const dummy = new THREE.Object3D();
    let idx = 0;
    for (const x of this.ROAD_LINES) {
      for (const z of this.ROAD_LINES) {
        dummy.position.set(x, 0.012, z);
        dummy.updateMatrix();
        intersections.setMatrixAt(idx++, dummy.matrix);
      }
    }
    intersections.instanceMatrix.needsUpdate = true;
    this.root.add(intersections);
  }

  private createRoadTexture(): THREE.CanvasTexture {
    const canvas = document.createElement('canvas');
    canvas.width = 512;
    canvas.height = 512;
    const ctx = canvas.getContext('2d')!;
    ctx.fillStyle = '#252930';
    ctx.fillRect(0, 0, 512, 512);

    for (let i = 0; i < 4500; i++) {
      const v = 30 + Math.floor(Math.random() * 24);
      ctx.fillStyle = `rgb(${v},${v + 2},${v + 5})`;
      ctx.fillRect(Math.random() * 512, Math.random() * 512, 2, 2);
    }

    ctx.fillStyle = '#cfd6e0';
    ctx.fillRect(18, 0, 7, 512);
    ctx.fillRect(487, 0, 7, 512);

    ctx.fillStyle = '#e6b83c';
    ctx.fillRect(247, 0, 6, 512);
    ctx.fillRect(259, 0, 6, 512);

    ctx.fillStyle = 'rgba(220, 226, 236, 0.82)';
    for (let y = 24; y < 512; y += 128) {
      ctx.fillRect(132, y, 5, 64);
      ctx.fillRect(375, y, 5, 64);
    }

    const tex = new THREE.CanvasTexture(canvas);
    tex.colorSpace = THREE.SRGBColorSpace;
    tex.anisotropy = 4;
    return tex;
  }

  private buildBlocksAndBuildings(): void {
    let seed = 133742;
    const rand = (): number => {
      seed = (seed * 1664525 + 1013904223) >>> 0;
      return seed / 4294967296;
    };

    const blockSize = this.GRID_STEP - this.ROAD_WIDTH - this.SIDEWALK_WIDTH * 2;
    const blockCenters: number[] = [];
    for (let i = 0; i < this.ROAD_LINES.length - 1; i++) {
      blockCenters.push((this.ROAD_LINES[i] + this.ROAD_LINES[i + 1]) * 0.5);
    }

    const curbGeo = new THREE.BoxGeometry(
      blockSize + this.SIDEWALK_WIDTH * 2,
      0.16,
      blockSize + this.SIDEWALK_WIDTH * 2
    );
    const curbs = new THREE.InstancedMesh(
      curbGeo,
      new THREE.MeshStandardMaterial({ color: 0x4c525e, roughness: 0.9, metalness: 0.05 }),
      blockCenters.length * blockCenters.length
    );
    curbs.receiveShadow = true;

    const buildingTransforms: Array<{
      x: number; y: number; z: number; sx: number; sy: number; sz: number;
      color: THREE.Color; hasNeon: boolean;
    }> = [];

    const palette = [0x3b4454, 0x4b5563, 0x2f3747, 0x565e6b, 0x384354, 0x625a55];
    const dummy = new THREE.Object3D();
    let curbIdx = 0;

    for (const bx of blockCenters) {
      for (const bz of blockCenters) {
        dummy.position.set(bx, 0.06, bz);
        dummy.scale.set(1, 1, 1);
        dummy.updateMatrix();
        curbs.setMatrixAt(curbIdx++, dummy.matrix);

        const cell = blockSize / 2;
        for (let ix = 0; ix < 2; ix++) {
          for (let iz = 0; iz < 2; iz++) {
            const cx = bx - blockSize * 0.5 + (ix + 0.5) * cell;
            const cz = bz - blockSize * 0.5 + (iz + 0.5) * cell;
            const margin = 5 + rand() * 4;
            const sx = cell - margin * 2;
            const sz = cell - margin * 2;
            const distFromCenter = Math.hypot(cx, cz) / this.WORLD_HALF;
            const sy = 12 + rand() * (distFromCenter < 0.45 ? 64 : 34);

            buildingTransforms.push({
              x: cx, y: sy * 0.5 + 0.14, z: cz, sx, sy, sz,
              color: new THREE.Color(palette[Math.floor(rand() * palette.length)]),
              hasNeon: sy > 28 && rand() > 0.45
            });

            this.colliders.push({
              minX: cx - sx * 0.5, maxX: cx + sx * 0.5,
              minZ: cz - sz * 0.5, maxZ: cz + sz * 0.5
            });
          }
        }
      }
    }

    curbs.instanceMatrix.needsUpdate = true;
    this.root.add(curbs);

    const bGeo = new THREE.BoxGeometry(1, 1, 1);
    const buildings = new THREE.InstancedMesh(
      bGeo,
      new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 0.78, metalness: 0.18 }),
      buildingTransforms.length
    );
    buildings.castShadow = true;
    buildings.receiveShadow = true;

    const winTex = this.createWindowTexture();
    this.windowMat = new THREE.MeshStandardMaterial({
      color: 0x2a3647,
      emissive: new THREE.Color(0xffd28a),
      emissiveMap: winTex,
      emissiveIntensity: 0.04,
      roughness: 0.25,
      metalness: 0.65,
      alphaMap: winTex,
      alphaTest: 0.5
    });
    const windows = new THREE.InstancedMesh(bGeo, this.windowMat, buildingTransforms.length);

    // Раздельные InstancedMesh для цианового и розового неона (emissive корректно светится в Bloom)
    const neonBuildings = buildingTransforms.filter((b) => b.hasNeon);
    const cyanList = neonBuildings.filter((_, idx) => idx % 2 === 0);
    const pinkList = neonBuildings.filter((_, idx) => idx % 2 === 1);

    this.neonCyanMat = new THREE.MeshStandardMaterial({
      color: 0x00e5ff, emissive: new THREE.Color(0x00e5ff), emissiveIntensity: 0.12, roughness: 0.2
    });
    this.neonPinkMat = new THREE.MeshStandardMaterial({
      color: 0xff2a85, emissive: new THREE.Color(0xff2a85), emissiveIntensity: 0.12, roughness: 0.2
    });

    const cyanMesh = new THREE.InstancedMesh(bGeo, this.neonCyanMat, Math.max(1, cyanList.length));
    const pinkMesh = new THREE.InstancedMesh(bGeo, this.neonPinkMat, Math.max(1, pinkList.length));

    buildingTransforms.forEach((b, i) => {
      dummy.position.set(b.x, b.y, b.z);
      dummy.scale.set(b.sx, b.sy, b.sz);
      dummy.rotation.set(0, 0, 0);
      dummy.updateMatrix();
      buildings.setMatrixAt(i, dummy.matrix);
      buildings.setColorAt(i, b.color);

      dummy.scale.set(b.sx + 0.08, b.sy * 0.92, b.sz + 0.08);
      dummy.updateMatrix();
      windows.setMatrixAt(i, dummy.matrix);
    });

    cyanList.forEach((b, i) => {
      dummy.position.set(b.x, b.sy + 0.35, b.z);
      dummy.scale.set(b.sx * 0.96, 0.38, b.sz * 0.96);
      dummy.rotation.set(0, 0, 0);
      dummy.updateMatrix();
      cyanMesh.setMatrixAt(i, dummy.matrix);
    });
    pinkList.forEach((b, i) => {
      dummy.position.set(b.x, b.sy + 0.35, b.z);
      dummy.scale.set(b.sx * 0.96, 0.38, b.sz * 0.96);
      dummy.rotation.set(0, 0, 0);
      dummy.updateMatrix();
      pinkMesh.setMatrixAt(i, dummy.matrix);
    });

    buildings.instanceMatrix.needsUpdate = true;
    if (buildings.instanceColor) buildings.instanceColor.needsUpdate = true;
    windows.instanceMatrix.needsUpdate = true;
    cyanMesh.instanceMatrix.needsUpdate = true;
    pinkMesh.instanceMatrix.needsUpdate = true;

    this.root.add(buildings, windows, cyanMesh, pinkMesh);
  }

  private createWindowTexture(): THREE.CanvasTexture {
    const canvas = document.createElement('canvas');
    canvas.width = 512;
    canvas.height = 512;
    const ctx = canvas.getContext('2d')!;
    ctx.fillStyle = '#000000';
    ctx.fillRect(0, 0, 512, 512);

    const cols = 16;
    const rows = 32;
    const cw = 512 / cols;
    const ch = 512 / rows;

    let s = 98765;
    const rnd = () => {
      s = (s * 1664525 + 1013904223) >>> 0;
      return s / 4294967296;
    };

    for (let r = 0; r < rows; r++) {
      for (let c = 0; c < cols; c++) {
        if (rnd() > 0.42) {
          const b = 165 + Math.floor(rnd() * 90);
          ctx.fillStyle = `rgb(${b},${b},${b})`;
          ctx.fillRect(c * cw + 4, r * ch + 3, cw - 8, ch - 6);
        }
      }
    }

    const tex = new THREE.CanvasTexture(canvas);
    tex.wrapS = THREE.RepeatWrapping;
    tex.wrapT = THREE.RepeatWrapping;
    return tex;
  }

  private buildStreetLamps(): void {
    const lampPositions: Array<{ x: number; z: number; rotY: number }> = [];
    const offset = this.ROAD_WIDTH * 0.5 + 1.3;

    for (const roadPos of this.ROAD_LINES) {
      for (let t = -260; t <= 260; t += 40) {
        if (this.ROAD_LINES.some((r) => Math.abs(t - r) < 16)) continue;
        lampPositions.push({ x: roadPos + offset, z: t, rotY: Math.PI });
        lampPositions.push({ x: roadPos - offset, z: t, rotY: 0 });
      }
    }

    const poles = new THREE.InstancedMesh(
      new THREE.CylinderGeometry(0.11, 0.15, 7.6, 6),
      new THREE.MeshStandardMaterial({ color: 0x2c323d, roughness: 0.6, metalness: 0.7 }),
      lampPositions.length
    );

    this.lampHeadMat = new THREE.MeshStandardMaterial({
      color: 0xffe4b5, emissive: new THREE.Color(0xffc978), emissiveIntensity: 0.15, roughness: 0.2
    });
    const heads = new THREE.InstancedMesh(
      new THREE.BoxGeometry(0.9, 0.18, 0.42),
      this.lampHeadMat,
      lampPositions.length
    );

    const dummy = new THREE.Object3D();
    lampPositions.forEach((p, i) => {
      dummy.position.set(p.x, 3.8, p.z);
      dummy.rotation.set(0, p.rotY, 0);
      dummy.scale.set(1, 1, 1);
      dummy.updateMatrix();
      poles.setMatrixAt(i, dummy.matrix);

      dummy.position.set(p.x + (p.rotY === 0 ? 0.55 : -0.55), 7.55, p.z);
      dummy.updateMatrix();
      heads.setMatrixAt(i, dummy.matrix);
    });

    poles.instanceMatrix.needsUpdate = true;
    heads.instanceMatrix.needsUpdate = true;
    this.root.add(poles, heads);
  }

  private buildPerimeterWalls(): void {
    const wallMat = new THREE.MeshStandardMaterial({ color: 0x5c6473, roughness: 0.7, metalness: 0.35 });
    const length = this.WORLD_HALF * 2;
    const ns = new THREE.BoxGeometry(length, 1.4, 1.2);
    const ew = new THREE.BoxGeometry(1.2, 1.4, length);

    for (const w of [
      { geo: ns, x: 0, z: this.WORLD_HALF },
      { geo: ns, x: 0, z: -this.WORLD_HALF },
      { geo: ew, x: this.WORLD_HALF, z: 0 },
      { geo: ew, x: -this.WORLD_HALF, z: 0 }
    ]) {
      const mesh = new THREE.Mesh(w.geo, wallMat);
      mesh.position.set(w.x, 0.7, w.z);
      mesh.receiveShadow = true;
      this.root.add(mesh);
    }
  }

  public setNightMode(isNight: boolean): void {
    this.windowMat.emissiveIntensity = isNight ? 1.55 : 0.04;
    this.lampHeadMat.emissiveIntensity = isNight ? 3.4 : 0.1;
    this.neonCyanMat.emissiveIntensity = isNight ? 2.5 : 0.12;
    this.neonPinkMat.emissiveIntensity = isNight ? 2.5 : 0.12;
  }

  public resolveCollision(x: number, z: number, vx: number, vz: number, radius: number): CollisionResult {
    let rx = x, rz = z, rvx = vx, rvz = vz, hitSpeed = 0;
    const limit = this.WORLD_HALF - radius - 1.0;

    if (rx > limit) { hitSpeed = Math.max(hitSpeed, Math.abs(rvx)); rx = limit; if (rvx > 0) rvx = -rvx * 0.22; rvz *= 0.85; }
    else if (rx < -limit) { hitSpeed = Math.max(hitSpeed, Math.abs(rvx)); rx = -limit; if (rvx < 0) rvx = -rvx * 0.22; rvz *= 0.85; }

    if (rz > limit) { hitSpeed = Math.max(hitSpeed, Math.abs(rvz)); rz = limit; if (rvz > 0) rvz = -rvz * 0.22; rvx *= 0.85; }
    else if (rz < -limit) { hitSpeed = Math.max(hitSpeed, Math.abs(rvz)); rz = -limit; if (rvz < 0) rvz = -rvz * 0.22; rvx *= 0.85; }

    for (const c of this.colliders) {
      const closestX = Math.max(c.minX, Math.min(rx, c.maxX));
      const closestZ = Math.max(c.minZ, Math.min(rz, c.maxZ));
      const dx = rx - closestX;
      const dz = rz - closestZ;
      const distSq = dx * dx + dz * dz;

      if (distSq < radius * radius) {
        let nx = 0, nz = 0, penetration = 0;
        if (distSq > 1e-6) {
          const dist = Math.sqrt(distSq);
          nx = dx / dist; nz = dz / dist; penetration = radius - dist;
        } else {
          const dL = Math.abs(rx - c.minX), dR = Math.abs(c.maxX - rx);
          const dB = Math.abs(rz - c.minZ), dT = Math.abs(c.maxZ - rz);
          const minD = Math.min(dL, dR, dB, dT);
          if (minD === dL) { nx = -1; penetration = dL + radius; }
          else if (minD === dR) { nx = 1; penetration = dR + radius; }
          else if (minD === dB) { nz = -1; penetration = dB + radius; }
          else { nz = 1; penetration = dT + radius; }
        }
        rx += nx * penetration;
        rz += nz * penetration;

        const vn = rvx * nx + rvz * nz;
        if (vn < 0) {
          hitSpeed = Math.max(hitSpeed, -vn);
          rvx = (rvx - nx * vn * 1.25) * 0.86;
          rvz = (rvz - nz * vn * 1.25) * 0.86;
        }
      }
    }

    return { x: rx, z: rz, vx: rvx, vz: rvz, hitSpeed };
  }

  public findNearestRoadAnchor(x: number, z: number): RoadAnchor {
    const cx = Math.max(-270, Math.min(270, x));
    const cz = Math.max(-270, Math.min(270, z));

    let bestX = this.ROAD_LINES[0], minDx = Infinity;
    for (const rx of this.ROAD_LINES) {
      const d = Math.abs(cx - rx);
      if (d < minDx) { minDx = d; bestX = rx; }
    }
    let bestZ = this.ROAD_LINES[0], minDz = Infinity;
    for (const rz of this.ROAD_LINES) {
      const d = Math.abs(cz - rz);
      if (d < minDz) { minDz = d; bestZ = rz; }
    }

    return minDx <= minDz
      ? { x: bestX - 4.2, z: cz, heading: 0 }
      : { x: cx, z: bestZ + 4.2, heading: Math.PI / 2 };
  }
}
EOF

cat > src/world/EnvironmentManager.ts << 'EOF'
import * as THREE from 'three';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';
import { EffectComposer } from 'three/examples/jsm/postprocessing/EffectComposer.js';
import { OutputPass } from 'three/examples/jsm/postprocessing/OutputPass.js';
import { RenderPass } from 'three/examples/jsm/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/examples/jsm/postprocessing/UnrealBloomPass.js';
import { TimeMode } from '../types';

export class EnvironmentManager {
  public readonly sunLight: THREE.DirectionalLight;
  public readonly composer: EffectComposer;
  public readonly bloomPass: UnrealBloomPass;

  private readonly renderer: THREE.WebGLRenderer;
  private readonly scene: THREE.Scene;
  private readonly camera: THREE.PerspectiveCamera;
  private readonly hemiLight: THREE.HemisphereLight;
  private readonly fog = new THREE.Fog(0xb9d7f5, 260, 580);

  private readonly skyUniforms: {
    uTopColor: { value: THREE.Color };
    uHorizonColor: { value: THREE.Color };
    uSunDir: { value: THREE.Vector3 };
    uSunColor: { value: THREE.Color };
    uStarIntensity: { value: number };
  };
  private readonly skyDome: THREE.Mesh;

  private readonly pmremEnvTexture: THREE.Texture;
  private reflectionsEnabled = true;
  private timeMode: TimeMode = 'day';
  private drawDistance = 620;
  private readonly sunOffset = new THREE.Vector3(65, 95, 45);

  constructor(
    renderer: THREE.WebGLRenderer,
    scene: THREE.Scene,
    camera: THREE.PerspectiveCamera,
    initialMode: TimeMode
  ) {
    this.renderer = renderer;
    this.scene = scene;
    this.camera = camera;

    this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
    this.renderer.toneMappingExposure = 1.0;
    this.scene.fog = this.fog;

    const pmrem = new THREE.PMREMGenerator(renderer);
    this.pmremEnvTexture = pmrem.fromScene(new RoomEnvironment(), 0.04).texture;
    pmrem.dispose();

    this.hemiLight = new THREE.HemisphereLight(0xaad4ff, 0x3b4048, 0.75);
    this.scene.add(this.hemiLight);

    this.sunLight = new THREE.DirectionalLight(0xfff6e5, 2.3);
    this.sunLight.position.copy(this.sunOffset);
    this.sunLight.castShadow = true;
    this.sunLight.shadow.bias = -0.0005;
    this.sunLight.shadow.normalBias = 0.03;

    const r = 46;
    this.sunLight.shadow.camera.left = -r;
    this.sunLight.shadow.camera.right = r;
    this.sunLight.shadow.camera.top = r;
    this.sunLight.shadow.camera.bottom = -r;
    this.sunLight.shadow.camera.near = 10;
    this.sunLight.shadow.camera.far = 220;

    this.scene.add(this.sunLight, this.sunLight.target);

    this.skyUniforms = {
      uTopColor: { value: new THREE.Color(0x2867c7) },
      uHorizonColor: { value: new THREE.Color(0xbcd8f6) },
      uSunDir: { value: this.sunOffset.clone().normalize() },
      uSunColor: { value: new THREE.Color(0xfff1cf) },
      uStarIntensity: { value: 0.0 }
    };

    const skyMat = new THREE.ShaderMaterial({
      uniforms: this.skyUniforms,
      side: THREE.BackSide,
      depthWrite: false,
      fog: false,
      vertexShader: `
        varying vec3 vWorldDir;
        void main() {
          vWorldDir = normalize(position);
          gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
        }
      `,
      fragmentShader: `
        uniform vec3 uTopColor;
        uniform vec3 uHorizonColor;
        uniform vec3 uSunDir;
        uniform vec3 uSunColor;
        uniform float uStarIntensity;
        varying vec3 vWorldDir;

        float hash(vec3 p) {
          p = fract(p * 0.3183099 + 0.1);
          p *= 17.0;
          return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
        }

        void main() {
          vec3 dir = normalize(vWorldDir);
          float h = clamp(dir.y, 0.0, 1.0);
          vec3 col = mix(uHorizonColor, uTopColor, pow(h, 0.55));
          float sunDot = max(dot(dir, normalize(uSunDir)), 0.0);
          col += uSunColor * pow(sunDot, 16.0) * 0.32;
          col += uSunColor * smoothstep(0.997, 0.9992, sunDot) * 1.4;
          if (uStarIntensity > 0.01 && h > 0.08) {
            float star = step(0.9965, hash(floor(dir * 260.0))) * uStarIntensity * smoothstep(0.08, 0.35, h);
            col += vec3(0.85, 0.92, 1.0) * star;
          }
          gl_FragColor = vec4(col, 1.0);
        }
      `
    });

    this.skyDome = new THREE.Mesh(new THREE.SphereGeometry(280, 24, 16), skyMat);
    this.skyDome.frustumCulled = false;
    this.scene.add(this.skyDome);

    const size = new THREE.Vector2();
    this.renderer.getSize(size);
    this.composer = new EffectComposer(this.renderer);
    this.composer.addPass(new RenderPass(this.scene, this.camera));
    this.bloomPass = new UnrealBloomPass(
      new THREE.Vector2(Math.max(1, size.x), Math.max(1, size.y)),
      0.42, 0.55, 0.92
    );
    this.composer.addPass(this.bloomPass);
    this.composer.addPass(new OutputPass());

    this.setTimeMode(initialMode);
  }

  public getTimeMode(): TimeMode {
    return this.timeMode;
  }

  public setTimeMode(mode: TimeMode): void {
    this.timeMode = mode;
    if (mode === 'day') {
      this.sunOffset.set(70, 95, 45);
      this.sunLight.color.set(0xfff5e4);
      this.sunLight.intensity = 2.4;
      this.hemiLight.color.set(0x9ec9ff);
      this.hemiLight.groundColor.set(0x464b54);
      this.hemiLight.intensity = 0.85;
      this.skyUniforms.uTopColor.value.set(0x2160c4);
      this.skyUniforms.uHorizonColor.value.set(0xb9d7f5);
      this.skyUniforms.uSunColor.value.set(0xfff2cc);
      this.skyUniforms.uStarIntensity.value = 0.0;
      this.renderer.toneMappingExposure = 1.0;
      this.scene.environmentIntensity = 0.85;
      this.fog.color.set(0xb9d7f5);
    } else {
      this.sunOffset.set(-60, 72, -55);
      this.sunLight.color.set(0x7aa4e8);
      this.sunLight.intensity = 0.52;
      this.hemiLight.color.set(0x223254);
      this.hemiLight.groundColor.set(0x0c101a);
      this.hemiLight.intensity = 0.45;
      this.skyUniforms.uTopColor.value.set(0x050814);
      this.skyUniforms.uHorizonColor.value.set(0x131d36);
      this.skyUniforms.uSunColor.value.set(0xd8e6ff);
      this.skyUniforms.uStarIntensity.value = 1.0;
      this.renderer.toneMappingExposure = 1.12;
      this.scene.environmentIntensity = 0.35;
      this.fog.color.set(0x10182b);
    }

    this.skyUniforms.uSunDir.value.copy(this.sunOffset).normalize();
    this.syncFogToDrawDistance(this.drawDistance);
    this.setReflectionsEnabled(this.reflectionsEnabled);
  }

  public setReflectionsEnabled(enabled: boolean): void {
    this.reflectionsEnabled = enabled;
    this.scene.environment = enabled ? this.pmremEnvTexture : null;
  }

  public syncFogToDrawDistance(drawDistance: number): void {
    this.drawDistance = drawDistance;
    this.fog.near = drawDistance * (this.timeMode === 'day' ? 0.42 : 0.35);
    this.fog.far = drawDistance * 0.94;
    this.skyDome.scale.setScalar((drawDistance * 0.78) / 280);
  }

  public update(focusX: number, focusZ: number): void {
    this.skyDome.position.copy(this.camera.position);
    const sx = Math.round(focusX), sz = Math.round(focusZ);
    this.sunLight.target.position.set(sx, 0, sz);
    this.sunLight.position.set(sx + this.sunOffset.x, this.sunOffset.y, sz + this.sunOffset.z);
  }

  public render(useBloom: boolean): void {
    if (useBloom && this.bloomPass.enabled) this.composer.render();
    else this.renderer.render(this.scene, this.camera);
  }
}
EOF

cat > src/camera/CameraController.ts << 'EOF'
import * as THREE from 'three';
import { CameraMode, DriveCameraMode, VehicleState } from '../types';
import { VehicleVisual } from '../visuals/interfaces';

export class CameraController {
  private readonly camera: THREE.PerspectiveCamera;
  private mode: CameraMode = 'chase';
  private driveMode: DriveCameraMode = 'chase';

  private readonly currentPos = new THREE.Vector3(0, 3, -7);
  private readonly currentLookAt = new THREE.Vector3(0, 1, 0);
  private smoothedHeading = 0;

  private garageAngle = 0.65;
  private garagePitch = 0.24;
  private garageDistance = 6.2;
  private isDraggingOrbit = false;
  private lastPointerX = 0;
  private lastPointerY = 0;

  private readonly tmpVec = new THREE.Vector3();
  private readonly tmpTarget = new THREE.Vector3();

  constructor(camera: THREE.PerspectiveCamera, initialDriveMode: DriveCameraMode) {
    this.camera = camera;
    this.driveMode = initialDriveMode;
    this.mode = initialDriveMode;
  }

  public attachOrbitControls(canvas: HTMLCanvasElement): void {
    canvas.addEventListener('pointerdown', (e) => {
      if (this.mode !== 'garage') return;
      this.isDraggingOrbit = true;
      this.lastPointerX = e.clientX;
      this.lastPointerY = e.clientY;
    });
    window.addEventListener('pointermove', (e) => {
      if (!this.isDraggingOrbit || this.mode !== 'garage') return;
      const dx = e.clientX - this.lastPointerX;
      const dy = e.clientY - this.lastPointerY;
      this.lastPointerX = e.clientX;
      this.lastPointerY = e.clientY;
      this.garageAngle -= dx * 0.008;
      this.garagePitch = THREE.MathUtils.clamp(this.garagePitch + dy * 0.005, 0.1, 0.65);
    });
    const endDrag = () => { this.isDraggingOrbit = false; };
    window.addEventListener('pointerup', endDrag);
    window.addEventListener('pointercancel', endDrag);
  }

  public toggleDriveMode(): DriveCameraMode {
    this.driveMode = this.driveMode === 'chase' ? 'hood' : 'chase';
    if (this.mode !== 'garage') this.mode = this.driveMode;
    return this.driveMode;
  }

  public setGarageMode(enabled: boolean): void {
    this.mode = enabled ? 'garage' : this.driveMode;
    if (enabled) { this.garageAngle = 0.68; this.garagePitch = 0.23; }
  }

  public snapToVehicle(state: VehicleState): void {
    this.smoothedHeading = state.heading;
    const sinH = Math.sin(state.heading), cosH = Math.cos(state.heading);
    this.currentPos.set(state.x - sinH * 6.8, state.y + 2.35, state.z - cosH * 6.8);
    this.currentLookAt.set(state.x + sinH * 4.0, state.y + 1.0, state.z + cosH * 4.0);
    this.camera.position.copy(this.currentPos);
    this.camera.lookAt(this.currentLookAt);
  }

  public update(dt: number, state: VehicleState, visual: VehicleVisual): void {
    const h = Math.min(dt, 0.05);

    if (this.mode === 'garage') {
      if (!this.isDraggingOrbit) this.garageAngle += 0.22 * h;
      const worldAngle = state.heading + this.garageAngle;
      const horiz = Math.cos(this.garagePitch) * this.garageDistance;
      const vert = Math.sin(this.garagePitch) * this.garageDistance;
      this.currentPos.lerp(
        this.tmpVec.set(state.x + Math.sin(worldAngle) * horiz, state.y + 0.85 + vert, state.z + Math.cos(worldAngle) * horiz),
        Math.min(1, 8 * h)
      );
      this.currentLookAt.lerp(this.tmpTarget.set(state.x, state.y + 0.72, state.z), Math.min(1, 10 * h));
      this.setFovSmooth(50, h);
      this.camera.position.copy(this.currentPos);
      this.camera.lookAt(this.currentLookAt);
      return;
    }

    if (this.mode === 'hood') {
      const localAnchor = visual.getHoodCameraLocalPosition();
      visual.root.updateMatrixWorld();
      const worldAnchor = localAnchor.applyMatrix4(visual.root.matrixWorld);
      const sinH = Math.sin(state.heading), cosH = Math.cos(state.heading);
      this.camera.position.copy(worldAnchor);
      this.camera.lookAt(worldAnchor.x + sinH * 28, worldAnchor.y - 0.15 - state.pitch * 4, worldAnchor.z + cosH * 28);
      this.setFovSmooth(64 + Math.min(1, state.speedKmh / 240) * 11, h);
      return;
    }

    let targetHeading = state.heading;
    if (state.speedMs > 5) {
      const velHeading = Math.atan2(state.vx, state.vz);
      targetHeading = lerpAngle(state.heading, velHeading, state.isDrifting ? 0.35 : 0.15);
    }
    this.smoothedHeading = lerpAngle(this.smoothedHeading, targetHeading, Math.min(1, 6.2 * h));

    const speedNorm = Math.min(1, state.speedKmh / 240);
    const dist = 6.5 + speedNorm * 1.35;
    const height = 2.25 + speedNorm * 0.25;
    const sinH = Math.sin(this.smoothedHeading), cosH = Math.cos(this.smoothedHeading);

    this.currentPos.lerp(
      this.tmpVec.set(state.x - sinH * dist, Math.max(1.2, state.y + height), state.z - cosH * dist),
      Math.min(1, 10.5 * h)
    );
    this.currentLookAt.lerp(
      this.tmpTarget.set(state.x + Math.sin(state.heading) * 4.5, state.y + 1.05, state.z + Math.cos(state.heading) * 4.5),
      Math.min(1, 13 * h)
    );
    this.setFovSmooth(60 + speedNorm * 13, h);
    this.camera.position.copy(this.currentPos);
    this.camera.lookAt(this.currentLookAt);
  }

  private setFovSmooth(targetFov: number, dt: number): void {
    if (Math.abs(this.camera.fov - targetFov) > 0.05) {
      this.camera.fov += (targetFov - this.camera.fov) * Math.min(1, 7 * dt);
      this.camera.updateProjectionMatrix();
    }
  }
}

function lerpAngle(a: number, b: number, t: number): number {
  let diff = ((b - a + Math.PI) % (Math.PI * 2)) - Math.PI;
  if (diff < -Math.PI) diff += Math.PI * 2;
  return a + diff * t;
}
EOF

cat > src/input/TouchInputManager.ts << 'EOF'
import { InputState } from '../types';

export type TouchControlName = 'left' | 'right' | 'throttle' | 'brake' | 'handbrake';

export interface InputActionCallbacks {
  onFirstInteraction?: () => void;
  onToggleCamera?: () => void;
  onToggleTime?: () => void;
  onResetVehicle?: () => void;
}

export class TouchInputManager {
  private readonly callbacks: InputActionCallbacks;
  private readonly keysDown = new Set<string>();
  private readonly touchPointers = new Map<number, TouchControlName>();
  private readonly boundElements = new Map<TouchControlName, HTMLElement>();

  private steerPointerId: number | null = null;
  private analogSteer = 0;
  private steerTrackEl: HTMLElement | null = null;
  private steerThumbEl: HTMLElement | null = null;

  private interacted = false;
  private enabled = true;

  constructor(callbacks: InputActionCallbacks = {}) {
    this.callbacks = callbacks;
    this.bindKeyboard();
  }

  public setEnabled(enabled: boolean): void {
    this.enabled = enabled;
    if (!enabled) this.clearAllTouch();
  }

  public bindSteerAxis(trackEl: HTMLElement, thumbEl?: HTMLElement): void {
    this.steerTrackEl = trackEl;
    this.steerThumbEl = thumbEl ?? null;

    const updateFromClientX = (clientX: number) => {
      const rect = trackEl.getBoundingClientRect();
      if (rect.width <= 1) return;
      const clamped = Math.max(-1, Math.min(1, ((clientX - rect.left) / rect.width) * 2 - 1));
      this.analogSteer = Math.abs(clamped) < 0.06 ? 0 : clamped;
      this.renderSteerThumb();
    };

    trackEl.addEventListener('pointerdown', (e) => {
      e.preventDefault();
      this.notifyFirstInteraction();
      if (!this.enabled) return;
      this.steerPointerId = e.pointerId;
      trackEl.classList.add('active');
      try { trackEl.setPointerCapture(e.pointerId); } catch {}
      updateFromClientX(e.clientX);
    }, { passive: false });

    trackEl.addEventListener('pointermove', (e) => {
      if (e.pointerId !== this.steerPointerId) return;
      e.preventDefault();
      updateFromClientX(e.clientX);
    }, { passive: false });

    const onUp = (e: PointerEvent) => {
      if (e.pointerId !== this.steerPointerId) return;
      this.steerPointerId = null;
      this.analogSteer = 0;
      trackEl.classList.remove('active');
      this.renderSteerThumb();
    };
    trackEl.addEventListener('pointerup', onUp);
    trackEl.addEventListener('pointercancel', onUp);
    trackEl.addEventListener('lostpointercapture', onUp);
    trackEl.addEventListener('contextmenu', (e) => e.preventDefault());
  }

  private renderSteerThumb(): void {
    if (this.steerThumbEl) this.steerThumbEl.style.left = `${50 + this.analogSteer * 38}%`;
  }

  public bindTouchButton(control: TouchControlName, element: HTMLElement): void {
    this.boundElements.set(control, element);

    element.addEventListener('pointerdown', (e) => {
      e.preventDefault();
      this.notifyFirstInteraction();
      if (!this.enabled) return;
      this.touchPointers.set(e.pointerId, control);
      element.classList.add('active');
      try { element.setPointerCapture(e.pointerId); } catch {}
    }, { passive: false });

    const onUp = (e: PointerEvent) => {
      if (this.touchPointers.get(e.pointerId) === control) this.touchPointers.delete(e.pointerId);
      this.syncElementActiveState(control);
    };
    element.addEventListener('pointerup', onUp);
    element.addEventListener('pointercancel', onUp);
    element.addEventListener('lostpointercapture', onUp);
    element.addEventListener('contextmenu', (e) => e.preventDefault());
  }

  private bindKeyboard(): void {
    window.addEventListener('keydown', (e) => {
      this.notifyFirstInteraction();
      if (['Space', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight'].includes(e.code)) e.preventDefault();
      if (e.repeat) return;
      this.keysDown.add(e.code);
      if (!this.enabled) return;
      if (e.code === 'KeyC') this.callbacks.onToggleCamera?.();
      else if (e.code === 'KeyN') this.callbacks.onToggleTime?.();
      else if (e.code === 'KeyR') this.callbacks.onResetVehicle?.();
    });
    window.addEventListener('keyup', (e) => this.keysDown.delete(e.code));
    window.addEventListener('blur', () => { this.keysDown.clear(); this.clearAllTouch(); });
  }

  private notifyFirstInteraction(): void {
    if (!this.interacted) {
      this.interacted = true;
      this.callbacks.onFirstInteraction?.();
    }
  }

  private clearAllTouch(): void {
    this.touchPointers.clear();
    for (const el of this.boundElements.values()) el.classList.remove('active');
    this.steerPointerId = null;
    this.analogSteer = 0;
    this.steerTrackEl?.classList.remove('active');
    this.renderSteerThumb();
  }

  private syncElementActiveState(control: TouchControlName): void {
    const el = this.boundElements.get(control);
    if (!el) return;
    let held = false;
    for (const active of this.touchPointers.values()) if (active === control) { held = true; break; }
    el.classList.toggle('active', held);
  }

  private isTouchHeld(control: TouchControlName): boolean {
    for (const active of this.touchPointers.values()) if (active === control) return true;
    return false;
  }

  public getInputState(): InputState {
    if (!this.enabled) return { throttle: 0, brake: 0, steer: 0, handbrake: false };

    const left = this.isTouchHeld('left') || this.keysDown.has('KeyA') || this.keysDown.has('ArrowLeft');
    const right = this.isTouchHeld('right') || this.keysDown.has('KeyD') || this.keysDown.has('ArrowRight');
    const throttle = this.isTouchHeld('throttle') || this.keysDown.has('KeyW') || this.keysDown.has('ArrowUp');
    const brake = this.isTouchHeld('brake') || this.keysDown.has('KeyS') || this.keysDown.has('ArrowDown');
    const handbrake = this.isTouchHeld('handbrake') || this.keysDown.has('Space');

    const digitalSteer = (right ? 1 : 0) - (left ? 1 : 0);
    return {
      throttle: throttle ? 1 : 0,
      brake: brake ? 1 : 0,
      steer: this.steerPointerId !== null ? this.analogSteer : digitalSteer,
      handbrake
    };
  }
}
EOF

cat > src/ui/HUD.ts << 'EOF'
import { QUALITY_PRESETS } from '../config/quality';
import { TouchInputManager } from '../input/TouchInputManager';
import { DriveCameraMode, QualityLevel, TimeMode, VehicleState } from '../types';

export interface HUDCallbacks {
  onToggleTime: () => void;
  onResetVehicle: () => void;
  onToggleCamera: () => void;
  onOpenGarage: () => void;
  onOpenSettings: () => void;
}

export class HUD {
  private readonly root: HTMLDivElement;
  private readonly toastEl: HTMLDivElement;
  private readonly carNameEl: HTMLElement;
  private readonly fpsValueEl: HTMLElement;
  private readonly qualityBadgeEl: HTMLElement;
  private readonly speedValueEl: HTMLElement;
  private readonly gearValueEl: HTMLElement;
  private readonly rpmFillEl: HTMLElement;
  private readonly driftBadgeEl: HTMLElement;
  private readonly timeBtn: HTMLButtonElement;
  private readonly cameraBtn: HTMLButtonElement;
  private toastTimer: number | null = null;

  constructor(container: HTMLElement, input: TouchInputManager, callbacks: HUDCallbacks) {
    this.root = document.createElement('div');
    this.root.className = 'hud';
    this.root.innerHTML = `
      <div class="hud-top">
        <div class="hud-info-pill">
          <span class="car-title" data-role="car-name">Toyota Supra RZ (MK4)</span>
          <span class="divider"></span>
          <span class="fps-chip"><strong data-role="fps">60</strong> FPS</span>
          <span class="quality-chip" data-role="quality-badge">Высокие</span>
        </div>
        <div class="hud-actions">
          <button type="button" class="hud-btn" data-action="time">День</button>
          <button type="button" class="hud-btn" data-action="reset">Сброс</button>
          <button type="button" class="hud-btn" data-action="camera">3-е лицо</button>
          <button type="button" class="hud-btn hud-btn-accent" data-action="garage">Гараж</button>
          <button type="button" class="hud-btn" data-action="settings" aria-label="Настройки">⚙</button>
        </div>
      </div>
      <div class="hud-toast" data-role="toast"></div>
      <div class="hud-bottom">
        <div class="steer-zone">
          <div class="steer-slider" data-control="steer-axis" role="slider" aria-label="Руль">
            <span class="steer-arrow left">◀</span>
            <div class="steer-center-mark"></div>
            <div class="steer-thumb" data-role="steer-thumb"></div>
            <span class="steer-arrow right">▶</span>
          </div>
        </div>
        <div class="telemetry-cluster">
          <div class="drift-badge" data-role="drift">ДРИФТ</div>
          <div class="speed-row">
            <span class="gear-box" data-role="gear">1</span>
            <div class="speed-block">
              <span class="speed-val" data-role="speed">0</span>
              <span class="speed-unit">КМ/Ч</span>
            </div>
          </div>
          <div class="rpm-bar"><div class="rpm-fill" data-role="rpm-fill"></div></div>
        </div>
        <div class="pedals-zone">
          <button type="button" class="touch-pedal pedal-handbrake" data-control="handbrake"><span>РУЧНИК</span></button>
          <button type="button" class="touch-pedal pedal-brake" data-control="brake"><span>ТОРМОЗ</span></button>
          <button type="button" class="touch-pedal pedal-throttle" data-control="throttle"><span>ГАЗ</span></button>
        </div>
      </div>
      <div class="portrait-warning">
        <div class="portrait-card">
          <div class="portrait-icon">📱↻</div>
          <h2>Поверните iPhone горизонтально</h2>
          <p>Для удобного управления и полного обзора дорог игра рассчитана на альбомную ориентацию.</p>
        </div>
      </div>
    `;
    container.appendChild(this.root);

    this.carNameEl = this.root.querySelector('[data-role="car-name"]')!;
    this.fpsValueEl = this.root.querySelector('[data-role="fps"]')!;
    this.qualityBadgeEl = this.root.querySelector('[data-role="quality-badge"]')!;
    this.speedValueEl = this.root.querySelector('[data-role="speed"]')!;
    this.gearValueEl = this.root.querySelector('[data-role="gear"]')!;
    this.rpmFillEl = this.root.querySelector('[data-role="rpm-fill"]')!;
    this.driftBadgeEl = this.root.querySelector('[data-role="drift"]')!;
    this.toastEl = this.root.querySelector('[data-role="toast"]')!;
    this.timeBtn = this.root.querySelector('[data-action="time"]')!;
    this.cameraBtn = this.root.querySelector('[data-action="camera"]')!;

    this.timeBtn.addEventListener('click', callbacks.onToggleTime);
    this.root.querySelector('[data-action="reset"]')!.addEventListener('click', callbacks.onResetVehicle);
    this.cameraBtn.addEventListener('click', callbacks.onToggleCamera);
    this.root.querySelector('[data-action="garage"]')!.addEventListener('click', callbacks.onOpenGarage);
    this.root.querySelector('[data-action="settings"]')!.addEventListener('click', callbacks.onOpenSettings);

    input.bindSteerAxis(
      this.root.querySelector<HTMLElement>('[data-control="steer-axis"]')!,
      this.root.querySelector<HTMLElement>('[data-role="steer-thumb"]')!
    );
    input.bindTouchButton('handbrake', this.root.querySelector('[data-control="handbrake"]')!);
    input.bindTouchButton('brake', this.root.querySelector('[data-control="brake"]')!);
    input.bindTouchButton('throttle', this.root.querySelector('[data-control="throttle"]')!);
  }

  public setVisible(visible: boolean): void { this.root.classList.toggle('hidden', !visible); }
  public setCarName(name: string): void { this.carNameEl.textContent = name; }
  public setTimeMode(mode: TimeMode): void { this.timeBtn.textContent = mode === 'day' ? '☀ День' : '☾ Ночь'; }
  public setCameraMode(mode: DriveCameraMode): void { this.cameraBtn.textContent = mode === 'chase' ? '3-е лицо' : 'Капот'; }
  public setQualityLevel(level: QualityLevel): void { this.qualityBadgeEl.textContent = QUALITY_PRESETS[level].label; }

  public showToast(message: string, durationMs = 2400): void {
    this.toastEl.textContent = message;
    this.toastEl.classList.add('visible');
    if (this.toastTimer !== null) window.clearTimeout(this.toastTimer);
    this.toastTimer = window.setTimeout(() => {
      this.toastEl.classList.remove('visible');
      this.toastTimer = null;
    }, durationMs);
  }

  public update(state: VehicleState, fps: number): void {
    this.fpsValueEl.textContent = String(fps);
    this.fpsValueEl.style.color = fps >= 55 ? '#4ade80' : fps >= 45 ? '#facc15' : '#f87171';
    this.speedValueEl.textContent = String(Math.round(state.speedKmh));
    this.gearValueEl.textContent = state.gear === -1 ? 'R' : String(state.gear);

    const rpmNorm = Math.max(0, Math.min(1, (state.rpm - 800) / 7000));
    this.rpmFillEl.style.transform = `scaleX(${rpmNorm.toFixed(3)})`;
    this.rpmFillEl.classList.toggle('redline', state.rpm > 6700);
    this.driftBadgeEl.classList.toggle('active', state.isDrifting);
  }
}
EOF

cat > src/ui/GarageUI.ts << 'EOF'
import { PaintConfig, PaintFinish } from '../types';

export interface GarageCallbacks {
  onPreviewPaint: (paint: PaintConfig) => void;
  onCommitPaint: (paint: PaintConfig) => void;
  onClose: () => void;
}

const COLOR_PRESETS = [
  { label: 'Supra Red', hex: '#e63946' },
  { label: 'Bayside Blue', hex: '#1d4ed8' },
  { label: 'Midnight Purple', hex: '#4c1d95' },
  { label: 'Pearl White', hex: '#f1f5f9' },
  { label: 'Obsidian Black', hex: '#111827' },
  { label: 'Solar Yellow', hex: '#facc15' },
  { label: 'Emerald GT', hex: '#059669' },
  { label: 'Nardo Grey', hex: '#64748b' },
  { label: 'Sunset Orange', hex: '#f97316' },
  { label: 'Neon Cyan', hex: '#06b6d4' }
];

const FINISHES: Array<{ id: PaintFinish; label: string }> = [
  { id: 'gloss', label: 'Глянец' },
  { id: 'metallic', label: 'Металлик' },
  { id: 'matte', label: 'Мат' },
  { id: 'pearl', label: 'Перламутр' }
];

export class GarageUI {
  private readonly root: HTMLDivElement;
  private readonly carNameEl: HTMLElement;
  private readonly colorInput: HTMLInputElement;
  private readonly swatchButtons: HTMLButtonElement[] = [];
  private readonly finishButtons = new Map<PaintFinish, HTMLButtonElement>();
  private currentPaint: PaintConfig;
  private readonly callbacks: GarageCallbacks;

  constructor(container: HTMLElement, initialPaint: PaintConfig, callbacks: GarageCallbacks) {
    this.currentPaint = { ...initialPaint };
    this.callbacks = callbacks;

    this.root = document.createElement('div');
    this.root.className = 'garage-overlay hidden';
    this.root.innerHTML = `
      <div class="garage-top">
        <div class="garage-header-card">
          <div class="garage-subtitle">ГАРАЖ • ПОКРАСКА</div>
          <h2 class="garage-car-name" data-role="car-name">Toyota Supra RZ (MK4)</h2>
        </div>
        <button type="button" class="hud-btn hud-btn-accent garage-exit-btn" data-action="close">На дорогу →</button>
      </div>
      <div class="garage-hint">Проведите пальцем по экрану, чтобы осмотреть автомобиль</div>
      <aside class="garage-panel">
        <div class="panel-section">
          <div class="panel-label">Цвет кузова</div>
          <div class="color-grid" data-role="swatches"></div>
          <label class="custom-color-row">
            <span>Свой оттенок</span>
            <input type="color" data-role="color-picker" value="${initialPaint.color}" />
          </label>
        </div>
        <div class="panel-section">
          <div class="panel-label">Тип покрытия</div>
          <div class="finish-grid" data-role="finishes"></div>
        </div>
      </aside>
    `;
    container.appendChild(this.root);

    this.carNameEl = this.root.querySelector('[data-role="car-name"]')!;
    this.colorInput = this.root.querySelector<HTMLInputElement>('[data-role="color-picker"]')!;

    const swatchesRoot = this.root.querySelector('[data-role="swatches"]')!;
    for (const preset of COLOR_PRESETS) {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'color-swatch';
      btn.style.backgroundColor = preset.hex;
      btn.title = preset.label;
      btn.dataset.hex = preset.hex.toLowerCase();
      btn.addEventListener('click', () => {
        this.currentPaint = { ...this.currentPaint, color: preset.hex };
        this.syncUI();
        this.callbacks.onCommitPaint({ ...this.currentPaint });
      });
      swatchesRoot.appendChild(btn);
      this.swatchButtons.push(btn);
    }

    const finishesRoot = this.root.querySelector('[data-role="finishes"]')!;
    for (const finish of FINISHES) {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'segment-btn';
      btn.textContent = finish.label;
      btn.addEventListener('click', () => {
        this.currentPaint = { ...this.currentPaint, finish: finish.id };
        this.syncUI();
        this.callbacks.onCommitPaint({ ...this.currentPaint });
      });
      finishesRoot.appendChild(btn);
      this.finishButtons.set(finish.id, btn);
    }

    this.colorInput.addEventListener('input', () => {
      this.currentPaint = { ...this.currentPaint, color: this.colorInput.value };
      this.syncUI();
      this.callbacks.onPreviewPaint({ ...this.currentPaint });
    });
    this.colorInput.addEventListener('change', () => {
      this.currentPaint = { ...this.currentPaint, color: this.colorInput.value };
      this.syncUI();
      this.callbacks.onCommitPaint({ ...this.currentPaint });
    });

    this.root.querySelector('[data-action="close"]')!.addEventListener('click', () => this.callbacks.onClose());
    this.syncUI();
  }

  public open(carName: string, paint: PaintConfig): void {
    this.carNameEl.textContent = carName;
    this.currentPaint = { ...paint };
    this.syncUI();
    this.root.classList.remove('hidden');
  }

  public close(): void { this.root.classList.add('hidden'); }
  public isOpen(): boolean { return !this.root.classList.contains('hidden'); }

  private syncUI(): void {
    const activeHex = this.currentPaint.color.toLowerCase();
    this.colorInput.value = this.currentPaint.color;
    for (const btn of this.swatchButtons) btn.classList.toggle('active', btn.dataset.hex === activeHex);
    for (const [id, btn] of this.finishButtons.entries()) btn.classList.toggle('active', id === this.currentPaint.finish);
  }
}
EOF

cat > src/ui/SettingsUI.ts << 'EOF'
import { QUALITY_ORDER, QUALITY_PRESETS } from '../config/quality';
import { QualityLevel, QualitySettings } from '../types';

export interface SettingsCallbacks {
  onSelectQuality: (level: QualityLevel) => void;
  onToggleAutoDowngrade: (enabled: boolean) => void;
  onToggleSound: (enabled: boolean) => void;
  onResetSave: () => void;
  onClose: () => void;
}

export class SettingsUI {
  private readonly root: HTMLDivElement;
  private readonly qualityButtons = new Map<QualityLevel, HTMLButtonElement>();
  private readonly activeHintEl: HTMLElement;
  private readonly autoToggle: HTMLInputElement;
  private readonly soundToggle: HTMLInputElement;
  private readonly resetBtn: HTMLButtonElement;
  private resetArmed = false;
  private resetArmTimer: number | null = null;

  constructor(container: HTMLElement, callbacks: SettingsCallbacks) {
    this.root = document.createElement('div');
    this.root.className = 'modal-backdrop hidden';
    this.root.innerHTML = `
      <div class="settings-modal">
        <div class="modal-header">
          <h2>Настройки</h2>
          <button type="button" class="hud-btn" data-action="close">✕</button>
        </div>
        <div class="settings-body">
          <div class="setting-block">
            <div class="setting-title">Качество графики</div>
            <div class="quality-grid" data-role="quality-grid"></div>
            <div class="setting-note" data-role="active-hint"></div>
          </div>
          <label class="setting-row">
            <div>
              <div class="setting-title">Автопонижение (&lt; 55 FPS)</div>
              <div class="setting-sub">Снижает пресет при просадке частоты кадров</div>
            </div>
            <input type="checkbox" class="toggle-input" data-role="auto-downgrade" />
          </label>
          <label class="setting-row">
            <div>
              <div class="setting-title">Звук двигателя и шин</div>
              <div class="setting-sub">Процедурный синтез (Web Audio)</div>
            </div>
            <input type="checkbox" class="toggle-input" data-role="sound-enabled" />
          </label>
          <div class="setting-row">
            <div>
              <div class="setting-title">Сброс прогресса</div>
              <div class="setting-sub">Вернуть покраску и настройки по умолчанию</div>
            </div>
            <button type="button" class="hud-btn btn-danger" data-action="reset-save">Сбросить</button>
          </div>
        </div>
      </div>
    `;
    container.appendChild(this.root);

    const grid = this.root.querySelector('[data-role="quality-grid"]')!;
    for (const level of QUALITY_ORDER) {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'segment-btn';
      btn.textContent = QUALITY_PRESETS[level].label;
      btn.addEventListener('click', () => callbacks.onSelectQuality(level));
      grid.appendChild(btn);
      this.qualityButtons.set(level, btn);
    }

    this.activeHintEl = this.root.querySelector('[data-role="active-hint"]')!;
    this.autoToggle = this.root.querySelector<HTMLInputElement>('[data-role="auto-downgrade"]')!;
    this.soundToggle = this.root.querySelector<HTMLInputElement>('[data-role="sound-enabled"]')!;
    this.resetBtn = this.root.querySelector<HTMLButtonElement>('[data-action="reset-save"]')!;

    this.autoToggle.addEventListener('change', () => callbacks.onToggleAutoDowngrade(this.autoToggle.checked));
    this.soundToggle.addEventListener('change', () => callbacks.onToggleSound(this.soundToggle.checked));

    this.resetBtn.addEventListener('click', () => {
      if (!this.resetArmed) {
        this.resetArmed = true;
        this.resetBtn.textContent = 'Точно сбросить?';
        this.resetArmTimer = window.setTimeout(() => this.disarmReset(), 3500);
        return;
      }
      this.disarmReset();
      callbacks.onResetSave();
    });

    this.root.querySelector('[data-action="close"]')!.addEventListener('click', () => callbacks.onClose());
    this.root.addEventListener('click', (e) => { if (e.target === this.root) callbacks.onClose(); });
  }

  public sync(settings: QualitySettings, activeLevel: QualityLevel, soundEnabled: boolean): void {
    for (const [level, btn] of this.qualityButtons.entries()) btn.classList.toggle('active', level === settings.level);
    this.activeHintEl.textContent =
      activeLevel !== settings.level
        ? `Активно сейчас: ${QUALITY_PRESETS[activeLevel].label} (автопонижение по FPS)`
        : `Активно сейчас: ${QUALITY_PRESETS[activeLevel].label}`;
    this.autoToggle.checked = settings.autoDowngrade;
    this.soundToggle.checked = soundEnabled;
  }

  public open(settings: QualitySettings, activeLevel: QualityLevel, soundEnabled: boolean): void {
    this.disarmReset();
    this.sync(settings, activeLevel, soundEnabled);
    this.root.classList.remove('hidden');
  }

  public close(): void { this.disarmReset(); this.root.classList.add('hidden'); }
  public isOpen(): boolean { return !this.root.classList.contains('hidden'); }

  private disarmReset(): void {
    this.resetArmed = false;
    this.resetBtn.textContent = 'Сбросить';
    if (this.resetArmTimer !== null) { window.clearTimeout(this.resetArmTimer); this.resetArmTimer = null; }
  }
}
EOF

cat > src/styles/main.css << 'EOF'
:root {
  --bg-glass: rgba(11, 15, 26, 0.72);
  --bg-glass-strong: rgba(11, 15, 26, 0.88);
  --border-glass: rgba(255, 255, 255, 0.14);
  --text-main: #f8fafc;
  --text-dim: #94a3b8;
  --accent: #e63946;
  --accent-glow: rgba(230, 57, 70, 0.45);
  --cyan: #38bdf8;
}

* {
  box-sizing: border-box;
  margin: 0;
  padding: 0;
  -webkit-tap-highlight-color: transparent;
  -webkit-user-select: none;
  user-select: none;
  -webkit-touch-callout: none;
}

html, body, #app {
  width: 100%;
  height: 100%;
  overflow: hidden;
  background: #0b0f1a;
  color: var(--text-main);
  font-family: -apple-system, BlinkMacSystemFont, 'SF Pro Display', 'Segoe UI', Roboto, sans-serif;
  touch-action: none;
}

#game-canvas { display: block; width: 100%; height: 100%; touch-action: none; }
#ui-root { position: fixed; inset: 0; pointer-events: none; z-index: 10; }
.hidden { display: none !important; }

.hud {
  position: fixed; inset: 0; display: flex; flex-direction: column; justify-content: space-between;
  padding-top: max(12px, env(safe-area-inset-top));
  padding-bottom: max(12px, env(safe-area-inset-bottom));
  padding-left: max(16px, env(safe-area-inset-left));
  padding-right: max(16px, env(safe-area-inset-right));
}

.hud-top { display: flex; align-items: center; justify-content: space-between; gap: 10px; }

.hud-info-pill {
  pointer-events: auto; display: flex; align-items: center; gap: 10px;
  padding: 8px 14px; border-radius: 12px;
  background: var(--bg-glass); border: 1px solid var(--border-glass);
  backdrop-filter: blur(10px); -webkit-backdrop-filter: blur(10px); font-size: 13px;
}

.car-title { font-weight: 700; }
.divider { width: 1px; height: 14px; background: var(--border-glass); }
.fps-chip { font-variant-numeric: tabular-nums; color: var(--text-dim); }
.quality-chip { font-size: 11px; padding: 2px 7px; border-radius: 6px; background: rgba(255, 255, 255, 0.1); }
.hud-actions { pointer-events: auto; display: flex; align-items: center; gap: 8px; }

.hud-btn {
  appearance: none; border: 1px solid var(--border-glass); background: var(--bg-glass);
  color: var(--text-main); padding: 8px 12px; border-radius: 10px; font-size: 13px; font-weight: 600;
  cursor: pointer; backdrop-filter: blur(10px); -webkit-backdrop-filter: blur(10px);
  transition: transform 0.08s ease, background 0.15s ease; touch-action: none;
}
.hud-btn:active { transform: scale(0.95); background: rgba(255, 255, 255, 0.16); }
.hud-btn-accent { background: var(--accent); border-color: rgba(255, 255, 255, 0.24); box-shadow: 0 4px 14px var(--accent-glow); }
.btn-danger { background: rgba(220, 38, 38, 0.28); border-color: rgba(248, 113, 113, 0.5); color: #fecaca; }

.hud-toast {
  position: fixed; top: max(60px, calc(env(safe-area-inset-top) + 48px)); left: 50%;
  transform: translateX(-50%) translateY(-8px); padding: 8px 16px; border-radius: 999px;
  background: var(--bg-glass-strong); border: 1px solid var(--border-glass);
  font-size: 13px; font-weight: 600; opacity: 0; transition: opacity 0.2s ease, transform 0.2s ease; pointer-events: none;
}
.hud-toast.visible { opacity: 1; transform: translateX(-50%) translateY(0); }

.hud-bottom { display: flex; align-items: flex-end; justify-content: space-between; gap: 12px; }
.steer-zone { pointer-events: auto; display: flex; align-items: center; }

.steer-slider {
  position: relative; width: 210px; height: 76px; border-radius: 20px;
  background: var(--bg-glass); border: 1.5px solid var(--border-glass);
  backdrop-filter: blur(8px); -webkit-backdrop-filter: blur(8px);
  display: flex; align-items: center; justify-content: space-between; padding: 0 18px; touch-action: none;
}
.steer-slider.active { border-color: rgba(56, 189, 248, 0.7); background: rgba(15, 23, 42, 0.85); }
.steer-arrow { font-size: 18px; color: rgba(255, 255, 255, 0.4); pointer-events: none; }
.steer-center-mark { position: absolute; left: 50%; top: 22%; bottom: 22%; width: 2px; transform: translateX(-50%); background: rgba(255, 255, 255, 0.16); pointer-events: none; }
.steer-thumb {
  position: absolute; top: 50%; left: 50%; width: 52px; height: 52px; transform: translate(-50%, -50%);
  border-radius: 14px; background: linear-gradient(180deg, rgba(255,255,255,0.26), rgba(255,255,255,0.1));
  border: 1.5px solid rgba(255, 255, 255, 0.45); box-shadow: 0 4px 12px rgba(0,0,0,0.35); pointer-events: none;
}

.telemetry-cluster {
  display: flex; flex-direction: column; align-items: center; min-width: 170px;
  padding: 10px 16px 12px; border-radius: 16px;
  background: var(--bg-glass); border: 1px solid var(--border-glass);
  backdrop-filter: blur(10px); -webkit-backdrop-filter: blur(10px);
}
.drift-badge { font-size: 11px; font-weight: 800; letter-spacing: 1.4px; color: #fbbf24; opacity: 0; height: 15px; transition: opacity 0.15s ease; }
.drift-badge.active { opacity: 1; }
.speed-row { display: flex; align-items: baseline; gap: 12px; }
.gear-box { display: inline-flex; align-items: center; justify-content: center; width: 30px; height: 30px; border-radius: 8px; background: var(--accent); font-size: 16px; font-weight: 800; }
.speed-block { display: flex; align-items: baseline; gap: 5px; }
.speed-val { font-size: 36px; font-weight: 800; line-height: 1; font-variant-numeric: tabular-nums; }
.speed-unit { font-size: 11px; font-weight: 700; color: var(--text-dim); }
.rpm-bar { width: 100%; height: 7px; margin-top: 8px; border-radius: 999px; background: rgba(255, 255, 255, 0.14); overflow: hidden; }
.rpm-fill { width: 100%; height: 100%; transform-origin: left center; transform: scaleX(0.1); background: linear-gradient(90deg, #38bdf8 0%, #4ade80 65%, #facc15 88%, #ef4444 100%); }
.rpm-fill.redline { filter: brightness(1.35); }

.pedals-zone { pointer-events: auto; display: flex; align-items: flex-end; gap: 10px; }
.touch-pedal {
  appearance: none; border-radius: 16px; border: 1.5px solid var(--border-glass);
  background: var(--bg-glass); color: var(--text-main); font-size: 12px; font-weight: 800; letter-spacing: 0.6px;
  display: flex; align-items: center; justify-content: center;
  backdrop-filter: blur(8px); -webkit-backdrop-filter: blur(8px); touch-action: none;
}
.pedal-handbrake { width: 68px; height: 60px; border-color: rgba(250, 204, 21, 0.4); color: #fde047; }
.pedal-brake { width: 74px; height: 76px; border-color: rgba(239, 68, 68, 0.5); color: #fca5a5; }
.pedal-throttle { width: 78px; height: 104px; border-color: rgba(74, 222, 128, 0.55); color: #86efac; }
.touch-pedal.active { transform: scale(0.95); background: rgba(255, 255, 255, 0.22); }

.garage-overlay {
  position: fixed; inset: 0; display: flex; flex-direction: column; justify-content: space-between;
  padding-top: max(14px, env(safe-area-inset-top)); padding-bottom: max(14px, env(safe-area-inset-bottom));
  padding-left: max(16px, env(safe-area-inset-left)); padding-right: max(16px, env(safe-area-inset-right));
  pointer-events: none;
}
.garage-top { display: flex; justify-content: space-between; align-items: flex-start; }
.garage-header-card {
  padding: 10px 16px; border-radius: 14px; background: var(--bg-glass-strong); border: 1px solid var(--border-glass);
  backdrop-filter: blur(12px); -webkit-backdrop-filter: blur(12px);
}
.garage-subtitle { font-size: 11px; font-weight: 700; letter-spacing: 1.2px; color: var(--cyan); }
.garage-car-name { font-size: 18px; margin-top: 2px; }
.garage-exit-btn { pointer-events: auto; padding: 10px 18px; font-size: 14px; }
.garage-hint {
  position: fixed; bottom: max(16px, env(safe-area-inset-bottom)); left: max(18px, env(safe-area-inset-left));
  padding: 7px 12px; border-radius: 999px; background: var(--bg-glass); font-size: 12px; color: var(--text-dim);
}
.garage-panel {
  pointer-events: auto; align-self: flex-end; width: 270px; padding: 14px; border-radius: 16px;
  background: var(--bg-glass-strong); border: 1px solid var(--border-glass);
  backdrop-filter: blur(14px); -webkit-backdrop-filter: blur(14px);
  display: flex; flex-direction: column; gap: 14px;
}
.panel-label { font-size: 12px; font-weight: 700; color: var(--text-dim); text-transform: uppercase; letter-spacing: 0.8px; margin-bottom: 8px; }
.color-grid { display: grid; grid-template-columns: repeat(5, 1fr); gap: 8px; }
.color-swatch { width: 100%; aspect-ratio: 1; border-radius: 10px; border: 2px solid rgba(255, 255, 255, 0.25); cursor: pointer; }
.color-swatch.active { border-color: #ffffff; box-shadow: 0 0 0 2px var(--accent); }
.custom-color-row { margin-top: 10px; display: flex; align-items: center; justify-content: space-between; font-size: 13px; }
.custom-color-row input[type='color'] { width: 44px; height: 28px; border: none; background: transparent; cursor: pointer; }
.finish-grid { display: grid; grid-template-columns: repeat(2, 1fr); gap: 6px; }
.quality-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 6px; }
.segment-btn {
  appearance: none; padding: 8px 6px; border-radius: 9px; border: 1px solid var(--border-glass);
  background: rgba(255, 255, 255, 0.06); color: var(--text-main); font-size: 12px; font-weight: 600; cursor: pointer;
}
.segment-btn.active { background: var(--accent); border-color: rgba(255, 255, 255, 0.35); }

.modal-backdrop {
  position: fixed; inset: 0; pointer-events: auto; background: rgba(5, 8, 16, 0.68);
  backdrop-filter: blur(8px); -webkit-backdrop-filter: blur(8px);
  display: flex; align-items: center; justify-content: center; padding: 16px;
}
.settings-modal {
  width: min(440px, 100%); max-height: 90vh; overflow-y: auto; border-radius: 18px;
  background: var(--bg-glass-strong); border: 1px solid var(--border-glass); padding: 18px;
}
.modal-header { display: flex; align-items: center; justify-content: space-between; margin-bottom: 14px; }
.modal-header h2 { font-size: 18px; }
.settings-body { display: flex; flex-direction: column; gap: 14px; }
.setting-block { display: flex; flex-direction: column; gap: 8px; }
.setting-row { display: flex; align-items: center; justify-content: space-between; gap: 12px; padding-top: 10px; border-top: 1px solid var(--border-glass); }
.setting-title { font-size: 14px; font-weight: 600; }
.setting-sub, .setting-note { font-size: 12px; color: var(--text-dim); margin-top: 2px; }
.toggle-input { width: 22px; height: 22px; accent-color: var(--accent); cursor: pointer; }

.portrait-warning { display: none; }
@media (orientation: portrait) and (max-width: 700px) {
  .portrait-warning {
    position: fixed; inset: 0; z-index: 50; pointer-events: auto; background: rgba(8, 12, 22, 0.92);
    display: flex; align-items: center; justify-content: center; padding: 24px; text-align: center;
  }
  .portrait-card { max-width: 300px; display: flex; flex-direction: column; gap: 10px; }
  .portrait-icon { font-size: 40px; }
  .portrait-card p { font-size: 14px; color: var(--text-dim); line-height: 1.45; }
}
EOF

cat > src/main.ts << 'EOF'
import './styles/main.css';
import * as THREE from 'three';
import { CameraController } from './camera/CameraController';
import { getCarById, getCarDisplayName } from './config/cars';
import { QUALITY_PRESETS } from './config/quality';
import { AudioEngine } from './core/AudioEngine';
import { QualityManager } from './core/QualityManager';
import { SaveManager } from './core/SaveManager';
import { TouchInputManager } from './input/TouchInputManager';
import { VehiclePhysics } from './physics/VehiclePhysics';
import { PaintConfig } from './types';
import { GarageUI } from './ui/GarageUI';
import { HUD } from './ui/HUD';
import { SettingsUI } from './ui/SettingsUI';
import { createVehicleVisual } from './visuals/VehicleVisualFactory';
import { CityWorld } from './world/CityWorld';
import { EnvironmentManager } from './world/EnvironmentManager';

async function bootstrap(): Promise<void> {
  const canvas = document.getElementById('game-canvas') as HTMLCanvasElement;
  const uiRoot = document.getElementById('ui-root') as HTMLDivElement;

  const saveManager = new SaveManager();
  const save = saveManager.getData();
  const carConfig = getCarById(save.selectedCarId);
  const carName = getCarDisplayName(carConfig);
  const initialPaint = saveManager.getCarPaint(carConfig.id, carConfig.defaultColor);

  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
  renderer.shadowMap.enabled = QUALITY_PRESETS[save.quality.level].shadows;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  renderer.outputColorSpace = THREE.SRGBColorSpace;

  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(
    60,
    window.innerWidth / Math.max(1, window.innerHeight),
    0.2,
    QUALITY_PRESETS[save.quality.level].drawDistance
  );

  const world = new CityWorld();
  scene.add(world.root);

  const envManager = new EnvironmentManager(renderer, scene, camera, save.timeMode);
  const audioEngine = new AudioEngine(save.soundEnabled);

  let hud: HUD | null = null;
  let settingsUI: SettingsUI | null = null;

  const qualityManager = new QualityManager(save.quality, {
    onLevelChanged: (level, reason) => {
      hud?.setQualityLevel(level);
      if (settingsUI?.isOpen()) {
        settingsUI.sync(qualityManager.getSettings(), level, audioEngine.isEnabled());
      }
      if (reason === 'auto-down') hud?.showToast(`Автокачество: «${QUALITY_PRESETS[level].label}» (< 55 FPS)`);
      else if (reason === 'auto-up') hud?.showToast(`Автокачество: «${QUALITY_PRESETS[level].label}»`);
    }
  });

  qualityManager.bind({
    renderer,
    scene,
    camera,
    sunLight: envManager.sunLight,
    composer: envManager.composer,
    bloomPass: envManager.bloomPass,
    onReflectionsChanged: (enabled) => envManager.setReflectionsEnabled(enabled),
    onDrawDistanceChanged: (distance) => envManager.syncFogToDrawDistance(distance)
  });

  envManager.syncFogToDrawDistance(qualityManager.getActivePreset().drawDistance);
  qualityManager.onResize(window.innerWidth, window.innerHeight);

  // TODO (тест перед Шагом 3): проверить резкий полный руль на > 80 км/ч — при спин-ауте добавить understeer-лимитер
  const vehicleVisual = await createVehicleVisual(carConfig, initialPaint);
  scene.add(vehicleVisual.root);

  const physics = new VehiclePhysics(carConfig, world.getDefaultSpawn());
  const cameraController = new CameraController(camera, save.cameraMode);
  cameraController.attachOrbitControls(canvas);

  const applyTimeMode = (mode: 'day' | 'night') => {
    const isNight = mode === 'night';
    envManager.setTimeMode(mode);
    world.setNightMode(isNight);
    vehicleVisual.setHeadlights(isNight);
    hud?.setTimeMode(mode);
  };

  applyTimeMode(save.timeMode);
  vehicleVisual.updateFromState(physics.getState(), 0);
  cameraController.snapToVehicle(physics.getState());

  const toggleTime = () => {
    const next = envManager.getTimeMode() === 'day' ? 'night' : 'day';
    applyTimeMode(next);
    saveManager.setTimeMode(next);
  };

  const resetVehicleToRoad = () => {
    const cur = physics.getState();
    physics.resetTo(world.findNearestRoadAnchor(cur.x, cur.z));
    const nextState = physics.getState();
    vehicleVisual.updateFromState(nextState, 0);
    cameraController.snapToVehicle(nextState);
    hud?.showToast('Машина возвращена на дорогу');
  };

  const toggleCamera = () => {
    const mode = cameraController.toggleDriveMode();
    hud?.setCameraMode(mode);
    saveManager.setCameraMode(mode);
  };

  const inputManager = new TouchInputManager({
    onFirstInteraction: () => audioEngine.unlock(),
    onToggleCamera: toggleCamera,
    onToggleTime: toggleTime,
    onResetVehicle: resetVehicleToRoad
  });

  const openGarage = () => {
    audioEngine.unlock();
    inputManager.setEnabled(false);
    hud?.setVisible(false);
    cameraController.setGarageMode(true);
    garageUI.open(carName, saveManager.getCarPaint(carConfig.id, carConfig.defaultColor));
  };

  const closeGarage = () => {
    saveManager.flush();
    garageUI.close();
    cameraController.setGarageMode(false);
    cameraController.snapToVehicle(physics.getState());
    hud?.setVisible(true);
    inputManager.setEnabled(true);
  };

  const garageUI = new GarageUI(uiRoot, initialPaint, {
    onPreviewPaint: (paint: PaintConfig) => vehicleVisual.applyPaint(paint),
    onCommitPaint: (paint: PaintConfig) => {
      vehicleVisual.applyPaint(paint);
      saveManager.setCarPaint(carConfig.id, paint);
    },
    onClose: closeGarage
  });

  settingsUI = new SettingsUI(uiRoot, {
    onSelectQuality: (level) => {
      qualityManager.setManualLevel(level);
      saveManager.setQuality(qualityManager.getSettings());
      settingsUI?.sync(qualityManager.getSettings(), qualityManager.getActiveLevel(), audioEngine.isEnabled());
    },
    onToggleAutoDowngrade: (enabled) => {
      qualityManager.setAutoDowngrade(enabled);
      saveManager.setQuality(qualityManager.getSettings());
      settingsUI?.sync(qualityManager.getSettings(), qualityManager.getActiveLevel(), audioEngine.isEnabled());
    },
    onToggleSound: (enabled) => {
      audioEngine.unlock();
      audioEngine.setEnabled(enabled);
      saveManager.setSoundEnabled(enabled);
    },
    onResetSave: () => {
      const fresh = saveManager.reset();
      vehicleVisual.applyPaint(saveManager.getCarPaint(carConfig.id, carConfig.defaultColor));
      qualityManager.setManualLevel(fresh.quality.level);
      qualityManager.setAutoDowngrade(fresh.quality.autoDowngrade);
      audioEngine.setEnabled(fresh.soundEnabled);
      applyTimeMode(fresh.timeMode);
      settingsUI?.sync(qualityManager.getSettings(), qualityManager.getActiveLevel(), audioEngine.isEnabled());
      hud?.showToast('Сохранение сброшено');
    },
    onClose: () => {
      settingsUI?.close();
      if (!garageUI.isOpen()) inputManager.setEnabled(true);
    }
  });

  hud = new HUD(uiRoot, inputManager, {
    onToggleTime: () => { audioEngine.unlock(); toggleTime(); },
    onResetVehicle: () => { audioEngine.unlock(); resetVehicleToRoad(); },
    onToggleCamera: () => { audioEngine.unlock(); toggleCamera(); },
    onOpenGarage: openGarage,
    onOpenSettings: () => {
      audioEngine.unlock();
      inputManager.setEnabled(false);
      settingsUI?.open(qualityManager.getSettings(), qualityManager.getActiveLevel(), audioEngine.isEnabled());
    }
  });

  hud.setCarName(carName);
  hud.setTimeMode(save.timeMode);
  hud.setCameraMode(save.cameraMode);
  hud.setQualityLevel(qualityManager.getActiveLevel());

  const handleResize = () => {
    const w = window.innerWidth;
    const h = Math.max(1, window.innerHeight);
    camera.aspect = w / h;
    camera.updateProjectionMatrix();
    qualityManager.onResize(w, h);
  };
  window.addEventListener('resize', handleResize);
  window.addEventListener('orientationchange', () => window.setTimeout(handleResize, 120));

  let prevTime = performance.now();
  const collisionResolver = world.resolveCollision.bind(world);

  const tick = (now: number) => {
    requestAnimationFrame(tick);
    const rawDt = (now - prevTime) / 1000;
    prevTime = now;
    if (rawDt <= 0 || rawDt > 0.25) return;

    const inGarage = garageUI.isOpen();
    const inSettings = settingsUI?.isOpen() ?? false;

    qualityManager.update(rawDt);

    const inputState = inputManager.getInputState();
    const vehicleState =
      inGarage || inSettings ? physics.getState() : physics.step(rawDt, inputState, collisionResolver);

    vehicleVisual.updateFromState(vehicleState, rawDt);
    cameraController.update(rawDt, vehicleState, vehicleVisual);
    envManager.update(vehicleState.x, vehicleState.z);
    audioEngine.update(vehicleState, inputState.throttle, inGarage || inSettings);

    if (!inGarage) hud?.update(vehicleState, qualityManager.getDisplayFps());
    envManager.render(qualityManager.isBloomActive());
  };

  requestAnimationFrame(tick);
}

void bootstrap();
EOF

echo "=== Установка зависимостей, генерация иконок и запуск Vite ==="
npm install && node scripts/generate-icons.mjs && npm run dev -- --host 0.0.0.0
