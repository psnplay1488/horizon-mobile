#!/usr/bin/env bash
set -e

echo "=== Полировка Шага 2: женский силуэт, 6 причёсок, 36 вещей и свой цвет для каждой вещи ==="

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
export type HairStyleId = 'short' | 'fade' | 'bob' | 'ponytail' | 'long' | 'braid';

export interface WardrobeItem {
  id: string;
  name: string;
  category: WardrobeCategory;
  style: WardrobeStyle;
  price: number;
  defaultColor: string;
  /** Если задан — вещь показывается только для этого пола; если не задан — унисекс */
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
  /** Индивидуально сохранённые цвета для каждой вещи (itemId -> hex) */
  itemColors: Record<string, string>;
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
import {
  CharacterGender,
  CharacterProfile,
  HairStyleId,
  WardrobeCategory,
  WardrobeItem,
  WardrobeStyle
} from '../types';

export const CHARACTER_GLB_URLS = {
  male: './models/character_male.glb',
  female: './models/character_female.glb'
} as const;

export const SKIN_TONES = [
  { id: 'fair', label: 'Светлый', hex: '#f5d4bc' },
  { id: 'light', label: 'Тёплый', hex: '#e4b490' },
  { id: 'olive', label: 'Загорелый', hex: '#c88f65' },
  { id: 'brown', label: 'Смуглый', hex: '#946142' },
  { id: 'deep', label: 'Тёмный', hex: '#5c3825' }
];

export const HAIR_STYLES: Array<{ id: HairStyleId; label: string }> = [
  { id: 'long', label: 'Длинные' },
  { id: 'ponytail', label: 'Хвост' },
  { id: 'bob', label: 'Каре' },
  { id: 'braid', label: 'Коса' },
  { id: 'short', label: 'Короткая' },
  { id: 'fade', label: 'Фейд' }
];

export const HAIR_COLORS = [
  '#1b1918', '#3b2618', '#6f4124', '#c99752',
  '#e7c785', '#a82323', '#e2e8f0', '#db2777',
  '#2563eb', '#7c3aed', '#0d9488', '#475569'
];

export const CLOTHING_COLORS = [
  '#111827', '#f8fafc', '#e63946', '#2563eb',
  '#16a34a', '#f59e0b', '#7c3aed', '#0891b2',
  '#ec4899', '#9a3412', '#475569', '#84cc16'
];

export const STYLE_LABELS: Record<WardrobeStyle, string> = {
  casual: 'Повседневная',
  sport: 'Спортивная',
  racing: 'Гоночная'
};

export const WARDROBE_ITEMS: WardrobeItem[] = [
  // ==================== ВЕРХ (11 вещей) ====================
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
    id: 'top_tank',
    name: 'Спортивная майка',
    category: 'top',
    style: 'sport',
    price: 0,
    defaultColor: '#e63946',
    unlockedByDefault: true
  },
  {
    id: 'top_crop',
    name: 'Кроп-топ Street',
    category: 'top',
    style: 'casual',
    price: 0,
    defaultColor: '#ec4899',
    gender: 'female',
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
    name: 'Гоночный комбинезон GP',
    category: 'top',
    style: 'racing',
    price: 5000,
    defaultColor: '#f8fafc'
  },

  // ==================== НИЗ (8 вещей) ====================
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
    id: 'bottom_skirt',
    name: 'Юбка мини',
    category: 'bottom',
    style: 'casual',
    price: 0,
    defaultColor: '#111827',
    gender: 'female',
    unlockedByDefault: true
  },
  {
    id: 'bottom_leggings',
    name: 'Спортивные легинсы',
    category: 'bottom',
    style: 'sport',
    price: 0,
    defaultColor: '#1e293b',
    gender: 'female',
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
    name: 'Гоночные штаны GP',
    category: 'bottom',
    style: 'racing',
    price: 2800,
    defaultColor: '#111827'
  },

  // ==================== ОБУВЬ (7 вещей) ====================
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
    id: 'shoes_heels',
    name: 'Ботильоны на каблуке',
    category: 'shoes',
    style: 'casual',
    price: 0,
    defaultColor: '#111827',
    gender: 'female',
    unlockedByDefault: true
  },
  {
    id: 'shoes_high_boots',
    name: 'Высокие сапоги',
    category: 'shoes',
    style: 'casual',
    price: 1400,
    defaultColor: '#1f1a18',
    gender: 'female'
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

  // ==================== АКСЕССУАРЫ (9 вещей) ====================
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
    id: 'acc_gloves',
    name: 'Гоночные перчатки',
    category: 'accessory',
    style: 'racing',
    price: 900,
    defaultColor: '#e63946'
  },
  {
    id: 'acc_scarf',
    name: 'Шарф',
    category: 'accessory',
    style: 'casual',
    price: 700,
    defaultColor: '#e63946'
  },
  {
    id: 'acc_mask',
    name: 'Спортивная маска / бафф',
    category: 'accessory',
    style: 'sport',
    price: 850,
    defaultColor: '#111827'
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
    skinTone: '#e4b490',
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
    accessoryColor: '#111827',
    itemColors: {}
  };
}

export function getWardrobeByCategory(
  category: WardrobeCategory,
  gender?: CharacterGender
): WardrobeItem[] {
  return WARDROBE_ITEMS.filter(
    (item) => item.category === category && (!item.gender || !gender || item.gender === gender)
  );
}

export function getWardrobeItem(id: string): WardrobeItem | undefined {
  return WARDROBE_ITEMS.find((item) => item.id === id);
}

export function getSavedColorForItem(profile: CharacterProfile, itemId: string): string {
  const saved = profile.itemColors?.[itemId];
  if (saved) return saved;
  return getWardrobeItem(itemId)?.defaultColor ?? '#111827';
}

