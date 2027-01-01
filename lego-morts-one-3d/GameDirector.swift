//
//  GameDirector.swift
//  lego-morts-one-3d
//
//  Objectives:
//  1–5 early game … escape village
//  6 Sonnelves zigzag house (speed 18, crouch/jump)
//  7 Glytcher cave — jump over electrified water ×10
//  8 Glytcher boss hallway — freeze+cut ×2, lava, water, elevator
//

import UIKit
import SceneKit
import simd

enum Killer {
    case godRed
    case sonnelves
    case hole
    case timeout
    case glitch
    case electric
    case glytcher
    case lava
    case damage
}

final class GameDirector {

    enum Objective: Int, CaseIterable {
        case collectMetal
        case buildRoads
        case metalRoom
        case giantHouse
        case escapeVillage
        case sonnelvesZigzag
        case glytcherCave
        case glytcherBoss
        case won
        // Kept for older Continue saves
        case escapeRed = 100
        case findFinalLevers = 101
        case elevatorEnd = 102
    }

    private enum MetalRoomPhase {
        case goToHole
        case rockCutscene
        case chase
        case hanging
        case mineCart
        case closeGate
        // Old names kept so leftover switch cases still compile if referenced.
        case run16km
        case doorBreaking
        case run8km
    }

    private let world: GameWorld

    private(set) var objective: Objective = .collectMetal
    private var metalCarried = 0
    private var metalDeposited = 0
    private let firstMetalGoal = 20
    private let totalMetalGoal = 35

    private var giantLeversTaken = 0
    private var tookLockedLever = false
    private var tookTunnelLever = false
    private var tookWaterLever = false
    private var waitingEscapeDoor = false

    private enum BossPhase { case run1, fight1, run2, fight2, lava, water, escape }
    private var bossPhase: BossPhase = .run1
    private var glytcherFrozen = false
    private var freezeTimer: Float = 0
    private var glytcherStun: Float = 0
    private var bossWatch: Float = 0
    private var holeCodeDone = false

    private(set) var isDead = false
    private var surviveTimer: Float = 0
    private var falling = false
    private var doorBreakStarted = false
    private var broughtToHouse = false
    private var roomPhase: MetalRoomPhase = .goToHole
    private var cutsceneDoorPlayed = false
    private var sonCeilingPlayed = false
    private var holeCodeProgress: [String] = []
    private let holeCode = ["red", "green", "blue", "black"]
    private var health = 3
    private var hangDone = false
    private var cartTimer: Float = 0
    private let maxHealth = 3
    private var barriersHit: Set<Int> = []

    private(set) var redChasing = false
    private var sonChasing = false
    private var glytcherChasing = false
    /// Seconds after Red starts chasing before he can catch you (stops instant death).
    private var catchGrace: Float = 0

    private let playerSpeed: Float = 21
    private let redSpeed: Float = 18
    private let redSpeedMetal: Float = 9
    private let sonSpeed: Float = 16
    private let sonSpeedZigzag: Float = 18
    private let glytcherSpeed: Float = 15
    private let catchRadius: Float = 1.8
    private let catchRadiusMetal: Float = 1.5
    private let pickupRadius: Float = 2.2
    private let goalRadius: Float = 4.5
    private let holeRadius: Float = 2.8
    private let lockerRadius: Float = 2.4
    private let escapeDeadline: Float = 150 // 2:30

    var onObjective: ((String) -> Void)?
    var onHUD: ((String) -> Void)?
    var onMessage: ((String) -> Void)?
    var onDeath: ((Killer) -> Void)?
    var onWin: (() -> Void)?
    var onInteractHint: ((String?) -> Void)?
    var onCutscene: ((CutsceneKind, @escaping () -> Void) -> Void)?
    var onSaveProgress: ((Int) -> Void)?
    var onActionButtons: ((ActionButtons) -> Void)?
    var onBloodDamage: ((Int) -> Void)?
    var onClearBlood: (() -> Void)?
    var onFlashlightTaken: (() -> Void)?
    var onTapeTaken: (() -> Void)?
    var onInventory: ((Bool, Bool) -> Void)?
    var onSpeakGlytcher: (() -> Void)?
    var onSpeakTV: (() -> Void)?
    private(set) var isPlayingCutscene = false

    struct ActionButtons {
        var jump = false
        var crouch = false
        var freeze = false
        var cut = false
    }

    enum CutsceneKind {
        case wakeVillage
        case redTakesRock
        case redBreaksDoor
        case sonnelvesCeiling
        case escapeVillage
        case glytcherAppears
        case bossIntro
    }

    private var lastHUD = ""
    private var interactHint: String?
    private var playingCutscene = false {
        didSet { isPlayingCutscene = playingCutscene }
    }

    init(world: GameWorld) {
        self.world = world
    }

    func start(at objectiveRaw: Int? = nil, flashlight: Bool = false, tape: Bool = false) {
        isDead = false
        fullReset()
        if flashlight { world.giveFlashlight() }
        if tape { world.giveTape() }
        if let raw = objectiveRaw, let saved = Objective(rawValue: raw), saved != .won {
            var mapped = saved
            if saved == .escapeRed { mapped = .escapeVillage }
            if saved == .findFinalLevers || saved == .elevatorEnd { mapped = .sonnelvesZigzag }
            // Saves made past the hole must already have needed the flashlight.
            if mapped.rawValue >= Objective.giantHouse.rawValue { world.giveFlashlight() }
            restore(to: mapped)
        } else {
            enter(.collectMetal, playWake: true)
        }
        emitInventory()
    }

    func tapJump() {
        let floor: Float = world.inMetalRoom ? world.roomY : 0
        _ = world.player.jump(floorY: floor)
    }

    func tapCrouch() {
        world.player.toggleCrouch()
    }

    private var atBossStation: Bool { bossPhase == .fight1 || bossPhase == .fight2 }

    func tapFreeze() {
        guard objective == .glytcherBoss, atBossStation, !glytcherFrozen, !isDead else { return }
        glytcherFrozen = true
        freezeTimer = 6
        // Bring him into view so the player can see the freeze and the cut.
        let d = world.bossDistance(world.player.position)
        let station = world.bossStep * (bossPhase == .fight1 ? 1 : 2)
        world.player.place(at: world.bossPos(min(d, station + 1)), yaw: 0)
        world.glytcher.spawn(at: world.bossPos(min(d, station + 1) + 6.5))
        world.glytcher.setFrozen(true)
        facePlayer(world.glytcher.node)
        glytcherChasing = false
        onMessage?(L10n.tr("msg.frozen"))
        setActionButtons()
    }

    func tapCut() {
        guard objective == .glytcherBoss, atBossStation, !isDead else { return }
        guard glytcherFrozen else {
            onMessage?(L10n.tr("msg.freeze_first"))
            return
        }
        glytcherFrozen = false
        world.glytcher.setFrozen(false)
        world.glytcher.cutHead()
        world.glytcher.node.runAction(SCNAction.sequence([
            SCNAction.wait(duration: 1.0),
            SCNAction.fadeOut(duration: 0.3)
        ]))
        let first = bossPhase == .fight1
        bossPhase = first ? .run2 : .lava
        world.openBossGate(first ? 0 : 1)
        glytcherStun = 3
        glytcherChasing = true
        onMessage?(L10n.tr("msg.cut", first ? 1 : 2))
        setActionButtons()
    }

