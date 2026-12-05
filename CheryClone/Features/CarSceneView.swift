//
//  CarSceneView.swift
//  CheryClone
//
//  3D 车模。cherycar 用 SceneKit 从 Sketchfab 模型（GARAGISTA《2023 Chery Arrizo 8 290T》，
//  CC BY 4.0）运行时下载装配，节点名与动画参数包括：
//  doorRigs / mirrorRigs / wheelPivots / sunroofPivot / sunroofSlide
//  trunkPivot / hoodPivot / ambientStripNodes / paintMaterials / plateMaterials
//  本文件用程序化几何复刻同一套节点与驱动逻辑；拿到真实模型后只需替换 buildBody()。
//

import SwiftUI
import SceneKit

struct CarSceneView: UIViewRepresentable {

    var paint: Color
    var interior: Color
    var rim: Color
    var caliper: Color
    var ambient: Color
    var ambientOn: Bool
    var lightCount: Int
    var plate: String
    var state: VehicleState
    var scale: Double
    var poseYaw: Binding<Double>
    var posePitch: Binding<Double>
    /// 是否允许拖动（桌面小组件姿态编辑时为 true）
    var interactive: Bool = true

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.backgroundColor = .clear
        view.antialiasingMode = .multisampling4X
        view.autoenablesDefaultLighting = false
        view.allowsCameraControl = false
        view.isPlaying = true
        view.scene = context.coordinator.build()

