//
//  GameWorld.swift
//  lego-morts-one-3d
//
//  The big spooky LEGO village you run around in.
//

import UIKit
import SceneKit
import simd

final class GameWorld {

    let scene = SCNScene()
    let player = Player()
    let godRed = DeuxRouge()
    let sonnelves = Sonnelves()
    let glytcher = Glytcher()

    private(set) var metals: [SCNNode] = []
    private(set) var housePositions: [SIMD3<Float>] = []

    let holeNode = Props.hole()
    private(set) var metalDoorRoot = SCNNode()         // breakable door in metal room
    private(set) var metalDoorPanel = SCNNode()
    private(set) var exitMetalDoorRoot = SCNNode()     // closable metal gate
    private(set) var exitMetalDoorPanel = SCNNode()
    private(set) var escapeDoorRoot = SCNNode()
    private(set) var escapeDoorPanel = SCNNode()
    private(set) var monsterDoorRoot = SCNNode()
    private(set) var monsterDoorPanel = SCNNode()
    private(set) var lockers: [SCNNode] = []
    private let roadsRoot = SCNNode()
    private let metalRoomRoot = SCNNode()
    private let bloodRoot = SCNNode()

    let goalBeam = Props.goalBeam(color: UIColor(red: 1.0, green: 0.9, blue: 0.3, alpha: 1))

    private var houseRects: [(cx: Float, cz: Float, halfW: Float, halfL: Float, yaw: Float)] = []
    private let bound: Float = 90

    // Key locations (surface)
    let spawn = SIMD3<Float>(0, 0, 78)
    let spawnYaw: Float = 0
    let depositHouse = SIMD3<Float>(-14, 0, 42)        // metal house near spawn (easy to find)
    let holeCenter = SIMD3<Float>(0, 0, 0)
    let escapeDoorPos = SIMD3<Float>(-22, 0, -55)
    let monsterDoorPos = SIMD3<Float>(22, 0, -55)
    let exitGoal = SIMD3<Float>(0, 0, -84)
    let surfaceAfterRoom = SIMD3<Float>(18, 0, 8)
    let portableLeverSpots = [SIMD3<Float>(-50, 0, 20),
                              SIMD3<Float>(55, 0, -5),
                              SIMD3<Float>(-25, 0, -45)]
    let finalPortableLeverSpots = [SIMD3<Float>(-30, 0, 55),
                                   SIMD3<Float>(25, 0, 60)]

    // GOD RED chase hall (meters): lava, fork, crouch, hanging bar, mine cart, sealed door.
    let roomY: Float = -14
    let hallwayWidth: Float = 5
    let lavaAt: Float = 38          // 30 m from spawn
    let forkAt: Float = 48          // +10 m
    let afterFork: Float = 78       // +30 m
    let crouchAt: Float = 88        // +10 m crouch
    let hangBarAt: Float = 96
    let cartStart: Float = 104
    let cartCrouchAt: Float = 154   // 50 m in the cart
    let cartEnd: Float = 184        // +30 m, crouch under bar
    let chaseDoorAt: Float = 190
    var run16km: Float { chaseDoorAt }
    var run8km: Float { 0 }
    var metalRoomSpawn: SIMD3<Float> { SIMD3<Float>(8, roomY, 0) }
    var redHoleSpawn: SIMD3<Float> { SIMD3<Float>(1.5, roomY, 0) }
    var breakDoorPos: SIMD3<Float> { SIMD3<Float>(chaseDoorAt, roomY, 0) }
    var turnJunction: SIMD3<Float> { breakDoorPos }
    var exitDoorPos: SIMD3<Float> { breakDoorPos }
    var postGateRunPos: SIMD3<Float> { SIMD3<Float>(chaseDoorAt + 4, roomY, 0) }
    var lavaGap: (x: Float, half: Float) { (lavaAt, 1.6) }

    // Little metal room + giant house (1000 long × 1000 high)
    let bigSquareCenter = SIMD3<Float>(0, 0, -40)
    let littleMetalRoomPos = SIMD3<Float>(0, 0, -40)
    let giantHouseOrigin = SIMD3<Float>(0, 0, -40)
    let giantHouseSize: Float = 1000
    let giantHouseHeight: Float = 1000
    private(set) var hasKey = false
    private(set) var lockedDoorOpen = false
    var keyNode = SCNNode()
    var lockedRoomDoor = SCNNode()
    var lockedRoomLever = SCNNode()
    var tunnelLever = SCNNode()
    var waterLever = SCNNode()
    var houseEscapeDoor = SCNNode()
    var houseEscapePos: SIMD3<Float> { SIMD3<Float>(giantHouseOrigin.x, 0, giantHouseOrigin.z - 10) }
    private(set) var houseLockers: [SCNNode] = []
    private var houseWallRects: [(cx: Float, cz: Float, hw: Float, hd: Float)] = []
    private var hazardHoles: [SIMD3<Float>] = []
    private let hazardRoot = SCNNode()
    var holesEnabled = true
    var forceNoHoles = false

    private(set) var metalDoorClosed = true
    private(set) var metalDoorBroken = false
    private(set) var gateClosed = false
    private(set) var choiceDoorsOpen = false
    private(set) var elevatorOpen = false
    private(set) var inMetalRoom = false
    private(set) var roadsBuilt = false
    private(set) var holeCodeUnlocked = false
    private(set) var flashlightTaken = false
    private(set) var tapeTaken = false
    private(set) var secretHouseInside = false
    private let ambientLight = SCNNode()
    private let moonLight = SCNNode()
    private var hallLights: [SCNNode] = []
    var chaseBarriers: [Float] = []
    var secretHousePos = SIMD3<Float>(28, 0, 28)
    var secretHouseHalf: Float = 3.4
    var flashlightNode = SCNNode()
    var tapeNode = SCNNode()
    var tvNode = SCNNode()
    private var warningNode = SCNNode()
    var littleTrainNode = SCNNode()
    var mineCartNode = SCNNode()
    var holePads: [(name: String, node: SCNNode, colorKey: String)] = []
    private let secretHouseRoot = SCNNode()
    private let holePadRoot = SCNNode()

    // Portable levers (pick up / carry / place)
    private(set) var portableLevers: [SCNNode] = []
    private(set) var finalPortableLevers: [SCNNode] = []
    let leverDepositPos = SIMD3<Float>(40, 0, -20)
    let leverGatePos = SIMD3<Float>(28, 0, -20)       // metal door you carry levers through
    let sonnelvesWaitPos = SIMD3<Float>(34, 0, -8)    // where Sonnelves waits
    private(set) var leverGateRoot = SCNNode()
    private(set) var leverDepositRoot = SCNNode()
    private(set) var elevatorRoot = SCNNode()
    private var finalDepositSlots: SCNNode?

    // End-game areas (after village escape)
    let zigzagOrigin = SIMD3<Float>(0, 0, -110)
    let zigzagExit = SIMD3<Float>(0, 0, -280)
    let caveOrigin = SIMD3<Float>(0, 0, -320)
    let bossArenaOrigin = SIMD3<Float>(0, 0, -480)
    private let zigzagRoot = SCNNode()
    private let caveRoot = SCNNode()
    private let bossRoot = SCNNode()
    private var zigzagWalls: [(cx: Float, cz: Float, hw: Float, hd: Float)] = []
    private var crouchZones: [(cx: Float, cz: Float, hw: Float, hd: Float)] = []
    private var glitchZones: [(cx: Float, cz: Float, hw: Float, hd: Float)] = []
    private(set) var cavePlatforms: [SIMD3<Float>] = []
    private var caveWaterZones: [(cx: Float, cz: Float, hw: Float, hd: Float)] = []
    // Boss hallway runs along -Z from bossArenaOrigin. Distances measured from the start.
    let bossStep: Float = 30
    let bossHalfWidth: Float = 3
    var caveElevatorRoot = SCNNode()
    private var bossGates: [SCNNode] = []
    private(set) var bossGateLimit: Float = 39

    func bossPos(_ d: Float) -> SIMD3<Float> {
        SIMD3<Float>(bossArenaOrigin.x, 0, bossArenaOrigin.z - d)
    }

    func bossDistance(_ point: SIMD3<Float>) -> Float {
        bossArenaOrigin.z - point.z
    }

    func resetBossArenaState() {
        bossGates.forEach { $0.isHidden = false }
        bossGateLimit = bossStep + 9
        glytcher.resetBoss()
    }

    func openBossGate(_ index: Int) {
        bossGates[index].isHidden = true
        bossGateLimit = index + 1 < bossGates.count ? bossStep * Float(index + 2) + 9 : bossStep * 5 + 6
    }

    private(set) var endAreaActive: EndArea = .none


    enum EndArea {
        case none, zigzag, cave, boss
    }

    init() {
        setupEnvironment()
        buildVillage()
        placeStreetLamps()
        placeBlood()
        placeHouseBloodMarks()
        buildSecretBlueHouse()
        placeMetals()
        placeHoleAndDoors()
        placeHoleCodePads()
        buildMetalRoom()
        placeLockers()
        placeLeverCarrySetup()
        placeElevatorInMetalHouse()
        placePortableLevers()
        placeFinalPortableLevers()
        buildGiantHouse()
        placeHazardHoles()
        buildZigzagHouse()
        buildGlytcherCave()
        buildBossArena()

        scene.rootNode.addChildNode(roadsRoot)

        player.place(at: spawn, yaw: spawnYaw)
        scene.rootNode.addChildNode(player.node)

        godRed.park()
        sonnelves.park()
        glytcher.park()
        scene.rootNode.addChildNode(godRed.node)
        scene.rootNode.addChildNode(sonnelves.node)
        scene.rootNode.addChildNode(glytcher.node)

        goalBeam.isHidden = true
        scene.rootNode.addChildNode(goalBeam)
    }

    // MARK: Environment