    private func facePlayer(_ node: SCNNode) {
        let dir = world.player.position - node.simdPosition
        node.eulerAngles = SCNVector3(0, atan2(dir.x, dir.z), 0)
    }

    private func updateBoss(dt: Float) {
        let p = world.player.position
        let d = world.bossDistance(p)
        let step = world.bossStep

        if bossWatch > 0 {
            bossWatch -= dt
            if bossWatch <= 0 {
                bossWatch = 0
                world.player.setLook(yaw: 0, pitch: 0)
            }
            return
        }

        if glytcherFrozen {
            freezeTimer -= dt
            if freezeTimer <= 0 {
                glytcherFrozen = false
                world.glytcher.setFrozen(false)
                world.glytcher.spawn(at: world.bossPos(d - 10))
                glytcherChasing = true
                catchGrace = 1.5
                onMessage?(L10n.tr("msg.thaws"))
                setActionButtons()
            }
        } else if glytcherStun > 0 {
            glytcherStun -= dt
            if glytcherStun <= 0 {
                let behind = max(-12, min(world.bossDistance(world.glytcher.node.simdPosition), d - 10))
                world.glytcher.resetBoss()
                world.glytcher.spawn(at: world.bossPos(bossPhase == .escape ? d - 8 : behind))
            }
        }

        if world.inBossLava(p) { die(killedBy: .lava); return }
        if world.inBossWater(p) { die(killedBy: .electric); return }

        switch bossPhase {
        case .run1, .run2:
            setHUD(L10n.tr("hud.boss_run"))
            let station = bossPhase == .run1 ? step : step * 2
            if d >= station {
                bossPhase = bossPhase == .run1 ? .fight1 : .fight2
                catchGrace = 4
                onMessage?(L10n.tr("msg.boss_station"))
                setActionButtons()
            }
        case .fight1, .fight2:
            setHUD(L10n.tr(glytcherFrozen ? "hud.boss_cut" : "hud.boss_freeze"))
        case .lava:
            setHUD(L10n.tr("hud.boss_lava"))
            if d > step * 3 + 2.5 {
                bossPhase = .water
                glytcherFallsInto(step * 3, duration: 2.5)
                onMessage?(L10n.tr("msg.boss_lava"))
            }
        case .water:
            setHUD(L10n.tr("hud.boss_water"))
            if d > step * 4 + 2.5 {
                bossPhase = .escape
                glytcherFallsInto(step * 4, duration: 1.2)
                world.glytcher.node.runAction(SCNAction.repeat(SCNAction.sequence([
                    SCNAction.fadeOpacity(to: 0.2, duration: 0.1),
                    SCNAction.fadeOpacity(to: 1, duration: 0.1)
                ]), count: 5))
                showBeam(at: world.bossPos(step * 5))
                onMessage?(L10n.tr("msg.boss_speech"))
                onSpeakGlytcher?()
            }
        case .escape:
            setHUD(L10n.tr("hud.boss_escape"))
            if d >= step * 5 { win() }
        }
    }

    private func glytcherFallsInto(_ d: Float, duration: Float) {
        world.glytcher.resetBoss()
        world.glytcher.spawn(at: world.bossPos(d) - SIMD3<Float>(0, 1.2, 0))
        // Briefly look back so the player sees what happens to him.
        world.player.setLook(yaw: Float.pi, pitch: -0.1)
        bossWatch = 1.6
        facePlayer(world.glytcher.node)
        glytcherStun = duration
        glytcherChasing = true
    }

    func update(dt: Float, move: SIMD2<Float>) {
        guard !isDead, objective != .won, !playingCutscene else { return }
        if falling { return }

        if catchGrace > 0 {
            catchGrace = max(0, catchGrace - dt)
        }

        updateHazardVisibility()

        if bossWatch > 0 {
            world.player.updateVertical(dt: dt, floorY: 0)
        } else if !world.player.isHiding && roomPhase != .hanging && roomPhase != .mineCart {
            movePlayer(dt: dt, move: move)
        } else if roomPhase == .mineCart {
            world.player.updateVertical(dt: dt, floorY: world.roomY)
            checkChaseHazards()
        }
        if isDead { return }
        updateMonsters(dt: dt)
        checkHazardDeath()
        updateObjective(dt: dt)
        updateInteractHint()
        checkCatch()
    }

    private func movePlayer(dt: Float, move: SIMD2<Float>) {
        // Camera look is always free (never locked to movement).
        // In the metal hallway chase, stick-forward follows the hall so you can
        // look around (even back at Red) while still running the correct way.
        let forward = world.player.forward
        let right = world.player.right

        var delta = forward * move.y + right * move.x
        delta.y = 0
        let len = simd_length(delta)
        if len > 0.001 {
            let slow = (objective == .metalRoom && world.inMetalRoom) || objective == .glytcherBoss
            let speed: Float = slow ? 10 : playerSpeed
            delta = delta / len * speed * dt
            var pos = world.player.position
            if !world.isBlocked(x: pos.x + delta.x, z: pos.z) { pos.x += delta.x }
            if !world.isBlocked(x: pos.x, z: pos.z + delta.z) { pos.z += delta.z }
            world.player.position = pos
        }

        let floorY: Float
        if world.inMetalRoom {
            floorY = world.roomY
        } else if world.isInWater(at: world.player.position) && world.endAreaActive == .none {
            floorY = -0.6
        } else {
            floorY = 0
        }
        world.player.updateVertical(dt: dt, floorY: floorY)
        trySecretWall()
        world.leaveSecretHouseIfNeeded()
        checkChaseHazards()
    }

    private func trySecretWall() {
        guard !world.inMetalRoom, world.endAreaActive == .none, objective != .giantHouse else { return }
        if !world.secretHouseInside && world.nearSecretWall(world.player.position) {
            world.enterSecretHouse()
            onMessage?(L10n.tr("msg.secret_inside"))
        } else if world.secretHouseInside && world.nearSecretWall(world.player.position) {
            world.leaveSecretHouse()
            onMessage?(L10n.tr("msg.secret_leave"))
        }
    }

    private func checkChaseHazards() {
        guard objective == .metalRoom, world.inMetalRoom, roomPhase == .chase || roomPhase == .mineCart else { return }
        let p = world.player.position
        if roomPhase == .chase && world.inChaseLava(p) && p.y < world.roomY + 0.35 {
            die(killedBy: .lava)
            return
        }
        for (i, x) in world.chaseBarriers.enumerated() where !barriersHit.contains(i) {
            if abs(p.x - x) < 1.0 && !world.player.isCrouching {
                barriersHit.insert(i)
                takeDamage()
                if isDead { return }
            }
        }
    }

    private func takeDamage() {
        health -= 1
        onBloodDamage?(health)
        onMessage?(L10n.tr("msg.blood_damage", maxHealth - health, maxHealth))
        if health <= 0 {
            die(killedBy: .damage)
        }
    }