/** При смене пола мягко заменяет гендерно-специфичные вещи на базовые, сохраняя цвета */
export function ensureValidOutfitForGender(
  profile: CharacterProfile,
  nextGender: CharacterGender
): CharacterProfile {
  const next: CharacterProfile = {
    ...profile,
    gender: nextGender,
    itemColors: { ...(profile.itemColors ?? {}) }
  };

  if (nextGender === 'female' && (next.hairStyle === 'fade' || next.hairStyle === 'short')) {
    next.hairStyle = 'long';
  } else if (
    nextGender === 'male' &&
    (next.hairStyle === 'long' || next.hairStyle === 'ponytail' || next.hairStyle === 'braid')
  ) {
    next.hairStyle = 'fade';
  }

  const checkSlot = (itemId: string, fallbackId: string): { id: string; color: string } => {
    const item = getWardrobeItem(itemId);
    if (item && (!item.gender || item.gender === nextGender)) {
      return { id: itemId, color: getSavedColorForItem(next, itemId) };
    }
    return { id: fallbackId, color: getSavedColorForItem(next, fallbackId) };
  };

  const top = checkSlot(next.topId, 'top_tee_basic');
  next.topId = top.id;
  next.topColor = top.color;

  const bottom = checkSlot(next.bottomId, 'bottom_jeans');
  next.bottomId = bottom.id;
  next.bottomColor = bottom.color;

  const shoes = checkSlot(next.shoesId, 'shoes_sneakers');
  next.shoesId = shoes.id;
  next.shoesColor = shoes.color;

  const acc = checkSlot(next.accessoryId, 'acc_none');
  next.accessoryId = acc.id;
  next.accessoryColor = acc.color;

  return next;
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
const SAVE_VERSION = 3;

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

      // Подхватываем текущие цвета надетых вещей в словарь itemColors при миграции с v2
      if (!mergedCharacter.itemColors[mergedCharacter.topId]) {
        mergedCharacter.itemColors[mergedCharacter.topId] = mergedCharacter.topColor;
      }
      if (!mergedCharacter.itemColors[mergedCharacter.bottomId]) {
        mergedCharacter.itemColors[mergedCharacter.bottomId] = mergedCharacter.bottomColor;
      }
      if (!mergedCharacter.itemColors[mergedCharacter.shoesId]) {
        mergedCharacter.itemColors[mergedCharacter.shoesId] = mergedCharacter.shoesColor;
      }
      if (!mergedCharacter.itemColors[mergedCharacter.accessoryId]) {
        mergedCharacter.itemColors[mergedCharacter.accessoryId] = mergedCharacter.accessoryColor;
      }

      return {
        ...defaults,
        ...parsed,
        version: SAVE_VERSION,
        quality: { ...defaults.quality, ...(parsed.quality ?? {}) },
        carPaints: { ...defaults.carPaints, ...(parsed.carPaints ?? {}) },
        character: mergedCharacter,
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

cat > src/visuals/ProceduralCharacterVisual.ts << 'EOF'
import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import { CharacterPose, CharacterProfile } from '../types';
import { CharacterVisual } from './interfaces';

/**
 * Стилизованный модульный low-poly персонаж (м/ж) с плавной анатомией на LatheGeometry/капсулах:
 * - Ось +Z = лицо (вперёд), +Y = вверх, стопы стоят на y = 0.
 * - Явно выраженные женские пропорции: узкие плечи, узкая талия, плавные широкие бёдра,
 *   контур груди, стройная шея, ресницы, губы, 4 женские причёски (длинные, хвост, каре, коса)
 *   и женский контрапост в позе осмотра.
 * - Оптимизирован под 60 FPS на iPhone 14 Pro: переиспользуемые материалы и экономные сегменты.
 */
export class ProceduralCharacterVisual implements CharacterVisual {
  public readonly root = new THREE.Group();
  public readonly sourceType = 'procedural' as const;

  private readonly rigRoot = new THREE.Group();
  private readonly pelvisGroup = new THREE.Group();
  private readonly torsoGroup = new THREE.Group();
  private readonly headGroup = new THREE.Group();
  private readonly leftArmPivot = new THREE.Group();
  private readonly rightArmPivot = new THREE.Group();
  private readonly leftForearmPivot = new THREE.Group();
  private readonly rightForearmPivot = new THREE.Group();
  private readonly leftLegPivot = new THREE.Group();
  private readonly rightLegPivot = new THREE.Group();

  private skirtMesh: THREE.Mesh | null = null;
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
    this.pelvisGroup.clear();
    this.torsoGroup.clear();
    this.headGroup.clear();
    this.leftArmPivot.clear();
    this.rightArmPivot.clear();
    this.leftForearmPivot.clear();
    this.rightForearmPivot.clear();
    this.leftLegPivot.clear();
    this.rightLegPivot.clear();
    this.skirtMesh = null;

    geometries.forEach((g) => g.dispose());
    materials.forEach((m) => m.dispose());
  }

  private rebuildMesh(): void {
    this.clearRig();

    const p = this.profile;
    const isFemale = p.gender === 'female';

    // Пропорции (мужчина ~1.78 м, женщина ~1.65 м с чёткой линией талии/бёдер)
    const scale = isFemale ? 0.925 : 1.0;
    const torsoH = isFemale ? 0.46 : 0.51;
    const legH = isFemale ? 0.80 : 0.78;
    const hipY = legH + 0.07;

    this.rigRoot.scale.setScalar(scale);

    // Общие PBR-материалы (минимум переключений шейдеров)
    const skinMat = new THREE.MeshStandardMaterial({ color: p.skinTone, roughness: 0.58, metalness: 0.03 });
    const hairMat = new THREE.MeshStandardMaterial({ color: p.hairColor, roughness: 0.68, metalness: 0.1 });
    const topMat = new THREE.MeshStandardMaterial({
      color: p.topColor,
      roughness: p.topId === 'top_jacket_leather' ? 0.3 : p.topId === 'top_windbreaker' ? 0.36 : 0.76,
      metalness: p.topId === 'top_jacket_leather' ? 0.24 : 0.05
    });
    const innerShirtMat = new THREE.MeshStandardMaterial({ color: 0xf8fafc, roughness: 0.85 });
    const accentWhiteMat = new THREE.MeshStandardMaterial({ color: 0xf8fafc, roughness: 0.5 });
    const darkTrimMat = new THREE.MeshStandardMaterial({ color: 0x161922, roughness: 0.65 });
    const bottomMat = new THREE.MeshStandardMaterial({
      color: p.bottomColor,
      roughness:
        p.bottomId === 'bottom_leggings' ? 0.55 : p.bottomId === 'bottom_racing_pants' ? 0.52 : 0.84,
      metalness: p.bottomId === 'bottom_leggings' ? 0.08 : 0.04
    });
    const shoeMat = new THREE.MeshStandardMaterial({
      color: p.shoesColor,
      roughness:
        p.shoesId === 'shoes_heels' || p.shoesId === 'shoes_high_boots' ? 0.32 : 0.55,
      metalness: p.shoesId === 'shoes_heels' ? 0.18 : 0.08
    });
    const soleMat = new THREE.MeshStandardMaterial({
      color: p.shoesId === 'shoes_heels' || p.shoesId === 'shoes_high_boots' ? 0x18181b : 0xe5e7eb,
      roughness: 0.75
    });
    const accMat = new THREE.MeshStandardMaterial({
      color: p.accessoryColor,
      roughness: p.accessoryId.includes('helmet') ? 0.18 : 0.48,
      metalness: p.accessoryId.includes('helmet') ? 0.35 : 0.12
    });

    const isRacingSuit = p.topId === 'top_racing_suit';
    const isRacingTop = p.topId === 'top_racing_jacket' || isRacingSuit;
    const isSleeveless = p.topId === 'top_tank' || p.topId === 'top_crop';
    const isShortSleeve = p.topId === 'top_tee_basic' || p.topId === 'top_tee_street';
    const isOpenJacket = p.topId === 'top_jacket_denim' || p.topId === 'top_jacket_leather';
    const isHoodie = p.topId === 'top_hoodie_sport';
    const isBomber = p.topId === 'top_bomber';
    const isCropTop = p.topId === 'top_crop';
    const isSkirt = p.bottomId === 'bottom_skirt';

    // При комбинезоне таз принимает цвет верха
    const pelvisMat = isRacingSuit ? topMat : bottomMat;

    // 1. ТАЗ / БЁДРА (гладкая округлая форма, у женской модели заметно шире талии)
    this.pelvisGroup.position.set(0, hipY, 0);
    this.rigRoot.add(this.pelvisGroup);

    if (isFemale) {
      const hipPts = [
        new THREE.Vector2(0.001, -0.095),
        new THREE.Vector2(0.148, -0.06),
        new THREE.Vector2(0.165, -0.005), // округлый максимум бёдер
        new THREE.Vector2(0.142, 0.055),
        new THREE.Vector2(0.106, 0.095),  // сужение к талии
        new THREE.Vector2(0.001, 0.10)
      ];
      const pelvisMesh = new THREE.Mesh(new THREE.LatheGeometry(hipPts, 14), pelvisMat);
      pelvisMesh.scale.set(1.16, 1.0, 0.78);
      pelvisMesh.castShadow = true;
      this.pelvisGroup.add(pelvisMesh);
    } else {
      const pelvisMesh = new THREE.Mesh(
        new RoundedBoxGeometry(0.35, 0.17, 0.22, 3, 0.06),
        pelvisMat
      );
      pelvisMesh.castShadow = true;
      this.pelvisGroup.add(pelvisMesh);
    }

    // Юбка (мягкий трапециевидный силуэт)
    if (isSkirt) {
      const skirtGeo = new THREE.CylinderGeometry(0.128, 0.205, 0.36, 16, 1, false);
      const skirt = new THREE.Mesh(skirtGeo, bottomMat);
      skirt.scale.set(1.18, 1.0, 0.84);
      skirt.position.set(0, -0.10, 0);
      skirt.castShadow = true;
      this.pelvisGroup.add(skirt);
      this.skirtMesh = skirt;
    }

    // 2. ТОРС (плавная токарная геометрия LatheGeometry — минимум draw calls, реалистичные кривые)
    this.torsoGroup.position.set(0, 0.06, 0);
    this.pelvisGroup.add(this.torsoGroup);

    const shoulderHalfX = isFemale ? 0.168 : 0.225;

    if (isFemale) {
      if (isCropTop) {
        // Обнажённая узкая талия снизу + укороченный кроп-топ сверху
        const midriffPts = [
          new THREE.Vector2(0.001, 0.0),
          new THREE.Vector2(0.118, 0.01),
          new THREE.Vector2(0.096, 0.095),
          new THREE.Vector2(0.102, 0.165),
          new THREE.Vector2(0.001, 0.17)
        ];
        const midriff = new THREE.Mesh(new THREE.LatheGeometry(midriffPts, 14), skinMat);
        midriff.scale.set(1.14, 1.0, 0.74);
        midriff.castShadow = true;
        this.torsoGroup.add(midriff);

        const cropPts = [
          new THREE.Vector2(0.001, 0.155),
          new THREE.Vector2(0.107, 0.16),
          new THREE.Vector2(0.126, 0.25),
          new THREE.Vector2(0.138, 0.34),
          new THREE.Vector2(0.132, 0.40),
          new THREE.Vector2(0.058, torsoH),
          new THREE.Vector2(0.001, torsoH + 0.005)
        ];
        const crop = new THREE.Mesh(new THREE.LatheGeometry(cropPts, 14), topMat);
        crop.scale.set(1.15, 1.0, 0.75);
        crop.castShadow = true;
        this.torsoGroup.add(crop);
      } else {
        const jacketPad = isOpenJacket || isHoodie || isBomber ? 1.07 : 1.0;
        const femaleTorsoPts = [
          new THREE.Vector2(0.001, -0.01),
          new THREE.Vector2(0.128 * jacketPad, 0.01),
          new THREE.Vector2(0.098 * jacketPad, 0.11), // выраженная узкая талия
          new THREE.Vector2(0.118 * jacketPad, 0.22),
          new THREE.Vector2(0.138 * jacketPad, 0.33), // грудная клетка
          new THREE.Vector2(0.136 * jacketPad, 0.40), // изящные узкие плечи
          new THREE.Vector2(0.056, torsoH),
          new THREE.Vector2(0.001, torsoH + 0.005)
        ];
        const torsoMesh = new THREE.Mesh(new THREE.LatheGeometry(femaleTorsoPts, 14), topMat);
        torsoMesh.scale.set(1.14, 1.0, 0.74);
        torsoMesh.castShadow = true;
        this.torsoGroup.add(torsoMesh);
      }

      // Аккуратный женский контур груди (считывается сбоку и в 3/4)
      const bustMat = isOpenJacket ? innerShirtMat : topMat;
      const bustGeo = new THREE.SphereGeometry(0.066, 12, 10);
      for (const side of [-1, 1]) {
        const bust = new THREE.Mesh(bustGeo, bustMat);
        bust.scale.set(1.06, 0.9, 0.84);
        bust.position.set(side * 0.056, torsoH * 0.66, 0.078);
        this.torsoGroup.add(bust);
      }
    } else {
      const jacketPad = isOpenJacket || isHoodie || isBomber ? 1.06 : 1.0;
      const maleTorsoPts = [
        new THREE.Vector2(0.001, -0.01),
        new THREE.Vector2(0.145 * jacketPad, 0.01),
        new THREE.Vector2(0.148 * jacketPad, 0.16),
        new THREE.Vector2(0.175 * jacketPad, 0.34),
        new THREE.Vector2(0.185 * jacketPad, 0.44), // широкие мужские плечи
        new THREE.Vector2(0.075, torsoH),
        new THREE.Vector2(0.001, torsoH + 0.005)
      ];
      const torsoMesh = new THREE.Mesh(new THREE.LatheGeometry(maleTorsoPts, 14), topMat);
      torsoMesh.scale.set(1.18, 1.0, 0.72);
      torsoMesh.castShadow = true;
      this.torsoGroup.add(torsoMesh);
    }

    // Детали одежды на торсе
    const torsoW = isFemale ? 0.27 : 0.36;
    if (isOpenJacket) {
      const inner = new THREE.Mesh(
        new RoundedBoxGeometry(torsoW * 0.42, torsoH * 0.82, 0.19, 2, 0.02),
        innerShirtMat
      );
      inner.position.set(0, torsoH * 0.46, 0.032);
      this.torsoGroup.add(inner);

      const collar = new THREE.Mesh(
        new RoundedBoxGeometry(torsoW * 0.62, 0.075, 0.17, 2, 0.025),
        topMat
      );
      collar.position.set(0, torsoH - 0.01, -0.015);
      this.torsoGroup.add(collar);
    }

    if (isHoodie) {
      const hood = new THREE.Mesh(new RoundedBoxGeometry(0.22, 0.13, 0.14, 2, 0.05), topMat);
      hood.position.set(0, torsoH - 0.03, -0.115);
      this.torsoGroup.add(hood);

      const pocket = new THREE.Mesh(
        new RoundedBoxGeometry(torsoW * 0.66, 0.12, 0.045, 2, 0.02),
        topMat
      );
      pocket.position.set(0, torsoH * 0.22, 0.092);
      this.torsoGroup.add(pocket);
    }

    if (isRacingTop || p.topId === 'top_windbreaker') {
      const stripe = new THREE.Mesh(
        new THREE.CylinderGeometry(
          (isFemale ? 0.138 : 0.18),
          (isFemale ? 0.132 : 0.172),
          0.065,
          14
        ),
        accentWhiteMat
      );
      stripe.scale.set(1.16, 1.0, 0.78);
      stripe.position.set(0, torsoH * 0.63, 0);
      this.torsoGroup.add(stripe);

      const neckCollar = new THREE.Mesh(
        new THREE.CylinderGeometry(isFemale ? 0.062 : 0.078, isFemale ? 0.07 : 0.088, 0.055, 12),
        darkTrimMat
      );
      neckCollar.position.set(0, torsoH + 0.015, 0);
      this.torsoGroup.add(neckCollar);
    }

    if (isBomber) {
      const hem = new THREE.Mesh(
        new THREE.CylinderGeometry(isFemale ? 0.128 : 0.155, isFemale ? 0.13 : 0.155, 0.055, 14),
        accentWhiteMat
      );
      hem.scale.set(1.16, 1.0, 0.77);
      hem.position.set(0, 0.035, 0);
      this.torsoGroup.add(hem);
    }

    // Шарф на шее (аксессуар)
    if (p.accessoryId === 'acc_scarf') {
      const scarfRing = new THREE.Mesh(
        new THREE.TorusGeometry(isFemale ? 0.078 : 0.094, 0.032, 8, 16),
        accMat
      );
      scarfRing.rotation.x = Math.PI / 2;
      scarfRing.position.set(0, torsoH + 0.02, 0.005);
      this.torsoGroup.add(scarfRing);

      const scarfTail = new THREE.Mesh(
        new RoundedBoxGeometry(0.075, 0.22, 0.028, 2, 0.012),
        accMat
      );
      scarfTail.position.set(0.038, torsoH - 0.1, 0.115);
      scarfTail.rotation.z = -0.1;
      this.torsoGroup.add(scarfTail);
    }

    // 3. ГОЛОВА, ЛИЦО, ПРИЧЁСКА, ГОЛОВНЫЕ АКСЕССУАРЫ
    this.headGroup.position.set(0, torsoH + 0.01, 0);
    this.torsoGroup.add(this.headGroup);

    const neckR = isFemale ? 0.043 : 0.06;
    const neck = new THREE.Mesh(new THREE.CylinderGeometry(neckR * 0.92, neckR * 1.12, 0.11, 10), skinMat);
    neck.position.set(0, 0.045, 0);
    this.headGroup.add(neck);

    // Скульптурная голова через LatheGeometry (у девушки изящный узкий подбородок и скулы)
    const headPts = isFemale
      ? [
          new THREE.Vector2(0.001, 0.068),
          new THREE.Vector2(0.038, 0.078), // аккуратный узкий подбородок
          new THREE.Vector2(0.072, 0.115), // мягкая линия челюсти
          new THREE.Vector2(0.095, 0.172), // скулы
          new THREE.Vector2(0.096, 0.225), // лоб
          new THREE.Vector2(0.072, 0.272),
          new THREE.Vector2(0.001, 0.292)
        ]
      : [
          new THREE.Vector2(0.001, 0.062),
          new THREE.Vector2(0.056, 0.074), // более выраженная челюсть
          new THREE.Vector2(0.092, 0.115),
          new THREE.Vector2(0.105, 0.175),
          new THREE.Vector2(0.104, 0.232),
          new THREE.Vector2(0.078, 0.28),
          new THREE.Vector2(0.001, 0.30)
        ];

    const headMesh = new THREE.Mesh(new THREE.LatheGeometry(headPts, 16), skinMat);
    headMesh.scale.set(0.95, 1.0, 1.05);
    headMesh.castShadow = true;
    this.headGroup.add(headMesh);

    const faceZ = isFemale ? 0.098 : 0.107;
    const headR = isFemale ? 0.098 : 0.106;

    // Детали лица
    this.buildFaceDetails(skinMat, hairMat, isFemale, faceZ);

    // Волосы (скрываем только под шлемом)
    const wearingHelmet = p.accessoryId === 'acc_helmet_open' || p.accessoryId === 'acc_helmet_full';
    if (!wearingHelmet) {
      this.buildHair(hairMat, headR, isFemale);
    }

    this.buildHeadAccessory(accMat, darkTrimMat, headR, faceZ);

    // 4. РУКИ (с локтевым шарниром для естественных поз)
    const armX = shoulderHalfX + (isFemale ? 0.025 : 0.038);
    this.leftArmPivot.position.set(armX, torsoH - 0.065, 0);
    this.rightArmPivot.position.set(-armX, torsoH - 0.065, 0);
    this.torsoGroup.add(this.leftArmPivot, this.rightArmPivot);

    const sleeveMat = isBomber ? accentWhiteMat : topMat;
    const wearingGloves = p.accessoryId === 'acc_gloves';
    const handMat = wearingGloves ? accMat : isRacingTop ? darkTrimMat : skinMat;

    this.buildArm(
      this.leftArmPivot,
      this.leftForearmPivot,
      sleeveMat,
      skinMat,
      handMat,
      isSleeveless,
      isShortSleeve,
      wearingGloves,
      isFemale
    );
    this.buildArm(
      this.rightArmPivot,
      this.rightForearmPivot,
      sleeveMat,
      skinMat,
      handMat,
      isSleeveless,
      isShortSleeve,
      wearingGloves,
      isFemale
    );

    // 5. НОГИ И ОБУВЬ
    const legX = isFemale ? 0.098 : 0.102;
    this.leftLegPivot.position.set(legX, hipY - 0.04, 0);
    this.rightLegPivot.position.set(-legX, hipY - 0.04, 0);
    this.rigRoot.add(this.leftLegPivot, this.rightLegPivot);

    const legBottomMat = isRacingSuit ? topMat : bottomMat;
    this.buildLeg(this.leftLegPivot, legBottomMat, skinMat, shoeMat, soleMat, accentWhiteMat, 1, isFemale, legH);
    this.buildLeg(this.rightLegPivot, legBottomMat, skinMat, shoeMat, soleMat, accentWhiteMat, -1, isFemale, legH);
  }

  private buildFaceDetails(
    skinMat: THREE.Material,
    hairMat: THREE.Material,
    isFemale: boolean,
    faceZ: number
  ): void {
    const eyeMat = new THREE.MeshStandardMaterial({ color: 0x111827, roughness: 0.15 });
    const glintMat = new THREE.MeshBasicMaterial({ color: 0xffffff });
    const lipMat = new THREE.MeshStandardMaterial({
      color: isFemale ? 0xc85a6e : 0xa96f5e,
      roughness: isFemale ? 0.32 : 0.65
    });

    // Аккуратный нос
    const nose = new THREE.Mesh(
      new THREE.CapsuleGeometry(isFemale ? 0.009 : 0.012, 0.018, 4, 6),
      skinMat
    );
    nose.position.set(0, 0.158, faceZ + 0.004);
    nose.rotation.x = 0.25;
    this.headGroup.add(nose);

    // Глаза, блики, брови и ресницы
    const eyeGeo = new THREE.SphereGeometry(isFemale ? 0.0135 : 0.012, 8, 8);
    const glintGeo = new THREE.SphereGeometry(0.0038, 6, 6);
    const browGeo = new THREE.BoxGeometry(isFemale ? 0.032 : 0.036, isFemale ? 0.0055 : 0.009, 0.008);
    const lashGeo = new THREE.BoxGeometry(0.022, 0.0045, 0.008);

    for (const side of [-1, 1]) {
      const ex = side * (isFemale ? 0.034 : 0.038);
      const ey = 0.184;

      const eye = new THREE.Mesh(eyeGeo, eyeMat);
      eye.scale.set(1.08, isFemale ? 1.05 : 0.9, 0.65);
      eye.position.set(ex, ey, faceZ - 0.004);
      this.headGroup.add(eye);

      const glint = new THREE.Mesh(glintGeo, glintMat);
      glint.position.set(ex + side * 0.003, ey + 0.004, faceZ + 0.004);
      this.headGroup.add(glint);

      // Бровь (у девушки выше, тоньше и с изящным изгибом)
      const brow = new THREE.Mesh(browGeo, hairMat);
      brow.position.set(ex, ey + (isFemale ? 0.023 : 0.019), faceZ - 0.003);
      brow.rotation.z = side * (isFemale ? -0.14 : -0.05);
      this.headGroup.add(brow);

      // Ресницы для женского персонажа
      if (isFemale) {
        const lash = new THREE.Mesh(lashGeo, eyeMat);
        lash.position.set(ex + side * 0.009, ey + 0.009, faceZ - 0.001);
        lash.rotation.z = side * 0.22;
        this.headGroup.add(lash);
      }
    }

    // Губы (скрываем при маске или закрытом шлеме)
    if (this.profile.accessoryId !== 'acc_mask' && this.profile.accessoryId !== 'acc_helmet_full') {
      const upperLip = new THREE.Mesh(
        new THREE.CapsuleGeometry(isFemale ? 0.0068 : 0.0052, isFemale ? 0.022 : 0.026, 4, 8),
        lipMat
      );
      upperLip.rotation.z = Math.PI / 2;
      upperLip.position.set(0, 0.118, faceZ - 0.011);
      this.headGroup.add(upperLip);

      if (isFemale) {
        const lowerLip = new THREE.Mesh(new THREE.CapsuleGeometry(0.0072, 0.016, 4, 8), lipMat);
        lowerLip.rotation.z = Math.PI / 2;
        lowerLip.position.set(0, 0.110, faceZ - 0.012);
        this.headGroup.add(lowerLip);
      }
    }
  }

  private buildHair(hairMat: THREE.Material, headR: number, isFemale: boolean): void {
    const style = this.profile.hairStyle;

    // Гладкая основа на макушке
    const crown = new THREE.Mesh(
      new THREE.SphereGeometry(headR * 1.07, 16, 12, 0, Math.PI * 2, 0, Math.PI * 0.6),
      hairMat
    );
    crown.scale.set(0.98, 1.06, 1.08);
    crown.position.set(0, 0.192, -0.004);
    crown.castShadow = true;
    this.headGroup.add(crown);

    // Лёгкая чёлка для женских стилей
    if (style === 'long' || style === 'ponytail' || style === 'bob' || style === 'braid') {
      const bangL = new THREE.Mesh(new THREE.CapsuleGeometry(0.026, 0.065, 5, 8), hairMat);
      bangL.position.set(0.052, 0.225, headR * 0.72);
      bangL.rotation.set(0.18, 0.25, -0.45);
      this.headGroup.add(bangL);

      const bangR = new THREE.Mesh(new THREE.CapsuleGeometry(0.024, 0.055, 5, 8), hairMat);
      bangR.position.set(-0.048, 0.23, headR * 0.74);
      bangR.rotation.set(0.2, -0.25, 0.55);
      this.headGroup.add(bangR);
    }

    if (style === 'fade') {
      const quiff = new THREE.Mesh(new RoundedBoxGeometry(0.125, 0.055, 0.155, 2, 0.024), hairMat);
      quiff.position.set(0, 0.295, 0.012);
      this.headGroup.add(quiff);
      return;
    }

    if (style === 'short') {
      return;
    }

    if (style === 'bob') {
      // Каре до подбородка: плавные боковые пряди + изогнутый затылок
      for (const side of [-1, 1]) {
        const lock = new THREE.Mesh(new THREE.CapsuleGeometry(0.036, 0.13, 6, 10), hairMat);
        lock.position.set(side * (headR * 0.92), 0.155, 0.005);
        lock.rotation.z = side * 0.12;
        this.headGroup.add(lock);
      }
      const backBob = new THREE.Mesh(
        new THREE.CylinderGeometry(headR * 1.02, headR * 1.12, 0.18, 14, 1, false, Math.PI * 0.55, Math.PI * 0.9),
        hairMat
      );
      backBob.position.set(0, 0.155, -0.015);
      backBob.castShadow = true;
      this.headGroup.add(backBob);
      return;
    }

    if (style === 'ponytail') {
      // Высокий/средний хвост с резинкой и плавным изгибом
      const tieMat = new THREE.MeshStandardMaterial({ color: this.profile.topColor, roughness: 0.5 });
      const tie = new THREE.Mesh(new THREE.TorusGeometry(0.034, 0.011, 6, 12), tieMat);
      tie.position.set(0, 0.225, -headR * 1.08);
      tie.rotation.x = 0.45;
      this.headGroup.add(tie);

      const seg1 = new THREE.Mesh(new THREE.CapsuleGeometry(0.042, 0.13, 6, 10), hairMat);
      seg1.position.set(0, 0.18, -headR * 1.38);
      seg1.rotation.x = 0.62;
      seg1.castShadow = true;
      this.headGroup.add(seg1);

      const seg2 = new THREE.Mesh(new THREE.CapsuleGeometry(0.034, 0.16, 6, 10), hairMat);
      seg2.position.set(0, 0.045, -headR * 1.62);
      seg2.rotation.x = 0.16;
      seg2.castShadow = true;
      this.headGroup.add(seg2);
      return;
    }

    if (style === 'long') {
      // Длинные струящиеся волосы ниже плеч + обрамляющие лицо локоны
      for (const side of [-1, 1]) {
        const frontStrand = new THREE.Mesh(new THREE.CapsuleGeometry(0.028, 0.23, 6, 10), hairMat);
        frontStrand.position.set(side * (headR * 0.96), 0.10, 0.015);
        frontStrand.rotation.z = side * 0.08;
        this.headGroup.add(frontStrand);
      }
      const backUpper = new THREE.Mesh(new THREE.CapsuleGeometry(0.095, 0.22, 6, 12), hairMat);
      backUpper.scale.set(1.18, 1.0, 0.55);
      backUpper.position.set(0, 0.08, -headR * 0.82);
      backUpper.rotation.x = 0.14;
      backUpper.castShadow = true;
      this.headGroup.add(backUpper);

      const backLower = new THREE.Mesh(new THREE.CapsuleGeometry(0.088, 0.2, 6, 12), hairMat);
      backLower.scale.set(1.22, 1.0, 0.48);
      backLower.position.set(0, -0.10, -headR * 1.02);
      backLower.rotation.x = 0.06;
      backLower.castShadow = true;
      this.headGroup.add(backLower);
      return;
    }

    if (style === 'braid') {
      // Коса из 6 плетёных звеньев, чуть смещена к правому плечу (видна в 3/4)
      const linkGeo = new THREE.SphereGeometry(0.032, 8, 8);
      for (let i = 0; i < 6; i++) {
        const s = 1 - i * 0.09;
        const link = new THREE.Mesh(linkGeo, hairMat);
        link.scale.set(1.05 * s, 1.28 * s, 0.85 * s);
        const sideShift = (i % 2 === 0 ? 1 : -1) * 0.012 * s;
        link.position.set(
          0.032 + i * 0.008 + sideShift,
          0.14 - i * 0.056,
          -headR * 0.98 - (i < 2 ? i * 0.01 : 0.018)
        );
        link.rotation.z = (i % 2 === 0 ? -0.35 : 0.35);
        link.castShadow = true;
        this.headGroup.add(link);
      }

      const tieMat = new THREE.MeshStandardMaterial({ color: this.profile.topColor, roughness: 0.5 });
      const endTie = new THREE.Mesh(new THREE.TorusGeometry(0.016, 0.006, 6, 10), tieMat);
      endTie.rotation.x = Math.PI / 2;
      endTie.position.set(0.075, -0.185, -headR * 1.15);
      this.headGroup.add(endTie);

      const tip = new THREE.Mesh(new THREE.ConeGeometry(0.018, 0.065, 8), hairMat);
      tip.rotation.x = Math.PI;
      tip.position.set(0.078, -0.225, -headR * 1.15);
      this.headGroup.add(tip);
    }

    void isFemale;
  }

  private buildHeadAccessory(
    accMat: THREE.Material,
    darkMat: THREE.Material,
    headR: number,
    faceZ: number
  ): void {
    const id = this.profile.accessoryId;
    if (id === 'acc_none' || id === 'acc_gloves' || id === 'acc_scarf') return;

    const visorMat = new THREE.MeshPhysicalMaterial({
      color: 0x0a0f1c,
      roughness: 0.08,
      metalness: 0.4,
      clearcoat: 1.0
    });

    if (id === 'acc_sunglasses') {
      const frame = new THREE.Mesh(new RoundedBoxGeometry(headR * 1.72, 0.044, 0.028, 2, 0.01), accMat);
      frame.position.set(0, 0.184, faceZ + 0.002);
      this.headGroup.add(frame);

      for (const side of [-1, 1]) {
        const lens = new THREE.Mesh(new THREE.BoxGeometry(headR * 0.65, 0.034, 0.014), visorMat);
        lens.position.set(side * (headR * 0.42), 0.184, faceZ + 0.012);
        this.headGroup.add(lens);
      }
    } else if (id === 'acc_cap') {
      const capTop = new THREE.Mesh(
        new THREE.SphereGeometry(headR * 1.14, 14, 10, 0, Math.PI * 2, 0, Math.PI * 0.52),
        accMat
      );
      capTop.position.set(0, 0.202, 0.004);
      this.headGroup.add(capTop);

      const brim = new THREE.Mesh(new RoundedBoxGeometry(headR * 1.65, 0.018, 0.115, 2, 0.008), accMat);
      brim.position.set(0, 0.23, faceZ + 0.045);
      brim.rotation.x = 0.08;
      this.headGroup.add(brim);
    } else if (id === 'acc_headphones') {
      const band = new THREE.Mesh(new THREE.TorusGeometry(headR * 1.2, 0.015, 8, 18, Math.PI), accMat);
      band.position.set(0, 0.195, 0.005);
      this.headGroup.add(band);

      const cupGeo = new THREE.CylinderGeometry(0.04, 0.04, 0.03, 12);
      cupGeo.rotateZ(Math.PI / 2);
      for (const side of [-1, 1]) {
        const cup = new THREE.Mesh(cupGeo, darkMat);
        cup.position.set(side * (headR + 0.016), 0.175, 0.005);
        this.headGroup.add(cup);
      }
    } else if (id === 'acc_mask') {
      // Спортивный бафф / маска на нижнюю половину лица и шею
      const mask = new THREE.Mesh(
        new THREE.CylinderGeometry(headR * 0.94, headR * 0.82, 0.115, 14),
        accMat
      );
      mask.scale.set(0.98, 1.0, 1.08);
      mask.position.set(0, 0.112, 0.005);
      this.headGroup.add(mask);
    } else if (id === 'acc_helmet_open' || id === 'acc_helmet_full') {
      const shell = new THREE.Mesh(new THREE.SphereGeometry(headR * 1.32, 18, 14), accMat);
      shell.scale.set(1.0, 1.05, 1.08);
      shell.position.set(0, 0.185, 0.005);
      shell.castShadow = true;
      this.headGroup.add(shell);

      const visor = new THREE.Mesh(
        new RoundedBoxGeometry(headR * 1.9, id === 'acc_helmet_full' ? 0.095 : 0.08, 0.1, 2, 0.025),
        visorMat
      );
      visor.position.set(0, 0.192, faceZ + 0.012);
      this.headGroup.add(visor);

      if (id === 'acc_helmet_full') {
        const chin = new THREE.Mesh(new RoundedBoxGeometry(headR * 1.78, 0.085, 0.12, 2, 0.03), accMat);
        chin.position.set(0, 0.118, faceZ + 0.006);
        this.headGroup.add(chin);
      }
    }
  }

  private buildArm(
    shoulderPivot: THREE.Group,
    forearmPivot: THREE.Group,
    sleeveMat: THREE.Material,
    skinMat: THREE.Material,
    handMat: THREE.Material,
    sleeveless: boolean,
    shortSleeve: boolean,
    wearingGloves: boolean,
    isFemale: boolean
  ): void {
    const r = isFemale ? 0.036 : 0.05;
    const upperLen = isFemale ? 0.24 : 0.26;
    const lowerLen = isFemale ? 0.23 : 0.25;

    const upperMat = sleeveless ? skinMat : sleeveMat;
    const lowerMat = sleeveless || shortSleeve ? skinMat : sleeveMat;

    const shoulderCap = new THREE.Mesh(new THREE.SphereGeometry(r * 1.05, 10, 8), upperMat);
    shoulderPivot.add(shoulderCap);

    const upper = new THREE.Mesh(
      new THREE.CylinderGeometry(r, r * 0.86, upperLen, 10),
      upperMat
    );
    upper.position.set(0, -upperLen * 0.5, 0);
    upper.castShadow = true;
    shoulderPivot.add(upper);

    // Локтевой шарнир
    forearmPivot.position.set(0, -upperLen, 0);
    shoulderPivot.add(forearmPivot);

    const elbow = new THREE.Mesh(new THREE.SphereGeometry(r * 0.86, 8, 8), lowerMat);
    forearmPivot.add(elbow);

    const lower = new THREE.Mesh(
      new THREE.CylinderGeometry(r * 0.85, r * 0.68, lowerLen, 10),
      lowerMat
    );
    lower.position.set(0, -lowerLen * 0.5, 0);
    lower.castShadow = true;
    forearmPivot.add(lower);

    if (wearingGloves) {
      const cuff = new THREE.Mesh(new THREE.CylinderGeometry(r * 0.8, r * 0.78, 0.045, 10), handMat);
      cuff.position.set(0, -lowerLen + 0.01, 0);
      forearmPivot.add(cuff);
    }

    const hand = new THREE.Mesh(new THREE.SphereGeometry(r * 0.82, 10, 8), handMat);
    hand.scale.set(0.85, 1.15, 0.95);
    hand.position.set(0, -lowerLen - 0.025, 0.005);
    forearmPivot.add(hand);
  }

  private buildLeg(
    pivot: THREE.Group,
    bottomMat: THREE.Material,
    skinMat: THREE.Material,
    shoeMat: THREE.Material,
    soleMat: THREE.Material,
    stripeMat: THREE.Material,
    side: number,
    isFemale: boolean,
    legH: number
  ): void {
    const isSkirt = this.profile.bottomId === 'bottom_skirt';
    const isShorts = this.profile.bottomId === 'bottom_shorts';
    const isLeggings = this.profile.bottomId === 'bottom_leggings';
    const isCargo = this.profile.bottomId === 'bottom_cargo';
    const isTrack = this.profile.bottomId === 'bottom_track_pants';

    const isHeels = this.profile.shoesId === 'shoes_heels';
    const isHighBoots = this.profile.shoesId === 'shoes_high_boots';
    const isHighShoe =
      this.profile.shoesId === 'shoes_hightops' ||
      this.profile.shoesId === 'shoes_boots' ||
      this.profile.shoesId === 'shoes_racing_boots';

    const thighTopR = isFemale ? (isLeggings || isSkirt ? 0.068 : 0.072) : 0.076;
    const kneeR = isFemale ? 0.048 : 0.056;
    const ankleR = isFemale ? 0.036 : 0.046;

    const thighLen = legH * 0.48;
    const calfLen = legH * 0.46;

    const thighMat = isSkirt ? skinMat : bottomMat;
    const calfMat = isHighBoots ? shoeMat : isSkirt || isShorts ? skinMat : bottomMat;

    // Бедро (сужается к колену)
    const thigh = new THREE.Mesh(new THREE.CylinderGeometry(thighTopR, kneeR, thighLen, 12), thighMat);
    thigh.position.set(0, -thighLen * 0.5, 0);
    thigh.castShadow = true;
    pivot.add(thigh);

    if (isCargo) {
      const pocket = new THREE.Mesh(new RoundedBoxGeometry(0.038, 0.13, 0.1, 2, 0.015), bottomMat);
      pocket.position.set(side * (thighTopR + 0.006), -thighLen * 0.55, 0);
      pivot.add(pocket);
    }

    // Колено + голень (сужается к щиколотке)
    const knee = new THREE.Mesh(new THREE.SphereGeometry(kneeR * 0.98, 10, 8), isSkirt || isShorts ? skinMat : bottomMat);
    knee.position.set(0, -thighLen, 0);
    pivot.add(knee);

    const calf = new THREE.Mesh(
      new THREE.CylinderGeometry(kneeR * (isHighBoots ? 1.06 : 0.96), ankleR * (isHighBoots ? 1.15 : 1.0), calfLen, 12),
      calfMat
    );
    calf.position.set(0, -thighLen - calfLen * 0.5, 0);
    calf.castShadow = true;
    pivot.add(calf);

    if (isTrack && !isSkirt) {
      const stripe = new THREE.Mesh(new THREE.BoxGeometry(0.016, thighLen + calfLen * 0.9, 0.028), stripeMat);
      stripe.position.set(side * (kneeR + 0.006), -(thighLen + calfLen) * 0.48, 0);
      pivot.add(stripe);
    }

    // Обувь (стоит ровно на y = 0 => -legH - 0.03 относительно hipY - 0.04)
    const footBottomY = -(legH + 0.03);

    if (isHeels || isHighBoots) {
      // Элегантный силуэт каблука / сапога
      const heelH = isHeels ? 0.072 : 0.048;
      const shoeW = isFemale ? 0.086 : 0.10;

      const heelPost = new THREE.Mesh(
        new THREE.CylinderGeometry(0.015, 0.011, heelH, 8),
        soleMat
      );
      heelPost.position.set(0, footBottomY + heelH * 0.5, -0.048);
      pivot.add(heelPost);

      const forefoot = new THREE.Mesh(
        new RoundedBoxGeometry(shoeW, 0.055, 0.19, 2, 0.022),
        shoeMat
      );
      forefoot.position.set(0, footBottomY + 0.042, 0.058);
      forefoot.rotation.x = isHeels ? 0.24 : 0.12;
      forefoot.castShadow = true;
      pivot.add(forefoot);

      const ankleCollar = new THREE.Mesh(
        new THREE.CylinderGeometry(ankleR * 1.16, ankleR * 1.12, isHeels ? 0.095 : 0.06, 10),
        shoeMat
      );
      ankleCollar.position.set(0, footBottomY + heelH + 0.035, 0);
      pivot.add(ankleCollar);
    } else {
      const shoeH = isHighShoe ? 0.13 : 0.082;
      const shoeW = isFemale ? 0.096 : 0.11;
      const shoeL = isFemale ? 0.22 : 0.245;

      const shoe = new THREE.Mesh(new RoundedBoxGeometry(shoeW, shoeH, shoeL, 2, 0.025), shoeMat);
      shoe.position.set(0, footBottomY + 0.028 + shoeH * 0.5, 0.045);
      shoe.castShadow = true;
      pivot.add(shoe);

      const sole = new THREE.Mesh(
        new RoundedBoxGeometry(shoeW + 0.008, 0.03, shoeL + 0.01, 2, 0.01),
        soleMat
      );
      sole.position.set(0, footBottomY + 0.015, 0.045);
      pivot.add(sole);
    }
  }

  private applyPoseTransforms(steerAngle: number): void {
    const isFemale = this.profile.gender === 'female';

    if (this.pose === 'driving') {
      this.rigRoot.position.set(0, -0.74, 0);
      this.pelvisGroup.rotation.set(0, 0, 0);
      this.torsoGroup.rotation.set(-0.12, 0, 0);
      this.headGroup.rotation.set(0.08, -steerAngle * 0.35, 0);

      const steerRoll = steerAngle * 0.45;
      this.leftArmPivot.rotation.set(-0.92 - steerRoll * 0.25, -0.14, -0.06);
      this.rightArmPivot.rotation.set(-0.92 + steerRoll * 0.25, 0.14, 0.06);
      this.leftForearmPivot.rotation.set(-0.28, 0, 0.12);
      this.rightForearmPivot.rotation.set(-0.28, 0, -0.12);

      this.leftLegPivot.rotation.set(-1.38, 0, 0.04);
      this.rightLegPivot.rotation.set(-1.38, 0, -0.04);
      if (this.skirtMesh) this.skirtMesh.rotation.x = -0.52;
      return;
    }

    const breath = Math.sin(this.animTime * 2.0) * 0.012;
    const sway = Math.sin(this.animTime * 0.85) * 0.035;
    this.rigRoot.position.set(0, 0, 0);
    if (this.skirtMesh) this.skirtMesh.rotation.x = 0;

    if (isFemale) {
      // Женская поза (контрапост): лёгкий перенос веса, угол бёдер, мягкая линия рук и головы
      this.pelvisGroup.rotation.set(0, 0.08, -0.055);
      this.torsoGroup.rotation.set(breath - 0.02, -0.05 + sway * 0.5, 0.06);
      this.headGroup.rotation.set(-0.02, -0.06 + sway, -0.045);

      this.leftArmPivot.rotation.set(0.06, 0, 0.12 + breath);
      this.leftForearmPivot.rotation.set(-0.18, 0, -0.06);

      // Правая рука слегка согнута к талии/бедру
      this.rightArmPivot.rotation.set(0.14, 0, -0.26 - breath);
      this.rightForearmPivot.rotation.set(-0.55, 0, 0.36);

      // Опорная левая нога прямо, правая чуть выставлена вперёд и вбок
      this.leftLegPivot.rotation.set(0.02, 0.05, 0.02);
      this.rightLegPivot.rotation.set(-0.10, -0.16, -0.055);
    } else {
      // Уверенная мужская стойка
      this.pelvisGroup.rotation.set(0, 0, 0);
      this.torsoGroup.rotation.set(breath, sway * 0.6, 0);
      this.headGroup.rotation.set(0, sway, 0);

      this.leftArmPivot.rotation.set(0.04, 0, 0.09 + breath);
      this.rightArmPivot.rotation.set(-0.04, 0, -0.09 - breath);
      this.leftForearmPivot.rotation.set(-0.12, 0, 0);
      this.rightForearmPivot.rotation.set(-0.12, 0, 0);

      this.leftLegPivot.rotation.set(0, 0.04, 0.035);
      this.rightLegPivot.rotation.set(0, -0.04, -0.035);
    }
  }

  public dispose(): void {
    this.clearRig();
  }
}
EOF

cat > src/ui/GarageUI.ts << 'EOF'
import {
  CLOTHING_COLORS,
  HAIR_COLORS,
  HAIR_STYLES,
  SKIN_TONES,
  STYLE_LABELS,
  ensureValidOutfitForGender,
  getSavedColorForItem,
  getWardrobeByCategory,
  getWardrobeItem
} from '../config/wardrobe';
import {
  CharacterGender,
  CharacterProfile,
  GarageFocusMode,
  PaintConfig,
  PaintFinish,
  WardrobeCategory,
  WardrobeItem
} from '../types';

export interface GarageCallbacks {
  onFocusChange: (focus: GarageFocusMode) => void;
  onPreviewPaint: (paint: PaintConfig) => void;
  onCommitPaint: (paint: PaintConfig) => void;
  onPreviewCharacter: (profile: CharacterProfile) => void;
  onCommitCharacter: (profile: CharacterProfile) => void;
  onPurchaseWardrobeItem: (item: WardrobeItem) => boolean;
  isWardrobeOwned: (itemId: string) => boolean;
  getMoney: () => number;
  onClose: () => void;
}

type CharacterSubTab = 'appearance' | WardrobeCategory;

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

const CHAR_SUBTABS: Array<{ id: CharacterSubTab; label: string }> = [
  { id: 'appearance', label: 'Образ' },
  { id: 'top', label: 'Верх' },
  { id: 'bottom', label: 'Низ' },
  { id: 'shoes', label: 'Обувь' },
  { id: 'accessory', label: 'Акс.' }
];

export class GarageUI {
  private readonly root: HTMLDivElement;
  private readonly subtitleEl: HTMLElement;
  private readonly carNameEl: HTMLElement;
  private readonly moneyEl: HTMLElement;
  private readonly hintEl: HTMLElement;

  private readonly mainTabCarBtn: HTMLButtonElement;
  private readonly mainTabCharBtn: HTMLButtonElement;
  private readonly carPanelBody: HTMLElement;
  private readonly charPanelBody: HTMLElement;

  private readonly colorInput: HTMLInputElement;
  private readonly swatchButtons: HTMLButtonElement[] = [];
  private readonly finishButtons = new Map<PaintFinish, HTMLButtonElement>();

  private readonly charSubtabRow: HTMLElement;
  private readonly charContentEl: HTMLElement;
  private readonly purchaseBarEl: HTMLElement;
  private readonly purchaseLabelEl: HTMLElement;
  private readonly purchaseBtn: HTMLButtonElement;

  private activeTab: GarageFocusMode = 'car';
  private activeCharSubTab: CharacterSubTab = 'appearance';

  private currentPaint: PaintConfig;
  private equippedCharacter: CharacterProfile;
  private previewCharacter: CharacterProfile;
  private previewLockedItem: WardrobeItem | null = null;

  private readonly callbacks: GarageCallbacks;

  constructor(
    container: HTMLElement,
    initialPaint: PaintConfig,
    initialCharacter: CharacterProfile,
    callbacks: GarageCallbacks
  ) {
    this.currentPaint = { ...initialPaint };
    this.equippedCharacter = this.cloneProfile(initialCharacter);
    this.previewCharacter = this.cloneProfile(initialCharacter);
    this.callbacks = callbacks;

    this.root = document.createElement('div');
    this.root.className = 'garage-overlay hidden';
    this.root.innerHTML = `
      <div class="garage-top">
        <div class="garage-header-card">
          <div class="garage-header-row">
            <span class="garage-subtitle" data-role="subtitle">ГАРАЖ • АВТОМОБИЛЬ</span>
            <span class="garage-money" data-role="garage-money">$25 000</span>
          </div>
          <h2 class="garage-car-name" data-role="car-name">Toyota Supra RZ (MK4)</h2>
        </div>

        <div class="garage-tabs">
          <button type="button" class="garage-tab-btn active" data-tab="car">Авто</button>
          <button type="button" class="garage-tab-btn" data-tab="character">Персонаж</button>
        </div>

        <button type="button" class="hud-btn hud-btn-accent garage-exit-btn" data-action="close">
          На дорогу →
        </button>
      </div>

      <div class="garage-hint" data-role="hint">Проведите пальцем по экрану, чтобы осмотреть автомобиль</div>

      <aside class="garage-panel">
        <div class="garage-panel-scroll" data-role="car-body">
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
        </div>

        <div class="garage-panel-scroll hidden" data-role="char-body">
          <div class="char-subtabs" data-role="char-subtabs"></div>
          <div class="char-content" data-role="char-content"></div>
        </div>

        <div class="purchase-bar hidden" data-role="purchase-bar">
          <div class="purchase-info" data-role="purchase-label">Примерка</div>
          <button type="button" class="hud-btn hud-btn-accent purchase-btn" data-action="buy-item">
            Купить
          </button>
        </div>
      </aside>
    `;
    container.appendChild(this.root);

    this.subtitleEl = this.root.querySelector('[data-role="subtitle"]')!;
    this.carNameEl = this.root.querySelector('[data-role="car-name"]')!;
    this.moneyEl = this.root.querySelector('[data-role="garage-money"]')!;
    this.hintEl = this.root.querySelector('[data-role="hint"]')!;

    this.mainTabCarBtn = this.root.querySelector('[data-tab="car"]')!;
    this.mainTabCharBtn = this.root.querySelector('[data-tab="character"]')!;
    this.carPanelBody = this.root.querySelector('[data-role="car-body"]')!;
    this.charPanelBody = this.root.querySelector('[data-role="char-body"]')!;

    this.colorInput = this.root.querySelector<HTMLInputElement>('[data-role="color-picker"]')!;
    this.charSubtabRow = this.root.querySelector('[data-role="char-subtabs"]')!;
    this.charContentEl = this.root.querySelector('[data-role="char-content"]')!;
    this.purchaseBarEl = this.root.querySelector('[data-role="purchase-bar"]')!;
    this.purchaseLabelEl = this.root.querySelector('[data-role="purchase-label"]')!;
    this.purchaseBtn = this.root.querySelector<HTMLButtonElement>('[data-action="buy-item"]')!;

    this.initCarControls();
    this.initCharacterTabs();

    this.mainTabCarBtn.addEventListener('click', () => this.switchMainTab('car'));
    this.mainTabCharBtn.addEventListener('click', () => this.switchMainTab('character'));

    this.purchaseBtn.addEventListener('click', () => {
      if (!this.previewLockedItem) return;
      const item = this.previewLockedItem;
      const ok = this.callbacks.onPurchaseWardrobeItem(item);
      if (!ok) {
        this.purchaseLabelEl.textContent = `Не хватает средств ($${item.price.toLocaleString('ru-RU')})`;
        return;
      }
      this.previewLockedItem = null;
      this.equippedCharacter = this.cloneProfile(this.previewCharacter);
      this.callbacks.onCommitCharacter(this.cloneProfile(this.equippedCharacter));
      this.refreshMoney();
      this.updatePurchaseBar();
      this.renderCharacterSubTab();
    });

    this.root.querySelector('[data-action="close"]')!.addEventListener('click', () => {
      this.revertLockedPreviewIfAny();
      this.callbacks.onClose();
    });

    this.syncCarUI();
    this.refreshMoney();
  }

  private cloneProfile(p: CharacterProfile): CharacterProfile {
    return { ...p, itemColors: { ...(p.itemColors ?? {}) } };
  }

  private initCarControls(): void {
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
        this.syncCarUI();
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
        this.syncCarUI();
        this.callbacks.onCommitPaint({ ...this.currentPaint });
      });
      finishesRoot.appendChild(btn);
      this.finishButtons.set(finish.id, btn);
    }

    this.colorInput.addEventListener('input', () => {
      this.currentPaint = { ...this.currentPaint, color: this.colorInput.value };
      this.syncCarUI();
      this.callbacks.onPreviewPaint({ ...this.currentPaint });
    });
    this.colorInput.addEventListener('change', () => {
      this.currentPaint = { ...this.currentPaint, color: this.colorInput.value };
      this.syncCarUI();
      this.callbacks.onCommitPaint({ ...this.currentPaint });
    });
  }

  private initCharacterTabs(): void {
    this.charSubtabRow.innerHTML = '';
    for (const tab of CHAR_SUBTABS) {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'char-subtab-btn';
      btn.textContent = tab.label;
      btn.dataset.subtab = tab.id;
      btn.addEventListener('click', () => {
        this.revertLockedPreviewIfAny();
        this.activeCharSubTab = tab.id;
        this.renderCharacterSubTab();
      });
      this.charSubtabRow.appendChild(btn);
    }
  }

  private switchMainTab(tab: GarageFocusMode): void {
    if (this.activeTab === tab) return;
    this.revertLockedPreviewIfAny();
    this.activeTab = tab;

    const isCar = tab === 'car';
    this.mainTabCarBtn.classList.toggle('active', isCar);
    this.mainTabCharBtn.classList.toggle('active', !isCar);
    this.carPanelBody.classList.toggle('hidden', !isCar);
    this.charPanelBody.classList.toggle('hidden', isCar);

    this.subtitleEl.textContent = isCar ? 'ГАРАЖ • АВТОМОБИЛЬ' : 'ГАРАЖ • ПЕРСОНАЖ И ОДЕЖДА';
    this.hintEl.textContent = isCar
      ? 'Проведите пальцем по экрану, чтобы осмотреть автомобиль'
      : 'Проведите пальцем, чтобы покрутить персонажа';

    if (!isCar) this.renderCharacterSubTab();
    else this.updatePurchaseBar();

    this.callbacks.onFocusChange(tab);
  }

  private revertLockedPreviewIfAny(): void {
    if (!this.previewLockedItem) return;
    this.previewLockedItem = null;
    this.previewCharacter = this.cloneProfile(this.equippedCharacter);
    this.callbacks.onPreviewCharacter(this.cloneProfile(this.equippedCharacter));
    this.updatePurchaseBar();
  }

  private updatePurchaseBar(): void {
    if (!this.previewLockedItem || this.activeTab !== 'character') {
      this.purchaseBarEl.classList.add('hidden');
      return;
    }
    const item = this.previewLockedItem;
    const canAfford = this.callbacks.getMoney() >= item.price;
    this.purchaseLabelEl.textContent = `Примерка: ${item.name}`;
    this.purchaseBtn.textContent = `Купить $${item.price.toLocaleString('ru-RU')}`;
    this.purchaseBtn.disabled = !canAfford;
    this.purchaseBarEl.classList.remove('hidden');
  }

  private renderCharacterSubTab(): void {
    const buttons = this.charSubtabRow.querySelectorAll<HTMLButtonElement>('.char-subtab-btn');
    buttons.forEach((b) => b.classList.toggle('active', b.dataset.subtab === this.activeCharSubTab));

    this.charContentEl.innerHTML = '';
    if (this.activeCharSubTab === 'appearance') {
      this.renderAppearanceControls();
    } else {
      this.renderWardrobeCategory(this.activeCharSubTab);
    }
    this.updatePurchaseBar();
  }

  private renderAppearanceControls(): void {
    const p = this.previewCharacter;

    // 1. Пол (м/ж) с авто-адаптацией причёски и гендерных вещей
    const genderSec = document.createElement('div');
    genderSec.className = 'panel-section';
    genderSec.innerHTML = `<div class="panel-label">Пол водителя</div>`;
    const genderGrid = document.createElement('div');
    genderGrid.className = 'finish-grid';

    const genders: Array<{ id: CharacterGender; label: string }> = [
      { id: 'male', label: 'Мужчина' },
      { id: 'female', label: 'Женщина' }
    ];
    for (const g of genders) {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = `segment-btn ${p.gender === g.id ? 'active' : ''}`;
      btn.textContent = g.label;
      btn.addEventListener('click', () => {
        if (this.equippedCharacter.gender === g.id) return;
        this.equippedCharacter = ensureValidOutfitForGender(this.equippedCharacter, g.id);
        this.previewCharacter = this.cloneProfile(this.equippedCharacter);
        this.callbacks.onCommitCharacter(this.cloneProfile(this.equippedCharacter));
        this.renderCharacterSubTab();
      });
      genderGrid.appendChild(btn);
    }
    genderSec.appendChild(genderGrid);
    this.charContentEl.appendChild(genderSec);

    // 2. Тон кожи
    const skinSec = document.createElement('div');
    skinSec.className = 'panel-section';
    skinSec.innerHTML = `<div class="panel-label">Тон кожи</div>`;
    const skinGrid = document.createElement('div');
    skinGrid.className = 'color-grid';
    for (const tone of SKIN_TONES) {
      const sw = document.createElement('button');
      sw.type = 'button';
      sw.className = `color-swatch ${p.skinTone.toLowerCase() === tone.hex.toLowerCase() ? 'active' : ''}`;
      sw.style.backgroundColor = tone.hex;
      sw.title = tone.label;
      sw.addEventListener('click', () => {
        this.equippedCharacter = { ...this.equippedCharacter, skinTone: tone.hex };
        this.previewCharacter = this.cloneProfile(this.equippedCharacter);
        this.callbacks.onCommitCharacter(this.cloneProfile(this.equippedCharacter));
        this.renderCharacterSubTab();
      });
      skinGrid.appendChild(sw);
    }
    skinSec.appendChild(skinGrid);
    this.charContentEl.appendChild(skinSec);

    // 3. Причёска (6 стилей, включая длинные, хвост, каре, коса)
    const hairSec = document.createElement('div');
    hairSec.className = 'panel-section';
    hairSec.innerHTML = `<div class="panel-label">Причёска</div>`;
    const hairGrid = document.createElement('div');
    hairGrid.className = 'hair-grid';
    for (const style of HAIR_STYLES) {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = `segment-btn ${p.hairStyle === style.id ? 'active' : ''}`;
      btn.textContent = style.label;
      btn.addEventListener('click', () => {
        this.equippedCharacter = { ...this.equippedCharacter, hairStyle: style.id };
        this.previewCharacter = this.cloneProfile(this.equippedCharacter);
        this.callbacks.onCommitCharacter(this.cloneProfile(this.equippedCharacter));
        this.renderCharacterSubTab();
      });
      hairGrid.appendChild(btn);
    }
    hairSec.appendChild(hairGrid);
    this.charContentEl.appendChild(hairSec);

    // 4. Цвет волос (палитра + свой цвет)
    const hairColorSec = document.createElement('div');
    hairColorSec.className = 'panel-section';
    hairColorSec.innerHTML = `<div class="panel-label">Цвет волос</div>`;
    const hairColorGrid = document.createElement('div');
    hairColorGrid.className = 'color-grid-compact';
    for (const hex of HAIR_COLORS) {
      const sw = document.createElement('button');
      sw.type = 'button';
      sw.className = `color-swatch ${p.hairColor.toLowerCase() === hex.toLowerCase() ? 'active' : ''}`;
      sw.style.backgroundColor = hex;
      sw.addEventListener('click', () => {
        this.equippedCharacter = { ...this.equippedCharacter, hairColor: hex };
        this.previewCharacter = this.cloneProfile(this.equippedCharacter);
        this.callbacks.onCommitCharacter(this.cloneProfile(this.equippedCharacter));
        this.renderCharacterSubTab();
      });
      hairColorGrid.appendChild(sw);
    }
    hairColorSec.appendChild(hairColorGrid);

    const customHairRow = document.createElement('label');
    customHairRow.className = 'custom-color-row';
    customHairRow.innerHTML = `<span>Свой цвет волос</span><input type="color" value="${p.hairColor}" />`;
    const customHairInput = customHairRow.querySelector<HTMLInputElement>('input')!;
    customHairInput.addEventListener('input', () => {
      this.previewCharacter = { ...this.previewCharacter, hairColor: customHairInput.value };
      this.callbacks.onPreviewCharacter(this.cloneProfile(this.previewCharacter));
    });
    customHairInput.addEventListener('change', () => {
      this.equippedCharacter = { ...this.equippedCharacter, hairColor: customHairInput.value };
      this.previewCharacter = this.cloneProfile(this.equippedCharacter);
      this.callbacks.onCommitCharacter(this.cloneProfile(this.equippedCharacter));
      this.renderCharacterSubTab();
    });
    hairColorSec.appendChild(customHairRow);

    this.charContentEl.appendChild(hairColorSec);
  }

  private renderWardrobeCategory(category: WardrobeCategory): void {
    const items = getWardrobeByCategory(category, this.previewCharacter.gender);
    const currentId = this.getCategoryItemId(this.previewCharacter, category);
    const currentColor = this.getCategoryColor(this.previewCharacter, category);

    // Палитра + свой цвет для текущей вещи (кроме «Без аксессуара»)
    if (currentId !== 'acc_none') {
      const colorSec = document.createElement('div');
      colorSec.className = 'panel-section';
      colorSec.innerHTML = `<div class="panel-label">Цвет вещи</div>`;

      const grid = document.createElement('div');
      grid.className = 'color-grid-compact';
      for (const hex of CLOTHING_COLORS) {
        const sw = document.createElement('button');
        sw.type = 'button';
        sw.className = `color-swatch ${currentColor.toLowerCase() === hex.toLowerCase() ? 'active' : ''}`;
        sw.style.backgroundColor = hex;
        sw.addEventListener('click', () => {
          this.applyItemColor(category, currentId, hex, true);
          this.renderCharacterSubTab();
        });
        grid.appendChild(sw);
      }
      colorSec.appendChild(grid);

      const customRow = document.createElement('label');
      customRow.className = 'custom-color-row';
      customRow.innerHTML = `<span>Свой цвет</span><input type="color" value="${currentColor}" />`;
      const colorPicker = customRow.querySelector<HTMLInputElement>('input')!;

      colorPicker.addEventListener('input', () => {
        this.applyItemColor(category, currentId, colorPicker.value, false);
      });
      colorPicker.addEventListener('change', () => {
        this.applyItemColor(category, currentId, colorPicker.value, true);
        this.renderCharacterSubTab();
      });

      colorSec.appendChild(customRow);
      this.charContentEl.appendChild(colorSec);
    }

    // Список вещей категории
    const list = document.createElement('div');
    list.className = 'wardrobe-list';

    for (const item of items) {
      const owned = this.callbacks.isWardrobeOwned(item.id);
      const isSelected = currentId === item.id;
      const isEquipped = this.getCategoryItemId(this.equippedCharacter, category) === item.id;

      const card = document.createElement('button');
      card.type = 'button';
      card.className = `wardrobe-card ${isSelected ? 'active' : ''} ${!owned ? 'locked' : ''}`;
      card.innerHTML = `
        <div class="wardrobe-card-main">
          <span class="wardrobe-name">${item.name}</span>
          <span class="wardrobe-style style-${item.style}">${STYLE_LABELS[item.style]}</span>
        </div>
        <span class="wardrobe-status">
          ${isEquipped ? 'Надето' : owned ? 'Есть' : `$${item.price.toLocaleString('ru-RU')}`}
        </span>
      `;

      card.addEventListener('click', () => {
        const savedOrDefaultColor = getSavedColorForItem(this.previewCharacter, item.id);
        let nextProfile = this.withCategoryItem(this.previewCharacter, category, item.id);
        nextProfile = this.withCategoryColor(nextProfile, category, savedOrDefaultColor);
        this.previewCharacter = nextProfile;

        if (owned) {
          this.previewLockedItem = null;
          this.equippedCharacter = this.cloneProfile(nextProfile);
          this.callbacks.onCommitCharacter(this.cloneProfile(this.equippedCharacter));
        } else {
          this.previewLockedItem = item;
          this.callbacks.onPreviewCharacter(this.cloneProfile(this.previewCharacter));
        }

        this.renderCharacterSubTab();
      });

      list.appendChild(card);
    }

    this.charContentEl.appendChild(list);
  }

  private applyItemColor(
    category: WardrobeCategory,
    itemId: string,
    hex: string,
    commit: boolean
  ): void {
    const updated = this.withCategoryColor(this.previewCharacter, category, hex);
    updated.itemColors[itemId] = hex;
    this.previewCharacter = updated;

    if (this.previewLockedItem || !commit) {
      this.callbacks.onPreviewCharacter(this.cloneProfile(this.previewCharacter));
    } else {
      this.equippedCharacter = this.cloneProfile(this.previewCharacter);
      this.callbacks.onCommitCharacter(this.cloneProfile(this.equippedCharacter));
    }
  }

  private getCategoryItemId(p: CharacterProfile, cat: WardrobeCategory): string {
    if (cat === 'top') return p.topId;
    if (cat === 'bottom') return p.bottomId;
    if (cat === 'shoes') return p.shoesId;
    return p.accessoryId;
  }

  private getCategoryColor(p: CharacterProfile, cat: WardrobeCategory): string {
    if (cat === 'top') return p.topColor;
    if (cat === 'bottom') return p.bottomColor;
    if (cat === 'shoes') return p.shoesColor;
    return p.accessoryColor;
  }

  private withCategoryItem(p: CharacterProfile, cat: WardrobeCategory, id: string): CharacterProfile {
    const copy = this.cloneProfile(p);
    if (cat === 'top') copy.topId = id;
    else if (cat === 'bottom') copy.bottomId = id;
    else if (cat === 'shoes') copy.shoesId = id;
    else copy.accessoryId = id;
    return copy;
  }

  private withCategoryColor(p: CharacterProfile, cat: WardrobeCategory, color: string): CharacterProfile {
    const copy = this.cloneProfile(p);
    if (cat === 'top') copy.topColor = color;
    else if (cat === 'bottom') copy.bottomColor = color;
    else if (cat === 'shoes') copy.shoesColor = color;
    else copy.accessoryColor = color;
    return copy;
  }

  public open(carName: string, paint: PaintConfig, character: CharacterProfile): void {
    this.carNameEl.textContent = carName;
    this.currentPaint = { ...paint };
    this.equippedCharacter = this.cloneProfile(character);
    this.previewCharacter = this.cloneProfile(character);
    this.previewLockedItem = null;
    this.activeTab = 'car';

    this.mainTabCarBtn.classList.add('active');
    this.mainTabCharBtn.classList.remove('active');
    this.carPanelBody.classList.remove('hidden');
    this.charPanelBody.classList.add('hidden');
    this.subtitleEl.textContent = 'ГАРАЖ • АВТОМОБИЛЬ';
    this.hintEl.textContent = 'Проведите пальцем по экрану, чтобы осмотреть автомобиль';

    this.syncCarUI();
    this.refreshMoney();
    this.updatePurchaseBar();
    this.root.classList.remove('hidden');
  }

  public close(): void {
    this.revertLockedPreviewIfAny();
    this.root.classList.add('hidden');
  }

  public isOpen(): boolean {
    return !this.root.classList.contains('hidden');
  }

  public refreshMoney(): void {
    const money = this.callbacks.getMoney();
    this.moneyEl.textContent = `$${money.toLocaleString('ru-RU')}`;
    if (this.previewLockedItem) {
      const item = getWardrobeItem(this.previewLockedItem.id);
      if (item) this.updatePurchaseBar();
    }
  }

  private syncCarUI(): void {
    const activeHex = this.currentPaint.color.toLowerCase();
    this.colorInput.value = this.currentPaint.color;
    for (const btn of this.swatchButtons) {
      btn.classList.toggle('active', btn.dataset.hex === activeHex);
    }
    for (const [id, btn] of this.finishButtons.entries()) {
      btn.classList.toggle('active', id === this.currentPaint.finish);
    }
  }
}
EOF

echo "=== Проверка TypeScript и сборка Vite ==="
npx tsc --noEmit && npm run build
echo "=== step2_polish.sh ГОТОВ! Обновите страницу Safari на iPhone (или запустите npm run dev -- --host 0.0.0.0) ==="