    private func setupEnvironment() {
        let night = UIColor(red: 0.02, green: 0.02, blue: 0.06, alpha: 1)
        scene.background.contents = night
        scene.fogColor = night
        scene.fogStartDistance = 40
        scene.fogEndDistance = 280
        scene.fogDensityExponent = 1.1

        let floor = SCNFloor()
        floor.reflectivity = 0
        let floorMat = SCNMaterial()
        floorMat.diffuse.contents = UIColor(white: 0.08, alpha: 1)
        floor.materials = [floorMat]
        scene.rootNode.addChildNode(SCNNode(geometry: floor))

        let ambient = ambientLight
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.color = UIColor(red: 0.12, green: 0.13, blue: 0.22, alpha: 1)
        ambient.light?.intensity = 240
        scene.rootNode.addChildNode(ambient)

        let moon = SCNNode(geometry: SCNSphere(radius: 5))
        let moonMat = SCNMaterial()
        moonMat.diffuse.contents = UIColor(white: 0.9, alpha: 1)
        moonMat.emission.contents = UIColor(white: 0.85, alpha: 1)
        moon.geometry?.materials = [moonMat]
        moon.position = SCNVector3(-50, 60, -90)
        scene.rootNode.addChildNode(moon)

        moonLight.light = SCNLight()
        moonLight.light?.type = .directional
        moonLight.light?.color = UIColor(red: 0.5, green: 0.6, blue: 0.9, alpha: 1)
        moonLight.light?.intensity = 420
        moonLight.light?.castsShadow = true
        moonLight.light?.shadowMode = .deferred
        moonLight.light?.shadowColor = UIColor(white: 0, alpha: 0.55)
        moonLight.eulerAngles = SCNVector3(-Float.pi / 3.5, -Float.pi / 5, 0)
        scene.rootNode.addChildNode(moonLight)
    }

    // MARK: Village

    private func buildVillage() {
        let bodyColors = [
            UIColor(red: 0.55, green: 0.12, blue: 0.12, alpha: 1),
            UIColor(red: 0.12, green: 0.2, blue: 0.4, alpha: 1),
            UIColor(red: 0.45, green: 0.4, blue: 0.12, alpha: 1),
            UIColor(red: 0.2, green: 0.35, blue: 0.2, alpha: 1),
            UIColor(red: 0.4, green: 0.25, blue: 0.1, alpha: 1),
            UIColor(red: 0.35, green: 0.15, blue: 0.35, alpha: 1)
        ]
        let roofColors = [
            UIColor(red: 0.25, green: 0.08, blue: 0.08, alpha: 1),
            UIColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1),
            UIColor(red: 0.2, green: 0.15, blue: 0.1, alpha: 1),
            UIColor(red: 0.15, green: 0.18, blue: 0.12, alpha: 1)
        ]

        let spacing: Float = 14
        var i = 0

        func addHouse(x: Float, z: Float) {
            if abs(x - secretHousePos.x) < 1 && abs(z - secretHousePos.z) < 1 { return }
            let isDeposit = abs(x - depositHouse.x) < 1 && abs(z - depositHouse.z) < 1
            let house = LegoBuilder.house(
                bodyColor: bodyColors[i % bodyColors.count],
                roofColor: roofColors[i % roofColors.count],
                metallic: isDeposit   // objective 2 house = shiny metal, easy to spot
            )
            house.position = SCNVector3(x, 0, z)
            // Metal house faces the main street so you see it coming from spawn.
            let yaw: Float = isDeposit ? Float.pi : Float.pi / 2 * Float(i % 4)
            house.eulerAngles = SCNVector3(0, yaw, 0)
            addInteriorBlood(to: house)
            scene.rootNode.addChildNode(house)
            houseRects.append((cx: x, cz: z, halfW: 1.6, halfL: 1.5, yaw: yaw))
            housePositions.append(SIMD3<Float>(x, 0, z))
            i += 1
        }

        // Force the deposit house to exist.
        addHouse(x: depositHouse.x, z: depositHouse.z)

        for gx in -5...5 {
            for gz in -5...5 {
                if gx == 0 || gz == 0 { continue }
                if abs(gx) == 1 && abs(gz) == 1 { continue }
                let x = Float(gx) * spacing
                let z = Float(gz) * spacing
                if abs(x - depositHouse.x) < 1 && abs(z - depositHouse.z) < 1 { continue }
                addHouse(x: x, z: z)
            }
        }

        for gx in [-6, 6] {
            for gz in stride(from: -5, through: 5, by: 2) {
                addHouse(x: Float(gx) * spacing, z: Float(gz) * spacing)
            }
        }
        for gz in [-6, 6] {
            for gx in stride(from: -4, through: 4, by: 2) {
                addHouse(x: Float(gx) * spacing, z: Float(gz) * spacing)
            }
        }