    private func resetHealth() {
        health = maxHealth
        barriersHit.removeAll()
        onClearBlood?()
    }

    private func updateHazardVisibility() {
        if world.forceNoHoles || objective == .giantHouse {
            world.setHazardHolesVisible(false)
            return
        }
        let monstersActive = redChasing || sonChasing
        world.setHazardHolesVisible(!monstersActive && !world.inMetalRoom)
    }

    private func checkHazardDeath() {
        guard !world.inMetalRoom, !world.forceNoHoles else { return }
        if objective == .metalRoom && roomPhase == .goToHole { return }
        if world.hazardHole(at: world.player.position) {
            dieFromHole()
            return
        }
        if objective != .metalRoom || roomPhase != .goToHole {
            if dist(world.holeCenter) < holeRadius * 0.85 {
                dieFromHole()
            }
        }
    }

    private func dieFromHole() {
        guard !isDead, !falling else { return }
        falling = true
        redChasing = false
        sonChasing = false
        onMessage?(L10n.tr("msg.fall_look"))
        world.player.lookUpThenDie { [weak self] in
            self?.falling = false
            self?.die(killedBy: .hole)
        }
    }

    private func updateMonsters(dt: Float) {
        let y = world.inMetalRoom ? world.roomY : Float(0)
        if redChasing {
            let speed = world.inMetalRoom ? redSpeedMetal : redSpeed
            let target = redChaseTarget()
            if world.inMetalRoom {
                chaseWithCollision(world.godRed, toward: target, speed: speed, dt: dt, keepY: y)
            } else {
                world.godRed.chase(toward: target, speed: speed, dt: dt, keepY: y)
            }
            world.godRed.updateWalk(dt: dt)
        } else {
            world.godRed.setRunning(false)
        }

        if sonChasing {
            let speed = objective == .sonnelvesZigzag ? sonSpeedZigzag : sonSpeed
            world.sonnelves.chase(toward: world.player.position, speed: speed, dt: dt, keepY: 0)
            world.sonnelves.updateWalk(dt: dt)
        } else {
            world.sonnelves.setRunning(false)
        }

        if glytcherChasing && !glytcherFrozen && glytcherStun <= 0 {
            var speed = glytcherSpeed
            if objective == .glytcherBoss {
                let gap = world.glytcher.groundDistance(to: world.player.position)
                if bossPhase == .escape {
                    speed = gap > 8 ? 12 : 8.5
                } else if atBossStation {
                    speed = gap > 7 ? 9 : 1.2
                } else {
                    speed = gap > 9 ? 11 : 7
                }
            }
            world.glytcher.chase(toward: world.player.position, speed: speed, dt: dt, keepY: 0)
            world.glytcher.updateWalk(dt: dt)
        } else {
            world.glytcher.setRunning(false)
        }
    }

    private func checkCatch() {
        if world.player.isHiding { return }
        if catchGrace > 0 { return }

        let metalSafe = objective == .metalRoom &&
            (roomPhase == .goToHole || roomPhase == .rockCutscene ||
             roomPhase == .hanging || roomPhase == .closeGate || world.metalDoorClosed)
        let radius = world.inMetalRoom ? catchRadiusMetal : catchRadius
        if redChasing && !metalSafe &&
            world.godRed.groundDistance(to: world.player.position) < radius {
            die(killedBy: .godRed)
        } else if sonChasing &&
                    world.sonnelves.groundDistance(to: world.player.position) < catchRadius {
            die(killedBy: .sonnelves)
        } else if glytcherChasing && !glytcherFrozen && glytcherStun <= 0 &&
                    world.glytcher.groundDistance(to: world.player.position) < catchRadius {
            die(killedBy: .glytcher)
        }

        // Zigzag glitch floor — must jump over
        if objective == .sonnelvesZigzag && world.inGlitchZone(world.player.position) {
            if world.player.position.y < 0.55 {
                die(killedBy: .glitch)
            }
        }
        // Cave electrified water
        if objective == .glytcherCave && world.inElectrifiedWater(world.player.position) {
            die(killedBy: .electric)
        }
    }

    private func setActionButtons() {
        var buttons = ActionButtons()
        switch objective {
        case .sonnelvesZigzag, .glytcherCave:
            buttons.jump = true
            buttons.crouch = (objective == .sonnelvesZigzag)
        case .glytcherBoss:
            buttons.freeze = atBossStation && !glytcherFrozen
            buttons.cut = atBossStation && glytcherFrozen
            buttons.jump = !atBossStation
        case .metalRoom:
            buttons.jump = world.inMetalRoom
            buttons.crouch = world.inMetalRoom
        default:
            break
        }
        onActionButtons?(buttons)
    }

    /// Start Red behind you with a grace window so you can run away.
    private func beginRedChase(behindDistance: Float = 28) {
        let behind = world.player.position - world.player.forward * behindDistance
        let y = world.inMetalRoom ? world.roomY : Float(0)
        if world.inMetalRoom {
            let spawnX = max(1, world.player.position.x - behindDistance)
            world.godRed.spawn(at: SIMD3<Float>(spawnX, y, 0))
            catchGrace = 10.0
        } else {
            world.godRed.spawn(at: SIMD3<Float>(behind.x, y, behind.z))
            catchGrace = 6.0
        }
        redChasing = true
        onMessage?(L10n.tr("msg.red_behind"))
    }

    // MARK: Objectives

    private func updateObjective(dt: Float) {
        switch objective {

        case .collectMetal:
            collectMetals()
            setHUD(L10n.tr("hud.metal", metalCarried, firstMetalGoal))
            if metalCarried >= firstMetalGoal {
                onMessage?(L10n.tr("msg.metals_done"))
                enter(.buildRoads)
            }

        case .buildRoads:
            collectMetals()
            if world.nearDepositHouse(world.player.position) && metalCarried > 0 {
                metalDeposited += metalCarried
                metalCarried = 0
                broughtToHouse = true
                onMessage?(L10n.tr("msg.metal_stored", metalDeposited, totalMetalGoal))
            }
            setHUD(L10n.tr("hud.deposited", metalDeposited, totalMetalGoal, metalCarried))
            if broughtToHouse && metalDeposited >= totalMetalGoal {
                world.buildRoadsToEveryHouse()
                onMessage?(L10n.tr("msg.roads"))
                enter(.metalRoom)
            }

        case .metalRoom:
            updateMetalRoom(dt: dt)

        case .giantHouse:
            updateGiantHouse()

        case .escapeVillage, .escapeRed:
            surviveTimer -= dt
            let m = Int(max(0, surviveTimer)) / 60
            let s = Int(max(0, surviveTimer)) % 60
            setHUD(world.player.isHiding
                   ? L10n.tr("hud.hidden", m, s)
                   : L10n.tr("hud.escape", m, s))
            if surviveTimer <= 0 {
                onMessage?(L10n.tr("msg.time_out"))
                die(killedBy: .timeout)
                return
            }
            if !world.player.isHiding && reachedGoal(world.exitGoal) {
                redChasing = false
                world.godRed.park()
                onMessage?(L10n.tr("msg.escaped_house"))
                enter(.sonnelvesZigzag)
            }

        case .sonnelvesZigzag:
            setHUD(L10n.tr("hud.zigzag"))
            if world.zigzagExitReached(world.player.position) {
                sonChasing = false
                world.sonnelves.park()
                onMessage?(L10n.tr("msg.escaped_son"))
                enter(.glytcherCave)
            }

        case .glytcherCave:
            setHUD(L10n.tr("hud.cave"))
            if world.caveExitReached(world.player.position) {
                glytcherChasing = false
                world.glytcher.park()
                onMessage?(L10n.tr("msg.boss_ahead"))
                enter(.glytcherBoss)
            }

        case .glytcherBoss:
            updateBoss(dt: dt)

        case .findFinalLevers, .elevatorEnd:
            enter(.sonnelvesZigzag)

        case .won:
            break
        }
    }

