#!/usr/bin/env bash
set -e

echo "=== Применение Части 2 Шага 2: салон, посадка водителя, камера гаража и HUD ==="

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
  private steeringWheelPivot: THREE.Group | null = null;

  private readonly hoodAnchor: THREE.Vector3;
  private readonly driverSeatAnchor: THREE.Vector3;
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

    const groundClearance = d.wheelRadius * 0.52;
    const cabinZ = d.bodyStyle === 'supercar' ? -d.length * 0.03 : -d.length * 0.09;

    this.buildChassis(d, groundClearance, cabinZ);
    this.buildWheels(d);
    this.buildHeadlightBeams(d);
    this.applyPaint(initialPaint);

    // Точка камеры 1-го лица (вид с капота)
    this.hoodAnchor = new THREE.Vector3(0, d.wheelRadius + d.height * 0.64, d.length * 0.12);
    // Точка водительского кресла (левый руль +X, высота откалибрована под посадку в салоне)
    this.driverSeatAnchor = new THREE.Vector3(d.width * 0.2, groundClearance + 0.08, cabinZ - 0.1);
  }

  private buildChassis(
    d: VehicleConfig['dimensions'],
    groundClearance: number,
    cabinZ: number
  ): void {
    const darkTrimMat = new THREE.MeshStandardMaterial({
      color: 0x161922,
      roughness: 0.72,
      metalness: 0.25
    });

    const interiorMat = new THREE.MeshStandardMaterial({
      color: 0x1a1e28,
      roughness: 0.85,
      metalness: 0.1
    });

    const seatMat = new THREE.MeshStandardMaterial({
      color: 0x232836,
      roughness: 0.78,
      metalness: 0.08
    });

    // Полупрозрачное тонированное стекло — видно водителя и салон снаружи
    const glassMat = new THREE.MeshPhysicalMaterial({
      color: 0x0d1828,
      roughness: 0.08,
      metalness: 0.12,
      clearcoat: 1.0,
      clearcoatRoughness: 0.04,
      transparent: true,
      opacity: 0.36,
      depthWrite: false
    });

    const chromeMat = new THREE.MeshStandardMaterial({
      color: 0xd4dbe3,
      roughness: 0.18,
      metalness: 0.92
    });

    const lowerHeight = d.height * 0.42;
    const upperHeight = d.height * 0.36;
    const beltY = groundClearance + lowerHeight;

    // 1. Нижний обтекаемый кузов
    const lowerBody = new THREE.Mesh(
      new RoundedBoxGeometry(d.width, lowerHeight, d.length, 3, 0.08),
      this.bodyMaterial
    );
    lowerBody.position.set(0, groundClearance + lowerHeight * 0.5, 0);
    lowerBody.castShadow = true;
    lowerBody.receiveShadow = true;
    this.chassisGroup.add(lowerBody);

    // 2. Длинный покатый капот
    const hood = new THREE.Mesh(
      new RoundedBoxGeometry(d.width * 0.92, lowerHeight * 0.3, d.length * 0.39, 3, 0.06),
      this.bodyMaterial
    );
    hood.position.set(0, beltY + lowerHeight * 0.05, d.length * 0.25);
    hood.rotation.x = 0.085;
    hood.castShadow = true;
    this.chassisGroup.add(hood);

    // 3. Салон (виден сквозь стёкла): панель, 2 ковша, вращающийся руль
    const cabinLength = d.bodyStyle === 'sedan' ? d.length * 0.5 : d.length * 0.43;
    const cabinWidth = d.width * 0.81;

    const dash = new THREE.Mesh(
      new RoundedBoxGeometry(cabinWidth * 0.92, 0.16, 0.34, 2, 0.04),
      interiorMat
    );
    dash.position.set(0, beltY + 0.07, cabinZ + cabinLength * 0.28);
    this.chassisGroup.add(dash);

    // Два спортивных кресла-ковша
    for (const side of [-1, 1]) {
      const seatBack = new THREE.Mesh(
        new RoundedBoxGeometry(0.42, 0.42, 0.11, 2, 0.03),
        seatMat
      );
      seatBack.position.set(side * (d.width * 0.2), beltY + 0.11, cabinZ - 0.34);
      seatBack.rotation.x = -0.22;
      this.chassisGroup.add(seatBack);

      const headrest = new THREE.Mesh(
        new RoundedBoxGeometry(0.22, 0.14, 0.09, 2, 0.03),
        seatMat
      );
      headrest.position.set(side * (d.width * 0.2), beltY + 0.33, cabinZ - 0.39);
      this.chassisGroup.add(headrest);
    }

    // Рулевая колонка и руль (крутится в updateFromState)
    this.steeringWheelPivot = new THREE.Group();
    this.steeringWheelPivot.position.set(
      d.width * 0.2,
      beltY + 0.15,
      cabinZ + cabinLength * 0.15
    );
    this.steeringWheelPivot.rotation.x = -0.35;
    this.chassisGroup.add(this.steeringWheelPivot);

    const wheelRim = new THREE.Mesh(
      new THREE.TorusGeometry(0.145, 0.02, 8, 18),
      darkTrimMat
    );
    const wheelHub = new THREE.Mesh(
      new THREE.CylinderGeometry(0.045, 0.045, 0.03, 10),
      chromeMat
    );
    wheelHub.rotation.x = Math.PI / 2;
    const wheelSpoke = new THREE.Mesh(new THREE.BoxGeometry(0.26, 0.028, 0.02), chromeMat);
    this.steeringWheelPivot.add(wheelRim, wheelHub, wheelSpoke);

    // 4. Стойки крыши (передние и задние)
    const pillarGeo = new THREE.BoxGeometry(0.065, upperHeight * 0.92, 0.08);
    for (const side of [-1, 1]) {
      const px = side * (cabinWidth * 0.46);
      const frontPillar = new THREE.Mesh(pillarGeo, darkTrimMat);
      frontPillar.position.set(px, beltY + upperHeight * 0.44, cabinZ + cabinLength * 0.38);
      frontPillar.rotation.x = -0.34;
      this.chassisGroup.add(frontPillar);

      const rearPillar = new THREE.Mesh(pillarGeo, this.bodyMaterial);
      rearPillar.position.set(px, beltY + upperHeight * 0.44, cabinZ - cabinLength * 0.38);
      rearPillar.rotation.x = 0.38;
      this.chassisGroup.add(rearPillar);
    }

    // Полупрозрачный колпак остекления
    const cabinGlass = new THREE.Mesh(
      new RoundedBoxGeometry(cabinWidth, upperHeight, cabinLength, 3, 0.07),
      glassMat
    );
    cabinGlass.position.set(0, beltY + upperHeight * 0.44, cabinZ);
    cabinGlass.renderOrder = 2;
    this.chassisGroup.add(cabinGlass);

    // Крыша в цвет кузова
    const roof = new THREE.Mesh(
      new RoundedBoxGeometry(d.width * 0.77, 0.09, cabinLength * 0.72, 2, 0.03),
      this.bodyMaterial
    );
    roof.position.set(0, beltY + upperHeight * 0.9, cabinZ - 0.05);
    roof.castShadow = true;
    this.chassisGroup.add(roof);

    // Расширители арок
    const fenderGeo = new RoundedBoxGeometry(0.11, lowerHeight * 0.75, 0.92, 2, 0.04);
    for (const side of [-1, 1]) {
      for (const zPos of [d.wheelbase * 0.5, -d.wheelbase * 0.5]) {
        const fender = new THREE.Mesh(fenderGeo, this.bodyMaterial);
        fender.position.set(
          side * (d.width * 0.5 - 0.01),
          groundClearance + lowerHeight * 0.44,
          zPos
        );
        this.chassisGroup.add(fender);
      }
    }

    // Передний сплиттер + интеркулер
    const splitter = new THREE.Mesh(
      new RoundedBoxGeometry(d.width * 1.02, 0.08, 0.52, 2, 0.02),
      darkTrimMat
    );
    splitter.position.set(0, groundClearance + 0.03, d.length * 0.46);
    this.chassisGroup.add(splitter);

    const intercooler = new THREE.Mesh(new THREE.BoxGeometry(d.width * 0.54, 0.19, 0.08), chromeMat);
    intercooler.position.set(0, groundClearance + 0.17, d.length * 0.5 - 0.01);
    this.chassisGroup.add(intercooler);

    // Задний диффузор + банка выхлопа
    const diffuser = new THREE.Mesh(
      new RoundedBoxGeometry(d.width * 0.94, 0.16, 0.24, 2, 0.03),
      darkTrimMat
    );
    diffuser.position.set(0, groundClearance + 0.08, -d.length * 0.47);
    this.chassisGroup.add(diffuser);

    const exhaust = new THREE.Mesh(new THREE.CylinderGeometry(0.065, 0.065, 0.22, 12), chromeMat);
    exhaust.rotation.x = Math.PI / 2;
    exhaust.position.set(-d.width * 0.3, groundClearance + 0.11, -d.length * 0.5 - 0.02);
    this.chassisGroup.add(exhaust);

    // Боковые зеркала
    for (const side of [-1, 1]) {
      const mirror = new THREE.Mesh(
        new RoundedBoxGeometry(0.18, 0.09, 0.13, 2, 0.02),
        this.bodyMaterial
      );
      mirror.position.set(
        side * (d.width * 0.5 + 0.06),
        beltY + 0.12,
        cabinZ + cabinLength * 0.3
      );
      this.chassisGroup.add(mirror);
    }

    // Антикрыло Supra MK4
    if (d.hasSpoiler) {
      const wingY = beltY + 0.32;
      const wingZ = -d.length * 0.44;
      const blade = new THREE.Mesh(
        new RoundedBoxGeometry(d.width * 0.95, 0.065, 0.24, 2, 0.02),
        this.bodyMaterial
      );
      blade.position.set(0, wingY, wingZ);
      blade.rotation.x = -0.08;
      blade.castShadow = true;
      this.chassisGroup.add(blade);

      for (const side of [-1, 1]) {
        const pillar = new THREE.Mesh(
          new RoundedBoxGeometry(0.08, 0.34, 0.22, 2, 0.02),
          this.bodyMaterial
        );
        pillar.position.set(side * (d.width * 0.43), wingY - 0.17, wingZ);
        pillar.castShadow = true;
        this.chassisGroup.add(pillar);
      }
    }

    // Передние фары
    const headlightY = groundClearance + lowerHeight * 0.72;
    for (const side of [-1, 1]) {
      const hl = new THREE.Mesh(
        new RoundedBoxGeometry(0.4, 0.13, 0.12, 2, 0.03),
        this.headlightMat
      );
      hl.position.set(side * (d.width * 0.33), headlightY, d.length * 0.485);
      this.chassisGroup.add(hl);
    }

    // Задняя оптика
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
    if (this.steeringWheelPivot) {
      this.steeringWheelPivot.rotation.z = state.steerAngle * 2.2;
    }

    const baseTail = this.headlightsOn ? 1.1 : 0.2;
    this.taillightMat.emissiveIntensity = state.isBraking ? 4.2 : baseTail;
    this.reverseLightMat.emissiveIntensity = state.isReversing ? 2.5 : 0;
  }

  public getHoodCameraLocalPosition(): THREE.Vector3 {
    return this.hoodAnchor.clone();
  }

  public getDriverSeatLocalPosition(): THREE.Vector3 {
    return this.driverSeatAnchor.clone();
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
  private readonly driverSeatAnchor: THREE.Vector3;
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
    this.driverSeatAnchor = new THREE.Vector3(d.width * 0.2, d.wheelRadius * 0.52 + 0.08, -d.length * 0.11);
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

  public getDriverSeatLocalPosition(): THREE.Vector3 {
    return this.driverSeatAnchor.clone();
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

cat > src/camera/CameraController.ts << 'EOF'
import * as THREE from 'three';
import { CameraMode, DriveCameraMode, GarageFocusMode, VehicleState } from '../types';
import { VehicleVisual } from '../visuals/interfaces';

export class CameraController {
  private readonly camera: THREE.PerspectiveCamera;
  private mode: CameraMode = 'chase';
  private driveMode: DriveCameraMode = 'chase';
  private garageFocus: GarageFocusMode = 'car';

  private readonly currentPos = new THREE.Vector3(0, 3, -7);
  private readonly currentLookAt = new THREE.Vector3(0, 1, 0);
  private smoothedHeading = 0;

  private garageAngle = 0.65;
  private garagePitch = 0.24;
  private garageDistance = 6.2;
  private targetGarageDistance = 6.2;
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
      this.garageAngle -= dx * 0.0085;
      this.garagePitch = THREE.MathUtils.clamp(this.garagePitch + dy * 0.005, 0.06, 0.62);
    });
    const endDrag = () => {
      this.isDraggingOrbit = false;
    };
    window.addEventListener('pointerup', endDrag);
    window.addEventListener('pointercancel', endDrag);
  }

  public getDriveMode(): DriveCameraMode {
    return this.driveMode;
  }

  public toggleDriveMode(): DriveCameraMode {
    this.driveMode = this.driveMode === 'chase' ? 'hood' : 'chase';
    if (this.mode !== 'garage') this.mode = this.driveMode;
    return this.driveMode;
  }

  public setGarageMode(enabled: boolean, focus: GarageFocusMode = 'car'): void {
    this.mode = enabled ? 'garage' : this.driveMode;
    if (enabled) {
      this.setGarageFocus(focus);
    }
  }

  public setGarageFocus(focus: GarageFocusMode): void {
    this.garageFocus = focus;
    if (focus === 'character') {
      this.garageAngle = 0.2;
      this.garagePitch = 0.14;
      this.targetGarageDistance = 2.75;
    } else {
      this.garageAngle = 0.68;
      this.garagePitch = 0.23;
      this.targetGarageDistance = 6.2;
    }
  }

  public snapToVehicle(state: VehicleState): void {
    this.smoothedHeading = state.heading;
    const sinH = Math.sin(state.heading);
    const cosH = Math.cos(state.heading);
    this.currentPos.set(state.x - sinH * 6.8, state.y + 2.35, state.z - cosH * 6.8);
    this.currentLookAt.set(state.x + sinH * 4.0, state.y + 1.0, state.z + cosH * 4.0);
    this.camera.position.copy(this.currentPos);
    this.camera.lookAt(this.currentLookAt);
  }

  public update(
    dt: number,
    state: VehicleState,
    visual: VehicleVisual,
    characterWorldPos?: THREE.Vector3,
    characterHeading?: number
  ): void {
    const h = Math.min(dt, 0.05);

    if (this.mode === 'garage') {
      this.garageDistance += (this.targetGarageDistance - this.garageDistance) * Math.min(1, 8 * h);

      if (this.garageFocus === 'character' && characterWorldPos) {
        const baseHeading = characterHeading ?? state.heading;
        const worldAngle = baseHeading + this.garageAngle;
        const horiz = Math.cos(this.garagePitch) * this.garageDistance;
        const vert = Math.sin(this.garagePitch) * this.garageDistance;

        const targetX = characterWorldPos.x + Math.sin(worldAngle) * horiz;
        const targetY = characterWorldPos.y + 1.05 + vert;
        const targetZ = characterWorldPos.z + Math.cos(worldAngle) * horiz;

        this.currentPos.lerp(this.tmpVec.set(targetX, targetY, targetZ), Math.min(1, 9 * h));
        this.currentLookAt.lerp(
          this.tmpTarget.set(characterWorldPos.x, characterWorldPos.y + 0.96, characterWorldPos.z),
          Math.min(1, 11 * h)
        );
        this.setFovSmooth(46, h);
        this.camera.position.copy(this.currentPos);
        this.camera.lookAt(this.currentLookAt);
        return;
      }

      if (!this.isDraggingOrbit) this.garageAngle += 0.22 * h;
      const worldAngle = state.heading + this.garageAngle;
      const horiz = Math.cos(this.garagePitch) * this.garageDistance;
      const vert = Math.sin(this.garagePitch) * this.garageDistance;

      this.currentPos.lerp(
        this.tmpVec.set(
          state.x + Math.sin(worldAngle) * horiz,
          state.y + 0.85 + vert,
          state.z + Math.cos(worldAngle) * horiz
        ),
        Math.min(1, 8 * h)
      );
      this.currentLookAt.lerp(
        this.tmpTarget.set(state.x, state.y + 0.72, state.z),
        Math.min(1, 10 * h)
      );
      this.setFovSmooth(50, h);
      this.camera.position.copy(this.currentPos);
      this.camera.lookAt(this.currentLookAt);
      return;
    }

    if (this.mode === 'hood') {
      const localAnchor = visual.getHoodCameraLocalPosition();
      visual.root.updateMatrixWorld();
      const worldAnchor = localAnchor.applyMatrix4(visual.root.matrixWorld);
      const sinH = Math.sin(state.heading);
      const cosH = Math.cos(state.heading);
      this.camera.position.copy(worldAnchor);
      this.camera.lookAt(
        worldAnchor.x + sinH * 28,
        worldAnchor.y - 0.15 - state.pitch * 4,
        worldAnchor.z + cosH * 28
      );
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
    const sinH = Math.sin(this.smoothedHeading);
    const cosH = Math.cos(this.smoothedHeading);

    this.currentPos.lerp(
      this.tmpVec.set(
        state.x - sinH * dist,
        Math.max(1.2, state.y + height),
        state.z - cosH * dist
      ),
      Math.min(1, 10.5 * h)
    );
    this.currentLookAt.lerp(
      this.tmpTarget.set(
        state.x + Math.sin(state.heading) * 4.5,
        state.y + 1.05,
        state.z + Math.cos(state.heading) * 4.5
      ),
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
  private readonly moneyValueEl: HTMLElement;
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
          <span class="money-chip" data-role="money">$25 000</span>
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
    this.moneyValueEl = this.root.querySelector('[data-role="money"]')!;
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

  public setVisible(visible: boolean): void {
    this.root.classList.toggle('hidden', !visible);
  }

  public setCarName(name: string): void {
    this.carNameEl.textContent = name;
  }

  public setMoney(amount: number): void {
    this.moneyValueEl.textContent = `$${amount.toLocaleString('ru-RU')}`;
  }

  public setTimeMode(mode: TimeMode): void {
    this.timeBtn.textContent = mode === 'day' ? '☀ День' : '☾ Ночь';
  }

  public setCameraMode(mode: DriveCameraMode): void {
    this.cameraBtn.textContent = mode === 'chase' ? '3-е лицо' : 'Капот';
  }

  public setQualityLevel(level: QualityLevel): void {
    this.qualityBadgeEl.textContent = QUALITY_PRESETS[level].label;
  }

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

echo "=== Часть 2 Шага 2 записана! Теперь переходим к step2_part3.sh ==="