        let corpseSpots = [
            SIMD3<Float>(6, 0, 60), SIMD3<Float>(-60, 0, 6),
            SIMD3<Float>(60, 0, -6), SIMD3<Float>(-6, 0, -60)
        ]
        let greenShirt = UIColor(red: 0.18, green: 0.62, blue: 0.28, alpha: 1)
        let bluePants = UIColor(red: 0.15, green: 0.28, blue: 0.75, alpha: 1)
        let yellowSkin = UIColor(red: 0.98, green: 0.82, blue: 0.25, alpha: 1)
        for spot in corpseSpots {
            let person = Person(slot: SCNVector3(spot.x, spot.y, spot.z),
                                shirt: greenShirt, pants: bluePants, skin: yellowSkin)
            scene.rootNode.addChildNode(person.node)
            person.die()
        }
    }

    private func addInteriorBlood(to house: SCNNode) {
        let marks: [(Float, Float, Float)] = [
            (0, 1.45, -1.22),
            (-1.28, 1.45, 0),
            (1.28, 1.45, 0.15),
            (-0.85, 1.3, 1.22)
        ]
        let yaws: [Float] = [0, Float.pi / 2, -Float.pi / 2, Float.pi]
        for (i, spot) in marks.enumerated() {
            let mark = Props.wallBlood()
            mark.position = SCNVector3(spot.0, spot.1, spot.2)
            mark.eulerAngles = SCNVector3(0, yaws[i], 0)
            house.addChildNode(mark)
        }
        let stain = Props.bloodStain(scale: 0.7)
        stain.position = SCNVector3(0.2, 0.08, -0.15)
        house.addChildNode(stain)
    }

    private func placeHouseBloodMarks() {
        for markOnSecret in 0..<4 {
            let mark = Props.wallBlood()
            let yaw = Float(markOnSecret) * Float.pi / 2
            let dist = secretHouseHalf - 0.28
            mark.position = SCNVector3(secretHousePos.x + sin(yaw) * dist,
                                       1.4,
                                       secretHousePos.z + cos(yaw) * dist)
            mark.eulerAngles = SCNVector3(0, yaw + Float.pi, 0)
            scene.rootNode.addChildNode(mark)
        }
    }

    private func placeStreetLamps() {
        let spots: [SIMD3<Float>] = [
            SIMD3<Float>(0, 0, 70), SIMD3<Float>(0, 0, 40), SIMD3<Float>(0, 0, 14),
            SIMD3<Float>(0, 0, -14), SIMD3<Float>(0, 0, -40), SIMD3<Float>(0, 0, -70),
            SIMD3<Float>(40, 0, 0), SIMD3<Float>(-40, 0, 0),
            SIMD3<Float>(70, 0, 0), SIMD3<Float>(-70, 0, 0)
        ]
        for spot in spots {
            scene.rootNode.addChildNode(Props.streetLamp(at: spot))
        }
    }

    private func placeBlood() {
        scene.rootNode.addChildNode(bloodRoot)
        let spots: [SIMD3<Float>] = [
            SIMD3<Float>(2, 0, 50), SIMD3<Float>(-3, 0, 35), SIMD3<Float>(4, 0, 18),
            SIMD3<Float>(-5, 0, 5), SIMD3<Float>(8, 0, -20), SIMD3<Float>(-6, 0, -35),
            SIMD3<Float>(12, 0, 8), SIMD3<Float>(-18, 0, 22), SIMD3<Float>(25, 0, -10),
            SIMD3<Float>(-30, 0, -5), SIMD3<Float>(0, 0, -50), SIMD3<Float>(15, 0, 40),
            SIMD3<Float>(-12, 0, 60), SIMD3<Float>(20, 0, -45), SIMD3<Float>(-22, 0, 12)
        ]
        for spot in spots {
            let stain = Props.bloodStain(scale: Float.random(in: 0.7...1.6))
            stain.simdPosition = spot
            bloodRoot.addChildNode(stain)
        }
    }

    // MARK: Roads

    func buildRoadsToEveryHouse() {
        guard !roadsBuilt else { return }
        roadsBuilt = true
        roadsRoot.childNodes.forEach { $0.removeFromParentNode() }

        // Roads from deposit house to every house.
        for house in housePositions {
            if abs(house.x - depositHouse.x) < 1 && abs(house.z - depositHouse.z) < 1 { continue }
            // Route via the cross streets (to deposit → axis → house) so roads look like streets.
            let mid = SIMD3<Float>(depositHouse.x, 0, house.z)
            roadsRoot.addChildNode(Props.road(from: depositHouse, to: mid))
            roadsRoot.addChildNode(Props.road(from: mid, to: house))
        }
    }

    func clearRoads() {
        roadsBuilt = false
        roadsRoot.childNodes.forEach { $0.removeFromParentNode() }
    }

    // MARK: Metal room

    private func buildMetalRoom() {
        // L-shaped mega hallway: 16 km along +X, then 8 km along +Z.
        metalRoomRoot.simdPosition = SIMD3<Float>(0, roomY, 0)
        metalRoomRoot.isHidden = true
        scene.rootNode.addChildNode(metalRoomRoot)

        let metal = UIColor(white: 0.35, alpha: 1)
        let dark = UIColor(white: 0.15, alpha: 1)
        let w = hallwayWidth

        func addCorridor(centerX: Float, centerZ: Float, lengthX: Float, lengthZ: Float) {
            let floor = SCNBox(width: CGFloat(lengthX), height: 0.4, length: CGFloat(lengthZ), chamferRadius: 0)
            let floorMat = SCNMaterial()
            floorMat.diffuse.contents = metal
            floorMat.metalness.contents = 0.9
            floorMat.emission.contents = UIColor(white: 0.05, alpha: 1)
            floor.materials = [floorMat]
            let floorNode = SCNNode(geometry: floor)
            floorNode.position = SCNVector3(centerX, 0, centerZ)
            metalRoomRoot.addChildNode(floorNode)

            let ceilNode = SCNNode(geometry: floor)
            ceilNode.position = SCNVector3(centerX, 5, centerZ)
            metalRoomRoot.addChildNode(ceilNode)

            let wallMat = SCNMaterial()
            wallMat.diffuse.contents = dark
            wallMat.metalness.contents = 0.7

            if lengthX >= lengthZ {
                // Corridor along X — side walls along Z edges
                for zSide: Float in [-1, 1] {
                    let wall = SCNBox(width: CGFloat(lengthX), height: 5, length: 0.4, chamferRadius: 0)
                    wall.materials = [wallMat]
                    let n = SCNNode(geometry: wall)
                    n.position = SCNVector3(centerX, 2.5, centerZ + zSide * (lengthZ * 0.5))
                    metalRoomRoot.addChildNode(n)
                }
            } else {
                // Corridor along Z — side walls along X edges
                for xSide: Float in [-1, 1] {
                    let wall = SCNBox(width: 0.4, height: 5, length: CGFloat(lengthZ), chamferRadius: 0)
                    wall.materials = [wallMat]
                    let n = SCNNode(geometry: wall)
                    n.position = SCNVector3(centerX + xSide * (lengthX * 0.5), 2.5, centerZ)
                    metalRoomRoot.addChildNode(n)
                }
            }
        }

        chaseBarriers = [crouchAt - 3.5, crouchAt + 3.5, cartCrouchAt + 6, cartCrouchAt + 22]
        for x in chaseBarriers {
            let barrier = Props.woodenBar()
            barrier.position = SCNVector3(x, 2.3, 0)
            metalRoomRoot.addChildNode(barrier)
        }

        // Main chase hall along +X, with a fork after the lava.
        addCorridor(centerX: chaseDoorAt * 0.5, centerZ: 0, lengthX: chaseDoorAt + 8, lengthZ: w)
        // Left dead end
        addCorridor(centerX: forkAt, centerZ: -8, lengthX: w, lengthZ: 16)
        // Right good path
        addCorridor(centerX: forkAt, centerZ: 8, lengthX: w, lengthZ: 16)
        addCorridor(centerX: forkAt + 10, centerZ: 14, lengthX: 20, lengthZ: w)
        addCorridor(centerX: forkAt + 20, centerZ: 7, lengthX: w, lengthZ: 14)

        // Straight hall after the fork is sealed — take the right path.
        let seal = SCNBox(width: 0.45, height: 5, length: CGFloat(w), chamferRadius: 0)
        let sealMat = SCNMaterial()
        sealMat.diffuse.contents = dark
        sealMat.metalness.contents = 0.7
        seal.materials = [sealMat]
        let sealNode = SCNNode(geometry: seal)
        sealNode.position = SCNVector3(forkAt + 3.2, 2.5, 0)
        metalRoomRoot.addChildNode(sealNode)

        let lava = Props.lavaPool(width: 3.4, length: w - 0.4)
        lava.position = SCNVector3(lavaAt, 0.14, 0)
        metalRoomRoot.addChildNode(lava)

        let hang = Props.woodenBar()
        hang.position = SCNVector3(hangBarAt, 3.4, 0)
        metalRoomRoot.addChildNode(hang)

        mineCartNode = Props.mineCart()
        mineCartNode.position = SCNVector3(cartStart, 0, 0)
        metalRoomRoot.addChildNode(mineCartNode)

        for x in stride(from: Float(12), through: chaseDoorAt, by: 16) {
            addBlueLight(at: SCNVector3(x, 4.4, 0))
        }

        let breakable = Props.metalDoor()
        metalDoorRoot = breakable.root
        metalDoorPanel = breakable.doorPanel
        metalDoorRoot.position = SCNVector3(chaseDoorAt, 0, 0)
        metalDoorRoot.eulerAngles = SCNVector3(0, -Float.pi / 2, 0)
        metalDoorPanel.position = SCNVector3(3.6, 2.4, 0) // open until you reach it
        metalRoomRoot.addChildNode(metalDoorRoot)
        metalDoorClosed = false
        metalDoorBroken = false

        exitMetalDoorRoot = metalDoorRoot
        exitMetalDoorPanel = metalDoorPanel
        gateClosed = false
    }

    func inChaseLava(_ point: SIMD3<Float>) -> Bool {
        abs(point.x - lavaAt) < 1.5 && abs(point.z) < hallwayWidth * 0.5
    }

    func closeChaseDoor(completion: (() -> Void)? = nil) {
        metalDoorClosed = true
        metalDoorPanel.runAction(SCNAction.move(to: SCNVector3(0, 2.4, 0), duration: 0.35)) {
            DispatchQueue.main.async { completion?() }
        }
    }

    private func addBlueLight(at pos: SCNVector3) {
        let bulb = SCNNode(geometry: SCNSphere(radius: 0.35))
        let bulbMat = SCNMaterial()
        bulbMat.diffuse.contents = UIColor(red: 0.3, green: 0.6, blue: 1.0, alpha: 1)
        bulbMat.emission.contents = UIColor(red: 0.2, green: 0.55, blue: 1.0, alpha: 1)
        bulb.geometry?.materials = [bulbMat]
        bulb.position = pos
        metalRoomRoot.addChildNode(bulb)

        let light = SCNNode()
        light.light = SCNLight()
        light.light?.type = .omni
        light.light?.color = UIColor(red: 0.35, green: 0.65, blue: 1.0, alpha: 1)
        light.light?.intensity = 900
        light.light?.attenuationEndDistance = 220
        light.position = pos
        metalRoomRoot.addChildNode(light)
        hallLights.append(light)
    }

    func enterMetalRoom() {
        inMetalRoom = true
        metalRoomRoot.isHidden = false
        holeNode.isHidden = true
        scene.fogStartDistance = 60
        scene.fogEndDistance = 450
        player.cameraNode.camera?.zFar = 900
    }

    func leaveMetalRoom() {
        inMetalRoom = false
        metalRoomRoot.isHidden = true
        holeNode.isHidden = false
        godRed.park()
        scene.fogStartDistance = 40
        scene.fogEndDistance = 280
        player.cameraNode.camera?.zFar = 2500
    }

    // MARK: Surface doors / hole

    private func placeHoleAndDoors() {
        holeNode.simdPosition = holeCenter
        scene.rootNode.addChildNode(holeNode)

        let escape = Props.choiceDoor(labelColor: UIColor(red: 0.2, green: 1.0, blue: 0.4, alpha: 1))
        escapeDoorRoot = escape.root
        escapeDoorPanel = escape.doorPanel
        escapeDoorRoot.simdPosition = escapeDoorPos
        escapeDoorRoot.eulerAngles = SCNVector3(0, Float.pi, 0)
        escapeDoorRoot.isHidden = true
        scene.rootNode.addChildNode(escapeDoorRoot)

        let monster = Props.choiceDoor(labelColor: UIColor(red: 1.0, green: 0.15, blue: 0.15, alpha: 1))
        monsterDoorRoot = monster.root
        monsterDoorPanel = monster.doorPanel
        monsterDoorRoot.simdPosition = monsterDoorPos
        monsterDoorRoot.eulerAngles = SCNVector3(0, Float.pi, 0)
        monsterDoorRoot.isHidden = true
        scene.rootNode.addChildNode(monsterDoorRoot)
    }

    func closeMetalGate(completion: (() -> Void)? = nil) {
        guard !gateClosed else {
            DispatchQueue.main.async { completion?() }
            return
        }
        gateClosed = true
        let close = SCNAction.move(to: SCNVector3(0, 2.4, 0), duration: 0.4)
        close.timingMode = .easeIn
        exitMetalDoorPanel.runAction(close) {
            DispatchQueue.main.async { completion?() }
        }
    }

    func resetMetalGate() {
        gateClosed = false
        exitMetalDoorPanel.removeAllActions()
        exitMetalDoorPanel.position = SCNVector3(3.6, 2.4, 0)
        exitMetalDoorPanel.isHidden = false
    }

    func breakMetalDoor(completion: (() -> Void)? = nil) {
        guard metalDoorClosed, !metalDoorBroken else {
            DispatchQueue.main.async { completion?() }
            return
        }
        metalDoorBroken = true
        metalDoorClosed = false
        let smash = SCNAction.group([
            SCNAction.moveBy(x: 2.5, y: 1.2, z: -3.5, duration: 0.35),
            SCNAction.rotateBy(x: 0.8, y: 1.2, z: 0.4, duration: 0.35)
        ])
        let drop = SCNAction.moveBy(x: 0, y: -3.5, z: 0, duration: 0.4)
        metalDoorPanel.runAction(SCNAction.sequence([smash, drop])) {
            DispatchQueue.main.async {
                self.metalDoorPanel.isHidden = true
                completion?()
            }
        }
    }

    func resetMetalDoor() {
        metalDoorClosed = false
        metalDoorBroken = false
        metalDoorPanel.isHidden = false
        metalDoorPanel.removeAllActions()
        metalDoorPanel.position = SCNVector3(3.6, 2.4, 0)
        metalDoorPanel.eulerAngles = SCNVector3Zero
        resetMetalGate()
        mineCartNode.position = SCNVector3(cartStart, 0, 0)
    }

    func showChoiceDoors(_ show: Bool) {
        escapeDoorRoot.isHidden = !show
        monsterDoorRoot.isHidden = !show
        choiceDoorsOpen = show
        if show {
            escapeDoorPanel.position = SCNVector3(3.6, 2.4, 0)
            monsterDoorPanel.position = SCNVector3(3.6, 2.4, 0)
        }
    }

    // MARK: Lockers outside houses

    private func placeLockers() {
        // One locker outside many houses (20 total).
        var count = 0
        for house in housePositions {
            guard count < 20 else { break }
            // Skip deposit house area a bit for clarity.
            let offset: Float = (count % 2 == 0) ? 3.6 : -3.6
            let locker = Props.locker()
            locker.position = SCNVector3(house.x + offset, 0, house.z + 3.2)
            locker.eulerAngles = SCNVector3(0, Float.pi, 0)
            scene.rootNode.addChildNode(locker)
            lockers.append(locker)
            count += 1
        }
    }

    func nearestLocker(to point: SIMD3<Float>, within radius: Float) -> SCNNode? {
        var best: SCNNode?
        var bestDist = radius
        let pools: [[SCNNode]] = [lockers, houseLockers]
        for pool in pools {
            for locker in pool where locker.isHidden == false {
                let world = locker.presentation.worldPosition
                let d = simd_length(SIMD2<Float>(world.x - point.x, world.z - point.z))
                if d < bestDist {
                    bestDist = d
                    best = locker
                }
            }
        }
        return best
    }

    // MARK: Metals

    private func placeMetals() {
        var placed = 0
        var attempts = 0
        while placed < 55 && attempts < 8000 {
            attempts += 1
            let x = Float.random(in: -72...72)
            let z = Float.random(in: -72...74)
            if blockedByHouse(x: x, z: z, margin: 2.0) { continue }
            if simd_length(SIMD2<Float>(x - spawn.x, z - spawn.z)) < 8 { continue }
            if simd_length(SIMD2<Float>(x, z)) < 5 { continue }
            let m = Props.metal()
            m.position = SCNVector3(x, 1.3, z)
            scene.rootNode.addChildNode(m)
            metals.append(m)
            placed += 1
        }
    }

    func restoreAllMetals() {
        metals.forEach { $0.isHidden = false }
    }

    // MARK: Portable levers + carry door + deposit

    private func makePortableLever() -> SCNNode {
        let made = Props.lever()
        made.beam.isHidden = false
        // Tint beam cyan so pickups are visible.
        return made.root
    }

    private func placePortableLevers() {
        for spot in portableLeverSpots {
            let lever = makePortableLever()
            lever.simdPosition = spot
            lever.isHidden = true
            scene.rootNode.addChildNode(lever)
            portableLevers.append(lever)
        }
    }

    private func placeFinalPortableLevers() {
        for spot in finalPortableLeverSpots {
            let lever = makePortableLever()
            lever.simdPosition = spot
            lever.isHidden = true
            scene.rootNode.addChildNode(lever)
            finalPortableLevers.append(lever)
        }
    }

    func showPortableLevers(_ show: Bool) {
        portableLevers.forEach { $0.isHidden = !show; if show { $0.opacity = 1 } }
    }

    func showFinalPortableLevers(_ show: Bool) {
        finalPortableLevers.forEach { $0.isHidden = !show; if show { $0.opacity = 1 } }
    }

    func restorePortableLevers() {
        for (i, lever) in portableLevers.enumerated() {
            lever.isHidden = false
            lever.opacity = 1
            lever.simdPosition = portableLeverSpots[i]
        }
        for (i, lever) in finalPortableLevers.enumerated() {
            lever.isHidden = true
            lever.opacity = 1
            lever.simdPosition = finalPortableLeverSpots[i]
        }
    }

    private func placeLeverCarrySetup() {
        let gate = Props.metalDoor()
        leverGateRoot = gate.root
        leverGateRoot.simdPosition = leverGatePos
        leverGateRoot.eulerAngles = SCNVector3(0, -Float.pi / 2, 0)
        gate.doorPanel.position = SCNVector3(3.6, 2.4, 0) // open passage
        leverGateRoot.isHidden = true
        scene.rootNode.addChildNode(leverGateRoot)

        // Deposit rack where carried levers are placed.
        let rack = SCNNode()
        let base = LegoBuilder.brick(width: 3.5, height: 0.4, length: 1.2,
                                     color: UIColor(white: 0.25, alpha: 1),
                                     emission: UIColor(white: 0.08, alpha: 1))
        base.position = SCNVector3(0, 0.2, 0)
        rack.addChildNode(base)
        for i in 0..<3 {
            let slot = LegoBuilder.brick(width: 0.35, height: 1.2, length: 0.35,
                                         color: UIColor(red: 0.2, green: 0.5, blue: 0.9, alpha: 1),
                                         emission: UIColor(red: 0.1, green: 0.25, blue: 0.5, alpha: 1))
            slot.position = SCNVector3(Float(i - 1) * 1.0, 1.0, 0)
            rack.addChildNode(slot)
        }
        let beam = Props.goalBeam(color: UIColor(red: 0.3, green: 0.7, blue: 1.0, alpha: 1))
        rack.addChildNode(beam)
        rack.simdPosition = leverDepositPos
        rack.isHidden = true
        leverDepositRoot = rack
        scene.rootNode.addChildNode(rack)
    }

    func showLeverCarrySetup(_ show: Bool) {
        leverGateRoot.isHidden = !show
        leverDepositRoot.isHidden = !show
    }

    private func placeElevatorInMetalHouse() {
        // Elevator shaft / secret door attached to the metal deposit house.
        let elev = Props.choiceDoor(labelColor: UIColor(red: 0.4, green: 0.8, blue: 1.0, alpha: 1))
        elevatorRoot = elev.root
        elevatorRoot.simdPosition = SIMD3<Float>(depositHouse.x, 0, depositHouse.z + 3.5)
        elevatorRoot.eulerAngles = SCNVector3(0, Float.pi, 0)
        elev.doorPanel.position = SCNVector3(0, 2.4, 0) // closed
        elevatorRoot.isHidden = true
        scene.rootNode.addChildNode(elevatorRoot)

        // Final deposit slots next to the elevator (for the last 2 levers).
        let slots = SCNNode()
        for i in 0..<2 {
            let slot = LegoBuilder.brick(width: 0.4, height: 1.3, length: 0.4,
                                         color: UIColor(red: 0.9, green: 0.75, blue: 0.2, alpha: 1),
                                         emission: UIColor(red: 0.5, green: 0.4, blue: 0.05, alpha: 1))
            slot.position = SCNVector3(Float(i) * 1.2 - 0.6, 0.7, -1.5)
            slots.addChildNode(slot)
        }
        slots.simdPosition = SIMD3<Float>(depositHouse.x, 0, depositHouse.z + 3.5)
        slots.isHidden = true
        finalDepositSlots = slots
        scene.rootNode.addChildNode(slots)
    }

    func showElevator(_ show: Bool) {
        elevatorRoot.isHidden = !show
        finalDepositSlots?.isHidden = !show
        if show {
            elevatorOpen = false
            if let panel = elevatorRoot.childNodes.first(where: { $0.geometry is SCNBox && ($0.geometry as? SCNBox)?.width ?? 0 > 2 }) {
                panel.position = SCNVector3(0, 2.4, 0)
            }
            // Reset elevator door panel (second child structure from Props.metalDoor).
            elevatorRoot.enumerateChildNodes { node, _ in
                if let box = node.geometry as? SCNBox, abs(box.width - 3.2) < 0.01 {
                    node.position = SCNVector3(0, 2.4, 0)
                }
            }
        }
    }

    func openElevator() {
        elevatorOpen = true
        elevatorRoot.enumerateChildNodes { node, _ in
            if let box = node.geometry as? SCNBox, abs(box.width - 3.2) < 0.01 {
                node.runAction(SCNAction.move(to: SCNVector3(3.6, 2.4, 0), duration: 0.55))
            }
        }
    }

    var elevatorPos: SIMD3<Float> {
        SIMD3<Float>(depositHouse.x, 0, depositHouse.z + 3.5)
    }

    var finalDepositPos: SIMD3<Float> {
        SIMD3<Float>(depositHouse.x, 0, depositHouse.z + 2.0)
    }

    // MARK: Secret blue house, hole code, flashlight

    private func buildSecretBlueHouse() {
        secretHouseRoot.simdPosition = secretHousePos
        scene.rootNode.addChildNode(secretHouseRoot)

        let blue = UIColor(red: 0.12, green: 0.22, blue: 0.55, alpha: 1)
        let wallH: Float = 3.8
        let half = secretHouseHalf

        let floor = SCNBox(width: CGFloat(half * 2), height: 0.12, length: CGFloat(half * 2), chamferRadius: 0)
        let floorMat = SCNMaterial()
        floorMat.diffuse.contents = UIColor(white: 0.16, alpha: 1)
        floor.materials = [floorMat]
        let floorNode = SCNNode(geometry: floor)
        floorNode.position = SCNVector3(0, 0.06, 0)
        secretHouseRoot.addChildNode(floorNode)

        func wall(x: Float, z: Float, w: Float, l: Float) {
            let box = SCNBox(width: CGFloat(w), height: CGFloat(wallH), length: CGFloat(l), chamferRadius: 0)
            let mat = SCNMaterial()
            mat.diffuse.contents = blue
            box.materials = [mat]
            let n = SCNNode(geometry: box)
            n.position = SCNVector3(x, wallH * 0.5, z)
            secretHouseRoot.addChildNode(n)
        }
        wall(x: 0, z: -half, w: half * 2, l: 0.25)
        wall(x: 0, z: half, w: half * 2, l: 0.25)
        wall(x: half, z: 0, w: 0.25, l: half * 2)
        wall(x: -half, z: 0, w: 0.25, l: half * 2)

        let roof = SCNNode(geometry: SCNPyramid(width: CGFloat(half * 2 + 0.4), height: 1.6, length: CGFloat(half * 2 + 0.4)))
        let roofMat = SCNMaterial()
        roofMat.diffuse.contents = UIColor(red: 0.08, green: 0.1, blue: 0.18, alpha: 1)
        roof.geometry?.materials = [roofMat]
        roof.position = SCNVector3(0, wallH + 0.8, 0)
        secretHouseRoot.addChildNode(roof)

        let warning = Props.wallText(L10n.tr("wall.dont_enter"))
        warning.position = SCNVector3(-half - 0.14, 1.7, 0)
        warning.eulerAngles = SCNVector3(0, -Float.pi / 2, 0)
        secretHouseRoot.addChildNode(warning)
        warningNode = warning

        let made = Props.chainedSkeleton()
        made.root.position = SCNVector3(0.4, 0, -0.4)
        secretHouseRoot.addChildNode(made.root)
        flashlightNode = made.flashlight

        let table = Props.table()
        table.position = SCNVector3(1.55, 0, 1.35)
        secretHouseRoot.addChildNode(table)

        tapeNode = Props.vhsTape()
        tapeNode.position = SCNVector3(1.15, 0.88, 1.35)
        secretHouseRoot.addChildNode(tapeNode)

        tvNode = Props.greenTV()
        tvNode.position = SCNVector3(1.9, 0.82, 1.28)
        tvNode.eulerAngles = SCNVector3(0, Float.pi, 0)
        secretHouseRoot.addChildNode(tvNode)

        let circle = Props.bloodCircle(radius: 1.5)
        circle.position = SCNVector3(0.2, 0.04, 0.3)
        secretHouseRoot.addChildNode(circle)

        let dim = SCNNode()
        dim.light = SCNLight()
        dim.light?.type = .omni
        dim.light?.intensity = 420
        dim.light?.color = UIColor(red: 0.4, green: 0.1, blue: 0.1, alpha: 1)
        dim.position = SCNVector3(0, 2.4, 0)
        secretHouseRoot.addChildNode(dim)
    }

    func nearSecretWall(_ point: SIMD3<Float>) -> Bool {
        let wallX = secretHousePos.x - secretHouseHalf
        return abs(point.x - wallX) < 0.85 && abs(point.z - secretHousePos.z) < 1.6
    }

    func isInsideSecretHouse(_ point: SIMD3<Float>) -> Bool {
        secretHouseInside &&
        abs(point.x - secretHousePos.x) < secretHouseHalf + 0.2 &&
        abs(point.z - secretHousePos.z) < secretHouseHalf + 0.2
    }

    private func secretHouseBlocks(x: Float, z: Float) -> Bool {
        let half = secretHouseHalf - 0.35
        return abs(x - secretHousePos.x) > half || abs(z - secretHousePos.z) > half
    }

    func enterSecretHouse() {
        secretHouseInside = true
        // Face the wall you just passed through.
        player.place(at: SIMD3<Float>(secretHousePos.x - secretHouseHalf + 1.1, 0, secretHousePos.z),
                     yaw: Float.pi / 2)
    }

    func leaveSecretHouse() {
        secretHouseInside = false
        player.place(at: SIMD3<Float>(secretHousePos.x - secretHouseHalf - 1.3, 0, secretHousePos.z),
                     yaw: Float.pi / 2)
    }

    func leaveSecretHouseIfNeeded() {
        if secretHouseInside && !isInsideSecretHouse(player.position) {
            secretHouseInside = false
        }
    }

    func tryTakeFlashlight(at point: SIMD3<Float>) -> Bool {
        guard secretHouseInside, !flashlightTaken else { return false }
        if distanceXZ(point, flashlightNode.worldPosition) < 3 {
            giveFlashlight()
            return true
        }
        return false
    }

    func giveFlashlight() {
        flashlightTaken = true
        flashlightNode.isHidden = true
    }

    func tryTakeTape(at point: SIMD3<Float>) -> Bool {
        guard secretHouseInside, !tapeTaken else { return false }
        if distanceXZ(point, tapeNode.worldPosition) < 2.6 {
            giveTape()
            return true
        }
        return false
    }

    /// Nearest secret-house action: flashlight, VHS tape, or the green TV.
    func nearestSecretAction(at point: SIMD3<Float>) -> String? {
        guard secretHouseInside else { return nil }
        var best: String?
        var bestD = Float.greatestFiniteMagnitude
        if !flashlightTaken {
            let d = distanceXZ(point, flashlightNode.worldPosition)
            if d < 3 && d < bestD { best = "flashlight"; bestD = d }
        }
        if !tapeTaken {
            let d = distanceXZ(point, tapeNode.worldPosition)
            if d < 2.6 && d < bestD { best = "tape"; bestD = d }
        }
        let tvD = distanceXZ(point, tvNode.worldPosition)
        if tvD < 2.8 && tvD < bestD { best = "tv"; bestD = tvD }
        return best
    }

    /// Take whichever leftover pickup is closer, so the tape and flashlight do not steal each other's tap.
    func tryTakeNearestPickup(at point: SIMD3<Float>) -> String? {
        switch nearestSecretAction(at: point) {
        case "flashlight":
            giveFlashlight()
            return "flashlight"
        case "tape":
            giveTape()
            return "tape"
        default:
            return nil
        }
    }

    private func distanceXZ(_ a: SIMD3<Float>, _ b: SCNVector3) -> Float {
        simd_length(SIMD2<Float>(a.x - b.x, a.z - b.z))
    }

    func giveTape() {
        tapeTaken = true
        tapeNode.isHidden = true
    }

    func nearTV(at point: SIMD3<Float>) -> Bool {
        guard secretHouseInside else { return false }
        return distanceXZ(point, tvNode.worldPosition) < 2.8
    }

    func refreshLocalizedProps() {
        let next = Props.wallText(L10n.tr("wall.dont_enter"))
        next.position = warningNode.position
        next.eulerAngles = warningNode.eulerAngles
        warningNode.removeFromParentNode()
        secretHouseRoot.addChildNode(next)
        warningNode = next
    }

    /// Dark levels are dim. The picked-up flashlight lights them back up.
    func setDarkLevel(_ dark: Bool) {
        let lit = dark && flashlightTaken
        ambientLight.light?.intensity = dark ? (lit ? 420 : 70) : 240
        moonLight.light?.intensity = dark ? (lit ? 300 : 90) : 420
        for hall in hallLights {
            hall.light?.intensity = lit ? 500 : 160
            hall.light?.attenuationEndDistance = lit ? 40 : 14
        }
        player.setFlashlightMode(dark: dark, powered: lit)
        if dark {
            scene.fogStartDistance = lit ? 50 : 8
            scene.fogEndDistance = lit ? 220 : 40
        } else if !inMetalRoom {
            scene.fogStartDistance = 40
            scene.fogEndDistance = 280
        }
    }

    private func placeHoleCodePads() {
        scene.rootNode.addChildNode(holePadRoot)
        let colors: [(String, UIColor)] = [
            ("red", UIColor(red: 0.85, green: 0.1, blue: 0.1, alpha: 1)),
            ("orange", UIColor(red: 1.0, green: 0.5, blue: 0.1, alpha: 1)),
            ("yellow", UIColor(red: 0.95, green: 0.85, blue: 0.15, alpha: 1)),
            ("green", UIColor(red: 0.15, green: 0.7, blue: 0.25, alpha: 1)),
            ("blue", UIColor(red: 0.15, green: 0.35, blue: 0.9, alpha: 1)),
            ("violet", UIColor(red: 0.55, green: 0.2, blue: 0.8, alpha: 1)),
            ("black", UIColor(white: 0.08, alpha: 1)),
            ("grey", UIColor(white: 0.5, alpha: 1)),
            ("brown", UIColor(red: 0.45, green: 0.28, blue: 0.12, alpha: 1))
        ]
        holePads.removeAll()
        for (i, item) in colors.enumerated() {
            let pad = Props.colorPad(color: item.1, name: "pad-\(item.0)")
            let angle = Float(i) / Float(colors.count) * Float.pi * 2
            pad.position = SCNVector3(holeCenter.x + cos(angle) * 5.2, 0.12, holeCenter.z + sin(angle) * 5.2)
            holePadRoot.addChildNode(pad)
            holePads.append((item.0, pad, item.0))
        }
        littleTrainNode = Props.littleTrain()
        littleTrainNode.position = SCNVector3(holeCenter.x + 8, 0, holeCenter.z + 6)
        littleTrainNode.isHidden = true
        scene.rootNode.addChildNode(littleTrainNode)
    }

    func nearestHolePad(to point: SIMD3<Float>) -> String? {
        var best: String?
        var bestD: Float = 1.5
        for pad in holePads {
            let p = pad.node.presentation.worldPosition
            let d = simd_length(SIMD2<Float>(point.x - p.x, point.z - p.z))
            if d < bestD {
                bestD = d
                best = pad.colorKey
            }
        }
        return best
    }

    func unlockHoleWithTrain() {
        holeCodeUnlocked = true
        littleTrainNode.isHidden = false
    }

    func resetHoleCode() {
        holeCodeUnlocked = false
        littleTrainNode.isHidden = true
        littleTrainNode.position = SCNVector3(holeCenter.x + 8, 0, holeCenter.z + 6)
        flashlightTaken = false
        flashlightNode.isHidden = false
        tapeTaken = false
        tapeNode.isHidden = false
        secretHouseInside = false
        setDarkLevel(false)
    }

    // MARK: Collision

    private func blockedByHouse(x: Float, z: Float, margin: Float) -> Bool {
        for rect in houseRects {
            let reach = max(rect.halfW, rect.halfL) + margin
            if abs(x - rect.cx) < reach && abs(z - rect.cz) < reach {
                return true
            }
        }
        if abs(x - secretHousePos.x) < secretHouseHalf + margin &&
            abs(z - secretHousePos.z) < secretHouseHalf + margin {
            return true
        }
        return false
    }

    private func localHousePoint(x: Float, z: Float,
                                 rect: (cx: Float, cz: Float, halfW: Float, halfL: Float, yaw: Float)) -> (Float, Float) {
        let dx = x - rect.cx
        let dz = z - rect.cz
        let c = cos(rect.yaw)
        let s = sin(rect.yaw)
        return (dx * c - dz * s, dx * s + dz * c)
    }

    /// Hollow houses: walls block, the door and interior stay open.
    private func houseWallBlocks(x: Float, z: Float) -> Bool {
        for rect in houseRects {
            let (lx, lz) = localHousePoint(x: x, z: z, rect: rect)
            let inOuter = abs(lx) <= rect.halfW + 0.12 && abs(lz) <= rect.halfL + 0.12
            guard inOuter else { continue }
            let inDoor = abs(lx) < 0.52 && lz > rect.halfL - 0.45 && lz < rect.halfL + 0.7
            let inRoom = abs(lx) < rect.halfW - 0.22 && abs(lz) < rect.halfL - 0.22
            if !(inDoor || inRoom) { return true }
        }
        return false
    }

    /// Deposit house: player can walk into the doorway area.
    func nearDepositHouse(_ point: SIMD3<Float>) -> Bool {
        simd_length(SIMD2<Float>(point.x - depositHouse.x, point.z - depositHouse.z)) < 4.5
    }

    func isBlocked(x: Float, z: Float) -> Bool {
        if inMetalRoom {
            let half = hallwayWidth * 0.5 - 0.4
            let inMain = x >= 0.2 && x <= chaseDoorAt + 3 && abs(z) <= half
            let inLeftDead = abs(x - forkAt) <= half && z <= -half && z >= -15
            let inRight = abs(x - forkAt) <= half && z >= half && z <= 15
            let inRightRun = x >= forkAt - half && x <= forkAt + 20 && abs(z - 14) <= half
            let inRightBack = abs(x - (forkAt + 20)) <= half && z >= -half && z <= 14 + half
            if !(inMain || inLeftDead || inRight || inRightRun || inRightBack) { return true }
            // After the fork the straight hall is a wall — the right path is the way through.
            if x > forkAt + 2.6 && x < forkAt + 18.5 && abs(z) <= half { return true }
            if metalDoorClosed {
                if abs(x - chaseDoorAt) < 1.0 && abs(z) < half + 0.2 { return true }
            }
            return false
        }

        let inVillage = endAreaActive == .none && giantHouseRoot?.isHidden != false
        if inVillage {
            if secretHouseInside {
                return secretHouseBlocks(x: x, z: z)
            }
            if nearSecretWall(SIMD3<Float>(x, 0, z)) {
                return false
            }
            if abs(x - secretHousePos.x) < secretHouseHalf &&
                abs(z - secretHousePos.z) < secretHouseHalf {
                return true
            }
        }

        if endAreaActive == .zigzag {
            for w in zigzagWalls {
                if abs(x - w.cx) < w.hw && abs(z - w.cz) < w.hd { return true }
            }
            // Collapsed low passages — must crouch to enter.
            if !player.isCrouching {
                for c in crouchZones {
                    if abs(x - c.cx) < c.hw && abs(z - c.cz) < c.hd { return true }
                }
            }
            return false
        }

        if endAreaActive == .cave || endAreaActive == .boss {
            // Soft bounds for cave/boss areas
            if endAreaActive == .cave {
                if abs(x - caveOrigin.x) > 35 || z > caveOrigin.z + 5 || z < caveOrigin.z - 230 {
                    return true
                }
            }
            if endAreaActive == .boss {
                let d = bossArenaOrigin.z - z
                let offset = abs(x - bossArenaOrigin.x)
                let roomStart = bossStep * 5 - 4
                let half: Float = d > roomStart ? 4.2 : bossHalfWidth - 0.5
                if offset > half || d < -12 || d > bossGateLimit { return true }
            }
            return false
        }

        // Giant house interior uses its own maze walls (much larger bounds).
        if giantHouseRoot?.isHidden == false {
            let o = giantHouseOrigin
            let half = giantHouseSize * 0.5
            if abs(x - o.x) > half - 1 || abs(z - o.z) > half - 1 { return true }
            if !lockedDoorOpen {
                let door = SIMD3<Float>(o.x - 80, 0, o.z - 120)
                if abs(x - door.x) < 1.4 && abs(z - door.z) < 1.6 { return true }
            }
            for wall in houseWallRects {
                if abs(x - (o.x + wall.cx)) < wall.hw + 0.6 &&
                    abs(z - (o.z + wall.cz)) < wall.hd + 0.6 {
                    return true
                }
            }
            return false
        }

        if x < -bound || x > bound || z > bound || z < -bound - 6 { return true }
        if elevatorRoot.isHidden == false && !elevatorOpen {
            let e = elevatorPos
            if abs(x - e.x) < 1.2 && abs(z - e.z) < 1.5 { return true }
        }
        if nearDepositHouse(SIMD3<Float>(x, 0, z)) { return false }
        if abs(x - secretHousePos.x) < secretHouseHalf + 0.4 &&
            abs(z - secretHousePos.z) < secretHouseHalf + 0.4 {
            return false
        }
        return houseWallBlocks(x: x, z: z)
    }

    /// Deadly pit under the player? (disabled while monsters are hunting / forced off)
    func hazardHole(at point: SIMD3<Float>) -> Bool {
        guard holesEnabled, !forceNoHoles else { return false }
        for hole in hazardHoles {
            if simd_length(SIMD2<Float>(point.x - hole.x, point.z - hole.z)) < 1.6 {
                return true
            }
        }
        return false
    }

    private func placeHazardHoles() {
        scene.rootNode.addChildNode(hazardRoot)
        let spots: [SIMD3<Float>] = [
            SIMD3<Float>(12, 0, 55), SIMD3<Float>(-25, 0, 30), SIMD3<Float>(30, 0, 10),
            SIMD3<Float>(-35, 0, -15), SIMD3<Float>(18, 0, -30), SIMD3<Float>(-10, 0, -55),
            SIMD3<Float>(45, 0, -40), SIMD3<Float>(-45, 0, 5)
        ]
        hazardHoles = spots
        for spot in spots {
            let hole = Props.hole()
            hole.simdPosition = spot
            hole.scale = SCNVector3(0.55, 0.55, 0.55)
            hazardRoot.addChildNode(hole)
        }
    }

    func setHazardHolesVisible(_ visible: Bool) {
        let show = visible && !forceNoHoles
        hazardRoot.isHidden = !show
        holesEnabled = show
    }

    // MARK: Giant house (1000 × 1000) + little metal room, maze walls, 10 lockers

    private func buildGiantHouse() {
        let size = giantHouseSize
        let wallH = min(giantHouseHeight, 80) // playable wall height; ceiling scare uses height cue
        let root = SCNNode()
        root.simdPosition = giantHouseOrigin
        houseWallRects.removeAll()

        let wallMat = SCNMaterial()
        wallMat.diffuse.contents = UIColor(white: 0.28, alpha: 1)
        wallMat.metalness.contents = 0.85
        wallMat.emission.contents = UIColor(white: 0.04, alpha: 1)

        let floor = SCNBox(width: CGFloat(size), height: 0.5, length: CGFloat(size), chamferRadius: 0)
        floor.materials = [wallMat]
        let floorNode = SCNNode(geometry: floor)
        floorNode.position = SCNVector3(0, 0.1, 0)
        root.addChildNode(floorNode)

        // Outer shell
        for (dx, dz, w, l) in [
            (Float(0), -size / 2, size, Float(2)),
            (Float(0), size / 2, size, Float(2)),
            (-size / 2, Float(0), Float(2), size),
            (size / 2, Float(0), Float(2), size)
        ] as [(Float, Float, Float, Float)] {
            let box = SCNBox(width: CGFloat(w), height: CGFloat(wallH), length: CGFloat(l), chamferRadius: 0)
            box.materials = [wallMat]
            let n = SCNNode(geometry: box)
            n.position = SCNVector3(dx, wallH * 0.5, dz)
            root.addChildNode(n)
        }

        // Lots of maze walls
        let maze: [(Float, Float, Float, Float)] = [
            (-200, -150, 180, 2), (100, -200, 2, 220), (250, 50, 200, 2),
            (-300, 200, 2, 260), (0, 300, 280, 2), (350, -100, 2, 180),
            (-100, 80, 140, 2), (180, 180, 2, 160), (-250, -50, 2, 200),
            (50, -320, 240, 2), (-380, -250, 160, 2), (300, 280, 2, 200),
            (-50, 400, 200, 2), (120, -50, 2, 140), (-180, 250, 160, 2),
            (400, 0, 2, 300), (-400, 100, 2, 240), (0, -400, 300, 2),
            (220, 400, 180, 2), (-320, 350, 140, 2)
        ]
        for (cx, cz, w, d) in maze {
            let box = SCNBox(width: CGFloat(w), height: 8, length: CGFloat(d), chamferRadius: 0)
            box.materials = [wallMat]
            let n = SCNNode(geometry: box)
            n.position = SCNVector3(cx, 4, cz)
            root.addChildNode(n)
            houseWallRects.append((cx, cz, w * 0.5, d * 0.5))
        }

        // --- Little metal room (escape door lives here) ---
        let littleMat = SCNMaterial()
        littleMat.diffuse.contents = UIColor(white: 0.4, alpha: 1)
        littleMat.metalness.contents = 0.95
        littleMat.emission.contents = UIColor(white: 0.08, alpha: 1)
        for (dx, dz, w, l) in [
            (Float(0), Float(-10), Float(16), Float(0.5)),
            (Float(-8), Float(-4), Float(0.5), Float(12)),
            (Float(8), Float(-4), Float(0.5), Float(12)),
            (Float(0), Float(2), Float(16), Float(0.5))
        ] as [(Float, Float, Float, Float)] {
            let box = SCNBox(width: CGFloat(w), height: 5, length: CGFloat(l), chamferRadius: 0)
            box.materials = [littleMat]
            let n = SCNNode(geometry: box)
            n.position = SCNVector3(dx, 2.5, dz)
            root.addChildNode(n)
            houseWallRects.append((dx, dz, w * 0.5, l * 0.5))
        }
        // Opening on +Z side of little room (entrance from house)
        houseWallRects.removeAll { abs($0.cx) < 0.1 && abs($0.cz - 2) < 0.1 }

        let escape = Props.metalDoor()
        houseEscapeDoor = escape.root
        houseEscapeDoor.position = SCNVector3(0, 0, -10)
        escape.doorPanel.position = SCNVector3(3.6, 2.4, 0)
        root.addChildNode(houseEscapeDoor)

        // --- Locked room (needs key) ---
        let roomX: Float = -80
        let roomZ: Float = -120
        for (dx, dz, w, l) in [
            (roomX, roomZ - 6, Float(14), Float(0.5)),
            (roomX, roomZ + 6, Float(14), Float(0.5)),
            (roomX - 7, roomZ, Float(0.5), Float(12)),
            (roomX + 7, roomZ - 3.5, Float(0.5), Float(5)),
            (roomX + 7, roomZ + 3.5, Float(0.5), Float(5))
        ] as [(Float, Float, Float, Float)] {
            let box = SCNBox(width: CGFloat(w), height: 5, length: CGFloat(l), chamferRadius: 0)
            box.materials = [wallMat]
            let n = SCNNode(geometry: box)
            n.position = SCNVector3(dx, 2.5, dz)
            root.addChildNode(n)
            houseWallRects.append((dx, dz, w * 0.5, l * 0.5))
        }
        let door = Props.metalDoor()
        lockedRoomDoor = door.root
        lockedRoomDoor.position = SCNVector3(roomX + 7, 0, roomZ)
        lockedRoomDoor.eulerAngles = SCNVector3(0, -Float.pi / 2, 0)
        door.doorPanel.position = SCNVector3(0, 2.4, 0)
        root.addChildNode(lockedRoomDoor)

        lockedRoomLever = makePortableLever()
        lockedRoomLever.position = SCNVector3(roomX, 0, roomZ)
        root.addChildNode(lockedRoomLever)

        let key = LegoBuilder.brick(width: 0.5, height: 0.2, length: 1.0,
                                    color: UIColor(red: 1, green: 0.85, blue: 0.2, alpha: 1),
                                    emission: UIColor(red: 0.6, green: 0.5, blue: 0.05, alpha: 1))
        keyNode = key
        keyNode.position = SCNVector3(roomX + 30, 1.0, roomZ + 20)
        keyNode.runAction(SCNAction.repeatForever(SCNAction.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 2)))
        root.addChildNode(keyNode)

        // --- Tunnel lever ---
        let tunnel = SCNBox(width: 5, height: 3.5, length: 40, chamferRadius: 0)
        let tunnelMat = SCNMaterial()
        tunnelMat.diffuse.contents = UIColor(white: 0.18, alpha: 1)
        tunnel.materials = [tunnelMat]
        let tunnelNode = SCNNode(geometry: tunnel)
        tunnelNode.position = SCNVector3(200, 1.7, 100)
        root.addChildNode(tunnelNode)
        tunnelLever = makePortableLever()
        tunnelLever.position = SCNVector3(200, 0, 115)
        root.addChildNode(tunnelLever)

        // --- Underwater lever ---
        let pool = SCNBox(width: 22, height: 3, length: 22, chamferRadius: 0)
        let waterMat = SCNMaterial()
        waterMat.diffuse.contents = UIColor(red: 0.1, green: 0.35, blue: 0.7, alpha: 0.45)
        waterMat.transparency = 0.55
        waterMat.isDoubleSided = true
        pool.materials = [waterMat]
        let poolNode = SCNNode(geometry: pool)
        poolNode.position = SCNVector3(-220, 0.9, 180)
        root.addChildNode(poolNode)
        waterLever = makePortableLever()
        waterLever.position = SCNVector3(-220, -0.2, 180)
        root.addChildNode(waterLever)

        // 10 lockers to hide from Sonnelves
        houseLockers.removeAll()
        let lockerSpots: [SIMD3<Float>] = [
            SIMD3(30, 0, -20), SIMD3(-40, 0, 40), SIMD3(90, 0, 60),
            SIMD3(-120, 0, -40), SIMD3(150, 0, -80), SIMD3(-60, 0, 140),
            SIMD3(70, 0, 200), SIMD3(-200, 0, 40), SIMD3(250, 0, -40),
            SIMD3(20, 0, -150)
        ]
        for spot in lockerSpots {
            let locker = Props.locker()
            locker.position = SCNVector3(spot.x, 0, spot.z)
            root.addChildNode(locker)
            houseLockers.append(locker)
        }

        root.isHidden = true
        root.name = "giantHouse"
        scene.rootNode.addChildNode(root)
    }

    private var giantHouseRoot: SCNNode? {
        scene.rootNode.childNode(withName: "giantHouse", recursively: false)
    }

    func showGiantHouse(_ show: Bool) {
        giantHouseRoot?.isHidden = !show
        forceNoHoles = show
        setHazardHolesVisible(!show)
        if show {
            hasKey = false
            lockedDoorOpen = false
            keyNode.isHidden = false
            lockedRoomLever.isHidden = false
            tunnelLever.isHidden = false
            waterLever.isHidden = false
            lockedRoomDoor.enumerateChildNodes { node, _ in
                if let box = node.geometry as? SCNBox, abs(box.width - 3.2) < 0.01 {
                    node.position = SCNVector3(0, 2.4, 0)
                }
            }
        }
    }

    func tryPickupKey(at point: SIMD3<Float>) -> Bool {
        guard !hasKey, !keyNode.isHidden else { return false }
        let keyWorld = keyNode.presentation.worldPosition
        if simd_length(SIMD2<Float>(point.x - keyWorld.x, point.z - keyWorld.z)) < 2.5 {
            hasKey = true
            keyNode.isHidden = true
            return true
        }
        return false
    }

    func tryUnlockDoor(at point: SIMD3<Float>) -> Bool {
        guard hasKey, !lockedDoorOpen else { return false }
        let door = SIMD3<Float>(giantHouseOrigin.x - 80 + 7, 0, giantHouseOrigin.z - 120)
        if simd_length(SIMD2<Float>(point.x - door.x, point.z - door.z)) < 4 {
            lockedDoorOpen = true
            lockedRoomDoor.enumerateChildNodes { node, _ in
                if let box = node.geometry as? SCNBox, abs(box.width - 3.2) < 0.01 {
                    node.runAction(SCNAction.move(to: SCNVector3(3.6, 2.4, 0), duration: 0.4))
                }
            }
            return true
        }
        return false
    }

    func isInWater(at point: SIMD3<Float>) -> Bool {
        let pool = SIMD3<Float>(giantHouseOrigin.x - 220, 0, giantHouseOrigin.z + 180)
        return abs(point.x - pool.x) < 11 && abs(point.z - pool.z) < 11
    }

    func nearHouseEscape(_ point: SIMD3<Float>) -> Bool {
        simd_length(SIMD2<Float>(point.x - houseEscapePos.x, point.z - houseEscapePos.z)) < 3.5
    }

    func respawnPlayer() {
        leaveMetalRoom()
        showEndArea(.none)
        secretHouseInside = false
        player.place(at: spawn, yaw: spawnYaw)
        player.setHidden(false)
    }

    // MARK: - End-game: zigzag house, Glytcher cave, boss arena

    private func buildZigzagHouse() {
        zigzagRoot.name = "zigzagHouse"
        zigzagRoot.isHidden = true
        zigzagRoot.simdPosition = zigzagOrigin
        scene.rootNode.addChildNode(zigzagRoot)
        zigzagWalls.removeAll()
        crouchZones.removeAll()
        glitchZones.removeAll()

        let wallMat = SCNMaterial()
        wallMat.diffuse.contents = UIColor(red: 0.35, green: 0.28, blue: 0.2, alpha: 1)
        wallMat.emission.contents = UIColor(white: 0.04, alpha: 1)

        // Floor strip
        let floor = SCNBox(width: 80, height: 0.4, length: 200, chamferRadius: 0)
        floor.materials = [wallMat]
        let floorNode = SCNNode(geometry: floor)
        floorNode.position = SCNVector3(0, 0.1, -90)
        zigzagRoot.addChildNode(floorNode)

        // Build 10 alternating L/R corridors: L R L R L R L R L R
        // Odd turns (1,3,5,7,9) = left; even = right.
        // Crouch: 2nd left (turn 3) and 4th right (turn 8)
        // Jump/glitch: 3rd left (turn 5) and 3rd right (turn 6)
        var x: Float = 0
        var z: Float = -5
        let segLen: Float = 16
        let hallW: Float = 4.5

        func addWallBox(cx: Float, cz: Float, w: Float, d: Float, h: Float = 5) {
            let box = SCNBox(width: CGFloat(w), height: CGFloat(h), length: CGFloat(d), chamferRadius: 0)
            box.materials = [wallMat]
            let n = SCNNode(geometry: box)
            n.position = SCNVector3(cx, h * 0.5, cz)
            zigzagRoot.addChildNode(n)
            zigzagWalls.append((zigzagOrigin.x + cx, zigzagOrigin.z + cz, w * 0.5, d * 0.5))
        }

        // Outer shell sides will be per-segment
        for i in 0..<10 {
            let turnIndex = i + 1 // 1...10
            let isLeft = turnIndex % 2 == 1
            // Move forward in current facing before each turn corridor
            // Pattern: start going -Z (deeper into house), then alternate lateral
            let dx: Float = isLeft ? -segLen : segLen
            let nextX = x + dx
            let nextZ = z - segLen * 0.35

            // Corridor along X for the turn
            let midX = (x + nextX) * 0.5
            let midZ = (z + nextZ) * 0.5
            // Side walls of corridor
            addWallBox(cx: midX, cz: midZ - hallW * 0.5, w: abs(dx) + 2, d: 0.5)
            addWallBox(cx: midX, cz: midZ + hallW * 0.5, w: abs(dx) + 2, d: 0.5)

            // Connecting north stub
            addWallBox(cx: nextX - hallW * 0.5, cz: nextZ - 4, w: 0.5, d: 10)
            addWallBox(cx: nextX + hallW * 0.5, cz: nextZ - 4, w: 0.5, d: 10)

            if turnIndex == 3 || turnIndex == 8 {
                // Collapsed low ceiling — crouch
                addWallBox(cx: midX, cz: midZ, w: abs(dx) * 0.6, d: hallW * 0.8, h: 1.15)
                crouchZones.append((zigzagOrigin.x + midX, zigzagOrigin.z + midZ,
                                    abs(dx) * 0.35, hallW * 0.45))
                // Debris look
                let debris = LegoBuilder.brick(width: 2, height: 0.4, length: 2,
                                               color: UIColor(white: 0.25, alpha: 1),
                                               emission: UIColor(white: 0.05, alpha: 1))
                debris.position = SCNVector3(midX, 0.4, midZ)
                zigzagRoot.addChildNode(debris)
            }

            if turnIndex == 5 || turnIndex == 6 {
                // Glitch particles on the floor
                glitchZones.append((zigzagOrigin.x + midX, zigzagOrigin.z + midZ,
                                    abs(dx) * 0.4, hallW * 0.4))
                for _ in 0..<8 {
                    let p = SCNNode(geometry: SCNBox(width: 0.35, height: 0.15, length: 0.35, chamferRadius: 0))
                    let mat = SCNMaterial()
                    mat.diffuse.contents = UIColor(red: 0.4, green: 1, blue: 0.3, alpha: 1)
                    mat.emission.contents = UIColor(red: 0.3, green: 1, blue: 0.2, alpha: 1)
                    p.geometry?.materials = [mat]
                    p.position = SCNVector3(midX + Float.random(in: -3...3), 0.2,
                                            midZ + Float.random(in: -1.5...1.5))
                    let flicker = SCNAction.repeatForever(SCNAction.sequence([
                        SCNAction.fadeOpacity(to: 0.2, duration: 0.15),
                        SCNAction.fadeOpacity(to: 1, duration: 0.15)
                    ]))
                    p.runAction(flicker)
                    zigzagRoot.addChildNode(p)
                }
            }

            x = nextX
            z = nextZ - 8
        }

        let exitPad = LegoBuilder.brick(width: 3, height: 0.3, length: 3,
                                        color: UIColor(red: 0.2, green: 0.8, blue: 0.4, alpha: 1),
                                        emission: UIColor(red: 0.1, green: 0.4, blue: 0.2, alpha: 1))
        exitPad.position = SCNVector3(x, 0.3, z - 4)
        zigzagRoot.addChildNode(exitPad)
        zigzagEndPos = SIMD3<Float>(zigzagOrigin.x + x, 0, zigzagOrigin.z + z - 4)
    }

    private(set) var zigzagEndPos = SIMD3<Float>(0, 0, -280)

    private func buildGlytcherCave() {
        caveRoot.name = "glytcherCave"
        caveRoot.isHidden = true
        caveRoot.simdPosition = caveOrigin
        scene.rootNode.addChildNode(caveRoot)

        let rock = SCNMaterial()
        rock.diffuse.contents = UIColor(white: 0.22, alpha: 1)
        rock.emission.contents = UIColor(white: 0.04, alpha: 1)

        let wMat = SCNMaterial()
        wMat.diffuse.contents = UIColor(red: 0.1, green: 0.4, blue: 1.0, alpha: 0.55)
        wMat.emission.contents = UIColor(red: 0.2, green: 0.6, blue: 1.0, alpha: 1)
        wMat.transparency = 0.45

        // Run → jump → run ×10: solid pads with narrow electrified gaps between them.
        let padLen: Float = 14
        let gapLen: Float = 4.5
        let padW: Float = 10
        let jumps = 10
        cavePlatforms.removeAll()
        caveWaterZones.removeAll()

        var z: Float = -4
        for _ in 0..<jumps {
            // Solid run pad
            let pad = SCNBox(width: CGFloat(padW), height: 0.5, length: CGFloat(padLen), chamferRadius: 0)
            pad.materials = [rock]
            let padNode = SCNNode(geometry: pad)
            padNode.position = SCNVector3(0, 0.15, z - padLen * 0.5)
            caveRoot.addChildNode(padNode)
            let padCenter = SIMD3<Float>(caveOrigin.x, 0, caveOrigin.z + z - padLen * 0.5)
            cavePlatforms.append(padCenter)

            z -= padLen

            // Narrow water gap to jump
            let water = SCNBox(width: CGFloat(padW + 2), height: 0.35, length: CGFloat(gapLen), chamferRadius: 0)
            water.materials = [wMat]
            let waterNode = SCNNode(geometry: water)
            waterNode.position = SCNVector3(0, -0.15, z - gapLen * 0.5)
            caveRoot.addChildNode(waterNode)
            caveWaterZones.append((
                caveOrigin.x,
                caveOrigin.z + z - gapLen * 0.5,
                (padW + 2) * 0.5,
                gapLen * 0.5
            ))

            // Dim pit under the gap so it reads as a hole of water
            let pit = SCNBox(width: CGFloat(padW + 2), height: 1.2, length: CGFloat(gapLen), chamferRadius: 0)
            let pitMat = SCNMaterial()
            pitMat.diffuse.contents = UIColor(white: 0.05, alpha: 1)
            pit.materials = [pitMat]
            let pitNode = SCNNode(geometry: pit)
            pitNode.position = SCNVector3(0, -0.9, z - gapLen * 0.5)
            caveRoot.addChildNode(pitNode)

            z -= gapLen
        }

        // Final landing pad after the 10th jump
        let endPad = SCNBox(width: CGFloat(padW), height: 0.5, length: CGFloat(padLen), chamferRadius: 0)
        endPad.materials = [rock]
        let endNode = SCNNode(geometry: endPad)
        endNode.position = SCNVector3(0, 0.15, z - padLen * 0.5)
        caveRoot.addChildNode(endNode)
        cavePlatforms.append(SIMD3<Float>(caveOrigin.x, 0, caveOrigin.z + z - padLen * 0.5))

        // Side walls along the path
        let totalDepth = Float(jumps) * (padLen + gapLen) + padLen + 8
        for side in [-1.0, 1.0] as [Float] {
            let wall = SCNBox(width: 1.2, height: 8, length: CGFloat(totalDepth), chamferRadius: 0)
            wall.materials = [rock]
            let wallNode = SCNNode(geometry: wall)
            wallNode.position = SCNVector3(side * (padW * 0.5 + 1.5), 4, -totalDepth * 0.5)
            caveRoot.addChildNode(wallNode)
        }
    }

    private func buildBossArena() {
        bossRoot.name = "bossArena"
        bossRoot.isHidden = true
        bossRoot.simdPosition = bossArenaOrigin
        scene.rootNode.addChildNode(bossRoot)

        func box(_ w: Float, _ h: Float, _ l: Float, _ x: Float, _ y: Float, _ d: Float,
                 _ color: UIColor, glow: UIColor = UIColor(white: 0.05, alpha: 1)) -> SCNNode {
            let g = SCNBox(width: CGFloat(w), height: CGFloat(h), length: CGFloat(l), chamferRadius: 0)
            let m = SCNMaterial()
            m.diffuse.contents = color
            m.emission.contents = glow
            g.materials = [m]
            let n = SCNNode(geometry: g)
            n.position = SCNVector3(x, y, -d)
            bossRoot.addChildNode(n)
            return n
        }

        let rock = UIColor(red: 0.2, green: 0.18, blue: 0.24, alpha: 1)
        let width = bossHalfWidth * 2
        let roomStart = bossStep * 5 - 4
        let len = roomStart + 14
        let mid = (roomStart - 14) * 0.5
        _ = box(width + 1, 0.4, len, 0, -0.2, mid, rock)
        _ = box(width + 1, 0.4, len, 0, 7, mid, rock)
        for side: Float in [-1, 1] {
            _ = box(0.6, 7, len, side * (bossHalfWidth + 0.3), 3.5, mid, rock)
        }
        _ = box(width, 7, 0.6, 0, 3.5, -13.5, rock)

        // Ceiling lamps along the hallway.
        for d in stride(from: Float(0), through: roomStart, by: 15) {
            _ = box(1.2, 0.2, 1.2, 0, 6.7, d, .green, glow: UIColor(red: 0.3, green: 1, blue: 0.3, alpha: 1))
            let lamp = SCNNode()
            lamp.light = SCNLight()
            lamp.light?.type = .omni
            lamp.light?.color = UIColor(red: 0.7, green: 1, blue: 0.7, alpha: 1)
            lamp.light?.intensity = 300
            lamp.light?.attenuationEndDistance = 18
            lamp.position = SCNVector3(0, 6, -d)
            bossRoot.addChildNode(lamp)
        }

        // Gates that only open once GLYTCHER is frozen and cut.
        for i in 1...2 {
            let gate = box(width, 7, 0.4, 0, 3.5, bossStep * Float(i) + 9.6,
                           UIColor(red: 0.2, green: 0.5, blue: 0.9, alpha: 1),
                           glow: UIColor(red: 0.05, green: 0.2, blue: 0.4, alpha: 1))
            bossGates.append(gate)
        }

        let lava = Props.lavaPool(width: width, length: 4.4)
        lava.position = SCNVector3(0, 0.02, -bossStep * 3)
        bossRoot.addChildNode(lava)
        let water = box(width, 0.2, 4.4, 0, 0.02, bossStep * 4,
                        UIColor(red: 0.1, green: 0.4, blue: 1.0, alpha: 1),
                        glow: UIColor(red: 0.2, green: 0.6, blue: 1.0, alpha: 1))
        water.runAction(SCNAction.repeatForever(SCNAction.sequence([
            SCNAction.fadeOpacity(to: 0.6, duration: 0.12),
            SCNAction.fadeOpacity(to: 1, duration: 0.12)
        ])))

        // Little room with the escape elevator.
        let metal = UIColor(white: 0.45, alpha: 1)
        let roomDepth: Float = 12
        let roomMid = roomStart + roomDepth * 0.5
        _ = box(10, 0.4, roomDepth, 0, -0.2, roomMid, metal)
        _ = box(10, 0.4, roomDepth, 0, 7, roomMid, metal)
        _ = box(10, 7, 0.6, 0, 3.5, roomStart + roomDepth, metal)
        for side: Float in [-1, 1] {
            _ = box(0.6, 7, roomDepth, side * 5, 3.5, roomMid, metal)
            _ = box(2, 7, 0.6, side * 4, 3.5, roomStart, metal)
        }
        let elev = Props.choiceDoor(labelColor: UIColor(red: 0.3, green: 1, blue: 0.6, alpha: 1))
        caveElevatorRoot = elev.root
        caveElevatorRoot.position = SCNVector3(0, 0, -(bossStep * 5 + 2))
        bossRoot.addChildNode(caveElevatorRoot)
        _ = box(3, 6.6, 0.2, 0, 3.3, bossStep * 5 + 3,
                UIColor(red: 0.3, green: 1, blue: 0.6, alpha: 1),
                glow: UIColor(red: 0.1, green: 0.5, blue: 0.25, alpha: 1))
    }

    func inBossLava(_ point: SIMD3<Float>) -> Bool {
        abs(bossDistance(point) - bossStep * 3) < 1.9 && point.y < 0.5
    }

    func inBossWater(_ point: SIMD3<Float>) -> Bool {
        abs(bossDistance(point) - bossStep * 4) < 1.9 && point.y < 0.5
    }

    func showEndArea(_ area: EndArea) {
        endAreaActive = area
        zigzagRoot.isHidden = area != .zigzag
        caveRoot.isHidden = area != .cave
        bossRoot.isHidden = area != .boss
        forceNoHoles = area != .none
        if area != .none {
            setHazardHolesVisible(false)
        }
    }

    func inCrouchZone(_ point: SIMD3<Float>) -> Bool {
        crouchZones.contains { abs(point.x - $0.cx) < $0.hw && abs(point.z - $0.cz) < $0.hd }
    }

    func inGlitchZone(_ point: SIMD3<Float>) -> Bool {
        glitchZones.contains { abs(point.x - $0.cx) < $0.hw && abs(point.z - $0.cz) < $0.hd }
    }

    func onCavePlatform(_ point: SIMD3<Float>) -> Bool {
        // Safe if not over a water gap (run pads are solid ground).
        !caveWaterZones.contains {
            abs(point.x - $0.cx) < $0.hw && abs(point.z - $0.cz) < $0.hd
        }
    }

    func inElectrifiedWater(_ point: SIMD3<Float>) -> Bool {
        guard endAreaActive == .cave else { return false }
        guard point.y < 0.85 else { return false } // mid-jump clears the gap
        return caveWaterZones.contains {
            abs(point.x - $0.cx) < $0.hw && abs(point.z - $0.cz) < $0.hd
        }
    }

    func caveExitReached(_ point: SIMD3<Float>) -> Bool {
        guard let last = cavePlatforms.last else { return false }
        return abs(point.x - last.x) < 5 && abs(point.z - last.z) < 6
    }

    func zigzagExitReached(_ point: SIMD3<Float>) -> Bool {
        abs(point.x - zigzagEndPos.x) < 4 && abs(point.z - zigzagEndPos.z) < 4
    }
}