    private func updateMetalRoom(dt: Float) {
        switch roomPhase {
        case .goToHole:
            if world.holeCodeUnlocked {
                setHUD(L10n.tr("hud.train_hole"))
                rideTrainIfNeeded(dt: dt)
                if dist(world.holeCenter) < holeRadius {
                    triggerFall()
                }
            } else if holeCodeDone {
                if world.flashlightTaken {
                    openHole()
                } else {
                    setHUD(L10n.tr("hud.need_flashlight"))
                }
            } else {
                setHUD(L10n.tr("hud.hole_code", holeCodeProgress.count, holeCode.count))
            }

        case .rockCutscene:
            break

        case .chase, .run16km, .run8km, .doorBreaking:
            let grace = catchGrace > 0 ? L10n.tr("hud.head_start", catchGrace) : ""
            setHUD(L10n.tr("hud.chase", grace) + "\n" + L10n.tr("hud.hits", maxHealth - health, maxHealth))
            if !hangDone && world.player.position.x >= world.hangBarAt - 1.2 {
                beginHang()
            }

        case .hanging:
            setHUD(L10n.tr("hud.hang"))

        case .mineCart:
            setHUD(L10n.tr("hud.minecart") + "\n" + L10n.tr("hud.hits", maxHealth - health, maxHealth))
            rideMineCart(dt: dt)

        case .closeGate:
            setHUD(L10n.tr("hud.sealed_door"))
        }
    }

    private func rideTrainIfNeeded(dt: Float) {
        let train = world.littleTrainNode
        guard !train.isHidden else { return }
        var pos = train.simdPosition
        let target = world.holeCenter
        var dir = SIMD3<Float>(target.x - pos.x, 0, target.z - pos.z)
        let d = simd_length(dir)
        if d > 0.4 {
            dir /= d
            pos += dir * 6 * dt
            train.simdPosition = pos
        }
        if dist(SIMD3<Float>(pos.x, 0, pos.z)) < 3.2 {
            var p = world.player.position
            p.x = pos.x
            p.z = pos.z
            world.player.position = p
        }
    }

