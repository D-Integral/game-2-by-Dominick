//
//  lego_morts_one_3dTests.swift
//  lego-morts-one-3dTests
//
//  Created by Dmytro Skorokhod on 12.11.2026.
//

import Testing
@testable import lego_morts_one_3d

struct lego_morts_one_3dTests {

    @MainActor @Test func lavaAndBarriers() {
        let world = GameWorld()
        let d = GameDirector(world: world)
        var deaths: [Killer] = []
        var hits = 0
        d.onDeath = { deaths.append($0) }
        d.onBloodDamage = { _ in hits += 1 }
        d.start(at: 2)
        d.prepareFeatureScreenshot("chase")

        world.player.setCrouching(true)
        world.player.position.x = world.chaseBarriers[0]
        d.update(dt: 0.01, move: .zero)
        #expect(hits == 0)

        world.player.setCrouching(false)
        for x in world.chaseBarriers.prefix(2) {
            world.player.position.x = x
            d.update(dt: 0.01, move: .zero)
            d.update(dt: 0.01, move: .zero)
        }
        #expect(hits == 2 && deaths.isEmpty)
        world.player.position.x = world.chaseBarriers[2]
        d.update(dt: 0.01, move: .zero)
        #expect(deaths == [.damage])

        d.revive()
        d.prepareFeatureScreenshot("chase")
        world.player.position.x = world.lavaAt
        d.update(dt: 0.01, move: .zero)
        #expect(deaths == [.damage, .lava])

    }

    @MainActor @Test func bossHallway() {
        let world = GameWorld()
        let d = GameDirector(world: world)
        var deaths: [Killer] = []
        d.onDeath = { deaths.append($0) }
        d.onCutscene = { _, done in done() }
        d.start(at: GameDirector.Objective.glytcherBoss.rawValue)
        var won = false
        var buttons = GameDirector.ActionButtons()
        var messages: [String] = []
        d.onWin = { won = true }
        d.onActionButtons = { buttons = $0 }
        d.onMessage = { messages.append($0) }
        for _ in 0..<3000 where !won && deaths.isEmpty {
            if buttons.freeze { d.tapFreeze() } else if buttons.cut { d.tapCut() }
            let dist = world.bossDistance(world.player.position)
            if abs(dist - 86) < 0.3 || abs(dist - 116) < 0.3 { d.tapJump() }
            d.update(dt: 1 / 60, move: SIMD2<Float>(0, 1))
        }
        #expect(deaths.isEmpty)
        #expect(won)
        #expect(messages.contains(L10n.tr("msg.boss_speech")))
    }

    @MainActor @Test func tapeAndTVInSecretHouse() {
        let world = GameWorld()
        let d = GameDirector(world: world)
        d.onCutscene = { _, done in done() }
        d.start()
        world.enterSecretHouse()
        #expect(!world.tapeTaken)
        // Tape sits on the table at local (1.15, 0.88, 1.35) inside the secret house.
        let tape = world.secretHousePos + SIMD3<Float>(1.15, 0, 1.35)
        world.player.place(at: tape, yaw: 0)
        #expect(d.canTapInteract())
        d.tryInteract()
        #expect(world.tapeTaken)
        let tv = world.secretHousePos + SIMD3<Float>(1.9, 0, 1.28)
        world.player.place(at: tv, yaw: 0)
        #expect(world.nearTV(at: world.player.position))
        var heardTV = false
        d.onSpeakTV = { heardTV = true }
        d.tryInteract()
        #expect(heardTV)
    }

}
