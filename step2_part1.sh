#!/usr/bin/env bash
set -e

echo "=== Применение Части 1 Шага 3: 54 автомобиля, система тюнинга и SaveManager v4 ==="

cat > src/types/index.ts << 'EOF'
export type PaintFinish = 'gloss' | 'metallic' | 'matte' | 'pearl';

export interface PaintConfig {
  color: string;
  finish: PaintFinish;
}

export type RimStyleId = 'stock_5spoke' | 'mesh_bbs' | 'deep_dish' | 'aero_turbo' | 'split_y';
export type VinylStyleId =
  | 'none'
  | 'racing_stripes'
  | 'side_stripe'
  | 'horizon_wave'
  | 'hood_carbon'
  | 'drift_livery';
export type TintLevelId = 'clear' | 'light' | 'medium' | 'dark' | 'limo';

export type UpgradeCategory = 'engine' | 'suspension' | 'tires' | 'brakes';
export type UpgradeLevel = 0 | 1 | 2 | 3;

export interface VehicleUpgrades {
  engine: UpgradeLevel;
  suspension: UpgradeLevel;
  tires: UpgradeLevel;
  brakes: UpgradeLevel;
}

export interface VehicleTuningConfig {
  paint: PaintConfig;
  rimStyle: RimStyleId;
  rimColor: string;
  vinylStyle: VinylStyleId;
  vinylColor: string;
  tintLevel: TintLevelId;
  upgrades: VehicleUpgrades;
}