    private func beginHang() {
        hangDone = true
        roomPhase = .hanging
        catchGrace = 8
        onMessage?(L10n.tr("msg.hang_bar"))
        var p = world.player.position
        p.x = world.hangBarAt
        p.y = world.roomY + 1.4
        world.player.position = p
        dropHangRocks()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in
            guard let self, self.objective == .metalRoom, !self.isDead, self.roomPhase == .hanging else { return }
            var drop = self.world.player.position
            drop.x = self.world.cartStart
            drop.y = self.world.roomY
            self.world.player.place(at: drop, yaw: -Float.pi / 2)
            self.world.mineCartNode.position = SCNVector3(self.world.cartStart, 0, 0)
            self.roomPhase = .mineCart
            self.cartTimer = 0
            self.onMessage?(L10n.tr("msg.minecart"))
        }
    }

    private func dropHangRocks() {
        for i in 0..<5 {
            let rock = Props.fallingRock()
            rock.position = SCNVector3(world.hangBarAt + Float(i) * 0.12 - 0.24,
                                       world.roomY + 4.2,
                                       Float(i % 2) * 0.2 - 0.1)
            world.scene.rootNode.addChildNode(rock)
            rock.runAction(SCNAction.sequence([
                SCNAction.moveBy(x: 0, y: -2.4, z: 0, duration: 0.45),
                SCNAction.fadeOut(duration: 0.2),
                SCNAction.removeFromParentNode()
            ]))
        }
    }

    private func redChaseTarget() -> SIMD3<Float> {
        let player = world.player.position
        guard world.inMetalRoom else { return player }
        let red = world.godRed.node.simdPosition
        let y = world.roomY
        // Straight hall after the fork is sealed, so Red follows the right path.
        if player.x > world.forkAt + 3 && red.x < world.forkAt + 19 {
            if red.z < -1.2 {
                return SIMD3<Float>(world.forkAt, y, 0)
            }
            if red.z < 11 {
                return SIMD3<Float>(world.forkAt, y, 12)
            }
            if red.x < world.forkAt + 19 {
                return SIMD3<Float>(world.forkAt + 20, y, 14)
            }
            return SIMD3<Float>(world.forkAt + 20, y, 0)
        }
        return player
    }

    private func chaseWithCollision(_ monster: Chaser, toward target: SIMD3<Float>,
                                    speed: Float, dt: Float, keepY: Float) {
        var pos = monster.node.simdPosition
        var dir = target - pos
        dir.y = 0
        let dist = simd_length(dir)
        guard dist > 0.001 else {
            monster.setRunning(false)
            return
        }
        dir /= dist
        let step = dir * speed * dt
        if !world.isBlocked(x: pos.x + step.x, z: pos.z) { pos.x += step.x }
        if !world.isBlocked(x: pos.x, z: pos.z + step.z) { pos.z += step.z }
        pos.y = keepY
        monster.node.simdPosition = pos
        monster.node.eulerAngles = SCNVector3(0, atan2(dir.x, dir.z), 0)
        monster.setRunning(true)
    }

    private func rideMineCart(dt: Float) {
        cartTimer += dt
        let speed: Float = 10
        var x = world.cartStart + cartTimer * speed
        if x >= world.cartEnd {
            x = world.cartEnd
            world.mineCartNode.position = SCNVector3(x, 0, 0)
            var p = world.player.position
            p.x = x
            p.z = 0
            p.y = world.roomY
            world.player.position = p
            roomPhase = .closeGate
            catchGrace = 99
            redChasing = false
            world.godRed.park()
            world.closeChaseDoor { [weak self] in
                self?.onMessage?(L10n.tr("msg.door_holds"))
                self?.escapeMetalRoom()
            }
            return
        }
        world.mineCartNode.position = SCNVector3(x, 0, 0)
        var p = world.player.position
        p.x = x
        p.z = 0
        world.player.position = p
    }

    private func playDoorBreakCutsceneThenSmash() {
        onMessage?(L10n.tr("msg.found_door"))
        let smash = { [weak self] in
            guard let self, self.objective == .metalRoom else { return }
            self.world.breakMetalDoor {
                // Through the door, turn LEFT into the second hall (+Z).
                var p = self.world.player.position
                p.x = self.world.run16km
                p.z = 10
                // yaw = π → forward is +Z (left turn when you were running +X).
                self.world.player.place(at: p, yaw: Float.pi)
                self.roomPhase = .run8km
                // Keep Red far back in the first hall so he does not eat you at the corner.
                self.world.godRed.spawn(at: SIMD3<Float>(self.world.run16km - 120, self.world.roomY, 0))
                self.redChasing = true
                self.catchGrace = 14.0
                self.onMessage?(L10n.tr("msg.door_broken"))
                self.showBeam(at: self.world.exitDoorPos)
            }
        }
        if cutsceneDoorPlayed {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: smash)
        } else {
            cutsceneDoorPlayed = true
            playingCutscene = true
            onCutscene?(.redBreaksDoor) { [weak self] in
                self?.playingCutscene = false
                smash()
            }
        }
    }

    private func updateGiantHouse() {
        let pos = world.player.position

        if world.tryPickupKey(at: pos) {
            onMessage?(L10n.tr("msg.key"))
        }
        if world.tryUnlockDoor(at: pos) {
            onMessage?(L10n.tr("msg.unlocked"))
        }

        if !tookLockedLever && !world.lockedRoomLever.isHidden && world.lockedDoorOpen {
            let leverWorld = world.lockedRoomLever.presentation.worldPosition
            if dist(SIMD3<Float>(leverWorld.x, 0, leverWorld.z)) < pickupRadius {
                world.lockedRoomLever.isHidden = true
                tookLockedLever = true
                giantLeversTaken += 1
                onMessage?(L10n.tr("msg.lever_room", giantLeversTaken))
            }
        }

        if !tookTunnelLever && !world.tunnelLever.isHidden {
            let leverWorld = world.tunnelLever.presentation.worldPosition
            if dist(SIMD3<Float>(leverWorld.x, 0, leverWorld.z)) < pickupRadius {
                world.tunnelLever.isHidden = true
                tookTunnelLever = true
                giantLeversTaken += 1
                onMessage?(L10n.tr("msg.lever_tunnel", giantLeversTaken))
            }
        }

        if !tookWaterLever && !world.waterLever.isHidden {
            let leverWorld = world.waterLever.presentation.worldPosition
            if dist(SIMD3<Float>(leverWorld.x, 0, leverWorld.z)) < pickupRadius + 0.5 {
                world.waterLever.isHidden = true
                tookWaterLever = true
                giantLeversTaken += 1
                onMessage?(L10n.tr("msg.lever_water", giantLeversTaken))
            }
        }

        if giantLeversTaken >= 3 {
            waitingEscapeDoor = true
            showBeam(at: world.houseEscapePos)
            setHUD(L10n.tr("hud.levers_done"))
            if world.nearHouseEscape(pos) {
                sonChasing = false
                world.sonnelves.park()
                world.showGiantHouse(false)
                onMessage?(L10n.tr("msg.escaped_house_room"))
                enter(.escapeVillage)
            }
            return
        }

        var bits: [String] = []
        bits.append(tookLockedLever ? L10n.tr("bit.room_ok") : (world.hasKey ? L10n.tr("bit.unlock") : L10n.tr("bit.key")))
        bits.append(tookTunnelLever ? L10n.tr("bit.tunnel_ok") : L10n.tr("bit.tunnel"))
        bits.append(tookWaterLever ? L10n.tr("bit.water_ok") : L10n.tr("bit.dive"))
        setHUD(L10n.tr("hud.levers", giantLeversTaken, bits.joined(separator: " · ")))
    }

    private func collectMetals() {
        for metal in world.metals where !metal.isHidden {
            if dist(metal.simdPosition) < pickupRadius {
                metal.isHidden = true
                metalCarried += 1
            }
        }
    }

    private func dist(_ pos: SIMD3<Float>) -> Float {
        simd_length(SIMD2<Float>(pos.x - world.player.position.x,
                                 pos.z - world.player.position.z))
    }

    private func reachedGoal(_ goal: SIMD3<Float>) -> Bool {
        dist(goal) < goalRadius
    }

    private func triggerFall() {
        guard !falling else { return }
        falling = true
        world.goalBeam.isHidden = true
        roomPhase = .rockCutscene
        playingCutscene = true
        onCutscene?(.redTakesRock) { [weak self] in
            guard let self else { return }
            self.playingCutscene = false
            self.onMessage?(L10n.tr("msg.fell_hole"))
            self.world.enterMetalRoom()
            self.world.resetMetalDoor()
            self.doorBreakStarted = false
            self.world.player.fallIntoHole(at: self.world.metalRoomSpawn, faceYaw: -Float.pi / 2) {
                self.falling = false
                self.roomPhase = .chase
                self.hangDone = false
                self.resetHealth()
                self.world.setDarkLevel(true)
                self.world.godRed.spawn(at: self.world.redHoleSpawn)
                self.redChasing = true
                self.catchGrace = 10.0
                self.onMessage?(L10n.tr("msg.red_hole"))
                self.onObjective?(L10n.tr("obj3.run"))
                self.showBeam(at: self.world.breakDoorPos)
                self.setActionButtons()
                self.setHUD(L10n.tr("hud.chase_start"))
            }
        }
    }

    private func escapeMetalRoom() {
        redChasing = false
        world.godRed.park()
        world.leaveMetalRoom()
        world.player.place(at: world.littleMetalRoomPos, yaw: 0)
        onMessage?(L10n.tr("msg.gate_closed"))
        enter(.giantHouse)
    }

    // MARK: Interact

    private func updateInteractHint() {
        var hint: String?
        if world.secretHouseInside && !world.flashlightTaken {
            hint = L10n.tr("hint.flashlight")
        } else if world.secretHouseInside && !world.tapeTaken {
            hint = L10n.tr("hint.tape")
        } else if world.nearTV(at: world.player.position) {
            hint = L10n.tr("hint.tv")
        } else if objective == .metalRoom && roomPhase == .goToHole && !world.holeCodeUnlocked && !world.secretHouseInside {
            hint = L10n.tr(holeCodeDone ? "hint.find_flashlight" : "hint.hole_code")
        } else if redChasing && catchGrace <= 0 && !world.player.isHiding {
            hint = L10n.tr("hint.hold_run")
        } else if catchGrace > 0 && redChasing {
            hint = L10n.tr("hint.head_start")
        } else if objective == .escapeVillage || objective == .giantHouse {
            if world.player.isHiding {
                hint = L10n.tr("hint.leave_locker")
            } else if world.nearestLocker(to: world.player.position, within: lockerRadius) != nil {
                hint = L10n.tr("hint.hide_locker")
            } else if objective == .giantHouse && waitingEscapeDoor {
                hint = L10n.tr("hint.escape_door")
            } else if objective == .giantHouse {
                hint = L10n.tr("hint.levers")
            }
        } else if objective == .sonnelvesZigzag {
            if world.inCrouchZone(world.player.position) {
                hint = L10n.tr("hint.crouch")
            } else if world.inGlitchZone(world.player.position) {
                hint = L10n.tr("hint.jump_glitch")
            } else {
                hint = L10n.tr("hint.zigzag")
            }
        } else if objective == .glytcherCave {
            hint = L10n.tr("hint.cave")
        } else if objective == .glytcherBoss {
            switch bossPhase {
            case .run1, .run2, .fight1, .fight2: hint = L10n.tr("hint.boss")
            case .escape: hint = L10n.tr("hud.elevator")
            case .lava, .water: break
            }
        } else if objective == .metalRoom && roomPhase == .closeGate {
            hint = L10n.tr("hint.gate")
        } else if objective == .buildRoads && !broughtToHouse {
            hint = L10n.tr("hint.metal_house")
        }
        if hint != interactHint {
            interactHint = hint
            onInteractHint?(hint)
        }
    }

    func tryInteract() {
        switch world.nearestSecretAction(at: world.player.position) {
        case "flashlight":
            world.giveFlashlight()
            onFlashlightTaken?()
            emitInventory()
            onMessage?(L10n.tr("msg.flashlight"))
            return
        case "tape":
            world.giveTape()
            onTapeTaken?()
            emitInventory()
            onMessage?(L10n.tr("msg.tape"))
            return
        case "tv":
            onMessage?(L10n.tr("msg.tv"))
            onSpeakTV?()
            return
        default:
            break
        }
        if objective == .metalRoom && roomPhase == .goToHole && !world.holeCodeUnlocked && !holeCodeDone {
            pressHolePad()
            return
        }
        guard objective == .escapeVillage || objective == .giantHouse else { return }
        if world.player.isHiding {
            world.player.setHidden(false)
            onMessage?(L10n.tr("msg.leave_locker"))
            return
        }
        if let locker = world.nearestLocker(to: world.player.position, within: lockerRadius) {
            let w = locker.presentation.worldPosition
            world.player.position = SIMD3<Float>(w.x, 0, w.z)
            world.player.setHidden(true)
            onMessage?(L10n.tr("msg.hide_locker"))
        }
    }

    func canTapInteract() -> Bool {
        if objective == .metalRoom && roomPhase == .goToHole && !holeCodeDone && !world.inMetalRoom &&
            world.nearestHolePad(to: world.player.position) != nil {
            return true
        }
        if world.secretHouseInside && (!world.flashlightTaken || !world.tapeTaken || world.nearTV(at: world.player.position)) {
            return true
        }
        return (objective == .escapeVillage || objective == .giantHouse) &&
        (world.player.isHiding ||
         world.nearestLocker(to: world.player.position, within: lockerRadius) != nil)
    }

    private func pressHolePad() {
        guard let color = world.nearestHolePad(to: world.player.position) else { return }
        let next = holeCode[holeCodeProgress.count]
        if color == next {
            holeCodeProgress.append(color)
            onMessage?(L10n.tr("msg.code_ok", color))
            if holeCodeProgress.count == holeCode.count {
                holeCodeDone = true
                if world.flashlightTaken {
                    openHole()
                } else {
                    onMessage?(L10n.tr("msg.need_flashlight"))
                    guideToFlashlight()
                }
            }
        } else {
            holeCodeProgress.removeAll()
            onMessage?(L10n.tr("msg.code_bad"))
        }
    }

    private func openHole() {
        world.unlockHoleWithTrain()
        showBeam(at: world.holeCenter)
        onMessage?(L10n.tr("msg.train"))
    }

    private func guideToFlashlight() {
        showBeam(at: world.secretHousePos - SIMD3<Float>(world.secretHouseHalf + 1.5, 0, 0))
    }

    // MARK: Enter / restore

    private func enter(_ next: Objective, playWake: Bool = false) {
        objective = next
        lastHUD = ""
        world.goalBeam.isHidden = true
        onSaveProgress?(next.rawValue)

        let begin: () -> Void = { [weak self] in
            self?.configure(for: next)
        }

        if playWake {
            playingCutscene = true
            onCutscene?(.wakeVillage) { [weak self] in
                self?.playingCutscene = false
                begin()
            }
        } else if next == .escapeVillage {
            playingCutscene = true
            onCutscene?(.escapeVillage) { [weak self] in
                self?.playingCutscene = false
                begin()
            }
        } else if next == .giantHouse && !sonCeilingPlayed {
            playingCutscene = true
            onCutscene?(.sonnelvesCeiling) { [weak self] in
                guard let self else { return }
                self.sonCeilingPlayed = true
                self.playingCutscene = false
                begin()
            }
        } else if next == .glytcherCave {
            playingCutscene = true
            onCutscene?(.glytcherAppears) { [weak self] in
                self?.playingCutscene = false
                begin()
            }
        } else if next == .glytcherBoss {
            playingCutscene = true
            onCutscene?(.bossIntro) { [weak self] in
                self?.playingCutscene = false
                begin()
            }
        } else {
            begin()
        }
    }

    private func configure(for next: Objective) {
        world.showEndArea(.none)
        glytcherChasing = false
        glytcherFrozen = false
        glytcherStun = 0
        bossWatch = 0
        emitInventory()
        setActionButtons()

        switch next {
        case .collectMetal:
            onObjective?(L10n.tr("obj1"))
            setHUD(L10n.tr("hud.metal", metalCarried, firstMetalGoal))

        case .buildRoads:
            onObjective?(L10n.tr("obj2"))
            setHUD(L10n.tr("hud.deposited", metalDeposited, totalMetalGoal, metalCarried))
            onMessage?(L10n.tr("msg.metal_house"))

        case .metalRoom:
            roomPhase = .goToHole
            doorBreakStarted = false
            onObjective?(L10n.tr("obj3"))
            showBeam(at: world.holeCenter)
            if holeCodeDone && !world.flashlightTaken { guideToFlashlight() }
            setHUD(L10n.tr("hud.hole_code", 0, 4))

        case .giantHouse:
            onObjective?(L10n.tr("obj4"))
            giantLeversTaken = 0
            tookLockedLever = false
            tookTunnelLever = false
            tookWaterLever = false
            waitingEscapeDoor = false
            world.showGiantHouse(true)
            world.player.place(at: world.littleMetalRoomPos, yaw: 0)
            world.sonnelves.spawn(at: SIMD3<Float>(world.giantHouseOrigin.x,
                                                   40,
                                                   world.giantHouseOrigin.z + 30))
            sonChasing = true
            showBeam(at: SIMD3<Float>(world.giantHouseOrigin.x - 50, 0, world.giantHouseOrigin.z - 100))
            setHUD(L10n.tr("hud.levers_start"))

        case .escapeVillage, .escapeRed:
            onObjective?(L10n.tr("obj5"))
            world.showGiantHouse(false)
            world.forceNoHoles = false
            world.player.place(at: world.spawn, yaw: world.spawnYaw)
            spawnRedBehindPlayer()
            surviveTimer = escapeDeadline
            showBeam(at: world.exitGoal)
            setHUD(L10n.tr("hud.escape_start"))

        case .sonnelvesZigzag:
            onObjective?(L10n.tr("obj6"))
            world.showGiantHouse(false)
            world.showEndArea(.zigzag)
            world.player.place(at: world.zigzagOrigin, yaw: Float.pi)
            world.sonnelves.spawn(at: SIMD3<Float>(world.zigzagOrigin.x,
                                                   0,
                                                   world.zigzagOrigin.z + 12))
            sonChasing = true
            catchGrace = 3
            showBeam(at: world.zigzagEndPos)
            setActionButtons()
            setHUD(L10n.tr("hud.zigzag_start"))

        case .glytcherCave:
            onObjective?(L10n.tr("obj7"))
            world.showEndArea(.cave)
            if let first = world.cavePlatforms.first {
                world.player.place(at: first, yaw: Float.pi)
            }
            world.glytcher.resetBoss()
            world.glytcher.spawn(at: SIMD3<Float>(world.caveOrigin.x + 8, 0, world.caveOrigin.z - 20))
            glytcherChasing = true
            catchGrace = 4
            if let last = world.cavePlatforms.last { showBeam(at: last) }
            setActionButtons()
            setHUD(L10n.tr("hud.cave_start"))

        case .glytcherBoss:
            onObjective?(L10n.tr("obj8"))
            world.showEndArea(.boss)
            bossPhase = .run1
            world.resetBossArenaState()
            world.player.place(at: world.bossPos(0), yaw: 0)
            world.glytcher.spawn(at: world.bossPos(-10))
            glytcherChasing = true
            catchGrace = 3
            setActionButtons()
            setHUD(L10n.tr("hud.boss_run"))

        case .findFinalLevers, .elevatorEnd:
            configure(for: .sonnelvesZigzag)

        case .won:
            break
        }

        resetHealth()
        world.setDarkLevel(next == .giantHouse || next == .sonnelvesZigzag)

        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-AppStoreScreenshot") {
            prepareAppStoreScreenshot()
        }
        #endif
    }

    private func restore(to saved: Objective) {
        world.restoreAllMetals()
        world.showPortableLevers(false)
        world.showFinalPortableLevers(false)
        world.showLeverCarrySetup(false)
        world.showGiantHouse(false)
        world.showElevator(false)
        world.showEndArea(.none)
        world.clearRoads()
        world.leaveMetalRoom()
        world.godRed.park()
        world.sonnelves.park()
        world.glytcher.park()
        world.respawnPlayer()

        if saved.rawValue >= Objective.buildRoads.rawValue && saved.rawValue < 50 {
            metalCarried = firstMetalGoal
            metalDeposited = totalMetalGoal
            broughtToHouse = true
            world.buildRoadsToEveryHouse()
        }
        enter(saved)
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-AppStoreScreenshot") { return }
        #endif
        onMessage?(L10n.tr("hud.continue_restore"))
    }

    private func showBeam(at pos: SIMD3<Float>) {
        world.goalBeam.simdPosition = pos
        world.goalBeam.isHidden = false
    }

    private func spawnRedBehindPlayer() {
        beginRedChase(behindDistance: 20)
    }

    // MARK: Death / win

    private func die(killedBy: Killer) {
        guard !isDead else { return }
        isDead = true
        redChasing = false
        sonChasing = false
        glytcherChasing = false
        falling = false
        doorBreakStarted = false
        catchGrace = 0
        world.player.setHidden(false)
        world.godRed.setRunning(false)
        world.sonnelves.setRunning(false)
        world.glytcher.setRunning(false)
        onDeath?(killedBy)
    }

    func revive() {
        guard isDead else { return }
        isDead = false
        resetForCurrentObjective()
        onMessage?(L10n.tr("msg.revived"))
        configure(for: objective)
    }

    /// Pause menu: go back to the start of the current objective and keep inventory.
    func restartCheckpoint() {
        guard objective != .won else { return }
        isDead = false
        resetForCurrentObjective()
        onMessage?(L10n.tr("msg.checkpoint"))
        configure(for: objective)
    }

    func refreshLanguage() {
        lastHUD = ""
        switch objective {
        case .collectMetal: onObjective?(L10n.tr("obj1"))
        case .buildRoads: onObjective?(L10n.tr("obj2"))
        case .metalRoom:
            onObjective?(L10n.tr(roomPhase == .goToHole ? "obj3" : "obj3.run"))
        case .giantHouse: onObjective?(L10n.tr("obj4"))
        case .escapeVillage, .escapeRed: onObjective?(L10n.tr("obj5"))
        case .sonnelvesZigzag: onObjective?(L10n.tr("obj6"))
        case .glytcherCave: onObjective?(L10n.tr("obj7"))
        case .glytcherBoss: onObjective?(L10n.tr("obj8"))
        case .findFinalLevers, .elevatorEnd, .won: break
        }
        updateInteractHint()
        emitInventory()
        world.refreshLocalizedProps()
    }

    private func emitInventory() {
        onInventory?(world.flashlightTaken, world.tapeTaken)
    }

    private func resetForCurrentObjective() {
        world.player.setHidden(false)
        world.godRed.park()
        world.sonnelves.park()
        world.glytcher.park()
        redChasing = false
        sonChasing = false
        glytcherChasing = false
        falling = false
        doorBreakStarted = false
        world.leaveMetalRoom()
        world.resetMetalDoor()
        world.goalBeam.isHidden = true

        switch objective {
        case .collectMetal:
            metalCarried = 0
            world.restoreAllMetals()
            world.respawnPlayer()

        case .buildRoads:
            metalCarried = 0
            world.respawnPlayer()

        case .metalRoom:
            roomPhase = .goToHole
            hangDone = false
            world.respawnPlayer()
            showBeam(at: world.holeCenter)

        case .giantHouse:
            giantLeversTaken = 0
            tookLockedLever = false
            tookTunnelLever = false
            tookWaterLever = false
            waitingEscapeDoor = false
            world.showGiantHouse(true)
            world.player.place(at: world.littleMetalRoomPos, yaw: 0)
            world.sonnelves.spawn(at: SIMD3<Float>(world.giantHouseOrigin.x, 40, world.giantHouseOrigin.z + 30))
            sonChasing = true

        case .escapeVillage, .escapeRed:
            surviveTimer = escapeDeadline
            world.player.place(at: world.spawn, yaw: world.spawnYaw)
            spawnRedBehindPlayer()
            showBeam(at: world.exitGoal)

        case .sonnelvesZigzag, .glytcherCave, .glytcherBoss, .findFinalLevers, .elevatorEnd:
            // configure() re-places the player for these
            break

        case .won:
            break
        }
    }

    private func win() {
        objective = .won
        redChasing = false
        sonChasing = false
        glytcherChasing = false
        world.godRed.park()
        world.sonnelves.park()
        world.glytcher.park()
        world.goalBeam.isHidden = true
        world.player.setHidden(false)
        onSaveProgress?(-1)
        onActionButtons?(ActionButtons())
        onWin?()
    }

    func restart() {
        start(at: nil)
    }

    private func fullReset() {
        metalCarried = 0
        metalDeposited = 0
        broughtToHouse = false
        giantLeversTaken = 0
        tookLockedLever = false
        tookTunnelLever = false
        tookWaterLever = false
        waitingEscapeDoor = false
        bossPhase = .run1
        glytcherFrozen = false
        glytcherStun = 0
        holeCodeDone = false
        falling = false
        doorBreakStarted = false
        cutsceneDoorPlayed = false
        sonCeilingPlayed = false
        catchGrace = 0
        roomPhase = .goToHole
        holeCodeProgress.removeAll()
        resetHealth()
        hangDone = false
        world.resetHoleCode()
        redChasing = false
        sonChasing = false
        glytcherChasing = false
        world.forceNoHoles = false
        world.restoreAllMetals()
        world.restorePortableLevers()
        world.showPortableLevers(false)
        world.showFinalPortableLevers(false)
        world.showLeverCarrySetup(false)
        world.showGiantHouse(false)
        world.showEndArea(.none)
        world.resetMetalDoor()
        world.showChoiceDoors(false)
        world.showElevator(false)
        world.clearRoads()
        world.leaveMetalRoom()
        world.godRed.park()
        world.sonnelves.park()
        world.glytcher.park()
        world.respawnPlayer()
    }

    private func setHUD(_ text: String) {
        if text != lastHUD {
            lastHUD = text
            onHUD?(text)
        }
    }

    #if DEBUG
    /// Stage readable App Store shots: keep monsters posed in view, no chase deaths.
    func prepareAppStoreScreenshot() {
        catchGrace = 999
        redChasing = false
        sonChasing = false
        glytcherChasing = false

        switch objective {
        case .collectMetal, .buildRoads:
            world.player.place(at: world.spawn, yaw: 0)
            lookAt(world.depositHouse, pitch: -0.18)

        case .escapeVillage, .escapeRed:
            world.player.place(at: SIMD3<Float>(0, 0, 62), yaw: 0)
            world.godRed.spawn(at: SIMD3<Float>(0, 0, 50))
            lookAt(world.godRed.node.simdPosition, pitch: -0.05)

        case .giantHouse:
            world.showGiantHouse(true)
            let stand = SIMD3<Float>(world.giantHouseOrigin.x, 0, world.giantHouseOrigin.z + 18)
            world.player.place(at: stand, yaw: Float.pi)
            world.sonnelves.spawn(at: SIMD3<Float>(world.giantHouseOrigin.x, 0, world.giantHouseOrigin.z + 6))
            lookAt(world.sonnelves.node.simdPosition, pitch: -0.04)

        case .sonnelvesZigzag:
            world.showEndArea(.zigzag)
            // Stand in the first left-turn corridor so walls and SONNELVES read clearly.
            world.player.place(at: SIMD3<Float>(world.zigzagOrigin.x - 1, 0, world.zigzagOrigin.z - 5.5), yaw: 0)
            world.sonnelves.spawn(at: SIMD3<Float>(world.zigzagOrigin.x - 9, 0, world.zigzagOrigin.z - 8))
            lookAt(world.sonnelves.node.simdPosition, pitch: -0.05)

        case .glytcherCave:
            world.showEndArea(.cave)
            if let first = world.cavePlatforms.first {
                world.player.place(at: first, yaw: 0)
            }
            world.glytcher.spawn(at: SIMD3<Float>(world.caveOrigin.x, 0, world.caveOrigin.z - 28))
            if let last = world.cavePlatforms.dropFirst().first {
                lookAt(last, pitch: -0.22)
            }

        case .glytcherBoss where ProcessInfo.processInfo.arguments.contains("-Elevator"):
            world.showEndArea(.boss)
            bossPhase = .escape
            world.openBossGate(0)
            world.openBossGate(1)
            world.player.place(at: world.bossPos(140), yaw: 0)
        case .glytcherBoss:
            world.showEndArea(.boss)
            world.player.place(at: world.bossPos(0), yaw: 0)
            world.glytcher.spawn(at: world.bossPos(10))
            lookAt(world.glytcher.node.simdPosition, pitch: -0.04)

        case .metalRoom:
            lookAt(world.holeCenter, pitch: -0.2)

        default:
            world.player.setLook(yaw: world.player.yaw, pitch: -0.16)
        }
    }

    func prepareFeatureScreenshot(_ name: String) {
        catchGrace = 999
        redChasing = false
        sonChasing = false
        glytcherChasing = false
        switch name {
        case "house":
            if let house = world.housePositions.first(where: { abs($0.x - 28) > 1 || abs($0.z - 28) > 1 }) {
                world.player.place(at: SIMD3<Float>(house.x, 0, house.z), yaw: 0)
                lookAt(SIMD3<Float>(house.x + 1.35, 1.35, house.z), pitch: -0.05)
            }
        case "secret":
            let wall = SIMD3<Float>(world.secretHousePos.x - world.secretHouseHalf - 5.4, 0, world.secretHousePos.z)
            world.player.place(at: wall, yaw: -Float.pi / 2)
            lookAt(SIMD3<Float>(world.secretHousePos.x - world.secretHouseHalf, 1.7, world.secretHousePos.z), pitch: -0.02)
        case "inside":
            world.enterSecretHouse()
            lookAt(world.secretHousePos + SIMD3<Float>(0.4, 1.6, -0.4), pitch: -0.08)
        case "tv":
            world.enterSecretHouse()
            world.player.place(at: world.secretHousePos + SIMD3<Float>(1.4, 0, -0.6), yaw: 0)
            lookAt(world.secretHousePos + SIMD3<Float>(1.55, 0.95, 1.35), pitch: -0.28)
        case "hole":
            world.player.place(at: SIMD3<Float>(0, 0, 8), yaw: Float.pi)
            lookAt(world.holeCenter, pitch: -0.22)
        case "chase", "chaseLit":
            if name == "chaseLit" { world.giveFlashlight() }
            world.enterMetalRoom()
            world.setDarkLevel(true)
            roomPhase = .chase
            world.player.place(at: SIMD3<Float>(world.lavaAt - 8, world.roomY, 0), yaw: -Float.pi / 2)
            world.godRed.spawn(at: SIMD3<Float>(world.lavaAt - 18, world.roomY, 0))
            lookAt(SIMD3<Float>(world.lavaAt, world.roomY + 0.2, 0), pitch: -0.18)
            setActionButtons()
            world.goalBeam.isHidden = true
            onObjective?(L10n.tr("obj3.run"))
            onHUD?(L10n.tr("hud.chase_start"))
        case "red":
            world.godRed.spawn(at: SIMD3<Float>(world.spawn.x, 0, world.spawn.z - 6))
            lookAt(world.godRed.node.simdPosition, pitch: -0.02)
        case "son":
            world.sonnelves.spawn(at: SIMD3<Float>(world.spawn.x, 0, world.spawn.z - 6))
            lookAt(world.sonnelves.node.simdPosition, pitch: -0.02)
        case "corpse":
            world.player.place(at: SIMD3<Float>(6, 0, 64), yaw: Float.pi)
            lookAt(SIMD3<Float>(6, 0.4, 60), pitch: -0.35)
        default:
            break
        }
    }

    private func lookAt(_ target: SIMD3<Float>, pitch: Float) {
        let dx = target.x - world.player.position.x
        let dz = target.z - world.player.position.z
        world.player.setLook(yaw: atan2(-dx, -dz), pitch: pitch)
    }
    #endif
}