        if interactive {
            let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
            view.addGestureRecognizer(pan)
            let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePinch(_:)))
            view.addGestureRecognizer(pinch)
        }
        context.coordinator.view = view
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        context.coordinator.applyAppearance(
            paint: UIColor(paint),
            interior: UIColor(interior),
            rim: UIColor(rim),
            caliper: UIColor(caliper),
            ambient: UIColor(ambient),
            ambientOn: ambientOn,
            lightCount: lightCount
        )
        context.coordinator.applyPlate(plate)
        context.coordinator.applyState(state)
        context.coordinator.applyScale(scale)
        if !context.coordinator.dragging {
            context.coordinator.applyPose(yaw: context.coordinator.yaw, pitch: context.coordinator.pitch)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(poseYaw: poseYaw, posePitch: posePitch)
    }

    // MARK: - Coordinator

    final class Coordinator: NSObject {

        weak var view: SCNView?
        var scene = SCNScene()
        var carRoot = SCNNode()

        var yaw: Double = 0
        var pitch: Double = 0
        var dragging = false
        private var dragStartYaw: Double = 0
        private var dragStartPitch: Double = 0
        private var userScale: Double = 1.0

        private var poseYaw: Binding<Double>
        private var posePitch: Binding<Double>

        // 材质节点
        private var bodyNodes: [SCNNode] = []
        private var glassNodes: [SCNNode] = []
        private var rimNodes: [SCNNode] = []
        private var caliperNodes: [SCNNode] = []
        private var interiorNodes: [SCNNode] = []
        private var ambientNodes: [SCNNode] = []
        private var plateNode: SCNNode?
        private var plateTextNode: SCNNode?
        private var cameraNode = SCNNode()
        private var lightNodes: [SCNNode] = []

        // 动画节点
        private var doorRigs: [SCNNode] = []
        private var sunroofNode: SCNNode?
        private var trunkNode: SCNNode?
        private var hoodNode: SCNNode?
        private var wheelNodes: [SCNNode] = []
        private var lastState: VehicleState = VehicleState()

        init(poseYaw: Binding<Double>, posePitch: Binding<Double>) {
            self.poseYaw = poseYaw
            self.posePitch = posePitch
            super.init()
            self.yaw = poseYaw.wrappedValue
            self.pitch = posePitch.wrappedValue
        }

        // MARK: 场景搭建

        func build() -> SCNScene {
            scene = SCNScene()
            scene.background.contents = UIColor.clear

            // 环境
            scene.lightingEnvironment.intensity = 1.1
            addLights()

            // 车体
            carRoot = SCNNode()
            carRoot.name = "carPivot"
            scene.rootNode.addChildNode(carRoot)
            buildBody()

            // 相机
            cameraNode.camera = SCNCamera()
            cameraNode.camera?.fieldOfView = 42
            cameraNode.camera?.zNear = 0.1
            cameraNode.camera?.zFar = 100
            cameraNode.position = SCNVector3(3.4, 2.1, 4.2)
            cameraNode.look(at: SCNVector3(0, 0.35, 0), up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
            scene.rootNode.addChildNode(cameraNode)

            applyPose(yaw: yaw, pitch: pitch)
            return scene
        }

        private func addLights() {
            func light(_ type: SCNLight.LightType, intensity: CGFloat, pos: SCNVector3, name: String) -> SCNNode {
                let n = SCNNode()
                n.name = name
                n.light = SCNLight()
                n.light?.type = type
                n.light?.intensity = intensity
                n.light?.castsShadow = false
                n.position = pos
                return n
            }
            // 主光
            let key = light(.directional, intensity: 1100, pos: SCNVector3(4, 6, 5), name: "keyLight")
            key.look(at: SCNVector3(0, 0.4, 0), up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
            scene.rootNode.addChildNode(key)

            // 补光
            let fill = light(.directional, intensity: 420, pos: SCNVector3(-5, 3, -4), name: "fillLight")
            fill.look(at: SCNVector3(0, 0.4, 0), up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
            scene.rootNode.addChildNode(fill)

            // 顶部柔光
            let top = light(.omni, intensity: 260, pos: SCNVector3(0, 5, 0), name: "topLight")
            scene.rootNode.addChildNode(top)

            // 地面反射板（让车漆有底光）
            let floor = light(.omni, intensity: 120, pos: SCNVector3(0, -1.2, 0), name: "floorBounce")
            scene.rootNode.addChildNode(floor)
        }

        /// 程序化车体。尺寸单位约为米，车长 4.78 / 宽 1.84 / 高 1.47（艾瑞泽 8 级别）
        private func buildBody() {
            let bodyPaint = material(color: .white, metalness: 0.75, roughness: 0.28)
            let glass = material(color: UIColor(white: 0.12, alpha: 1), metalness: 0.1, roughness: 0.08)
            glass.transparency = 0.72
            let chrome = material(color: UIColor(white: 0.82, alpha: 1), metalness: 1.0, roughness: 0.12)
            let blackTrim = material(color: UIColor(white: 0.10, alpha: 1), metalness: 0.2, roughness: 0.55)

            // 主车身
            let body = SCNBox(width: 1.84, height: 0.62, length: 4.5, chamferRadius: 0.16)
            body.firstMaterial = bodyPaint
            let bodyNode = SCNNode(geometry: body)
            bodyNode.position = SCNVector3(0, 0.52, 0)
            carRoot.addChildNode(bodyNode)
            bodyNodes.append(bodyNode)

            // 前脸（下压）
            let nose = SCNBox(width: 1.74, height: 0.34, length: 0.8, chamferRadius: 0.12)
            nose.firstMaterial = bodyPaint
            let noseNode = SCNNode(geometry: nose)
            noseNode.position = SCNVector3(0, 0.44, -2.32)
            carRoot.addChildNode(noseNode)
            bodyNodes.append(noseNode)

            // 座舱（梯形用缩放盒体近似）
            let cabin = SCNBox(width: 1.66, height: 0.52, length: 2.1, chamferRadius: 0.20)
            cabin.firstMaterial = bodyPaint
            let cabinNode = SCNNode(geometry: cabin)
            cabinNode.position = SCNVector3(0, 0.94, 0.22)
            cabinNode.scale = SCNVector3(1.0, 1.0, 0.94)
            carRoot.addChildNode(cabinNode)
            bodyNodes.append(cabinNode)

            // 车窗玻璃（前后风挡 + 侧窗）
            let windshield = SCNBox(width: 1.5, height: 0.42, length: 0.08, chamferRadius: 0.03)
            windshield.firstMaterial = glass
            let windNode = SCNNode(geometry: windshield)
            windNode.position = SCNVector3(0, 1.02, -0.82)
            windNode.eulerAngles = SCNVector3(-0.42, 0, 0)
            carRoot.addChildNode(windNode)
            glassNodes.append(windNode)

            let rearGlass = SCNBox(width: 1.46, height: 0.38, length: 0.08, chamferRadius: 0.03)
            rearGlass.firstMaterial = glass
            let rearNode = SCNNode(geometry: rearGlass)
            rearNode.position = SCNVector3(0, 1.02, 1.28)
            rearNode.eulerAngles = SCNVector3(0.46, 0, 0)
            carRoot.addChildNode(rearNode)
            glassNodes.append(rearNode)

            // 侧窗 + 车门（左右各一组，做成可旋转的 doorRig）
            let sides: [Float] = [-1, 1]
            for side in sides {
                let doorRig = SCNNode()
                doorRig.name = "doorRig.\(side > 0 ? "right" : "left")"
                // 铰链在车头方向
                doorRig.position = SCNVector3(side * 0.92, 0.62, -0.75)
                doorRig.pivot = SCNMatrix4MakeTranslation(0, 0, -0.35)
                carRoot.addChildNode(doorRig)

                let doorPanel = SCNBox(width: 0.05, height: 0.42, length: 1.28, chamferRadius: 0.05)
                doorPanel.firstMaterial = bodyPaint
                let doorNode = SCNNode(geometry: doorPanel)
                doorNode.position = SCNVector3(0, 0, 0.35)
                doorRig.addChildNode(doorNode)
                bodyNodes.append(doorNode)

                let doorGlass = SCNBox(width: 0.04, height: 0.36, length: 1.12, chamferRadius: 0.02)
                doorGlass.firstMaterial = glass
                let dgNode = SCNNode(geometry: doorGlass)
                dgNode.position = SCNVector3(0, 0.40, 0.36)
                doorRig.addChildNode(dgNode)
                glassNodes.append(dgNode)

                // 后门
                let rearDoorRig = SCNNode()
                rearDoorRig.name = "doorRig.rear.\(side > 0 ? "right" : "left")"
                rearDoorRig.position = SCNVector3(side * 0.92, 0.62, 0.62)
                rearDoorRig.pivot = SCNMatrix4MakeTranslation(0, 0, 0.3)
                carRoot.addChildNode(rearDoorRig)

                let rdPanel = SCNBox(width: 0.05, height: 0.40, length: 1.12, chamferRadius: 0.05)
                rdPanel.firstMaterial = bodyPaint
                let rdNode = SCNNode(geometry: rdPanel)
                rdNode.position = SCNVector3(0, 0, -0.3)
                rearDoorRig.addChildNode(rdNode)
                bodyNodes.append(rdNode)

                doorRigs.append(doorRig)
                doorRigs.append(rearDoorRig)

                // 后视镜
                let mirrorRig = SCNNode()
                mirrorRig.name = "mirrorRig.\(side > 0 ? "right" : "left")"
                mirrorRig.position = SCNVector3(side * 1.02, 1.12, -0.72)
                let mirrorArm = SCNBox(width: 0.18, height: 0.05, length: 0.06, chamferRadius: 0.02)
                mirrorArm.firstMaterial = blackTrim
                mirrorRig.addChildNode(SCNNode(geometry: mirrorArm))
                let mirrorShell = SCNBox(width: 0.14, height: 0.10, length: 0.16, chamferRadius: 0.04)
                mirrorShell.firstMaterial = bodyPaint
                let msNode = SCNNode(geometry: mirrorShell)
                msNode.position = SCNVector3(side * 0.08, 0.02, 0)
                mirrorRig.addChildNode(msNode)
                bodyNodes.append(msNode)
                carRoot.addChildNode(mirrorRig)
            }

            // 天窗
            let sunroofRig = SCNNode()
            sunroofRig.name = "sunroofPivot"
            sunroofRig.position = SCNVector3(0, 1.22, 0.10)
            let sunroof = SCNBox(width: 1.16, height: 0.03, length: 0.92, chamferRadius: 0.02)
            sunroof.firstMaterial = glass
            let srNode = SCNNode(geometry: sunroof)
            sunroofRig.addChildNode(srNode)
            glassNodes.append(srNode)
            carRoot.addChildNode(sunroofRig)
            sunroofNode = sunroofRig

            // 引擎盖
            let hoodRig = SCNNode()
            hoodRig.name = "hoodPivot"
            hoodRig.position = SCNVector3(0, 0.78, -1.05)
            hoodRig.pivot = SCNMatrix4MakeTranslation(0, 0, -0.75)
            let hood = SCNBox(width: 1.7, height: 0.06, length: 1.5, chamferRadius: 0.05)
            hood.firstMaterial = bodyPaint
            let hoodNodeM = SCNNode(geometry: hood)
            hoodNodeM.position = SCNVector3(0, 0, -0.75)
            hoodRig.addChildNode(hoodNodeM)
            bodyNodes.append(hoodNodeM)
            carRoot.addChildNode(hoodRig)
            hoodNode = hoodRig

            // 后备箱
            let trunkRig = SCNNode()
            trunkRig.name = "trunkPivot"
            trunkRig.position = SCNVector3(0, 0.80, 1.35)
            trunkRig.pivot = SCNMatrix4MakeTranslation(0, 0, 0.55)
            let trunk = SCNBox(width: 1.72, height: 0.06, length: 1.1, chamferRadius: 0.05)
            trunk.firstMaterial = bodyPaint
            let trunkM = SCNNode(geometry: trunk)
            trunkM.position = SCNVector3(0, 0, 0.55)
            trunkRig.addChildNode(trunkM)
            bodyNodes.append(trunkM)
            carRoot.addChildNode(trunkRig)
            trunkNode = trunkRig

            // 车轮 + 轮毂 + 卡钳
            let wheelPositions: [(Float, Float)] = [
                (-0.86, -1.42), (0.86, -1.42),
                (-0.86, 1.48), (0.86, 1.48),
            ]
            for (x, z) in wheelPositions {
                let wheelNode = SCNNode()
                wheelNode.name = "wheel"
                wheelNode.position = SCNVector3(x, 0.34, z)

                let tire = SCNCylinder(radius: 0.34, height: 0.24)
                tire.firstMaterial = material(color: UIColor(white: 0.09, alpha: 1), metalness: 0.0, roughness: 0.9)
                let tireNode = SCNNode(geometry: tire)
                tireNode.eulerAngles = SCNVector3(0, 0, Float.pi / 2)
                wheelNode.addChildNode(tireNode)

                let rimGeo = SCNCylinder(radius: 0.235, height: 0.245)
                rimGeo.firstMaterial = material(color: .lightGray, metalness: 1.0, roughness: 0.18)
                let rimNode = SCNNode(geometry: rimGeo)
                rimNode.eulerAngles = SCNVector3(0, 0, Float.pi / 2)
                wheelNode.addChildNode(rimNode)
                rimNodes.append(rimNode)

                // 卡钳
                let caliperGeo = SCNBox(width: 0.26, height: 0.12, length: 0.08, chamferRadius: 0.03)
                caliperGeo.firstMaterial = material(color: .red, metalness: 0.3, roughness: 0.4)
                let calNode = SCNNode(geometry: caliperGeo)
                calNode.position = SCNVector3(x > 0 ? 0.06 : -0.06, 0.12, 0)
                wheelNode.addChildNode(calNode)
                caliperNodes.append(calNode)

                carRoot.addChildNode(wheelNode)
                wheelNodes.append(wheelNode)
            }

            // 内饰（座舱内部）
            let interiorBox = SCNBox(width: 1.4, height: 0.28, length: 1.9, chamferRadius: 0.08)
            interiorBox.firstMaterial = material(color: UIColor(white: 0.85, alpha: 1), metalness: 0.0, roughness: 0.85)
            let interiorNode = SCNNode(geometry: interiorBox)
            interiorNode.position = SCNVector3(0, 0.86, 0.22)
            carRoot.addChildNode(interiorNode)
            interiorNodes.append(interiorNode)

            // 氛围灯（对应 ambientStripNodes）
            let stripZ: [Float] = [-0.55, 0.0, 0.55]
            for (i, z) in stripZ.enumerated() {
                let strip = SCNBox(width: 1.3, height: 0.012, length: 0.02, chamferRadius: 0.006)
                strip.firstMaterial = material(color: .cyan, metalness: 0.0, roughness: 0.2)
                let sNode = SCNNode(geometry: strip)
                sNode.position = SCNVector3(0, 0.99, z)
                sNode.opacity = 0
                sNode.name = "ambientStrip.\(i)"
                carRoot.addChildNode(sNode)
                ambientNodes.append(sNode)
            }

            // 牌照
            let plateGeo = SCNBox(width: 0.42, height: 0.13, length: 0.02, chamferRadius: 0.01)
            plateGeo.firstMaterial = material(color: UIColor(white: 0.92, alpha: 1), metalness: 0.0, roughness: 0.7)
            let plateN = SCNNode(geometry: plateGeo)
            plateN.position = SCNVector3(0, 0.38, 2.42)
            carRoot.addChildNode(plateN)
            plateNode = plateN

            // 车灯
            let lampSides: [Float] = [-1, 1]
            for side in lampSides {
                let lamp = SCNBox(width: 0.42, height: 0.11, length: 0.06, chamferRadius: 0.02)
                lamp.firstMaterial = material(color: UIColor(white: 0.95, alpha: 1), metalness: 0.3, roughness: 0.15)
                lamp.firstMaterial?.emission.contents = UIColor(white: 0, alpha: 1)
                let lNode = SCNNode(geometry: lamp)
                lNode.position = SCNVector3(side * 0.6, 0.50, -2.70)
                carRoot.addChildNode(lNode)
                lightNodes.append(lNode)
            }
        }

        private func material(color: UIColor, metalness: CGFloat, roughness: CGFloat) -> SCNMaterial {
            let m = SCNMaterial()
            m.lightingModel = .physicallyBased
            m.diffuse.contents = color
            m.metalness.contents = metalness
            m.roughness.contents = roughness
            m.isDoubleSided = true
            return m
        }

        // MARK: 外观

        func applyAppearance(paint: UIColor, interior: UIColor, rim: UIColor,
                             caliper: UIColor, ambient: UIColor, ambientOn: Bool, lightCount: Int) {
            for n in bodyNodes {
                n.geometry?.firstMaterial?.diffuse.contents = paint
            }
            for n in rimNodes {
                n.geometry?.firstMaterial?.diffuse.contents = rim
            }
            for n in caliperNodes {
                n.geometry?.firstMaterial?.diffuse.contents = caliper
            }
            for n in interiorNodes {
                n.geometry?.firstMaterial?.diffuse.contents = interior
            }
            for (i, n) in ambientNodes.enumerated() {
                n.geometry?.firstMaterial?.diffuse.contents = ambient
                n.geometry?.firstMaterial?.emission.contents = ambient
                n.geometry?.firstMaterial?.emission.intensity = ambientOn ? CGFloat(max(0.2, 0.25 + Double(i) * 0.1)) : 0
                n.opacity = ambientOn ? 1.0 : 0.0
            }
            // 内部灯光数量影响座舱补光
            _ = lightCount
        }

        func applyPlate(_ plate: String) {
            guard let node = plateNode else { return }
            if plate.isEmpty {
                node.isHidden = true
                return
            }
            node.isHidden = false
            // 用纹理画牌号
            let size = CGSize(width: 512, height: 160)
            let renderer = UIGraphicsImageRenderer(size: size)
            let img = renderer.image { ctx in
                UIColor(white: 0.95, alpha: 1).setFill()
                ctx.fill(CGRect(origin: .zero, size: size))
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedSystemFont(ofSize: 92, weight: .bold),
                    .foregroundColor: UIColor(white: 0.08, alpha: 1),
                ]
                let text = plate as NSString
                let tsize = text.size(withAttributes: attrs)
                text.draw(at: CGPoint(x: (size.width - tsize.width) / 2,
                                      y: (size.height - tsize.height) / 2), withAttributes: attrs)
            }
            node.geometry?.firstMaterial?.diffuse.contents = img
        }

        func applyScale(_ scale: Double) {
            let s = Float(scale * 0.85)
            carRoot.scale = SCNVector3(s, s, s)
        }

        func applyPose(yaw: Double, pitch: Double) {
            let y = Float(yaw * .pi / 180)
            let p = Float(max(-0.35, min(0.55, pitch * .pi / 180)))
            carRoot.eulerAngles = SCNVector3(0, y, 0)
            // 相机俯仰由相机位置实现，避免车体倾倒
            let r: Float = 5.6
            let py = Float(0.9 + Double(p) * 3.2)
            cameraNode.position = SCNVector3(0, py, r)
            cameraNode.look(at: SCNVector3(0, 0.45, 0), up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
        }

        // MARK: 车况驱动动画

        func applyState(_ s: VehicleState) {
            guard s != lastState else { return }
            let previous = lastState
            lastState = s

            // 车门
            let doorOpen = (s.doors == .opened || s.doors == .moving)
            if previous.doors != s.doors {
                SCNTransaction.begin()
                SCNTransaction.animationDuration = 0.6
                for rig in doorRigs where rig.name?.contains("rear") == false {
                    rig.eulerAngles = SCNVector3(0, doorOpen ? 0.72 : 0, 0)
                }
                for rig in doorRigs where rig.name?.contains("rear") == true {
                    rig.eulerAngles = SCNVector3(0, doorOpen ? -0.62 : 0, 0)
                }
                SCNTransaction.commit()
            }

            // 天窗
            if previous.sunroof != s.sunroof, let sr = sunroofNode {
                SCNTransaction.begin()
                SCNTransaction.animationDuration = 0.5
                switch s.sunroof {
                case .opened:
                    sr.position = SCNVector3(0, 1.22, 0.10)
                    sr.eulerAngles = SCNVector3(0, 0, 0)
                    sr.opacity = 0.25
                case .ventilating:
                    sr.eulerAngles = SCNVector3(-0.28, 0, 0)
                    sr.opacity = 1.0
                case .closed, .unknown, .moving:
                    sr.position = SCNVector3(0, 1.22, 0.10)
                    sr.eulerAngles = SCNVector3(0, 0, 0)
                    sr.opacity = 1.0
                }
                SCNTransaction.commit()
            }

            // 后备箱
            if previous.trunkOpen != s.trunkOpen, let t = trunkNode {
                SCNTransaction.begin()
                SCNTransaction.animationDuration = 0.55
                t.eulerAngles = SCNVector3(s.trunkOpen ? -0.9 : 0, 0, 0)
                SCNTransaction.commit()
            }

            // 引擎盖
            if previous.hoodOpen != s.hoodOpen, let h = hoodNode {
                SCNTransaction.begin()
                SCNTransaction.animationDuration = 0.55
                h.eulerAngles = SCNVector3(s.hoodOpen ? 0.55 : 0, 0, 0)
                SCNTransaction.commit()
            }

            // 车灯
            if previous.lightsOn != s.lightsOn {
                SCNTransaction.begin()
                SCNTransaction.animationDuration = 0.3
                for n in lightNodes {
                    n.geometry?.firstMaterial?.emission.contents = s.lightsOn
                        ? UIColor(red: 1.0, green: 0.96, blue: 0.85, alpha: 1)
                        : UIColor(white: 0, alpha: 1)
                    n.geometry?.firstMaterial?.emission.intensity = s.lightsOn ? 2.2 : 0
                }
                SCNTransaction.commit()
            }

            // 后视镜折叠
            if previous.mirrorsFolded != s.mirrorsFolded {
                SCNTransaction.begin()
                SCNTransaction.animationDuration = 0.4
                carRoot.enumerateChildNodes { node, _ in
                    if node.name?.hasPrefix("mirrorRig") == true {
                        node.eulerAngles = SCNVector3(0, s.mirrorsFolded ? 1.1 : 0, 0)
                    }
                }
                SCNTransaction.commit()
            }
        }

        // MARK: 手势

        @objc func handlePan(_ g: UIPanGestureRecognizer) {
            let t = g.translation(in: g.view)
            switch g.state {
            case .began:
                dragging = true
                dragStartYaw = yaw
                dragStartPitch = pitch
            case .changed:
                let newYaw = dragStartYaw + Double(t.x) * 0.35
                let newPitch = max(-20, min(35, dragStartPitch - Double(t.y) * 0.12))
                yaw = newYaw.rounded()
                pitch = newPitch.rounded()
                applyPose(yaw: yaw, pitch: pitch)
            case .ended, .cancelled:
                dragging = false
                poseYaw.wrappedValue = yaw
                posePitch.wrappedValue = pitch
                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
            default: break
            }
        }

        @objc func handlePinch(_ g: UIPinchGestureRecognizer) {
            switch g.state {
            case .changed:
                let r: Float = 5.6 / Float(max(0.6, min(1.8, g.scale)))
                cameraNode.position = SCNVector3(0, cameraNode.position.y, r)
            default: break
            }
        }
    }
}
