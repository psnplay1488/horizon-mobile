#!/usr/bin/env bash
set -e

echo "=== Применение Части 3 (финал Шага 2): GarageUI, CSS и main.ts ==="

cat > src/ui/GarageUI.ts << 'EOF'
import {
  CLOTHING_COLORS,
  HAIR_COLORS,
  HAIR_STYLES,
  SKIN_TONES,
  STYLE_LABELS,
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

  // Авто
  private readonly colorInput: HTMLInputElement;
  private readonly swatchButtons: HTMLButtonElement[] = [];
  private readonly finishButtons = new Map<PaintFinish, HTMLButtonElement>();

  // Персонаж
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
    this.equippedCharacter = { ...initialCharacter };
    this.previewCharacter = { ...initialCharacter };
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
      this.equippedCharacter = { ...this.previewCharacter };
      this.callbacks.onCommitCharacter({ ...this.equippedCharacter });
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

    if (!isCar) {
      this.renderCharacterSubTab();
    } else {
      this.updatePurchaseBar();
    }

    this.callbacks.onFocusChange(tab);
  }

  private revertLockedPreviewIfAny(): void {
    if (!this.previewLockedItem) return;
    this.previewLockedItem = null;
    this.previewCharacter = { ...this.equippedCharacter };
    this.callbacks.onPreviewCharacter({ ...this.equippedCharacter });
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

    // Пол (м/ж)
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
        const nextHair =
          g.id === 'female' && (this.equippedCharacter.hairStyle === 'fade' || this.equippedCharacter.hairStyle === 'short')
            ? 'ponytail'
            : g.id === 'male' && (this.equippedCharacter.hairStyle === 'long' || this.equippedCharacter.hairStyle === 'ponytail')
              ? 'fade'
              : this.equippedCharacter.hairStyle;
        this.equippedCharacter = { ...this.equippedCharacter, gender: g.id, hairStyle: nextHair };
        this.previewCharacter = { ...this.equippedCharacter };
        this.callbacks.onCommitCharacter({ ...this.equippedCharacter });
        this.renderCharacterSubTab();
      });
      genderGrid.appendChild(btn);
    }
    genderSec.appendChild(genderGrid);
    this.charContentEl.appendChild(genderSec);

    // Тон кожи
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
        this.previewCharacter = { ...this.equippedCharacter };
        this.callbacks.onCommitCharacter({ ...this.equippedCharacter });
        this.renderCharacterSubTab();
      });
      skinGrid.appendChild(sw);
    }
    skinSec.appendChild(skinGrid);
    this.charContentEl.appendChild(skinSec);

    // Причёска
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
        this.previewCharacter = { ...this.equippedCharacter };
        this.callbacks.onCommitCharacter({ ...this.equippedCharacter });
        this.renderCharacterSubTab();
      });
      hairGrid.appendChild(btn);
    }
    hairSec.appendChild(hairGrid);
    this.charContentEl.appendChild(hairSec);

    // Цвет волос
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
        this.previewCharacter = { ...this.equippedCharacter };
        this.callbacks.onCommitCharacter({ ...this.equippedCharacter });
        this.renderCharacterSubTab();
      });
      hairColorGrid.appendChild(sw);
    }
    hairColorSec.appendChild(hairColorGrid);
    this.charContentEl.appendChild(hairColorSec);
  }

  private renderWardrobeCategory(category: WardrobeCategory): void {
    const items = getWardrobeByCategory(category);
    const currentId = this.getCategoryItemId(this.previewCharacter, category);
    const currentColor = this.getCategoryColor(this.previewCharacter, category);

    // Палитра цвета для выбранного элемента (кроме «Без аксессуара»)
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
          this.previewCharacter = this.withCategoryColor(this.previewCharacter, category, hex);
          if (this.previewLockedItem) {
            this.callbacks.onPreviewCharacter({ ...this.previewCharacter });
          } else {
            this.equippedCharacter = { ...this.previewCharacter };
            this.callbacks.onCommitCharacter({ ...this.equippedCharacter });
          }
          this.renderCharacterSubTab();
        });
        grid.appendChild(sw);
      }
      colorSec.appendChild(grid);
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
        const prevItemId = this.getCategoryItemId(this.previewCharacter, category);
        const itemChanged = prevItemId !== item.id;
        let nextProfile = this.withCategoryItem(this.previewCharacter, category, item.id);
        if (itemChanged) {
          nextProfile = this.withCategoryColor(nextProfile, category, item.defaultColor);
        }
        this.previewCharacter = nextProfile;

        if (owned) {
          this.previewLockedItem = null;
          this.equippedCharacter = { ...nextProfile };
          this.callbacks.onCommitCharacter({ ...this.equippedCharacter });
        } else {
          this.previewLockedItem = item;
          this.callbacks.onPreviewCharacter({ ...this.previewCharacter });
        }

        this.renderCharacterSubTab();
      });

      list.appendChild(card);
    }

    this.charContentEl.appendChild(list);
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
    if (cat === 'top') return { ...p, topId: id };
    if (cat === 'bottom') return { ...p, bottomId: id };
    if (cat === 'shoes') return { ...p, shoesId: id };
    return { ...p, accessoryId: id };
  }

  private withCategoryColor(p: CharacterProfile, cat: WardrobeCategory, color: string): CharacterProfile {
    if (cat === 'top') return { ...p, topColor: color };
    if (cat === 'bottom') return { ...p, bottomColor: color };
    if (cat === 'shoes') return { ...p, shoesColor: color };
    return { ...p, accessoryColor: color };
  }

  public open(carName: string, paint: PaintConfig, character: CharacterProfile): void {
    this.carNameEl.textContent = carName;
    this.currentPaint = { ...paint };
    this.equippedCharacter = { ...character };
    this.previewCharacter = { ...character };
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
    // Если смотрим заблокированную вещь, обновим состояние кнопки «Купить»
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

cat > src/styles/main.css << 'EOF'
:root {
  --bg-glass: rgba(11, 15, 26, 0.72);
  --bg-glass-strong: rgba(11, 15, 26, 0.9);
  --border-glass: rgba(255, 255, 255, 0.14);
  --text-main: #f8fafc;
  --text-dim: #94a3b8;
  --accent: #e63946;
  --accent-glow: rgba(230, 57, 70, 0.45);
  --cyan: #38bdf8;
  --money: #4ade80;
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

/* ==================== HUD ==================== */
.hud {
  position: fixed; inset: 0; display: flex; flex-direction: column; justify-content: space-between;
  padding-top: max(10px, env(safe-area-inset-top));
  padding-bottom: max(10px, env(safe-area-inset-bottom));
  padding-left: max(16px, env(safe-area-inset-left));
  padding-right: max(16px, env(safe-area-inset-right));
}

.hud-top { display: flex; align-items: center; justify-content: space-between; gap: 10px; }

.hud-info-pill {
  pointer-events: auto; display: flex; align-items: center; gap: 9px;
  padding: 7px 12px; border-radius: 12px;
  background: var(--bg-glass); border: 1px solid var(--border-glass);
  backdrop-filter: blur(10px); -webkit-backdrop-filter: blur(10px); font-size: 12px;
}

.car-title { font-weight: 700; }
.money-chip { font-weight: 700; color: var(--money); font-variant-numeric: tabular-nums; }
.divider { width: 1px; height: 13px; background: var(--border-glass); }
.fps-chip { font-variant-numeric: tabular-nums; color: var(--text-dim); }
.quality-chip { font-size: 11px; padding: 2px 6px; border-radius: 6px; background: rgba(255, 255, 255, 0.1); }
.hud-actions { pointer-events: auto; display: flex; align-items: center; gap: 7px; }

.hud-btn {
  appearance: none; border: 1px solid var(--border-glass); background: var(--bg-glass);
  color: var(--text-main); padding: 7px 11px; border-radius: 10px; font-size: 12px; font-weight: 600;
  cursor: pointer; backdrop-filter: blur(10px); -webkit-backdrop-filter: blur(10px);
  transition: transform 0.08s ease, background 0.15s ease; touch-action: none;
}
.hud-btn:active { transform: scale(0.95); background: rgba(255, 255, 255, 0.16); }
.hud-btn:disabled { opacity: 0.45; cursor: not-allowed; }
.hud-btn-accent { background: var(--accent); border-color: rgba(255, 255, 255, 0.24); box-shadow: 0 4px 14px var(--accent-glow); }
.btn-danger { background: rgba(220, 38, 38, 0.28); border-color: rgba(248, 113, 113, 0.5); color: #fecaca; }

.hud-toast {
  position: fixed; top: max(56px, calc(env(safe-area-inset-top) + 46px)); left: 50%;
  transform: translateX(-50%) translateY(-8px); padding: 8px 16px; border-radius: 999px;
  background: var(--bg-glass-strong); border: 1px solid var(--border-glass);
  font-size: 13px; font-weight: 600; opacity: 0; transition: opacity 0.2s ease, transform 0.2s ease; pointer-events: none;
}
.hud-toast.visible { opacity: 1; transform: translateX(-50%) translateY(0); }

.hud-bottom { display: flex; align-items: flex-end; justify-content: space-between; gap: 12px; }
.steer-zone { pointer-events: auto; display: flex; align-items: center; }

.steer-slider {
  position: relative; width: 210px; height: 74px; border-radius: 20px;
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
  display: flex; flex-direction: column; align-items: center; min-width: 168px;
  padding: 9px 15px 11px; border-radius: 16px;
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
.pedal-throttle { width: 78px; height: 102px; border-color: rgba(74, 222, 128, 0.55); color: #86efac; }
.touch-pedal.active { transform: scale(0.95); background: rgba(255, 255, 255, 0.22); }

/* ==================== ГАРАЖ И ГАРДЕРОБ ==================== */
.garage-overlay {
  position: fixed; inset: 0; display: flex; flex-direction: column; justify-content: space-between;
  padding-top: max(10px, env(safe-area-inset-top)); padding-bottom: max(10px, env(safe-area-inset-bottom));
  padding-left: max(16px, env(safe-area-inset-left)); padding-right: max(16px, env(safe-area-inset-right));
  pointer-events: none;
}

.garage-top {
  display: flex; justify-content: space-between; align-items: flex-start; gap: 10px;
}

.garage-header-card {
  padding: 8px 14px; border-radius: 12px; background: var(--bg-glass-strong); border: 1px solid var(--border-glass);
  backdrop-filter: blur(12px); -webkit-backdrop-filter: blur(12px);
}
.garage-header-row { display: flex; align-items: center; gap: 12px; }
.garage-subtitle { font-size: 10px; font-weight: 700; letter-spacing: 1.1px; color: var(--cyan); }
.garage-money { font-size: 12px; font-weight: 800; color: var(--money); font-variant-numeric: tabular-nums; }
.garage-car-name { font-size: 16px; margin-top: 2px; }

.garage-tabs {
  pointer-events: auto;
  display: flex; gap: 4px; padding: 4px; border-radius: 12px;
  background: var(--bg-glass-strong); border: 1px solid var(--border-glass);
  backdrop-filter: blur(12px); -webkit-backdrop-filter: blur(12px);
}

.garage-tab-btn {
  appearance: none; border: none; background: transparent; color: var(--text-dim);
  padding: 7px 14px; border-radius: 9px; font-size: 13px; font-weight: 700; cursor: pointer;
}
.garage-tab-btn.active { background: var(--accent); color: #ffffff; }

.garage-exit-btn { pointer-events: auto; padding: 9px 16px; font-size: 13px; }

.garage-hint {
  position: fixed; bottom: max(12px, env(safe-area-inset-bottom)); left: max(18px, env(safe-area-inset-left));
  padding: 6px 11px; border-radius: 999px; background: var(--bg-glass); font-size: 11px; color: var(--text-dim);
}

.garage-panel {
  pointer-events: auto;
  align-self: flex-end;
  width: 300px;
  max-height: calc(100vh - 76px);
  border-radius: 16px;
  background: var(--bg-glass-strong);
  border: 1px solid var(--border-glass);
  backdrop-filter: blur(14px);
  -webkit-backdrop-filter: blur(14px);
  display: flex;
  flex-direction: column;
  overflow: hidden;
}

.garage-panel-scroll {
  padding: 12px;
  overflow-y: auto;
  -webkit-overflow-scrolling: touch;
  touch-action: pan-y;
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.panel-label {
  font-size: 11px; font-weight: 700; color: var(--text-dim);
  text-transform: uppercase; letter-spacing: 0.7px; margin-bottom: 6px;
}

.color-grid { display: grid; grid-template-columns: repeat(5, 1fr); gap: 7px; }
.color-grid-compact { display: grid; grid-template-columns: repeat(6, 1fr); gap: 6px; }
.color-swatch {
  width: 100%; aspect-ratio: 1; border-radius: 9px;
  border: 2px solid rgba(255, 255, 255, 0.25); cursor: pointer;
}
.color-swatch.active { border-color: #ffffff; box-shadow: 0 0 0 2px var(--accent); }

.custom-color-row { margin-top: 8px; display: flex; align-items: center; justify-content: space-between; font-size: 12px; }
.custom-color-row input[type='color'] { width: 42px; height: 26px; border: none; background: transparent; cursor: pointer; }

.finish-grid { display: grid; grid-template-columns: repeat(2, 1fr); gap: 6px; }
.quality-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 6px; }
.hair-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 5px; }

.segment-btn {
  appearance: none; padding: 7px 6px; border-radius: 9px; border: 1px solid var(--border-glass);
  background: rgba(255, 255, 255, 0.06); color: var(--text-main); font-size: 12px; font-weight: 600; cursor: pointer;
}
.segment-btn.active { background: var(--accent); border-color: rgba(255, 255, 255, 0.35); }

.char-subtabs {
  display: grid; grid-template-columns: repeat(5, 1fr); gap: 4px;
}
.char-subtab-btn {
  appearance: none; padding: 6px 2px; border-radius: 8px;
  border: 1px solid var(--border-glass); background: rgba(255, 255, 255, 0.05);
  color: var(--text-dim); font-size: 11px; font-weight: 700; cursor: pointer;
}
.char-subtab-btn.active {
  background: rgba(56, 189, 248, 0.22); border-color: var(--cyan); color: #ffffff;
}

.char-content { display: flex; flex-direction: column; gap: 11px; }

.wardrobe-list { display: flex; flex-direction: column; gap: 6px; }

.wardrobe-card {
  appearance: none; width: 100%; text-align: left;
  display: flex; align-items: center; justify-content: space-between; gap: 8px;
  padding: 8px 10px; border-radius: 10px;
  border: 1px solid var(--border-glass); background: rgba(255, 255, 255, 0.05);
  color: var(--text-main); cursor: pointer;
}
.wardrobe-card.active {
  border-color: var(--accent); background: rgba(230, 57, 70, 0.2);
}
.wardrobe-card-main { display: flex; flex-direction: column; gap: 2px; }
.wardrobe-name { font-size: 12px; font-weight: 600; }
.wardrobe-style { font-size: 10px; font-weight: 700; letter-spacing: 0.4px; }
.style-casual { color: #93c5fd; }
.style-sport { color: #86efac; }
.style-racing { color: #fca5a5; }

.wardrobe-status {
  font-size: 11px; font-weight: 700; padding: 3px 7px; border-radius: 6px;
  background: rgba(255, 255, 255, 0.1); color: var(--text-main); white-space: nowrap;
}
.wardrobe-card.locked .wardrobe-status {
  background: rgba(250, 204, 21, 0.16); color: #fde047;
}

.purchase-bar {
  display: flex; align-items: center; justify-content: space-between; gap: 8px;
  padding: 9px 12px; border-top: 1px solid var(--border-glass);
  background: rgba(15, 23, 42, 0.95);
}
.purchase-info { font-size: 11px; color: var(--text-dim); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.purchase-btn { padding: 7px 11px; font-size: 12px; white-space: nowrap; }

/* ==================== НАСТРОЙКИ ==================== */
.modal-backdrop {
  position: fixed; inset: 0; pointer-events: auto; background: rgba(5, 8, 16, 0.68);
  backdrop-filter: blur(8px); -webkit-backdrop-filter: blur(8px);
  display: flex; align-items: center; justify-content: center; padding: 16px;
}
.settings-modal {
  width: min(440px, 100%); max-height: 90vh; overflow-y: auto; border-radius: 18px;
  background: var(--bg-glass-strong); border: 1px solid var(--border-glass); padding: 18px;
  touch-action: pan-y;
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
import { CharacterProfile, PaintConfig } from './types';
import { GarageUI } from './ui/GarageUI';
import { HUD } from './ui/HUD';
import { SettingsUI } from './ui/SettingsUI';
import { createCharacterVisual } from './visuals/CharacterVisualFactory';
import { CharacterVisual } from './visuals/interfaces';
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
  const initialCharacter = saveManager.getCharacter();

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

  // Машина + Персонаж (через единые фабрики Procedural / GLB)
  const vehicleVisual = await createVehicleVisual(carConfig, initialPaint);
  scene.add(vehicleVisual.root);

  let characterVisual: CharacterVisual = await createCharacterVisual(initialCharacter);
  let loadedCharGender = initialCharacter.gender;
  let loadedCharVisualType = initialCharacter.visualType;
  scene.add(characterVisual.root);

  const applyCharacterVisualProfile = (profile: CharacterProfile) => {
    // Для процедурного персонажа applyProfile меняет пол и одежду мгновенно.
    // Для GLB при смене пола/типа подгружаем соответствующий .glb через фабрику.
    if (
      profile.visualType !== loadedCharVisualType ||
      (profile.visualType === 'glb' && profile.gender !== loadedCharGender)
    ) {
      loadedCharGender = profile.gender;
      loadedCharVisualType = profile.visualType;
      void createCharacterVisual(profile).then((nextVisual) => {
        scene.remove(characterVisual.root);
        characterVisual.dispose();
        characterVisual = nextVisual;
        scene.add(characterVisual.root);
      });
      return;
    }
    loadedCharGender = profile.gender;
    characterVisual.applyProfile(profile);
  };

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
    cameraController.setGarageMode(true, 'car');
    garageUI.open(
      carName,
      saveManager.getCarPaint(carConfig.id, carConfig.defaultColor),
      saveManager.getCharacter()
    );
  };

  const closeGarage = () => {
    saveManager.flush();
    garageUI.close();
    cameraController.setGarageMode(false);
    cameraController.snapToVehicle(physics.getState());
    hud?.setMoney(saveManager.getMoney());
    hud?.setVisible(true);
    inputManager.setEnabled(true);
  };

  const garageUI = new GarageUI(uiRoot, initialPaint, initialCharacter, {
    onFocusChange: (focus) => cameraController.setGarageFocus(focus),
    onPreviewPaint: (paint: PaintConfig) => vehicleVisual.applyPaint(paint),
    onCommitPaint: (paint: PaintConfig) => {
      vehicleVisual.applyPaint(paint);
      saveManager.setCarPaint(carConfig.id, paint);
    },
    onPreviewCharacter: (profile: CharacterProfile) => {
      applyCharacterVisualProfile(profile);
    },
    onCommitCharacter: (profile: CharacterProfile) => {
      applyCharacterVisualProfile(profile);
      saveManager.setCharacter(profile);
    },
    onPurchaseWardrobeItem: (item) => {
      const ok = saveManager.purchaseWardrobeItem(item.id, item.price);
      if (ok) {
        hud?.setMoney(saveManager.getMoney());
      }
      return ok;
    },
    isWardrobeOwned: (itemId) => saveManager.ownsWardrobeItem(itemId),
    getMoney: () => saveManager.getMoney(),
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
      applyCharacterVisualProfile(fresh.character);
      qualityManager.setManualLevel(fresh.quality.level);
      qualityManager.setAutoDowngrade(fresh.quality.autoDowngrade);
      audioEngine.setEnabled(fresh.soundEnabled);
      applyTimeMode(fresh.timeMode);
      hud?.setMoney(fresh.money);
      garageUI.refreshMoney();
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
  hud.setMoney(saveManager.getMoney());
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
  const charWorldPos = new THREE.Vector3();
  const seatWorldPos = new THREE.Vector3();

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

    // Позиционирование и анимация персонажа (в гараже стоит рядом, на дороге сидит за рулём)
    let charHeading = vehicleState.heading;
    if (inGarage) {
      const sinH = Math.sin(vehicleState.heading);
      const cosH = Math.cos(vehicleState.heading);
      // Стоит слева от водительской двери в полный рост, слегка развёрнут к камере
      const sideOffset = carConfig.dimensions.width * 0.5 + 0.95;
      const fwdOffset = 0.25;
      charWorldPos.set(
        vehicleState.x + cosH * sideOffset + sinH * fwdOffset,
        0,
        vehicleState.z - sinH * sideOffset + cosH * fwdOffset
      );
      charHeading = vehicleState.heading + 0.55;

      characterVisual.setVisible(true);
      characterVisual.setPose('garage_inspect');
      characterVisual.root.scale.setScalar(1.0);
      characterVisual.root.position.copy(charWorldPos);
      characterVisual.root.rotation.set(0, charHeading, 0);
      characterVisual.update(rawDt, 0);
    } else if (cameraController.getDriveMode() === 'hood') {
      // В камере с капота скрываем модель водителя, чтобы шлем/голова не мешали обзору
      characterVisual.setVisible(false);
    } else {
      vehicleVisual.root.updateMatrixWorld();
      seatWorldPos.copy(vehicleVisual.getDriverSeatLocalPosition()).applyMatrix4(vehicleVisual.root.matrixWorld);
      // Посадка и масштаб 0.82 подогнаны под низкую крышу купе Supra MK4
      seatWorldPos.y -= 0.1;

      characterVisual.setVisible(true);
      characterVisual.setPose('driving');
      characterVisual.root.scale.setScalar(0.82);
      characterVisual.root.position.copy(seatWorldPos);
      characterVisual.root.rotation.order = 'YXZ';
      characterVisual.root.rotation.set(vehicleState.pitch, vehicleState.heading, vehicleState.roll);
      characterVisual.update(rawDt, vehicleState.steerAngle);
    }

    cameraController.update(rawDt, vehicleState, vehicleVisual, charWorldPos, charHeading);
    envManager.update(vehicleState.x, vehicleState.z);
    audioEngine.update(vehicleState, inputState.throttle, inGarage || inSettings);

    if (!inGarage) hud?.update(vehicleState, qualityManager.getDisplayFps());
    envManager.render(qualityManager.isBloomActive());
  };

  requestAnimationFrame(tick);
}

void bootstrap();
EOF

echo "=== Проверка TypeScript и тестовая сборка Vite ==="
npx tsc --noEmit && npm run build
echo "=== ШАГ 2 ГОТОВ! Если Vite ещё не запущен, выполните: npm run dev -- --host 0.0.0.0 ==="