export interface VehiclePerformanceStats {
  speed: number;        // 0..100
  acceleration: number; // 0..100
  handling: number;     // 0..100
  braking: number;      // 0..100
  rating: number;       // Общий индекс PI (100..999)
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
export type GarageFocusMode = 'car' | 'character';
export type TimeMode = 'day' | 'night';

export type BodyStyle = 'coupe' | 'sedan' | 'supercar' | 'hatch' | 'suv';
export type VisualSourceType = 'procedural' | 'glb';
export type SpoilerStyle = 'none' | 'lip' | 'wing' | 'gt_wing';
export type HeadlightStyle = 'modern' | 'round' | 'popup' | 'slim';
export type TaillightStyle = 'quad' | 'bar' | 'twin' | 'vertical';
export type ExhaustStyle = 'single' | 'dual' | 'quad' | 'center';

export interface VehicleVisualStyle {
  spoilerStyle: SpoilerStyle;
  headlightStyle: HeadlightStyle;
  taillightStyle: TaillightStyle;
  exhaustStyle: ExhaustStyle;
  roofRack?: boolean;
}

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
  visualStyle: VehicleVisualStyle;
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

// ==================== ПЕРСОНАЖ И ГАРДЕРОБ (ШАГ 2) ====================
export type CharacterGender = 'male' | 'female';
export type CharacterPose = 'idle' | 'driving' | 'garage_inspect';
export type WardrobeCategory = 'top' | 'bottom' | 'shoes' | 'accessory';
export type WardrobeStyle = 'casual' | 'sport' | 'racing';
export type HairStyleId = 'short' | 'fade' | 'bob' | 'ponytail' | 'long' | 'braid';

export interface WardrobeItem {
  id: string;
  name: string;
  category: WardrobeCategory;
  style: WardrobeStyle;
  price: number;
  defaultColor: string;
  gender?: CharacterGender;
  unlockedByDefault?: boolean;
}

export interface CharacterProfile {
  gender: CharacterGender;
  skinTone: string;
  hairStyle: HairStyleId;
  hairColor: string;
  visualType: VisualSourceType;
  topId: string;
  topColor: string;
  bottomId: string;
  bottomColor: string;
  shoesId: string;
  shoesColor: string;
  accessoryId: string;
  accessoryColor: string;
  itemColors: Record<string, string>;
}

export interface SaveData {
  version: number;
  money: number;
  selectedCarId: string;
  ownedCarIds: string[];
  carPaints: Record<string, PaintConfig>;
  carTunings: Record<string, VehicleTuningConfig>;
  /** Купленные косметические детали на конкретную машину (carId -> ['rim:mesh_bbs', 'vinyl:racing_stripes', ...]) */
  carUnlockedParts: Record<string, string[]>;
  /** Максимально купленный уровень апгрейда на конкретную машину (чтобы можно было свободно переключать 0..max) */
  carMaxUpgrades: Record<string, VehicleUpgrades>;
  character: CharacterProfile;
  ownedWardrobeIds: string[];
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
  audi: { id: 'audi', real: 'Audi', fictional: 'Ingol', country: 'DE' },
  volkswagen: { id: 'volkswagen', real: 'Volkswagen', fictional: 'Wolfsberg', country: 'DE' },
  ford: { id: 'ford', real: 'Ford', fictional: 'Dearborn', country: 'US' },
  chevrolet: { id: 'chevrolet', real: 'Chevrolet', fictional: 'Detroit', country: 'US' },
  dodge: { id: 'dodge', real: 'Dodge', fictional: 'Auburn', country: 'US' },
  ferrari: { id: 'ferrari', real: 'Ferrari', fictional: 'Maranello', country: 'IT' },
  lamborghini: { id: 'lamborghini', real: 'Lamborghini', fictional: 'Toro', country: 'IT' },
  mclaren: { id: 'mclaren', real: 'McLaren', fictional: 'Woking', country: 'UK' }
};

export const BRAND_ORDER: string[] = [
  'toyota',
  'nissan',
  'bmw',
  'mercedes',
  'porsche',
  'mazda',
  'honda',
  'subaru',
  'mitsubishi',
  'audi',
  'volkswagen',
  'ford',
  'chevrolet',
  'dodge',
  'ferrari',
  'lamborghini',
  'mclaren'
];

export function getBrandName(brandId: string): string {
  const brand = BRANDS[brandId];
  if (!brand) return brandId;
  return USE_REAL_NAMES ? brand.real : brand.fictional;
}
EOF

cat > src/config/tuning.ts << 'EOF'
import {
  RimStyleId,
  TintLevelId,
  UpgradeCategory,
  UpgradeLevel,
  VehiclePerformanceStats,
  VehiclePhysicsSpec,
  VehicleTuningConfig,
  VehicleUpgrades,
  VinylStyleId
} from '../types';

export interface RimOption {
  id: RimStyleId;
  name: string;
  price: number;
}

export interface VinylOption {
  id: VinylStyleId;
  name: string;
  price: number;
}

export interface TintOption {
  id: TintLevelId;
  name: string;
  price: number;
  opacity: number;
  color: number;
}

export interface UpgradeTierInfo {
  level: UpgradeLevel;
  label: string;
  shortLabel: string;
  price: number;
}

export const RIM_OPTIONS: RimOption[] = [
  { id: 'stock_5spoke', name: 'Сток 5 спиц', price: 0 },
  { id: 'mesh_bbs', name: 'Сетка Classic Mesh', price: 1800 },
  { id: 'deep_dish', name: 'Глубокая полка JDM', price: 2400 },
  { id: 'aero_turbo', name: 'Турбо-диски Aero', price: 2800 },
  { id: 'split_y', name: 'Ковка Split-Y GT', price: 3600 }
];

export const RIM_COLORS: Array<{ label: string; hex: string }> = [
  { label: 'Серебро', hex: '#d9dfe8' },
  { label: 'Графит', hex: '#475569' },
  { label: 'Чёрный глянец', hex: '#14171f' },
  { label: 'Бронза', hex: '#9a7144' },
  { label: 'Золото', hex: '#d4a63a' },
  { label: 'Белый', hex: '#f1f5f9' },
  { label: 'Красный', hex: '#dc2626' },
  { label: 'Синий', hex: '#2563eb' }
];

export const VINYL_OPTIONS: VinylOption[] = [
  { id: 'none', name: 'Без винила', price: 0 },
  { id: 'racing_stripes', name: 'Двойные гоночные полосы', price: 1200 },
  { id: 'side_stripe', name: 'Боковая полоса GT', price: 1500 },
  { id: 'hood_carbon', name: 'Карбоновый капот + крыша', price: 2200 },
  { id: 'horizon_wave', name: 'Графика Horizon Wave', price: 2800 },
  { id: 'drift_livery', name: 'Дрифт-ливрея Pro', price: 3600 }
];

export const VINYL_COLORS: Array<{ label: string; hex: string }> = [
  { label: 'Белый', hex: '#f8fafc' },
  { label: 'Чёрный', hex: '#0f172a' },
  { label: 'Красный', hex: '#e63946' },
  { label: 'Золотой', hex: '#facc15' },
  { label: 'Неон-циан', hex: '#06b6d4' },
  { label: 'Маджента', hex: '#ec4899' },
  { label: 'Лайм', hex: '#84cc16' },
  { label: 'Оранжевый', hex: '#f97316' }
];

export const TINT_OPTIONS: TintOption[] = [
  { id: 'clear', name: 'Без тонировки', price: 0, opacity: 0.24, color: 0x162438 },
  { id: 'light', name: 'Лёгкая (35%)', price: 450, opacity: 0.42, color: 0x0d1828 },
  { id: 'medium', name: 'Средняя (55%)', price: 800, opacity: 0.60, color: 0x08101c },
  { id: 'dark', name: 'Тёмная (75%)', price: 1200, opacity: 0.78, color: 0x05080f },
  { id: 'limo', name: 'Лимузин (90%)', price: 1700, opacity: 0.90, color: 0x03050a }
];

export const UPGRADE_CATEGORIES: Array<{
  id: UpgradeCategory;
  name: string;
  desc: string;
}> = [
  { id: 'engine', name: 'Двигатель', desc: 'Увеличивает разгон и максимальную скорость' },
  { id: 'suspension', name: 'Подвеска', desc: 'Уменьшает крены, улучшает рулёжку и клиренс' },
  { id: 'tires', name: 'Шины', desc: 'Повышает держак в поворотах и стабильность дрифта' },
  { id: 'brakes', name: 'Тормоза', desc: 'Сокращает тормозной путь на высокой скорости' }
];

export const UPGRADE_TIERS: Record<UpgradeCategory, UpgradeTierInfo[]> = {
  engine: [
    { level: 0, label: 'Сток', shortLabel: 'Сток', price: 0 },
    { level: 1, label: 'Ур. 1 • Чип-тюнинг', shortLabel: 'Ур. 1', price: 2800 },
    { level: 2, label: 'Ур. 2 • Спорт-турбо', shortLabel: 'Ур. 2', price: 6500 },
    { level: 3, label: 'Ур. 3 • Гоночный мотор', shortLabel: 'Ур. 3', price: 13000 }
  ],
  suspension: [
    { level: 0, label: 'Сток', shortLabel: 'Сток', price: 0 },
    { level: 1, label: 'Ур. 1 • Спорт-пружины', shortLabel: 'Ур. 1', price: 1800 },
    { level: 2, label: 'Ур. 2 • Койловеры', shortLabel: 'Ур. 2', price: 4200 },
    { level: 3, label: 'Ур. 3 • Трек-подвеска', shortLabel: 'Ур. 3', price: 8500 }
  ],
  tires: [
    { level: 0, label: 'Сток', shortLabel: 'Сток', price: 0 },
    { level: 1, label: 'Ур. 1 • Спорт-резина', shortLabel: 'Ур. 1', price: 1600 },
    { level: 2, label: 'Ур. 2 • Полуслики', shortLabel: 'Ур. 2', price: 3900 },
    { level: 3, label: 'Ур. 3 • Слики Horizon', shortLabel: 'Ур. 3', price: 7800 }
  ],
  brakes: [
    { level: 0, label: 'Сток', shortLabel: 'Сток', price: 0 },
    { level: 1, label: 'Ур. 1 • Спорт-колодки', shortLabel: 'Ур. 1', price: 1400 },
    { level: 2, label: 'Ур. 2 • Перфорация', shortLabel: 'Ур. 2', price: 3200 },
    { level: 3, label: 'Ур. 3 • Карбон-керамика', shortLabel: 'Ур. 3', price: 6800 }
  ]
};

export function createDefaultUpgrades(): VehicleUpgrades {
  return { engine: 0, suspension: 0, tires: 0, brakes: 0 };
}

export function createDefaultTuning(defaultColor: string): VehicleTuningConfig {
  return {
    paint: { color: defaultColor, finish: 'metallic' },
    rimStyle: 'stock_5spoke',
    rimColor: '#d9dfe8',
    vinylStyle: 'none',
    vinylColor: '#f8fafc',
    tintLevel: 'light',
    upgrades: createDefaultUpgrades()
  };
}

export function getTintOption(id: TintLevelId): TintOption {
  return TINT_OPTIONS.find((t) => t.id === id) ?? TINT_OPTIONS[1];
}

export function getRimOption(id: RimStyleId): RimOption {
  return RIM_OPTIONS.find((r) => r.id === id) ?? RIM_OPTIONS[0];
}

export function getVinylOption(id: VinylStyleId): VinylOption {
  return VINYL_OPTIONS.find((v) => v.id === id) ?? VINYL_OPTIONS[0];
}

/** Визуальное занижение кузова от уровня подвески (в метрах) */
export function getSuspensionLoweringMeters(level: UpgradeLevel): number {
  const table = [0, 0.025, 0.052, 0.078];
  return table[level] ?? 0;
}

/**
 * Реальный пересчёт физических параметров автомобиля с учётом всех 4 веток апгрейдов.
 * Используется и в VehiclePhysics (на дороге), и в GarageUI (для полос характеристик).
 */
export function computeTunedPhysics(
  base: VehiclePhysicsSpec,
  upgrades: VehicleUpgrades
): VehiclePhysicsSpec {
  const engPowerMult = [1.0, 1.11, 1.23, 1.36][upgrades.engine] ?? 1.0;
  const engSpeedMult = [1.0, 1.05, 1.11, 1.18][upgrades.engine] ?? 1.0;

  const suspGripMult = [1.0, 1.05, 1.10, 1.16][upgrades.suspension] ?? 1.0;
  const suspSteerMult = [1.0, 1.08, 1.16, 1.24][upgrades.suspension] ?? 1.0;
  const suspRollMult = [1.0, 0.86, 0.72, 0.58][upgrades.suspension] ?? 1.0;

  const tireGripMult = [1.0, 1.07, 1.15, 1.24][upgrades.tires] ?? 1.0;
  const tireDriftMult = [1.0, 1.05, 1.11, 1.18][upgrades.tires] ?? 1.0;
  const tireLaunchMult = [1.0, 1.03, 1.06, 1.10][upgrades.tires] ?? 1.0;

  const brakeMult = [1.0, 1.11, 1.23, 1.36][upgrades.brakes] ?? 1.0;

  return {
    ...base,
    engineForce: Number((base.engineForce * engPowerMult * tireLaunchMult).toFixed(2)),
    topSpeedKmh: Math.min(410, Math.round(base.topSpeedKmh * engSpeedMult)),
    brakeForce: Number((base.brakeForce * brakeMult).toFixed(2)),
    lateralGrip: Number((base.lateralGrip * suspGripMult * tireGripMult).toFixed(2)),
    driftGrip: Number((base.driftGrip * tireDriftMult).toFixed(2)),
    steerSpeed: Number((base.steerSpeed * suspSteerMult).toFixed(2)),
    weightTransferFactor: Number((base.weightTransferFactor * suspRollMult).toFixed(2))
  };
}

/** Расчёт читаемых характеристик (0..100) и индекса класса PI (100..999) для интерфейса гаража */
export function computeCarStats(spec: VehiclePhysicsSpec): VehiclePerformanceStats {
  const clamp100 = (v: number) => Math.max(10, Math.min(100, Math.round(v)));

  const speed = clamp100(((spec.topSpeedKmh - 170) / 215) * 100);
  const acceleration = clamp100(((spec.engineForce - 4.5) / 10.5) * 100);
  const handling = clamp100(((spec.lateralGrip - 7.5) / 10.5) * 100);
  const braking = clamp100(((spec.brakeForce - 8.5) / 10.0) * 100);

  const avg = speed * 0.28 + acceleration * 0.30 + handling * 0.25 + braking * 0.17;
  const rating = Math.max(200, Math.min(999, Math.round(220 + avg * 7.6)));

  return { speed, acceleration, handling, braking, rating };
}
EOF

cat > src/config/cars.ts << 'EOF'
import {
  BodyStyle,
  ExhaustStyle,
  HeadlightStyle,
  SpoilerStyle,
  TaillightStyle,
  VehicleConfig
} from '../types';
import { getBrandName, USE_REAL_NAMES } from './brands';

interface CarBlueprint {
  id: string;
  brandId: string;
  modelName: string;
  fictionalModelName: string;
  year: number;
  price: number;
  unlockedByDefault?: boolean;
  defaultColor: string;
  bodyStyle: BodyStyle;
  length: number;
  width: number;
  height: number;
  wheelbase: number;
  wheelRadius?: number;
  wheelWidth?: number;
  spoiler: SpoilerStyle;
  headlights?: HeadlightStyle;
  taillights?: TaillightStyle;
  exhaust?: ExhaustStyle;
  roofRack?: boolean;
  massKg: number;
  engineForce: number;  // м/с²
  topSpeedKmh: number;
  brakeForce: number;   // м/с²
  lateralGrip: number;  // м/с²
  driftGrip?: number;
  gearRatios?: number[];
}

function defineCar(b: CarBlueprint): VehicleConfig {
  const defaultWheelR =
    b.bodyStyle === 'suv' ? 0.43 : b.bodyStyle === 'supercar' ? 0.35 : b.bodyStyle === 'hatch' ? 0.32 : 0.34;
  const defaultWheelW =
    b.bodyStyle === 'supercar' ? 0.30 : b.bodyStyle === 'suv' ? 0.29 : 0.26;

  return {
    id: b.id,
    brandId: b.brandId,
    modelName: b.modelName,
    fictionalModelName: b.fictionalModelName,
    year: b.year,
    price: b.price,
    unlockedByDefault: b.unlockedByDefault,
    visualType: 'procedural',
    // Подмена на 3D-модель в 1 клик: положите файл в public/models/<id>.glb и смените visualType на 'glb'
    modelUrl: `./models/${b.id}.glb`,
    glbScale: 1.0,
    defaultColor: b.defaultColor,
    dimensions: {
      length: b.length,
      width: b.width,
      height: b.height,
      wheelbase: b.wheelbase,
      trackWidth: Number((b.width * 0.85).toFixed(2)),
      wheelRadius: b.wheelRadius ?? defaultWheelR,
      wheelWidth: b.wheelWidth ?? defaultWheelW,
      hasSpoiler: b.spoiler !== 'none',
      bodyStyle: b.bodyStyle
    },
    visualStyle: {
      spoilerStyle: b.spoiler,
      headlightStyle: b.headlights ?? 'modern',
      taillightStyle: b.taillights ?? 'twin',
      exhaustStyle: b.exhaust ?? 'dual',
      roofRack: b.roofRack
    },
    physics: {
      massKg: b.massKg,
      engineForce: b.engineForce,
      topSpeedKmh: b.topSpeedKmh,
      brakeForce: b.brakeForce,
      lateralGrip: b.lateralGrip,
      driftGrip: b.driftGrip ?? Number((b.lateralGrip * 0.41).toFixed(2)),
      handbrakeGripMultiplier: b.bodyStyle === 'suv' ? 0.46 : 0.36,
      steerSpeed: b.bodyStyle === 'suv' ? 4.1 : b.bodyStyle === 'supercar' ? 5.2 : 4.8,
      maxSteerAngle: b.bodyStyle === 'suv' ? 0.52 : 0.56,
      weightTransferFactor: b.bodyStyle === 'suv' ? 1.32 : b.bodyStyle === 'supercar' ? 0.78 : 1.0,
      gearRatios: b.gearRatios ?? [3.2, 2.15, 1.55, 1.18, 0.94, 0.78]
    }
  };
}

/**
 * Автопарк из 54 машин (17 марок, 5 типов кузова: coupe, sedan, supercar, hatch, suv).
 * Стартовая машина: Toyota Supra RZ (MK4) — открыта сразу.
 */
export const CARS: VehicleConfig[] = [
  // ==================== TOYOTA (6) ====================
  defineCar({
    id: 'toyota_supra_mk4',
    brandId: 'toyota',
    modelName: 'Supra RZ (MK4)',
    fictionalModelName: 'Sakura GT (MK4)',
    year: 1998,
    price: 0,
    unlockedByDefault: true,
    defaultColor: '#e63946',
    bodyStyle: 'coupe',
    length: 4.52, width: 1.84, height: 1.27, wheelbase: 2.55,
    spoiler: 'wing', headlights: 'modern', taillights: 'quad', exhaust: 'single',
    massKg: 1510, engineForce: 7.4, topSpeedKmh: 255, brakeForce: 11.5, lateralGrip: 11.2, driftGrip: 4.6
  }),
  defineCar({
    id: 'toyota_supra_mk3',
    brandId: 'toyota',
    modelName: 'Supra 2.5GT Twin Turbo (MK3)',
    fictionalModelName: 'Sakura Turbo (MK3)',
    year: 1990,
    price: 16500,
    defaultColor: '#f1f5f9',
    bodyStyle: 'coupe',
    length: 4.62, width: 1.75, height: 1.30, wheelbase: 2.60,
    spoiler: 'lip', headlights: 'popup', taillights: 'bar', exhaust: 'single',
    massKg: 1560, engineForce: 6.7, topSpeedKmh: 242, brakeForce: 10.6, lateralGrip: 10.4, driftGrip: 4.2
  }),
  defineCar({
    id: 'toyota_supra_mk5',
    brandId: 'toyota',
    modelName: 'GR Supra (MK5)',
    fictionalModelName: 'Sakura GR (MK5)',
    year: 2022,
    price: 54000,
    defaultColor: '#facc15',
    bodyStyle: 'coupe',
    length: 4.38, width: 1.86, height: 1.29, wheelbase: 2.47,
    spoiler: 'lip', headlights: 'slim', taillights: 'twin', exhaust: 'dual',
    massKg: 1495, engineForce: 8.6, topSpeedKmh: 274, brakeForce: 12.6, lateralGrip: 12.1
  }),
  defineCar({
    id: 'toyota_ae86',
    brandId: 'toyota',
    modelName: 'Sprinter Trueno AE86',
    fictionalModelName: 'Hachiroku GT',
    year: 1985,
    price: 13500,
    defaultColor: '#f8fafc',
    bodyStyle: 'hatch',
    length: 4.20, width: 1.65, height: 1.33, wheelbase: 2.40,
    spoiler: 'lip', headlights: 'popup', taillights: 'twin', exhaust: 'single',
    massKg: 940, engineForce: 5.9, topSpeedKmh: 208, brakeForce: 10.5, lateralGrip: 10.8, driftGrip: 4.0
  }),
  defineCar({
    id: 'toyota_gr_yaris',
    brandId: 'toyota',
    modelName: 'GR Yaris',
    fictionalModelName: 'Kuroda Rally H',
    year: 2023,
    price: 36000,
    defaultColor: '#dc2626',
    bodyStyle: 'hatch',
    length: 4.00, width: 1.81, height: 1.45, wheelbase: 2.56,
    spoiler: 'wing', headlights: 'slim', taillights: 'twin', exhaust: 'dual',
    massKg: 1280, engineForce: 7.7, topSpeedKmh: 235, brakeForce: 12.0, lateralGrip: 12.2
  }),
  defineCar({
    id: 'toyota_land_cruiser',
    brandId: 'toyota',
    modelName: 'Land Cruiser 300 GR',
    fictionalModelName: 'Kuroda Atlas 300',
    year: 2023,
    price: 68000,
    defaultColor: '#1e293b',
    bodyStyle: 'suv',
    length: 4.98, width: 1.98, height: 1.92, wheelbase: 2.85,
    spoiler: 'none', headlights: 'modern', taillights: 'twin', exhaust: 'dual', roofRack: true,
    massKg: 2520, engineForce: 6.4, topSpeedKmh: 210, brakeForce: 9.8, lateralGrip: 9.2
  }),

  // ==================== NISSAN (7) ====================
  defineCar({
    id: 'nissan_skyline_r32',
    brandId: 'nissan',
    modelName: 'Skyline GT-R (R32)',
    fictionalModelName: 'Kaze R32',
    year: 1993,
    price: 34000,
    defaultColor: '#475569',
    bodyStyle: 'coupe',
    length: 4.54, width: 1.76, height: 1.34, wheelbase: 2.61,
    spoiler: 'wing', headlights: 'modern', taillights: 'quad', exhaust: 'single',
    massKg: 1430, engineForce: 7.7, topSpeedKmh: 256, brakeForce: 11.6, lateralGrip: 11.8
  }),
  defineCar({
    id: 'nissan_skyline_r34',
    brandId: 'nissan',
    modelName: 'Skyline GT-R V-Spec (R34)',
    fictionalModelName: 'Kaze R34 V-Spec',
    year: 1999,
    price: 62000,
    defaultColor: '#1d4ed8',
    bodyStyle: 'coupe',
    length: 4.60, width: 1.79, height: 1.36, wheelbase: 2.66,
    spoiler: 'gt_wing', headlights: 'modern', taillights: 'quad', exhaust: 'single',
    massKg: 1540, engineForce: 8.3, topSpeedKmh: 272, brakeForce: 12.2, lateralGrip: 12.3
  }),
  defineCar({
    id: 'nissan_silvia_s15',
    brandId: 'nissan',
    modelName: 'Silvia S15 Spec-R',
    fictionalModelName: 'Hayashi S15',
    year: 2000,
    price: 22500,
    defaultColor: '#facc15',
    bodyStyle: 'coupe',
    length: 4.44, width: 1.70, height: 1.29, wheelbase: 2.53,
    spoiler: 'wing', headlights: 'slim', taillights: 'twin', exhaust: 'single',
    massKg: 1240, engineForce: 7.2, topSpeedKmh: 245, brakeForce: 11.4, lateralGrip: 11.3, driftGrip: 4.1
  }),
  defineCar({
    id: 'nissan_350z',
    brandId: 'nissan',
    modelName: '350Z (Z33)',
    fictionalModelName: 'Fairway 350',
    year: 2004,
    price: 19500,
    defaultColor: '#f97316',
    bodyStyle: 'coupe',
    length: 4.31, width: 1.82, height: 1.32, wheelbase: 2.65,
    spoiler: 'lip', headlights: 'modern', taillights: 'vertical', exhaust: 'dual',
    massKg: 1470, engineForce: 7.3, topSpeedKmh: 250, brakeForce: 11.5, lateralGrip: 11.3, driftGrip: 4.3
  }),
  defineCar({
    id: 'nissan_370z',
    brandId: 'nissan',
    modelName: '370Z Nismo',
    fictionalModelName: 'Fairway 370 Pro',
    year: 2015,
    price: 32000,
    defaultColor: '#e2e8f0',
    bodyStyle: 'coupe',
    length: 4.33, width: 1.87, height: 1.31, wheelbase: 2.55,
    spoiler: 'wing', headlights: 'slim', taillights: 'vertical', exhaust: 'dual',
    massKg: 1525, engineForce: 7.9, topSpeedKmh: 262, brakeForce: 12.1, lateralGrip: 11.8
  }),
  defineCar({
    id: 'nissan_gtr_r35',
    brandId: 'nissan',
    modelName: 'GT-R Nismo (R35)',
    fictionalModelName: 'Kaze R35 Apex',
    year: 2022,
    price: 125000,
    defaultColor: '#cbd5e1',
    bodyStyle: 'coupe',
    length: 4.71, width: 1.90, height: 1.37, wheelbase: 2.78,
    spoiler: 'gt_wing', headlights: 'slim', taillights: 'quad', exhaust: 'quad',
    massKg: 1725, engineForce: 10.6, topSpeedKmh: 318, brakeForce: 13.6, lateralGrip: 13.2
  }),
  defineCar({
    id: 'nissan_180sx',
    brandId: 'nissan',
    modelName: '180SX Type X',
    fictionalModelName: 'Hayashi 180X',
    year: 1996,
    price: 15500,
    defaultColor: '#4c1d95',
    bodyStyle: 'coupe',
    length: 4.52, width: 1.70, height: 1.29, wheelbase: 2.48,
    spoiler: 'wing', headlights: 'popup', taillights: 'quad', exhaust: 'single',
    massKg: 1220, engineForce: 6.8, topSpeedKmh: 236, brakeForce: 10.8, lateralGrip: 10.9, driftGrip: 3.9
  }),

  // ==================== BMW (6) ====================
  defineCar({
    id: 'bmw_m3_e46',
    brandId: 'bmw',
    modelName: 'M3 (E46)',
    fictionalModelName: 'Bavaria B3 E46',
    year: 2003,
    price: 38000,
    defaultColor: '#0284c7',
    bodyStyle: 'coupe',
    length: 4.49, width: 1.78, height: 1.37, wheelbase: 2.73,
    spoiler: 'lip', headlights: 'round', taillights: 'twin', exhaust: 'quad',
    massKg: 1549, engineForce: 8.1, topSpeedKmh: 268, brakeForce: 12.1, lateralGrip: 12.0
  }),
  defineCar({
    id: 'bmw_m3_e92',
    brandId: 'bmw',
    modelName: 'M3 V8 (E92)',
    fictionalModelName: 'Bavaria B3 V8',
    year: 2011,
    price: 49000,
    defaultColor: '#f8fafc',
    bodyStyle: 'coupe',
    length: 4.62, width: 1.80, height: 1.42, wheelbase: 2.76,
    spoiler: 'lip', headlights: 'modern', taillights: 'twin', exhaust: 'quad',
    massKg: 1655, engineForce: 8.6, topSpeedKmh: 282, brakeForce: 12.5, lateralGrip: 12.2
  }),
  defineCar({
    id: 'bmw_m4_g82',
    brandId: 'bmw',
    modelName: 'M4 Competition',
    fictionalModelName: 'Bavaria B4 Comp',
    year: 2022,
    price: 78000,
    defaultColor: '#059669',
    bodyStyle: 'coupe',
    length: 4.79, width: 1.89, height: 1.39, wheelbase: 2.86,
    spoiler: 'lip', headlights: 'slim', taillights: 'twin', exhaust: 'quad',
    massKg: 1725, engineForce: 9.7, topSpeedKmh: 294, brakeForce: 13.1, lateralGrip: 12.7
  }),
  defineCar({
    id: 'bmw_m5_cs',
    brandId: 'bmw',
    modelName: 'M5 CS (F90)',
    fictionalModelName: 'Bavaria B5 CS',
    year: 2022,
    price: 112000,
    defaultColor: '#14532d',
    bodyStyle: 'sedan',
    length: 4.98, width: 1.90, height: 1.47, wheelbase: 2.98,
    spoiler: 'lip', headlights: 'slim', taillights: 'twin', exhaust: 'quad',
    massKg: 1825, engineForce: 10.3, topSpeedKmh: 308, brakeForce: 13.2, lateralGrip: 12.5
  }),
  defineCar({
    id: 'bmw_m2_f87',
    brandId: 'bmw',
    modelName: 'M2 Competition',
    fictionalModelName: 'Bavaria B2 Sport',
    year: 2020,
    price: 56000,
    defaultColor: '#06b6d4',
    bodyStyle: 'coupe',
    length: 4.46, width: 1.85, height: 1.41, wheelbase: 2.69,
    spoiler: 'lip', headlights: 'modern', taillights: 'twin', exhaust: 'quad',
    massKg: 1550, engineForce: 8.8, topSpeedKmh: 280, brakeForce: 12.6, lateralGrip: 12.3
  }),
  defineCar({
    id: 'bmw_x5m',
    brandId: 'bmw',
    modelName: 'X5 M Competition',
    fictionalModelName: 'Bavaria X5 Sport',
    year: 2023,
    price: 92000,
    defaultColor: '#1e3a8a',
    bodyStyle: 'suv',
    length: 4.94, width: 2.02, height: 1.75, wheelbase: 2.97,
    spoiler: 'lip', headlights: 'slim', taillights: 'twin', exhaust: 'quad',
    massKg: 2385, engineForce: 8.7, topSpeedKmh: 285, brakeForce: 11.4, lateralGrip: 10.8
  }),

  // ==================== MERCEDES-AMG (5) ====================
  defineCar({
    id: 'mercedes_amg_gt',
    brandId: 'mercedes',
    modelName: 'AMG GT R',
    fictionalModelName: 'Stuttgart GT-R',
    year: 2019,
    price: 138000,
    defaultColor: '#15803d',
    bodyStyle: 'supercar',
    length: 4.55, width: 2.00, height: 1.28, wheelbase: 2.63,
    spoiler: 'gt_wing', headlights: 'slim', taillights: 'bar', exhaust: 'center',
    massKg: 1630, engineForce: 10.2, topSpeedKmh: 318, brakeForce: 13.7, lateralGrip: 13.3
  }),
  defineCar({
    id: 'mercedes_c63',
    brandId: 'mercedes',
    modelName: 'C63 S AMG',
    fictionalModelName: 'Stuttgart C63 V8',
    year: 2018,
    price: 72000,
    defaultColor: '#64748b',
    bodyStyle: 'sedan',
    length: 4.76, width: 1.84, height: 1.43, wheelbase: 2.84,
    spoiler: 'lip', headlights: 'modern', taillights: 'twin', exhaust: 'quad',
    massKg: 1715, engineForce: 9.2, topSpeedKmh: 290, brakeForce: 12.6, lateralGrip: 12.1
  }),
  defineCar({
    id: 'mercedes_e63',
    brandId: 'mercedes',
    modelName: 'E63 S 4MATIC+',
    fictionalModelName: 'Stuttgart E63',
    year: 2021,
    price: 96000,
    defaultColor: '#111827',
    bodyStyle: 'sedan',
    length: 4.99, width: 1.91, height: 1.46, wheelbase: 2.94,
    spoiler: 'lip', headlights: 'slim', taillights: 'twin', exhaust: 'quad',
    massKg: 1955, engineForce: 9.8, topSpeedKmh: 300, brakeForce: 12.8, lateralGrip: 12.2
  }),
  defineCar({
    id: 'mercedes_a45s',
    brandId: 'mercedes',
    modelName: 'A45 S AMG',
    fictionalModelName: 'Stuttgart A45',
    year: 2022,
    price: 48000,
    defaultColor: '#facc15',
    bodyStyle: 'hatch',
    length: 4.44, width: 1.85, height: 1.41, wheelbase: 2.73,
    spoiler: 'wing', headlights: 'slim', taillights: 'twin', exhaust: 'quad',
    massKg: 1635, engineForce: 8.7, topSpeedKmh: 270, brakeForce: 12.4, lateralGrip: 12.2
  }),
  defineCar({
    id: 'mercedes_g63',
    brandId: 'mercedes',
    modelName: 'G63 AMG',
    fictionalModelName: 'Stuttgart G-Class',
    year: 2023,
    price: 135000,
    defaultColor: '#18181b',
    bodyStyle: 'suv',
    length: 4.87, width: 1.98, height: 1.97, wheelbase: 2.89,
    spoiler: 'none', headlights: 'round', taillights: 'twin', exhaust: 'dual', roofRack: true,
    massKg: 2560, engineForce: 8.1, topSpeedKmh: 240, brakeForce: 10.6, lateralGrip: 9.8
  }),

  // ==================== PORSCHE (5) ====================
  defineCar({
    id: 'porsche_911_carrera',
    brandId: 'porsche',
    modelName: '911 Carrera S (992)',
    fictionalModelName: 'Zuffen 992 S',
    year: 2021,
    price: 108000,
    defaultColor: '#e2e8f0',
    bodyStyle: 'coupe',
    length: 4.52, width: 1.85, height: 1.30, wheelbase: 2.45,
    spoiler: 'lip', headlights: 'round', taillights: 'bar', exhaust: 'dual',
    massKg: 1515, engineForce: 9.8, topSpeedKmh: 308, brakeForce: 13.6, lateralGrip: 13.1
  }),
  defineCar({
    id: 'porsche_911_gt3',
    brandId: 'porsche',
    modelName: '911 GT3 (992)',
    fictionalModelName: 'Zuffen 992 Track',
    year: 2022,
    price: 168000,
    defaultColor: '#0284c7',
    bodyStyle: 'supercar',
    length: 4.57, width: 1.85, height: 1.28, wheelbase: 2.46,
    spoiler: 'gt_wing', headlights: 'round', taillights: 'bar', exhaust: 'center',
    massKg: 1435, engineForce: 10.4, topSpeedKmh: 320, brakeForce: 14.3, lateralGrip: 14.0
  }),
  defineCar({
    id: 'porsche_718_cayman',
    brandId: 'porsche',
    modelName: '718 Cayman GT4',
    fictionalModelName: 'Zuffen 718 GT',
    year: 2021,
    price: 88000,
    defaultColor: '#facc15',
    bodyStyle: 'coupe',
    length: 4.46, width: 1.80, height: 1.27, wheelbase: 2.48,
    spoiler: 'wing', headlights: 'round', taillights: 'bar', exhaust: 'dual',
    massKg: 1420, engineForce: 9.1, topSpeedKmh: 302, brakeForce: 13.4, lateralGrip: 13.4
  }),
  defineCar({
    id: 'porsche_taycan',
    brandId: 'porsche',
    modelName: 'Taycan Turbo S',
    fictionalModelName: 'Zuffen Volt S',
    year: 2023,
    price: 142000,
    defaultColor: '#f1f5f9',
    bodyStyle: 'sedan',
    length: 4.96, width: 1.97, height: 1.38, wheelbase: 2.90,
    spoiler: 'lip', headlights: 'slim', taillights: 'bar', exhaust: 'dual',
    massKg: 2295, engineForce: 11.1, topSpeedKmh: 265, brakeForce: 13.2, lateralGrip: 12.6
  }),
  defineCar({
    id: 'porsche_cayenne_gt',
    brandId: 'porsche',
    modelName: 'Cayenne Turbo GT',
    fictionalModelName: 'Zuffen Atlas GT',
    year: 2023,
    price: 128000,
    defaultColor: '#475569',
    bodyStyle: 'suv',
    length: 4.94, width: 1.99, height: 1.64, wheelbase: 2.89,
    spoiler: 'wing', headlights: 'modern', taillights: 'bar', exhaust: 'center',
    massKg: 2220, engineForce: 9.6, topSpeedKmh: 300, brakeForce: 12.4, lateralGrip: 11.7
  }),

  // ==================== MAZDA (2) ====================
  defineCar({
    id: 'mazda_rx7_fd',
    brandId: 'mazda',
    modelName: 'RX-7 Spirit R (FD3S)',
    fictionalModelName: 'Hirota R7 FD',
    year: 2002,
    price: 42000,
    defaultColor: '#facc15',
    bodyStyle: 'coupe',
    length: 4.29, width: 1.76, height: 1.23, wheelbase: 2.43,
    spoiler: 'wing', headlights: 'popup', taillights: 'bar', exhaust: 'single',
    massKg: 1270, engineForce: 8.0, topSpeedKmh: 265, brakeForce: 12.0, lateralGrip: 12.2, driftGrip: 4.3
  }),
  defineCar({
    id: 'mazda_mx5_nd',
    brandId: 'mazda',
    modelName: 'MX-5 Miata RF',
    fictionalModelName: 'Hirota Roadster',
    year: 2022,
    price: 17500,
    defaultColor: '#dc2626',
    bodyStyle: 'coupe',
    length: 3.92, width: 1.74, height: 1.24, wheelbase: 2.31,
    spoiler: 'none', headlights: 'slim', taillights: 'round' as never || 'twin', exhaust: 'dual',
    massKg: 1090, engineForce: 6.4, topSpeedKmh: 220, brakeForce: 11.4, lateralGrip: 11.8
  }),

  // ==================== HONDA (3) ====================
  defineCar({
    id: 'honda_civic_fl5',
    brandId: 'honda',
    modelName: 'Civic Type R (FL5)',
    fictionalModelName: 'Aoyama R-Hatch',
    year: 2023,
    price: 35000,
    defaultColor: '#f8fafc',
    bodyStyle: 'hatch',
    length: 4.59, width: 1.89, height: 1.41, wheelbase: 2.73,
    spoiler: 'gt_wing', headlights: 'slim', taillights: 'bar', exhaust: 'center',
    massKg: 1430, engineForce: 7.9, topSpeedKmh: 275, brakeForce: 12.4, lateralGrip: 12.4
  }),
  defineCar({
    id: 'honda_s2000',
    brandId: 'honda',
    modelName: 'S2000 CR',
    fictionalModelName: 'Aoyama S2K',
    year: 2008,
    price: 27500,
    defaultColor: '#06b6d4',
    bodyStyle: 'coupe',
    length: 4.12, width: 1.75, height: 1.29, wheelbase: 2.40,
    spoiler: 'wing', headlights: 'slim', taillights: 'twin', exhaust: 'dual',
    massKg: 1275, engineForce: 7.4, topSpeedKmh: 245, brakeForce: 11.9, lateralGrip: 12.1
  }),
  defineCar({
    id: 'honda_nsx_na1',
    brandId: 'honda',
    modelName: 'NSX-R (NA1)',
    fictionalModelName: 'Aoyama Apex 92',
    year: 1995,
    price: 86000,
    defaultColor: '#e63946',
    bodyStyle: 'supercar',
    length: 4.42, width: 1.81, height: 1.17, wheelbase: 2.53,
    spoiler: 'wing', headlights: 'popup', taillights: 'bar', exhaust: 'dual',
    massKg: 1230, engineForce: 8.5, topSpeedKmh: 275, brakeForce: 12.8, lateralGrip: 13.0
  }),

  // ==================== SUBARU (2) ====================
  defineCar({
    id: 'subaru_wrx_sti',
    brandId: 'subaru',
    modelName: 'Impreza WRX STI',
    fictionalModelName: 'Fujiwara Rally S',
    year: 2006,
    price: 29000,
    defaultColor: '#1d4ed8',
    bodyStyle: 'sedan',
    length: 4.46, width: 1.74, height: 1.44, wheelbase: 2.54,
    spoiler: 'gt_wing', headlights: 'modern', taillights: 'twin', exhaust: 'single',
    massKg: 1495, engineForce: 8.0, topSpeedKmh: 255, brakeForce: 11.8, lateralGrip: 12.1
  }),
  defineCar({
    id: 'subaru_brz',
    brandId: 'subaru',
    modelName: 'BRZ tS',
    fictionalModelName: 'Fujiwara Boxer GT',
    year: 2023,
    price: 23500,
    defaultColor: '#2563eb',
    bodyStyle: 'coupe',
    length: 4.27, width: 1.78, height: 1.31, wheelbase: 2.58,
    spoiler: 'lip', headlights: 'slim', taillights: 'twin', exhaust: 'dual',
    massKg: 1280, engineForce: 7.0, topSpeedKmh: 230, brakeForce: 11.6, lateralGrip: 11.8, driftGrip: 4.2
  }),

  // ==================== MITSUBISHI (2) ====================
  defineCar({
    id: 'mitsubishi_evo9',
    brandId: 'mitsubishi',
    modelName: 'Lancer Evolution IX MR',
    fictionalModelName: 'Sanbishi Evo 9',
    year: 2006,
    price: 31000,
    defaultColor: '#e63946',
    bodyStyle: 'sedan',
    length: 4.49, width: 1.77, height: 1.45, wheelbase: 2.63,
    spoiler: 'gt_wing', headlights: 'slim', taillights: 'twin', exhaust: 'single',
    massKg: 1470, engineForce: 8.2, topSpeedKmh: 258, brakeForce: 12.0, lateralGrip: 12.3
  }),
  defineCar({
    id: 'mitsubishi_3000gt',
    brandId: 'mitsubishi',
    modelName: '3000GT VR-4',
    fictionalModelName: 'Sanbishi GTO',
    year: 1996,
    price: 24500,
    defaultColor: '#111827',
    bodyStyle: 'coupe',
    length: 4.56, width: 1.84, height: 1.29, wheelbase: 2.47,
    spoiler: 'wing', headlights: 'modern', taillights: 'bar', exhaust: 'quad',
    massKg: 1690, engineForce: 7.5, topSpeedKmh: 258, brakeForce: 11.3, lateralGrip: 11.4
  }),

  // ==================== AUDI (3) ====================
  defineCar({
    id: 'audi_r8_v10',
    brandId: 'audi',
    modelName: 'R8 V10 Performance',
    fictionalModelName: 'Ingol V10 GT',
    year: 2022,
    price: 158000,
    defaultColor: '#64748b',
    bodyStyle: 'supercar',
    length: 4.43, width: 1.94, height: 1.24, wheelbase: 2.65,
    spoiler: 'gt_wing', headlights: 'slim', taillights: 'twin', exhaust: 'dual',
    massKg: 1595, engineForce: 10.7, topSpeedKmh: 331, brakeForce: 13.9, lateralGrip: 13.5
  }),
  defineCar({
    id: 'audi_rs3',
    brandId: 'audi',
    modelName: 'RS3 Sportback',
    fictionalModelName: 'Ingol R3 Hatch',
    year: 2023,
    price: 47000,
    defaultColor: '#84cc16',
    bodyStyle: 'hatch',
    length: 4.39, width: 1.85, height: 1.44, wheelbase: 2.63,
    spoiler: 'lip', headlights: 'slim', taillights: 'twin', exhaust: 'dual',
    massKg: 1570, engineForce: 8.8, topSpeedKmh: 280, brakeForce: 12.5, lateralGrip: 12.3
  }),
  defineCar({
    id: 'audi_rsq8',
    brandId: 'audi',
    modelName: 'RS Q8',
    fictionalModelName: 'Ingol Q8 Sport',
    year: 2023,
    price: 104000,
    defaultColor: '#1e293b',
    bodyStyle: 'suv',
    length: 5.01, width: 2.00, height: 1.69, wheelbase: 3.00,
    spoiler: 'lip', headlights: 'slim', taillights: 'bar', exhaust: 'dual',
    massKg: 2390, engineForce: 8.9, topSpeedKmh: 295, brakeForce: 11.8, lateralGrip: 11.1
  }),

  // ==================== VOLKSWAGEN (1) ====================
  defineCar({
    id: 'vw_golf_r',
    brandId: 'volkswagen',
    modelName: 'Golf R (Mk8)',
    fictionalModelName: 'Wolfsberg R8',
    year: 2023,
    price: 33000,
    defaultColor: '#2563eb',
    bodyStyle: 'hatch',
    length: 4.29, width: 1.79, height: 1.46, wheelbase: 2.63,
    spoiler: 'wing', headlights: 'slim', taillights: 'twin', exhaust: 'quad',
    massKg: 1550, engineForce: 8.0, topSpeedKmh: 265, brakeForce: 12.0, lateralGrip: 11.9
  }),

  // ==================== FORD (3) ====================
  defineCar({
    id: 'ford_mustang_gt500',
    brandId: 'ford',
    modelName: 'Mustang Shelby GT500',
    fictionalModelName: 'Dearborn Stallion 500',
    year: 2022,
    price: 76000,
    defaultColor: '#1d4ed8',
    bodyStyle: 'coupe',
    length: 4.81, width: 1.95, height: 1.38, wheelbase: 2.72,
    spoiler: 'gt_wing', headlights: 'slim', taillights: 'vertical', exhaust: 'quad',
    massKg: 1890, engineForce: 9.9, topSpeedKmh: 295, brakeForce: 12.9, lateralGrip: 12.1
  }),
  defineCar({
    id: 'ford_focus_rs',
    brandId: 'ford',
    modelName: 'Focus RS',
    fictionalModelName: 'Dearborn Rally RS',
    year: 2018,
    price: 28000,
    defaultColor: '#06b6d4',
    bodyStyle: 'hatch',
    length: 4.39, width: 1.82, height: 1.47, wheelbase: 2.65,
    spoiler: 'wing', headlights: 'modern', taillights: 'twin', exhaust: 'dual',
    massKg: 1599, engineForce: 7.8, topSpeedKmh: 266, brakeForce: 11.9, lateralGrip: 12.0
  }),
  defineCar({
    id: 'ford_raptor',
    brandId: 'ford',
    modelName: 'F-150 Raptor R',
    fictionalModelName: 'Dearborn Titan R',
    year: 2023,
    price: 84000,
    defaultColor: '#f97316',
    bodyStyle: 'suv',
    length: 5.45, width: 2.15, height: 1.98, wheelbase: 3.30,
    wheelRadius: 0.48, wheelWidth: 0.34,
    spoiler: 'none', headlights: 'modern', taillights: 'vertical', exhaust: 'dual', roofRack: true,
    massKg: 2680, engineForce: 8.2, topSpeedKmh: 215, brakeForce: 10.1, lateralGrip: 9.5
  }),

  // ==================== CHEVROLET (2) ====================
  defineCar({
    id: 'chevy_corvette_c8',
    brandId: 'chevrolet',
    modelName: 'Corvette Z06 (C8)',
    fictionalModelName: 'Detroit Stingray Z',
    year: 2023,
    price: 118000,
    defaultColor: '#e63946',
    bodyStyle: 'supercar',
    length: 4.69, width: 2.02, height: 1.23, wheelbase: 2.72,
    spoiler: 'gt_wing', headlights: 'slim', taillights: 'quad', exhaust: 'center',
    massKg: 1560, engineForce: 10.8, topSpeedKmh: 315, brakeForce: 13.8, lateralGrip: 13.5
  }),
  defineCar({
    id: 'chevy_camaro_zl1',
    brandId: 'chevrolet',
    modelName: 'Camaro ZL1 1LE',
    fictionalModelName: 'Detroit Panther ZL',
    year: 2021,
    price: 66000,
    defaultColor: '#facc15',
    bodyStyle: 'coupe',
    length: 4.78, width: 1.90, height: 1.35, wheelbase: 2.81,
    spoiler: 'gt_wing', headlights: 'slim', taillights: 'quad', exhaust: 'quad',
    massKg: 1730, engineForce: 9.4, topSpeedKmh: 300, brakeForce: 12.9, lateralGrip: 12.5
  }),

  // ==================== DODGE (2) ====================
  defineCar({
    id: 'dodge_challenger_hellcat',
    brandId: 'dodge',
    modelName: 'Challenger SRT Hellcat',
    fictionalModelName: 'Auburn Demon V8',
    year: 2021,
    price: 64000,
    defaultColor: '#4c1d95',
    bodyStyle: 'coupe',
    length: 5.02, width: 1.99, height: 1.46, wheelbase: 2.95,
    spoiler: 'lip', headlights: 'round', taillights: 'bar', exhaust: 'dual',
    massKg: 2010, engineForce: 9.7, topSpeedKmh: 315, brakeForce: 11.8, lateralGrip: 10.9, driftGrip: 4.1
  }),
  defineCar({
    id: 'dodge_charger_srt',
    brandId: 'dodge',
    modelName: 'Charger SRT Redeye',
    fictionalModelName: 'Auburn Fury Sedan',
    year: 2022,
    price: 69000,
    defaultColor: '#dc2626',
    bodyStyle: 'sedan',
    length: 5.10, width: 1.99, height: 1.48, wheelbase: 3.05,
    spoiler: 'lip', headlights: 'slim', taillights: 'bar', exhaust: 'dual',
    massKg: 2080, engineForce: 9.8, topSpeedKmh: 320, brakeForce: 11.7, lateralGrip: 10.8
  }),

  // ==================== FERRARI (2) ====================
  defineCar({
    id: 'ferrari_488_pista',
    brandId: 'ferrari',
    modelName: '488 Pista',
    fictionalModelName: 'Maranello 488 Corsa',
    year: 2020,
    price: 245000,
    defaultColor: '#dc2626',
    bodyStyle: 'supercar',
    length: 4.60, width: 1.98, height: 1.21, wheelbase: 2.65,
    spoiler: 'lip', headlights: 'slim', taillights: 'twin', exhaust: 'dual',
    massKg: 1385, engineForce: 11.4, topSpeedKmh: 340, brakeForce: 14.4, lateralGrip: 14.0
  }),
  defineCar({
    id: 'ferrari_f40',
    brandId: 'ferrari',
    modelName: 'F40',
    fictionalModelName: 'Maranello M40',
    year: 1989,
    price: 295000,
    defaultColor: '#e63946',
    bodyStyle: 'supercar',
    length: 4.36, width: 1.97, height: 1.12, wheelbase: 2.45,
    spoiler: 'wing', headlights: 'popup', taillights: 'quad', exhaust: 'center',
    massKg: 1250, engineForce: 10.5, topSpeedKmh: 324, brakeForce: 13.3, lateralGrip: 13.2
  }),

  // ==================== LAMBORGHINI (2) ====================
  defineCar({
    id: 'lambo_huracan_sto',
    brandId: 'lamborghini',
    modelName: 'Huracán STO',
    fictionalModelName: 'Toro Tempesta STO',
    year: 2022,
    price: 265000,
    defaultColor: '#06b6d4',
    bodyStyle: 'supercar',
    length: 4.55, width: 1.95, height: 1.22, wheelbase: 2.62,
    spoiler: 'gt_wing', headlights: 'slim', taillights: 'bar', exhaust: 'center',
    massKg: 1339, engineForce: 11.3, topSpeedKmh: 315, brakeForce: 14.5, lateralGrip: 14.2
  }),
  defineCar({
    id: 'lambo_urus',
    brandId: 'lamborghini',
    modelName: 'Urus Performante',
    fictionalModelName: 'Toro Bison GT',
    year: 2023,
    price: 175000,
    defaultColor: '#facc15',
    bodyStyle: 'suv',
    length: 5.14, width: 2.02, height: 1.62, wheelbase: 3.00,
    spoiler: 'wing', headlights: 'slim', taillights: 'bar', exhaust: 'quad',
    massKg: 2150, engineForce: 9.8, topSpeedKmh: 306, brakeForce: 12.6, lateralGrip: 11.9
  }),

  // ==================== MCLAREN (1) ====================
  defineCar({
    id: 'mclaren_720s',
    brandId: 'mclaren',
    modelName: '720S Coupe',
    fictionalModelName: 'Woking 720 Aero',
    year: 2021,
    price: 275000,
    defaultColor: '#f97316',
    bodyStyle: 'supercar',
    length: 4.54, width: 1.93, height: 1.20, wheelbase: 2.67,
    spoiler: 'lip', headlights: 'slim', taillights: 'bar', exhaust: 'center',
    massKg: 1419, engineForce: 11.6, topSpeedKmh: 342, brakeForce: 14.4, lateralGrip: 13.9
  })
];

export function getCarById(id: string): VehicleConfig {
  return CARS.find((c) => c.id === id) ?? CARS[0];
}

export function getCarDisplayName(car: VehicleConfig): string {
  const brand = getBrandName(car.brandId);
  const model = USE_REAL_NAMES ? car.modelName : car.fictionalModelName;
  return `${brand} ${model}`;
}

export function getCarsByBrand(brandId: string | 'all'): VehicleConfig[] {
  if (brandId === 'all') return CARS;
  return CARS.filter((c) => c.brandId === brandId);
}
EOF

cat > src/core/SaveManager.ts << 'EOF'
import { CARS, getCarById } from '../config/cars';
import { createDefaultTuning, createDefaultUpgrades } from '../config/tuning';
import { createDefaultCharacter, getDefaultOwnedWardrobeIds } from '../config/wardrobe';
import {
  CharacterProfile,
  DriveCameraMode,
  PaintConfig,
  QualitySettings,
  SaveData,
  TimeMode,
  UpgradeCategory,
  UpgradeLevel,
  VehicleTuningConfig,
  VehicleUpgrades
} from '../types';

const STORAGE_KEY = 'horizon_mobile_save_v1';
const SAVE_VERSION = 4;

function createDefaultSave(): SaveData {
  const starterCar = CARS[0];
  const starterTuning = createDefaultTuning(starterCar.defaultColor);

  return {
    version: SAVE_VERSION,
    money: 45000,
    selectedCarId: starterCar.id,
    ownedCarIds: [starterCar.id],
    carPaints: {
      [starterCar.id]: { ...starterTuning.paint }
    },
    carTunings: {
      [starterCar.id]: starterTuning
    },
    carUnlockedParts: {},
    carMaxUpgrades: {
      [starterCar.id]: createDefaultUpgrades()
    },
    character: createDefaultCharacter(),
    ownedWardrobeIds: getDefaultOwnedWardrobeIds(),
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

      const mergedWardrobe = new Set<string>([
        ...defaults.ownedWardrobeIds,
        ...(Array.isArray(parsed.ownedWardrobeIds) ? parsed.ownedWardrobeIds : [])
      ]);

      const parsedChar = parsed.character;
      const mergedCharacter: CharacterProfile = {
        ...defaults.character,
        ...(parsedChar ?? {}),
        itemColors: {
          ...(defaults.character.itemColors ?? {}),
          ...(parsedChar?.itemColors ?? {})
        }
      };

      const ownedCarIds =
        Array.isArray(parsed.ownedCarIds) && parsed.ownedCarIds.length > 0
          ? Array.from(new Set([CARS[0].id, ...parsed.ownedCarIds]))
          : defaults.ownedCarIds;

      const selectedCarId =
        parsed.selectedCarId && ownedCarIds.includes(parsed.selectedCarId)
          ? parsed.selectedCarId
          : ownedCarIds[0];

      // Миграция покрасок из v1-v3 в единую структуру carTunings (v4)
      const carPaints = { ...defaults.carPaints, ...(parsed.carPaints ?? {}) };
      const carTunings: Record<string, VehicleTuningConfig> = {
        ...(parsed.carTunings ?? {})
      };

      for (const carId of ownedCarIds) {
        const car = getCarById(carId);
        const baseTuning = createDefaultTuning(car.defaultColor);
        const existing = carTunings[carId];
        const legacyPaint = carPaints[carId];

        carTunings[carId] = {
          ...baseTuning,
          ...(existing ?? {}),
          paint: {
            ...baseTuning.paint,
            ...(legacyPaint ?? {}),
            ...(existing?.paint ?? {})
          },
          upgrades: {
            ...baseTuning.upgrades,
            ...(existing?.upgrades ?? {})
          }
        };
      }

      return {
        ...defaults,
        ...parsed,
        version: SAVE_VERSION,
        selectedCarId,
        ownedCarIds,
        carPaints,
        carTunings,
        carUnlockedParts: { ...(parsed.carUnlockedParts ?? {}) },
        carMaxUpgrades: { ...(parsed.carMaxUpgrades ?? {}) },
        quality: { ...defaults.quality, ...(parsed.quality ?? {}) },
        character: mergedCharacter,
        ownedWardrobeIds: Array.from(mergedWardrobe)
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

  public getMoney(): number {
    return this.data.money;
  }

  public addMoney(amount: number): void {
    this.data.money = Math.max(0, Math.round(this.data.money + amount));
    this.scheduleSave(150);
  }

  // ==================== АВТОПАРК ====================
  public getSelectedCarId(): string {
    return this.data.selectedCarId;
  }

  public ownsCar(carId: string): boolean {
    return this.data.ownedCarIds.includes(carId);
  }

  public selectCar(carId: string): boolean {
    if (!this.ownsCar(carId)) return false;
    this.data.selectedCarId = carId;
    this.dirty = true;
    this.flush();
    return true;
  }

  public purchaseCar(carId: string, price: number): boolean {
    if (this.ownsCar(carId)) return true;
    if (this.data.money < price) return false;
    this.data.money -= price;
    this.data.ownedCarIds.push(carId);
    const car = getCarById(carId);
    if (!this.data.carTunings[carId]) {
      this.data.carTunings[carId] = createDefaultTuning(car.defaultColor);
    }
    this.data.selectedCarId = carId;
    this.dirty = true;
    this.flush();
    return true;
  }

  // ==================== ТЮНИНГ И ПОКРАСКА ====================
  public getCarTuning(carId: string, fallbackColor?: string): VehicleTuningConfig {
    const car = getCarById(carId);
    const base = createDefaultTuning(fallbackColor ?? car.defaultColor);
    const saved = this.data.carTunings[carId];
    if (!saved) return base;
    return {
      ...base,
      ...saved,
      paint: { ...base.paint, ...saved.paint },
      upgrades: { ...base.upgrades, ...saved.upgrades }
    };
  }

  public setCarTuning(carId: string, tuning: VehicleTuningConfig, immediate = false): void {
    this.data.carTunings[carId] = {
      ...tuning,
      paint: { ...tuning.paint },
      upgrades: { ...tuning.upgrades }
    };
    this.data.carPaints[carId] = { ...tuning.paint };
    if (immediate) {
      this.dirty = true;
      this.flush();
    } else {
      this.scheduleSave(250);
    }
  }

  public isCarPartOwned(carId: string, partKey: string, price: number): boolean {
    if (price <= 0) return true;
    const list = this.data.carUnlockedParts[carId];
    return Array.isArray(list) && list.includes(partKey);
  }

  public purchaseCarPart(carId: string, partKey: string, price: number): boolean {
    if (this.isCarPartOwned(carId, partKey, price)) return true;
    if (this.data.money < price) return false;
    this.data.money -= price;
    if (!this.data.carUnlockedParts[carId]) this.data.carUnlockedParts[carId] = [];
    this.data.carUnlockedParts[carId].push(partKey);
    this.dirty = true;
    this.flush();
    return true;
  }

  public getCarMaxUpgradeLevel(carId: string, category: UpgradeCategory): UpgradeLevel {
    const maxMap = this.data.carMaxUpgrades[carId];
    const current = this.data.carTunings[carId]?.upgrades?.[category] ?? 0;
    const stored = maxMap?.[category] ?? 0;
    return Math.max(current, stored) as UpgradeLevel;
  }

  public purchaseCarUpgrade(
    carId: string,
    category: UpgradeCategory,
    level: UpgradeLevel,
    price: number
  ): boolean {
    const maxOwned = this.getCarMaxUpgradeLevel(carId, category);
    if (level <= maxOwned) return true;
    if (this.data.money < price) return false;

    this.data.money -= price;
    if (!this.data.carMaxUpgrades[carId]) {
      this.data.carMaxUpgrades[carId] = createDefaultUpgrades();
    }
    this.data.carMaxUpgrades[carId][category] = level;
    this.dirty = true;
    this.flush();
    return true;
  }

  // Обратная совместимость с вызовами Шагов 1–2
  public getCarPaint(carId: string, fallbackColor: string): PaintConfig {
    return this.getCarTuning(carId, fallbackColor).paint;
  }

  public setCarPaint(carId: string, paint: PaintConfig, immediate = false): void {
    const tuning = this.getCarTuning(carId, paint.color);
    tuning.paint = { ...paint };
    this.setCarTuning(carId, tuning, immediate);
  }

  // ==================== ПЕРСОНАЖ И ГАРДЕРОБ ====================
  public getCharacter(): CharacterProfile {
    return {
      ...this.data.character,
      itemColors: { ...(this.data.character.itemColors ?? {}) }
    };
  }

  public setCharacter(profile: CharacterProfile, immediate = false): void {
    this.data.character = {
      ...profile,
      itemColors: { ...(profile.itemColors ?? {}) }
    };
    if (immediate) {
      this.dirty = true;
      this.flush();
    } else {
      this.scheduleSave(200);
    }
  }

  public ownsWardrobeItem(itemId: string): boolean {
    return this.data.ownedWardrobeIds.includes(itemId);
  }

  public purchaseWardrobeItem(itemId: string, price: number): boolean {
    if (this.ownsWardrobeItem(itemId)) return true;
    if (this.data.money < price) return false;
    this.data.money -= price;
    this.data.ownedWardrobeIds.push(itemId);
    this.dirty = true;
    this.flush();
    return true;
  }

  // ==================== НАСТРОЙКИ ====================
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

echo "=== Проверка TypeScript после Части 1 Шага 3 ==="
npx tsc --noEmit
echo "=== Часть 1 Шага 3 успешно применена! Напишите «дальше» для step3_part2.sh ==="
