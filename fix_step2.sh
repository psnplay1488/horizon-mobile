#!/usr/bin/env bash
set -e

echo "=== Применение Части 1: фикс физики + система персонажа и гардероба ==="

cat > src/physics/VehiclePhysics.ts << 'EOF'
import { MathUtils } from 'three';
import { InputState, RoadAnchor, VehicleConfig, VehicleState } from '../types';

/**
 * КОНВЕНЦИИ:
 * - heading = 0 => перед вдоль +Z; forward = (sin(h), 0, cos(h)); right = (-cos(h), 0, sin(h)).
 * - Рост heading (+) = поворот ВЛЕВО (совпадает с root.rotation.y = state.heading).
 * - input.steer: -1 (влево) .. +1 (вправо). steerAngle > 0 = поворот колёс ВПРАВО (pivot.rotation.y = -steerAngle).
 * - engineForce / brakeForce / lateralGrip / driftGrip заданы в м/с².
 *
 * СОХРАНЕНИЕ ЭНЕРГИИ В ДРИФТЕ:
 * 1) Тяга/тормоз и векторное сопротивление обновляют мировую скорость (vx, vz).
 * 2) Затем поворачивается heading, и (vx, vz) точно проецируются в новый базис (матрица поворота сохраняет норму).
 * 3) Боковое трение шин и боковое сопротивление только ГАСЯТ скорость, не создавая энергию из воздуха.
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
  private readonly MAX_LATERAL_SPEED_MS = 28.0; // Предел бокового скольжения (~100 км/ч)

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
    const topSpeedMs = p.topSpeedKmh / 3.6;

    // 1. Текущий базис машины
    const oldSin = Math.sin(s.heading);
    const oldCos = Math.cos(s.heading);
    const oldFwdX = oldSin, oldFwdZ = oldCos;
    const oldRightX = -oldCos, oldRightZ = oldSin;

    let vFwd = s.vx * oldFwdX + s.vz * oldFwdZ;
    let vRight = s.vx * oldRightX + s.vz * oldRightZ;
    const absSpeed = Math.hypot(vFwd, vRight);

    // 2. Скоростно-зависимый руль (плавно уменьшаем угол на высоких скоростях)
    const speedSteerScale = 1 / (1 + Math.pow(absSpeed / 18, 1.55));
    const targetSteer = input.steer * p.maxSteerAngle * Math.max(0.18, speedSteerScale);
    const steerRate = input.steer === 0 ? p.steerSpeed * 1.45 : p.steerSpeed;
    s.steerAngle += (targetSteer - s.steerAngle) * Math.min(1, steerRate * h);

    // 3. Продольные силы: газ, тормоз, задний ход (gear = -1)
    let driveAccel = 0;
    let braking = false;
    let reversing = false;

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

    // Ручник замедляет заднюю ось (гасит продольную скорость при удержании)
    if (input.handbrake && Math.abs(vFwd) > 0.3) {
      driveAccel -= Math.sign(vFwd) * p.brakeForce * 0.42;
      braking = true;
    }

    const prevVFwd = vFwd;
    vFwd += driveAccel * h;

    if (braking && !reversing && prevVFwd > 0 && vFwd < 0) vFwd = 0;
    if (braking && reversing && prevVFwd < 0 && vFwd > 0) vFwd = 0;
    if (Math.abs(vFwd) < 0.06 && Math.abs(vRight) < 0.06 && input.throttle < 0.01 && input.brake < 0.01) {
      vFwd = 0;
      vRight = 0;
    }

    // Возвращаем промежуточную скорость в мировые координаты (в СТАРОМ базисе)
    let worldVx = vFwd * oldFwdX + vRight * oldRightX;
    let worldVz = vFwd * oldFwdZ + vRight * oldRightZ;

    // 4. Векторное аэродинамическое сопротивление + качение (действуют на ОБЕ компоненты)
    const worldSpeed = Math.hypot(worldVx, worldVz);
    let dragDecel = 0;
    if (worldSpeed > 0.02) {
      // Реалистичный коэффициент лобового сопротивления спорткара (~Cd*A*rho / 2m)
      const aeroCoeff = 0.00032;
      const aeroDecel = aeroCoeff * worldSpeed * worldSpeed;
      const rollingDecel = 0.38 + 0.01 * worldSpeed;
      dragDecel = aeroDecel + rollingDecel;
      const newSpeed = Math.max(0, worldSpeed - dragDecel * h);
      const scale = newSpeed / worldSpeed;
      worldVx *= scale;
      worldVz *= scale;
    }

    // 5. Перенос веса и состояние дрифта (Forza-баланс: стабильный держак, дрифт по инициативе)
    const throttleDrop = Math.max(0, this.prevThrottle - input.throttle);
    this.prevThrottle = input.throttle;
    const targetWeightFront = (braking ? 0.85 : 0) + (throttleDrop > 0.25 ? 0.55 : 0);
    this.weightShiftFront += (targetWeightFront - this.weightShiftFront) * Math.min(1, 6 * h);

    const rawSlip = absSpeed > 2.2 ? Math.atan2(vRight, Math.max(Math.abs(vFwd), 1.0)) : 0;
    const rearUnloaded = this.weightShiftFront > 0.45 && Math.abs(input.steer) > 0.65 && absSpeed > 16;
    const powerOversteer =
      this.driftFactor > 0.22 && input.throttle > 0.6 && Math.abs(rawSlip) > 0.16 && vFwd > 7;

    if (input.handbrake && absSpeed > 5.5) this.driftFactor = Math.min(1, this.driftFactor + 4.8 * h);
    else if (rearUnloaded) this.driftFactor = Math.min(0.7, this.driftFactor + 1.7 * h);
    else if (powerOversteer) this.driftFactor = Math.min(0.92, this.driftFactor + 0.45 * h);
    else this.driftFactor = Math.max(0, this.driftFactor - 2.6 * h);

    const frontGrip = p.lateralGrip * (input.handbrake ? 0.86 : 1.0);
    const rearBaseGrip = p.lateralGrip + (p.driftGrip - p.lateralGrip) * this.driftFactor;
    const rearGrip = input.handbrake ? rearBaseGrip * p.handbrakeGripMultiplier : rearBaseGrip;
    const effectiveLatGrip = frontGrip * 0.42 + rearGrip * 0.58;

    // 6. Угловая скорость с мягким understeer-лимитером на высокой скорости
    const rawKinematicYaw = -(vFwd / d.wheelbase) * Math.tan(s.steerAngle);
    const rearSlipRatio = Math.max(0, 1 - rearGrip / frontGrip);
    const driftYawBoost =
      absSpeed > 5 && Math.abs(s.steerAngle) > 0.02
        ? -Math.sign(s.steerAngle) * Math.abs(s.steerAngle) * rearSlipRatio * 1.1
        : 0;
    const yawDamping = -Math.sign(vRight) * Math.min(Math.abs(vRight), 10) * 0.06 * this.driftFactor;

    // Физический предел поворота по сцеплению шин: не даёт полному рулю на >80 км/ч закрутить машину
    const maxGripYaw = (1.32 * frontGrip) / Math.max(absSpeed, 4.5);
    const maxAllowedYaw = Math.min(2.35, maxGripYaw + this.driftFactor * 0.85);
    const yawRate = MathUtils.clamp(
      rawKinematicYaw + driftYawBoost + yawDamping,
      -maxAllowedYaw,
      maxAllowedYaw
    );

    s.heading += yawRate * h;
    s.heading = (((s.heading + Math.PI) % (Math.PI * 2)) + Math.PI * 2) % (Math.PI * 2) - Math.PI;

    // 7. ТОЧНАЯ проекция мировой скорости в новый повёрнутый базис (сохраняет |v| без накачки энергии)
    const newSin = Math.sin(s.heading);
    const newCos = Math.cos(s.heading);
    const newFwdX = newSin, newFwdZ = newCos;
    const newRightX = -newCos, newRightZ = newSin;

    vFwd = worldVx * newFwdX + worldVz * newFwdZ;
    vRight = worldVx * newRightX + worldVz * newRightZ;

    // 8. Боковое трение шин + дополнительное гашение скольжения (дрифт всегда рассеивает энергию)
    const prevVRight = vRight;
    const maxLatDelta = effectiveLatGrip * h;
    if (Math.abs(vRight) <= maxLatDelta) {
      vRight = 0;
    } else {
      vRight -= Math.sign(vRight) * maxLatDelta;
    }

    // Поперечное аэродинамическое и шинное демпфирование (боком сопротивление выше)
    const lateralAeroDamping = Math.exp(-(0.55 + 0.04 * Math.abs(vRight)) * h);
    vRight *= lateralAeroDamping;

    // Потери продольной скорости от трения скользящих шин в глубоком заносе
    if (Math.abs(vRight) > 2.5) {
      const scrubFactor = Math.min(0.45, (Math.abs(vRight) / 30) * 0.35);
      vFwd *= Math.max(0, 1 - scrubFactor * h);
    }

    // Жёсткое ограничение боковой скорости
    vRight = MathUtils.clamp(vRight, -this.MAX_LATERAL_SPEED_MS, this.MAX_LATERAL_SPEED_MS);
    const appliedLatAccel = (vRight - prevVRight) / h;

    // 9. Обратно в мировые координаты + страхующий лимит максимальной скорости
    s.vx = vFwd * newFwdX + vRight * newRightX;
    s.vz = vFwd * newFwdZ + vRight * newRightZ;

    const finalSpeed = Math.hypot(s.vx, s.vz);
    const hardCapMs = reversing ? this.REVERSE_MAX_MS * 1.05 : topSpeedMs * 1.06;
    if (finalSpeed > hardCapMs) {
      const capScale = hardCapMs / finalSpeed;
      s.vx *= capScale;
      s.vz *= capScale;
      vFwd *= capScale;
      vRight *= capScale;
    }

    s.x += s.vx * h;
    s.z += s.vz * h;

    // 10. Коллизии со зданиями и периметром карты
    if (resolveCollision) {
      const hit = resolveCollision(s.x, s.z, s.vx, s.vz, Math.max(d.width, d.length) * 0.42);
      s.x = hit.x; s.z = hit.z; s.vx = hit.vx; s.vz = hit.vz;
    }

    // 11. Телеметрия: скорость, КПП, RPM, угол заноса, вращение колёс, подвеска
    s.speedMs = Math.hypot(s.vx, s.vz);
    s.speedKmh = s.speedMs * 3.6;
    s.isBraking = braking;
    s.isReversing = reversing;

    this.updateGearboxAndRpm(vFwd, input.throttle, h);

    s.slipAngle = s.speedMs > 2.5 ? Math.atan2(vRight, Math.max(Math.abs(vFwd), 1.0)) : 0;
    s.isDrifting = s.speedKmh > 22 && (Math.abs(s.slipAngle) > 0.22 || this.driftFactor > 0.35);
    s.wheelSpin = (s.wheelSpin + (vFwd / d.wheelRadius) * h) % (Math.PI * 200);

    const netFwdAccel = driveAccel - Math.sign(vFwd) * dragDecel;
    this.smoothAccelFwd += (netFwdAccel - this.smoothAccelFwd) * Math.min(1, 9 * h);
    this.smoothAccelRight += (appliedLatAccel - this.smoothAccelRight) * Math.min(1, 9 * h);

    const wtf = p.weightTransferFactor;
    const targetPitch = MathUtils.clamp(-this.smoothAccelFwd * 0.0042 * wtf, -0.055, 0.065);
    const targetRoll = MathUtils.clamp(-this.smoothAccelRight * 0.0055 * wtf, -0.085, 0.085);
    s.pitch += (targetPitch - s.pitch) * Math.min(1, 10 * h);
    s.roll += (targetRoll - s.roll) * Math.min(1, 10 * h);

    return s;
  }

  /**
   * Ускорение двигателя (м/с²).
   * Выше topSpeedMs тяга строго равна 0 (никакого искусственного «пола» 0.18).
   */
  private computeEngineAccel(vFwd: number, topSpeedMs: number): number {
    if (vFwd >= topSpeedMs) return 0;

    const p = this.config.physics;
    const gearIdx = Math.max(0, Math.min(p.gearRatios.length - 1, this.state.gear - 1));
    const ratioNorm = p.gearRatios[gearIdx] / p.gearRatios[0];

    const speedRatio = Math.max(0, vFwd) / topSpeedMs;
    // Плавный спад тяги к максимальной скорости до чистого 0
    const powerCurve = Math.max(0, 1 - Math.pow(speedRatio, 1.85));
    const gearPull = 0.45 + 0.55 * ratioNorm;
    return p.engineForce * gearPull * powerCurve;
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
export type GarageFocusMode = 'car' | 'character';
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

// ==================== ПЕРСОНАЖ И ГАРДЕРОБ (ШАГ 2) ====================
export type CharacterGender = 'male' | 'female';
export type CharacterPose = 'idle' | 'driving' | 'garage_inspect';
export type WardrobeCategory = 'top' | 'bottom' | 'shoes' | 'accessory';
export type WardrobeStyle = 'casual' | 'sport' | 'racing';
export type HairStyleId = 'short' | 'fade' | 'bob' | 'ponytail' | 'long';

export interface WardrobeItem {
  id: string;
  name: string;
  category: WardrobeCategory;
  style: WardrobeStyle;
  price: number;
  defaultColor: string;
  unlockedByDefault?: boolean;
}

export interface CharacterProfile {
  gender: CharacterGender;
  skinTone: string;
  hairStyle: HairStyleId;
  hairColor: string;
  /** Переключение на внешнюю .glb модель: visualType: 'glb' + файл в public/models/character_*.glb */
  visualType: VisualSourceType;
  topId: string;
  topColor: string;
  bottomId: string;
  bottomColor: string;
  shoesId: string;
  shoesColor: string;
  accessoryId: string;
  accessoryColor: string;
}

export interface SaveData {
  version: number;
  money: number;
  selectedCarId: string;
  ownedCarIds: string[];
  carPaints: Record<string, PaintConfig>;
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

cat > src/config/wardrobe.ts << 'EOF'
import { CharacterProfile, HairStyleId, WardrobeCategory, WardrobeItem, WardrobeStyle } from '../types';

export const CHARACTER_GLB_URLS = {
  male: './models/character_male.glb',
  female: './models/character_female.glb'
} as const;

export const SKIN_TONES = [
  { id: 'fair', label: 'Светлый', hex: '#f3cfb3' },
  { id: 'light', label: 'Тёплый', hex: '#e2b18c' },
  { id: 'olive', label: 'Загорелый', hex: '#c88f65' },
  { id: 'brown', label: 'Смуглый', hex: '#946142' },
  { id: 'deep', label: 'Тёмный', hex: '#5c3825' }
];

export const HAIR_STYLES: Array<{ id: HairStyleId; label: string }> = [
  { id: 'short', label: 'Короткая' },
  { id: 'fade', label: 'Фейд' },
  { id: 'bob', label: 'Каре' },
  { id: 'ponytail', label: 'Хвост' },
  { id: 'long', label: 'Длинные' }
];

export const HAIR_COLORS = [
  '#1b1918', '#3b2618', '#7c4d2b', '#c6934b',
  '#b91c1c', '#e2e8f0', '#2563eb', '#db2777'
];

export const CLOTHING_COLORS = [
  '#111827', '#f8fafc', '#e63946', '#2563eb',
  '#16a34a', '#f59e0b', '#7c3aed', '#0891b2',
  '#475569', '#9a3412', '#db2777', '#84cc16'
];

export const STYLE_LABELS: Record<WardrobeStyle, string> = {
  casual: 'Повседневная',
  sport: 'Спортивная',
  racing: 'Гоночная'
};

export const WARDROBE_ITEMS: WardrobeItem[] = [
  // ==================== ВЕРХ (9 вещей) ====================
  {
    id: 'top_tee_basic',
    name: 'Базовая футболка',
    category: 'top',
    style: 'casual',
    price: 0,
    defaultColor: '#f8fafc',
    unlockedByDefault: true
  },
  {
    id: 'top_hoodie_sport',
    name: 'Спортивное худи',
    category: 'top',
    style: 'sport',
    price: 0,
    defaultColor: '#1e293b',
    unlockedByDefault: true
  },
  {
    id: 'top_tee_street',
    name: 'Оверсайз футболка',
    category: 'top',
    style: 'casual',
    price: 600,
    defaultColor: '#e63946'
  },
  {
    id: 'top_windbreaker',
    name: 'Спортивная ветровка',
    category: 'top',
    style: 'sport',
    price: 1200,
    defaultColor: '#0891b2'
  },
  {
    id: 'top_jacket_denim',
    name: 'Джинсовая куртка',
    category: 'top',
    style: 'casual',
    price: 1500,
    defaultColor: '#2563eb'
  },
  {
    id: 'top_bomber',
    name: 'Университетский бомбер',
    category: 'top',
    style: 'sport',
    price: 1900,
    defaultColor: '#16a34a'
  },
  {
    id: 'top_jacket_leather',
    name: 'Кожаная куртка',
    category: 'top',
    style: 'casual',
    price: 2500,
    defaultColor: '#111827'
  },
  {
    id: 'top_racing_jacket',
    name: 'Гоночная куртка Horizon',
    category: 'top',
    style: 'racing',
    price: 3500,
    defaultColor: '#e63946'
  },
  {
    id: 'top_racing_suit',
    name: 'Комбинезон Pro GP',
    category: 'top',
    style: 'racing',
    price: 5000,
    defaultColor: '#f8fafc'
  },

  // ==================== НИЗ (6 вещей) ====================
  {
    id: 'bottom_jeans',
    name: 'Классические джинсы',
    category: 'bottom',
    style: 'casual',
    price: 0,
    defaultColor: '#1e3a5f',
    unlockedByDefault: true
  },
  {
    id: 'bottom_joggers',
    name: 'Спорт-джоггеры',
    category: 'bottom',
    style: 'sport',
    price: 0,
    defaultColor: '#1f2937',
    unlockedByDefault: true
  },
  {
    id: 'bottom_shorts',
    name: 'Летние шорты',
    category: 'bottom',
    style: 'casual',
    price: 700,
    defaultColor: '#475569'
  },
  {
    id: 'bottom_track_pants',
    name: 'Брюки с лампасами',
    category: 'bottom',
    style: 'sport',
    price: 1300,
    defaultColor: '#111827'
  },
  {
    id: 'bottom_cargo',
    name: 'Штаны карго',
    category: 'bottom',
    style: 'casual',
    price: 1500,
    defaultColor: '#3f4a3c'
  },
  {
    id: 'bottom_racing_pants',
    name: 'Гоночные брюки GP',
    category: 'bottom',
    style: 'racing',
    price: 2800,
    defaultColor: '#111827'
  },

  // ==================== ОБУВЬ (5 вещей) ====================
  {
    id: 'shoes_sneakers',
    name: 'Повседневные кеды',
    category: 'shoes',
    style: 'casual',
    price: 0,
    defaultColor: '#f8fafc',
    unlockedByDefault: true
  },
  {
    id: 'shoes_runners',
    name: 'Беговые кроссовки',
    category: 'shoes',
    style: 'sport',
    price: 0,
    defaultColor: '#e63946',
    unlockedByDefault: true
  },
  {
    id: 'shoes_hightops',
    name: 'Высокие кеды Street',
    category: 'shoes',
    style: 'casual',
    price: 1100,
    defaultColor: '#111827'
  },
  {
    id: 'shoes_boots',
    name: 'Городские ботинки',
    category: 'shoes',
    style: 'casual',
    price: 1600,
    defaultColor: '#78350f'
  },
  {
    id: 'shoes_racing_boots',
    name: 'Гоночные ботинки FIA',
    category: 'shoes',
    style: 'racing',
    price: 2600,
    defaultColor: '#e63946'
  },

  // ==================== АКСЕССУАРЫ (6 вещей) ====================
  {
    id: 'acc_none',
    name: 'Без аксессуара',
    category: 'accessory',
    style: 'casual',
    price: 0,
    defaultColor: '#111827',
    unlockedByDefault: true
  },
  {
    id: 'acc_sunglasses',
    name: 'Солнечные очки',
    category: 'accessory',
    style: 'casual',
    price: 0,
    defaultColor: '#111827',
    unlockedByDefault: true
  },
  {
    id: 'acc_cap',
    name: 'Бейсболка',
    category: 'accessory',
    style: 'casual',
    price: 800,
    defaultColor: '#e63946'
  },
  {
    id: 'acc_headphones',
    name: 'Накладные наушники',
    category: 'accessory',
    style: 'sport',
    price: 1400,
    defaultColor: '#38bdf8'
  },
  {
    id: 'acc_helmet_open',
    name: 'Открытый шлем Jet',
    category: 'accessory',
    style: 'racing',
    price: 2500,
    defaultColor: '#f8fafc'
  },
  {
    id: 'acc_helmet_full',
    name: 'Шлем Full-Face GP',
    category: 'accessory',
    style: 'racing',
    price: 4000,
    defaultColor: '#e63946'
  }
];

export function getDefaultOwnedWardrobeIds(): string[] {
  return WARDROBE_ITEMS.filter((item) => item.unlockedByDefault || item.price === 0).map(
    (item) => item.id
  );
}

export function createDefaultCharacter(): CharacterProfile {
  return {
    gender: 'male',
    skinTone: '#e2b18c',
    hairStyle: 'fade',
    hairColor: '#1b1918',
    visualType: 'procedural',
    topId: 'top_hoodie_sport',
    topColor: '#1e293b',
    bottomId: 'bottom_jeans',
    bottomColor: '#1e3a5f',
    shoesId: 'shoes_sneakers',
    shoesColor: '#f8fafc',
    accessoryId: 'acc_sunglasses',
    accessoryColor: '#111827'
  };
}

export function getWardrobeByCategory(category: WardrobeCategory): WardrobeItem[] {
  return WARDROBE_ITEMS.filter((item) => item.category === category);
}

export function getWardrobeItem(id: string): WardrobeItem | undefined {
  return WARDROBE_ITEMS.find((item) => item.id === id);
}
EOF

cat > src/core/SaveManager.ts << 'EOF'
import { CARS } from '../config/cars';
import { createDefaultCharacter, getDefaultOwnedWardrobeIds } from '../config/wardrobe';
import {
  CharacterProfile,
  DriveCameraMode,
  PaintConfig,
  QualitySettings,
  SaveData,
  TimeMode
} from '../types';

const STORAGE_KEY = 'horizon_mobile_save_v1';
const SAVE_VERSION = 2;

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

      // Мягкая миграция с v1 (сохраняет покраску и настройки из Шага 1)
      const mergedWardrobe = new Set<string>([
        ...defaults.ownedWardrobeIds,
        ...(Array.isArray(parsed.ownedWardrobeIds) ? parsed.ownedWardrobeIds : [])
      ]);

      return {
        ...defaults,
        ...parsed,
        version: SAVE_VERSION,
        quality: { ...defaults.quality, ...(parsed.quality ?? {}) },
        carPaints: { ...defaults.carPaints, ...(parsed.carPaints ?? {}) },
        character: { ...defaults.character, ...(parsed.character ?? {}) },
        ownedWardrobeIds: Array.from(mergedWardrobe),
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

  public getMoney(): number {
    return this.data.money;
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

  public getCharacter(): CharacterProfile {
    return { ...this.data.character };
  }

  public setCharacter(profile: CharacterProfile, immediate = false): void {
    this.data.character = { ...profile };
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

cat > src/visuals/interfaces.ts << 'EOF'
import * as THREE from 'three';
import {
  CharacterPose,
  CharacterProfile,
  PaintConfig,
  VehicleState,
  VisualSourceType
} from '../types';

export interface VehicleVisual {
  readonly root: THREE.Group;
  readonly sourceType: VisualSourceType;
  applyPaint(paint: PaintConfig): void;
  updateFromState(state: VehicleState, dt: number): void;
  setHeadlights(enabled: boolean): void;
  getHoodCameraLocalPosition(): THREE.Vector3;
  /** Локальная точка водительского сиденья (таз водителя) внутри кузова */
  getDriverSeatLocalPosition(): THREE.Vector3;
  dispose(): void;
}

export interface CharacterVisual {
  readonly root: THREE.Group;
  readonly sourceType: VisualSourceType;
  applyProfile(profile: CharacterProfile): void;
  setPose(pose: CharacterPose): void;
  update(dt: number, steerAngle?: number): void;
  setVisible(visible: boolean): void;
  dispose(): void;
}
EOF

cat > src/visuals/ProceduralCharacterVisual.ts << 'EOF'
import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import { CharacterPose, CharacterProfile } from '../types';
import { CharacterVisual } from './interfaces';

/**
 * Стилизованный модульный low-poly персонаж (м/ж):
 * - Ось +Z = лицо (вперёд), +Y = вверх, стопы стоят на y = 0 (в позе стоя).
 * - Различные пропорции силуэта для male / female.
 * - Реальная геометрия слоёв: футболка, худи с капюшоном, кожанка/джинсовка с лацканами,
 *   бомбер, гоночный комбез, шорты, карго, лампасы, кеды/ботинки, очки, кепка, наушники, шлемы.
 */
export class ProceduralCharacterVisual implements CharacterVisual {
  public readonly root = new THREE.Group();
  public readonly sourceType = 'procedural' as const;

  private readonly rigRoot = new THREE.Group();
  private readonly torsoGroup = new THREE.Group();
  private readonly headGroup = new THREE.Group();
  private readonly leftArmPivot = new THREE.Group();
  private readonly rightArmPivot = new THREE.Group();
  private readonly leftLegPivot = new THREE.Group();
  private readonly rightLegPivot = new THREE.Group();

  private profile: CharacterProfile;
  private pose: CharacterPose = 'garage_inspect';
  private animTime = 0;

  constructor(initialProfile: CharacterProfile) {
    this.profile = { ...initialProfile };
    this.root.name = 'character_procedural';
    this.root.add(this.rigRoot);
    this.rebuildMesh();
    this.applyPoseTransforms(0);
  }

  public applyProfile(profile: CharacterProfile): void {
    this.profile = { ...profile };
    this.rebuildMesh();
    this.applyPoseTransforms(0);
  }

  public setPose(pose: CharacterPose): void {
    this.pose = pose;
    this.applyPoseTransforms(0);
  }

  public setVisible(visible: boolean): void {
    this.root.visible = visible;
  }

  public update(dt: number, steerAngle = 0): void {
    if (!this.root.visible) return;
    this.animTime += Math.min(dt, 0.05);
    this.applyPoseTransforms(steerAngle);
  }

  private clearRig(): void {
    const geometries = new Set<THREE.BufferGeometry>();
    const materials = new Set<THREE.Material>();

    this.rigRoot.traverse((obj) => {
      if ((obj as THREE.Mesh).isMesh) {
        const mesh = obj as THREE.Mesh;
        geometries.add(mesh.geometry);
        if (Array.isArray(mesh.material)) mesh.material.forEach((m) => materials.add(m));
        else materials.add(mesh.material);
      }
    });

    this.rigRoot.clear();
    this.torsoGroup.clear();
    this.headGroup.clear();
    this.leftArmPivot.clear();
    this.rightArmPivot.clear();
    this.leftLegPivot.clear();
    this.rightLegPivot.clear();

    geometries.forEach((g) => g.dispose());
    materials.forEach((m) => m.dispose());
  }

  private rebuildMesh(): void {
    this.clearRig();

    const p = this.profile;
    const isFemale = p.gender === 'female';

    // Пропорции тела (мужской ~1.78 м, женский ~1.67 м)
    const scale = isFemale ? 0.94 : 1.0;
    const shoulderW = isFemale ? 0.36 : 0.44;
    const waistW = isFemale ? 0.27 : 0.34;
    const hipW = isFemale ? 0.34 : 0.35;
    const torsoH = isFemale ? 0.48 : 0.52;
    const legH = 0.78;
    const hipY = legH + 0.08;

    this.rigRoot.scale.setScalar(scale);

    // Базовые PBR-материалы
    const skinMat = new THREE.MeshStandardMaterial({ color: p.skinTone, roughness: 0.62, metalness: 0.04 });
    const hairMat = new THREE.MeshStandardMaterial({ color: p.hairColor, roughness: 0.78, metalness: 0.08 });
    const topMat = new THREE.MeshStandardMaterial({
      color: p.topColor,
      roughness: p.topId === 'top_jacket_leather' ? 0.32 : p.topId === 'top_windbreaker' ? 0.38 : 0.78,
      metalness: p.topId === 'top_jacket_leather' ? 0.22 : 0.05
    });
    const innerShirtMat = new THREE.MeshStandardMaterial({ color: 0xf1f5f9, roughness: 0.85 });
    const accentWhiteMat = new THREE.MeshStandardMaterial({ color: 0xf8fafc, roughness: 0.5 });
    const darkTrimMat = new THREE.MeshStandardMaterial({ color: 0x161922, roughness: 0.7 });
    const bottomMat = new THREE.MeshStandardMaterial({
      color: p.bottomColor,
      roughness: p.bottomId === 'bottom_racing_pants' ? 0.55 : 0.86,
      metalness: 0.04
    });
    const shoeMat = new THREE.MeshStandardMaterial({ color: p.shoesColor, roughness: 0.55, metalness: 0.1 });
    const soleMat = new THREE.MeshStandardMaterial({ color: 0xe5e7eb, roughness: 0.8 });
    const accMat = new THREE.MeshStandardMaterial({
      color: p.accessoryColor,
      roughness: p.accessoryId.includes('helmet') ? 0.18 : 0.45,
      metalness: p.accessoryId.includes('helmet') ? 0.35 : 0.15
    });

    // 1. ТАЗ
    const pelvis = new THREE.Mesh(
      new RoundedBoxGeometry(hipW, 0.16, 0.21, 2, 0.05),
      bottomMat
    );
    pelvis.position.set(0, hipY, 0);
    pelvis.castShadow = true;
    this.rigRoot.add(pelvis);

    // 2. ТОРС
    this.torsoGroup.position.set(0, hipY + 0.07, 0);
    this.rigRoot.add(this.torsoGroup);

    const chestMesh = new THREE.Mesh(
      new RoundedBoxGeometry(shoulderW * 0.9, torsoH * 0.62, 0.23, 3, 0.06),
      topMat
    );
    chestMesh.position.set(0, torsoH * 0.66, 0);
    chestMesh.castShadow = true;
    this.torsoGroup.add(chestMesh);

    const waistMesh = new THREE.Mesh(
      new RoundedBoxGeometry(waistW, torsoH * 0.48, 0.20, 2, 0.05),
      topMat
    );
    waistMesh.position.set(0, torsoH * 0.24, 0);
    waistMesh.castShadow = true;
    this.torsoGroup.add(waistMesh);

    // Детали выбранного верха
    const isShortSleeve = p.topId === 'top_tee_basic' || p.topId === 'top_tee_street';
    const isOpenJacket = p.topId === 'top_jacket_denim' || p.topId === 'top_jacket_leather';
    const isHoodie = p.topId === 'top_hoodie_sport';
    const isRacingTop = p.topId === 'top_racing_jacket' || p.topId === 'top_racing_suit';
    const isBomber = p.topId === 'top_bomber';

    if (isOpenJacket) {
      // Внутренняя белая футболка в вырезе куртки + воротник
      const inner = new THREE.Mesh(
        new THREE.BoxGeometry(waistW * 0.44, torsoH * 0.88, 0.242),
        innerShirtMat
      );
      inner.position.set(0, torsoH * 0.48, 0.005);
      this.torsoGroup.add(inner);

      const collar = new THREE.Mesh(
        new RoundedBoxGeometry(shoulderW * 0.56, 0.08, 0.22, 2, 0.02),
        topMat
      );
      collar.position.set(0, torsoH + 0.01, -0.02);
      this.torsoGroup.add(collar);
    }

    if (isHoodie) {
      // Капюшон на спине + карман-кенгуру
      const hood = new THREE.Mesh(
        new RoundedBoxGeometry(0.24, 0.14, 0.16, 2, 0.05),
        topMat
      );
      hood.position.set(0, torsoH - 0.02, -0.13);
      this.torsoGroup.add(hood);

      const pocket = new THREE.Mesh(
        new RoundedBoxGeometry(waistW * 0.72, 0.14, 0.05, 2, 0.02),
        topMat
      );
      pocket.position.set(0, torsoH * 0.22, 0.1);
      this.torsoGroup.add(pocket);
    }

    if (isRacingTop || p.topId === 'top_windbreaker') {
      // Гоночные/спортивные полосы на груди + стойка-воротник
      const stripe = new THREE.Mesh(
        new THREE.BoxGeometry(shoulderW * 0.92, 0.075, 0.245),
        accentWhiteMat
      );
      stripe.position.set(0, torsoH * 0.65, 0);
      this.torsoGroup.add(stripe);

      if (isRacingTop) {
        const stripe2 = new THREE.Mesh(
          new THREE.BoxGeometry(0.07, torsoH * 0.9, 0.245),
          darkTrimMat
        );
        stripe2.position.set(0.08, torsoH * 0.48, 0);
        this.torsoGroup.add(stripe2);
      }

      const neckCollar = new THREE.Mesh(
        new THREE.CylinderGeometry(0.082, 0.09, 0.06, 12),
        darkTrimMat
      );
      neckCollar.position.set(0, torsoH + 0.02, 0);
      this.torsoGroup.add(neckCollar);
    }

    if (isBomber) {
      // Контрастная резинка по низу бомбера
      const hem = new THREE.Mesh(
        new RoundedBoxGeometry(waistW * 1.03, 0.06, 0.215, 2, 0.02),
        accentWhiteMat
      );
      hem.position.set(0, 0.04, 0);
      this.torsoGroup.add(hem);
    }

    // 3. ГОЛОВА + ПРИЧЁСКА + АКСЕССУАРЫ
    this.headGroup.position.set(0, torsoH + 0.03, 0);
    this.torsoGroup.add(this.headGroup);

    const neck = new THREE.Mesh(new THREE.CylinderGeometry(0.055, 0.065, 0.1, 10), skinMat);
    neck.position.set(0, 0.04, 0);
    this.headGroup.add(neck);

    const headR = isFemale ? 0.112 : 0.118;
    const head = new THREE.Mesh(new THREE.SphereGeometry(headR, 16, 14), skinMat);
    head.scale.set(0.92, 1.08, 0.98);
    head.position.set(0, 0.17, 0.01);
    head.castShadow = true;
    this.headGroup.add(head);

    // Глаза (чтобы лицо было живым и чётко читалось направление взгляда)
    const eyeMat = new THREE.MeshStandardMaterial({ color: 0x111827, roughness: 0.2 });
    const eyeGeo = new THREE.SphereGeometry(0.014, 8, 8);
    for (const side of [-1, 1]) {
      const eye = new THREE.Mesh(eyeGeo, eyeMat);
      eye.position.set(side * 0.04, 0.185, headR * 0.92);
      this.headGroup.add(eye);
    }

    // Скрываем волосы, если надет шлем (чтобы не торчали сквозь шлем)
    const wearingHelmet = p.accessoryId === 'acc_helmet_open' || p.accessoryId === 'acc_helmet_full';
    if (!wearingHelmet) {
      this.buildHair(hairMat, headR);
    }

    this.buildAccessory(accMat, darkTrimMat, headR);

    // 4. РУКИ (левая +X, правая -X)
    const armX = shoulderW * 0.5 + 0.045;
    this.leftArmPivot.position.set(armX, torsoH - 0.07, 0);
    this.rightArmPivot.position.set(-armX, torsoH - 0.07, 0);
    this.torsoGroup.add(this.leftArmPivot, this.rightArmPivot);

    const sleeveMat = isBomber ? accentWhiteMat : topMat;
    const gloveMat = isRacingTop ? darkTrimMat : skinMat;
    this.buildArm(this.leftArmPivot, sleeveMat, skinMat, gloveMat, isShortSleeve, isFemale);
    this.buildArm(this.rightArmPivot, sleeveMat, skinMat, gloveMat, isShortSleeve, isFemale);

    // 5. НОГИ + ОБУВЬ
    const legX = hipW * 0.28;
    this.leftLegPivot.position.set(legX, hipY - 0.04, 0);
    this.rightLegPivot.position.set(-legX, hipY - 0.04, 0);
    this.rigRoot.add(this.leftLegPivot, this.rightLegPivot);

    this.buildLeg(this.leftLegPivot, bottomMat, skinMat, shoeMat, soleMat, accentWhiteMat, 1, isFemale);
    this.buildLeg(this.rightLegPivot, bottomMat, skinMat, shoeMat, soleMat, accentWhiteMat, -1, isFemale);
  }

  private buildHair(hairMat: THREE.Material, headR: number): void {
    const style = this.profile.hairStyle;

    // Базовая «шапочка» волос
    const crown = new THREE.Mesh(
      new THREE.SphereGeometry(headR * 1.04, 14, 10, 0, Math.PI * 2, 0, Math.PI * 0.58),
      hairMat
    );
    crown.position.set(0, 0.185, 0.005);
    this.headGroup.add(crown);

    if (style === 'fade') {
      const topFade = new THREE.Mesh(new RoundedBoxGeometry(0.14, 0.06, 0.17, 2, 0.025), hairMat);
      topFade.position.set(0, 0.295, 0.015);
      this.headGroup.add(topFade);
    } else if (style === 'bob') {
      const back = new THREE.Mesh(new RoundedBoxGeometry(0.23, 0.19, 0.15, 2, 0.05), hairMat);
      back.position.set(0, 0.14, -0.05);
      this.headGroup.add(back);
    } else if (style === 'ponytail') {
      const tail = new THREE.Mesh(new THREE.CapsuleGeometry(0.042, 0.18, 6, 10), hairMat);
      tail.position.set(0, 0.16, -0.14);
      tail.rotation.x = 0.38;
      this.headGroup.add(tail);
    } else if (style === 'long') {
      const backLong = new THREE.Mesh(new RoundedBoxGeometry(0.24, 0.34, 0.13, 2, 0.05), hairMat);
      backLong.position.set(0, 0.06, -0.065);
      this.headGroup.add(backLong);
    }
  }

  private buildAccessory(accMat: THREE.Material, darkMat: THREE.Material, headR: number): void {
    const id = this.profile.accessoryId;
    if (id === 'acc_none') return;

    const visorMat = new THREE.MeshPhysicalMaterial({
      color: 0x0a0f1c, roughness: 0.08, metalness: 0.4, clearcoat: 1.0
    });

    if (id === 'acc_sunglasses') {
      const frame = new THREE.Mesh(new RoundedBoxGeometry(0.18, 0.048, 0.03, 2, 0.01), accMat);
      frame.position.set(0, 0.188, headR * 0.94);
      this.headGroup.add(frame);

      for (const side of [-1, 1]) {
        const lens = new THREE.Mesh(new THREE.BoxGeometry(0.068, 0.036, 0.015), visorMat);
        lens.position.set(side * 0.044, 0.188, headR * 0.99);
        this.headGroup.add(lens);
      }
    } else if (id === 'acc_cap') {
      const capTop = new THREE.Mesh(
        new THREE.SphereGeometry(headR * 1.08, 14, 10, 0, Math.PI * 2, 0, Math.PI * 0.52),
        accMat
      );
      capTop.position.set(0, 0.195, 0.008);
      this.headGroup.add(capTop);

      const brim = new THREE.Mesh(new RoundedBoxGeometry(0.17, 0.018, 0.12, 2, 0.008), accMat);
      brim.position.set(0, 0.225, headR + 0.04);
      brim.rotation.x = 0.08;
      this.headGroup.add(brim);
    } else if (id === 'acc_headphones') {
      const band = new THREE.Mesh(new THREE.TorusGeometry(headR * 1.15, 0.016, 8, 18, Math.PI), accMat);
      band.position.set(0, 0.19, 0.01);
      this.headGroup.add(band);

      const cupGeo = new THREE.CylinderGeometry(0.042, 0.042, 0.032, 12);
      cupGeo.rotateZ(Math.PI / 2);
      for (const side of [-1, 1]) {
        const cup = new THREE.Mesh(cupGeo, darkMat);
        cup.position.set(side * (headR + 0.016), 0.175, 0.01);
        this.headGroup.add(cup);
      }
    } else if (id === 'acc_helmet_open' || id === 'acc_helmet_full') {
      const shell = new THREE.Mesh(new THREE.SphereGeometry(headR * 1.24, 18, 14), accMat);
      shell.scale.set(1.0, 1.04, 1.08);
      shell.position.set(0, 0.18, 0.005);
      shell.castShadow = true;
      this.headGroup.add(shell);

      const visor = new THREE.Mesh(
        new RoundedBoxGeometry(headR * 1.75, id === 'acc_helmet_full' ? 0.095 : 0.08, 0.1, 2, 0.025),
        visorMat
      );
      visor.position.set(0, 0.19, headR * 0.92);
      this.headGroup.add(visor);

      if (id === 'acc_helmet_full') {
        const chin = new THREE.Mesh(new RoundedBoxGeometry(headR * 1.65, 0.085, 0.12, 2, 0.03), accMat);
        chin.position.set(0, 0.115, headR * 0.85);
        this.headGroup.add(chin);
      }
    }
  }

  private buildArm(
    pivot: THREE.Group,
    sleeveMat: THREE.Material,
    skinMat: THREE.Material,
    handMat: THREE.Material,
    shortSleeve: boolean,
    isFemale: boolean
  ): void {
    const r = isFemale ? 0.042 : 0.05;

    const upper = new THREE.Mesh(new THREE.CapsuleGeometry(r, 0.21, 6, 10), sleeveMat);
    upper.position.set(0, -0.14, 0);
    upper.castShadow = true;
    pivot.add(upper);

    const lower = new THREE.Mesh(
      new THREE.CapsuleGeometry(r * 0.86, 0.21, 6, 10),
      shortSleeve ? skinMat : sleeveMat
    );
    lower.position.set(0, -0.39, 0.02);
    lower.rotation.x = -0.12;
    lower.castShadow = true;
    pivot.add(lower);

    const hand = new THREE.Mesh(new THREE.SphereGeometry(r * 0.85, 10, 8), handMat);
    hand.position.set(0, -0.54, 0.04);
    pivot.add(hand);
  }

  private buildLeg(
    pivot: THREE.Group,
    bottomMat: THREE.Material,
    skinMat: THREE.Material,
    shoeMat: THREE.Material,
    soleMat: THREE.Material,
    stripeMat: THREE.Material,
    side: number,
    isFemale: boolean
  ): void {
    const r = isFemale ? 0.062 : 0.07;
    const isShorts = this.profile.bottomId === 'bottom_shorts';
    const isCargo = this.profile.bottomId === 'bottom_cargo';
    const isTrack = this.profile.bottomId === 'bottom_track_pants';
    const isHighShoe =
      this.profile.shoesId === 'shoes_hightops' ||
      this.profile.shoesId === 'shoes_boots' ||
      this.profile.shoesId === 'shoes_racing_boots';

    const thigh = new THREE.Mesh(new THREE.CapsuleGeometry(r, 0.28, 6, 10), bottomMat);
    thigh.position.set(0, -0.19, 0);
    thigh.castShadow = true;
    pivot.add(thigh);

    if (isCargo) {
      const pocket = new THREE.Mesh(new RoundedBoxGeometry(0.04, 0.13, 0.1, 2, 0.015), bottomMat);
      pocket.position.set(side * (r + 0.01), -0.22, 0);
      pivot.add(pocket);
    }

    const calf = new THREE.Mesh(
      new THREE.CapsuleGeometry(r * 0.82, 0.28, 6, 10),
      isShorts ? skinMat : bottomMat
    );
    calf.position.set(0, -0.52, 0);
    calf.castShadow = true;
    pivot.add(calf);

    if (isTrack) {
      const stripe = new THREE.Mesh(new THREE.BoxGeometry(0.018, 0.62, 0.03), stripeMat);
      stripe.position.set(side * (r * 0.92), -0.35, 0);
      pivot.add(stripe);
    }

    // Обувь
    const shoeH = isHighShoe ? 0.14 : 0.085;
    const shoe = new THREE.Mesh(new RoundedBoxGeometry(0.11, shoeH, 0.24, 2, 0.025), shoeMat);
    shoe.position.set(0, -0.74 + (shoeH - 0.085) * 0.5, 0.045);
    shoe.castShadow = true;
    pivot.add(shoe);

    const sole = new THREE.Mesh(new RoundedBoxGeometry(0.116, 0.032, 0.25, 2, 0.01), soleMat);
    sole.position.set(0, -0.78, 0.045);
    pivot.add(sole);
  }

  private applyPoseTransforms(steerAngle: number): void {
    if (this.pose === 'driving') {
      // Сидя за рулём: таз опущен в точку сиденья, ноги вытянуты к педалям, руки на руле
      this.rigRoot.position.set(0, -0.74, 0);
      this.torsoGroup.rotation.set(-0.14, 0, 0);
      this.headGroup.rotation.set(0.1, -steerAngle * 0.35, 0);

      // Руки тянутся вперёд к рулю (+Z) и слегка поворачиваются с рулём
      const steerRoll = steerAngle * 0.45;
      this.leftArmPivot.rotation.set(-1.12 - steerRoll * 0.28, -0.18, -0.08);
      this.rightArmPivot.rotation.set(-1.12 + steerRoll * 0.28, 0.18, 0.08);

      // Ноги вперёд к педалям
      this.leftLegPivot.rotation.set(-1.38, 0, 0.05);
      this.rightLegPivot.rotation.set(-1.38, 0, -0.05);
      return;
    }

    // Стоя рядом с машиной в гараже (лёгкое живое дыхание)
    const breath = Math.sin(this.animTime * 2.1) * 0.012;
    this.rigRoot.position.set(0, 0, 0);
    this.torsoGroup.rotation.set(breath, Math.sin(this.animTime * 0.7) * 0.03, 0);
    this.headGroup.rotation.set(0, Math.sin(this.animTime * 0.9) * 0.06, 0);

    this.leftArmPivot.rotation.set(0.05, 0, 0.09 + breath);
    this.rightArmPivot.rotation.set(-0.04, 0, -0.09 - breath);
    this.leftLegPivot.rotation.set(0, 0, 0.03);
    this.rightLegPivot.rotation.set(0, 0, -0.03);
  }

  public dispose(): void {
    this.clearRig();
  }
}
EOF

cat > src/visuals/GlbCharacterVisual.ts << 'EOF'
import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { CHARACTER_GLB_URLS } from '../config/wardrobe';
import { CharacterPose, CharacterProfile } from '../types';
import { CharacterVisual } from './interfaces';

/**
 * КОНТРАКТ ДЛЯ ВНЕШНИХ .GLB-МОДЕЛЕЙ ПЕРСОНАЖА:
 * - Файлы: public/models/character_male.glb и public/models/character_female.glb
 * - Ориентация: лицо вдоль +Z, верх +Y, стопы на y = 0.
 * - Имена материалов для перекраски: Top/Jacket/Shirt, Bottom/Pants, Shoes/Boots,
 *   Accessory/Helmet, Skin, Hair.
 */
const sharedLoader = new GLTFLoader();

export class GlbCharacterVisual implements CharacterVisual {
  public readonly root = new THREE.Group();
  public readonly sourceType = 'glb' as const;

  private readonly modelGroup = new THREE.Group();
  private readonly topMats: THREE.MeshStandardMaterial[] = [];
  private readonly bottomMats: THREE.MeshStandardMaterial[] = [];
  private readonly shoeMats: THREE.MeshStandardMaterial[] = [];
  private readonly accMats: THREE.MeshStandardMaterial[] = [];
  private readonly skinMats: THREE.MeshStandardMaterial[] = [];
  private readonly hairMats: THREE.MeshStandardMaterial[] = [];

  private pose: CharacterPose = 'garage_inspect';
  private animTime = 0;

  private constructor(loadedScene: THREE.Group, profile: CharacterProfile) {
    this.root.name = `character_glb_${profile.gender}`;
    this.root.add(this.modelGroup);
    this.modelGroup.add(loadedScene);

    // Авто-масштабирование до целевого роста (1.78 м м / 1.67 м ж) и посадка стоп на y = 0
    const box = new THREE.Box3().setFromObject(loadedScene);
    const size = new THREE.Vector3();
    box.getSize(size);
    const targetHeight = profile.gender === 'female' ? 1.67 : 1.78;
    const scale = targetHeight / Math.max(size.y, 0.01);
    loadedScene.scale.setScalar(scale);

    const scaledBox = new THREE.Box3().setFromObject(loadedScene);
    const center = new THREE.Vector3();
    scaledBox.getCenter(center);
    loadedScene.position.set(-center.x, -scaledBox.min.y, -center.z);

    this.discoverMaterials(loadedScene);
    this.applyProfile(profile);
  }

  public static async load(profile: CharacterProfile): Promise<GlbCharacterVisual> {
    const url = CHARACTER_GLB_URLS[profile.gender];
    const gltf = await sharedLoader.loadAsync(url);
    return new GlbCharacterVisual(gltf.scene, profile);
  }

  private discoverMaterials(scene: THREE.Object3D): void {
    scene.traverse((obj) => {
      if (!(obj as THREE.Mesh).isMesh) return;
      const mesh = obj as THREE.Mesh;
      mesh.castShadow = true;
      mesh.receiveShadow = true;
      const mats = Array.isArray(mesh.material) ? mesh.material : [mesh.material];
      for (const mat of mats) {
        if (!(mat instanceof THREE.MeshStandardMaterial)) continue;
        const n = `${obj.name.toLowerCase()}_${mat.name.toLowerCase()}`;
        if (/top|shirt|jacket|hoodie|torso/.test(n)) this.topMats.push(mat);
        else if (/bottom|pants|jeans|legs/.test(n)) this.bottomMats.push(mat);
        else if (/shoe|boot|sneaker|foot/.test(n)) this.shoeMats.push(mat);
        else if (/acc|helmet|glass|cap|hat/.test(n)) this.accMats.push(mat);
        else if (/skin|face|body/.test(n)) this.skinMats.push(mat);
        else if (/hair/.test(n)) this.hairMats.push(mat);
      }
    });
  }

  public applyProfile(profile: CharacterProfile): void {
    this.topMats.forEach((m) => m.color.set(profile.topColor));
    this.bottomMats.forEach((m) => m.color.set(profile.bottomColor));
    this.shoeMats.forEach((m) => m.color.set(profile.shoesColor));
    this.accMats.forEach((m) => m.color.set(profile.accessoryColor));
    this.skinMats.forEach((m) => m.color.set(profile.skinTone));
    this.hairMats.forEach((m) => m.color.set(profile.hairColor));
  }

  public setPose(pose: CharacterPose): void {
    this.pose = pose;
    this.modelGroup.position.set(0, pose === 'driving' ? -0.78 : 0, 0);
  }

  public update(dt: number, _steerAngle = 0): void {
    if (!this.root.visible) return;
    this.animTime += Math.min(dt, 0.05);
    if (this.pose !== 'driving') {
      this.modelGroup.rotation.y = Math.sin(this.animTime * 0.6) * 0.04;
    } else {
      this.modelGroup.rotation.y = 0;
    }
  }

  public setVisible(visible: boolean): void {
    this.root.visible = visible;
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

cat > src/visuals/CharacterVisualFactory.ts << 'EOF'
import { CharacterProfile } from '../types';
import { GlbCharacterVisual } from './GlbCharacterVisual';
import { CharacterVisual } from './interfaces';
import { ProceduralCharacterVisual } from './ProceduralCharacterVisual';

export async function createCharacterVisual(profile: CharacterProfile): Promise<CharacterVisual> {
  if (profile.visualType === 'glb') {
    try {
      return await GlbCharacterVisual.load(profile);
    } catch (err) {
      console.warn('[CharacterVisualFactory] Fallback к процедурному персонажу:', err);
    }
  }
  return new ProceduralCharacterVisual(profile);
}
EOF

echo "=== Часть 1 успешно записана! Теперь выполните step2_part2.sh ==="
