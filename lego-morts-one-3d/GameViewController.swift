//
 //  GameViewController.swift
//  lego-morts-one-3d
//
//  Village Deads by Dominick Skorokhod — first-person horror survival game.
//  Left finger = move. Right finger = look (works while moving).
//  Tap near a locker (or the hint) to hide / leave.
//

import UIKit
import SceneKit
import simd

final class GameViewController: UIViewController {

    private var sceneView: SCNView!
    private var world: GameWorld!
    private var director: GameDirector!
    private let cutscenes = CutscenePlayer()
    private var menuView: MainMenuView?
    private var pauseMenu: PauseMenuView?
    private var isPaused = false

    private var displayLink: CADisplayLink?
    private var lastTime: CFTimeInterval = 0
    private var moveInput = SIMD2<Float>(0, 0)
    private var gameStarted = false
    private var hasFlashlight = false
    private var hasTape = false

    private var moveTouch: UITouch?
    private var lookTouch: UITouch?
    private var moveOrigin = CGPoint.zero
    private let joyRadius: CGFloat = 55

    private var tapTouch: UITouch?
    private var tapStart = CGPoint.zero

    private let objectiveLabel = UILabel()
    private let hudLabel = UILabel()
    private let messageLabel = UILabel()
    private let hintLabel = UILabel()
    private let interactLabel = UILabel()
    private let inventoryView = UIView()
    private let inventoryLabel = UILabel()
    private let inventorySlot = UIImageView()
    private let crosshair = UIView()
    private let joyBase = UIView()
    private let joyKnob = UIView()
    private let deathView = UIView()
    private let deathLabel = UILabel()
    private let jumpscareView = UIView()
    private let jumpscareLabel = UILabel()
    private let winView = UIView()
    private let bloodOverlay = UIView()
    private let blackoutView = UIView()
    private let blackoutLabel = UILabel()
    private let jumpButton = UIButton(type: .system)
    private let crouchButton = UIButton(type: .system)
    private let freezeButton = UIButton(type: .system)
    private let cutButton = UIButton(type: .system)
    private let pauseButton = UIButton(type: .system)
    private let visionOverlay = UIView()
    private var winLabel: UILabel?

    private var clearMessageWork: DispatchWorkItem?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        view.isMultipleTouchEnabled = true

        setupScene()
        setupUI()
        setupDirectorCallbacks()
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged),
                                               name: GameSettings.changed, object: nil)
        applyVision()
        AudioManager.shared.startMusic()
        showMainMenu()
        applyAppStoreScreenshotLaunch()
    }

    /// Debug-only launch modes used to capture App Store screenshots.
    private func applyAppStoreScreenshotLaunch() {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-AppStoreScreenshot"), i + 1 < args.count else { return }
        switch args[i + 1] {
        case "menu":
            break
        case "intro":
            beginNewGame()
        case "house", "secret", "inside", "tv", "hole", "chase", "chaseLit", "red", "corpse", "son", "sonLit":
            menuView?.removeFromSuperview()
            menuView = nil
            let name = args[i + 1]
            let raw = name == "sonLit" ? 3 : (name == "hole" || name.hasPrefix("chase") ? 2 : 0)
            startGameplay(at: raw, quiet: true, flashlight: name == "sonLit", tape: false)
            director.prepareFeatureScreenshot(name)
        case "win":
            menuView?.removeFromSuperview()
            menuView = nil
            startGameplay(at: 0, quiet: true)
            playWinBlackout()
        default:
            guard let raw = Int(args[i + 1]) else { return }
            menuView?.removeFromSuperview()
            menuView = nil
            startGameplay(at: raw, quiet: true)
        }
        #endif
    }

    // MARK: Setup

    private func setupScene() {
        let scn = SCNView(frame: view.bounds)
        scn.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scn.backgroundColor = .black
        scn.isPlaying = true
        scn.antialiasingMode = .multisampling2X
        scn.isUserInteractionEnabled = false
        view.addSubview(scn)
        sceneView = scn

        world = GameWorld()
        scn.scene = world.scene
        scn.pointOfView = world.player.cameraNode

        director = GameDirector(world: world)
    }

    private func setupDirectorCallbacks() {
        director.onObjective = { [weak self] text in
            Self.onMain { self?.objectiveLabel.text = text }
        }
        director.onHUD = { [weak self] text in
            Self.onMain { self?.hudLabel.text = text }
        }
        director.onMessage = { [weak self] text in
            Self.onMain { self?.showMessage(text) }
        }
        director.onDeath = { [weak self] killer in
            Self.onMain { self?.playKillThenDeath(killedBy: killer) }
        }
        director.onWin = { [weak self] in
            Self.onMain {
                SaveGameStore.markActiveFinished()
                self?.playWinBlackout()
            }
        }
        director.onBloodDamage = { [weak self] health in
            Self.onMain { self?.flashBloodMarks(health: health) }
        }
        director.onClearBlood = { [weak self] in
            Self.onMain {
                self?.bloodOverlay.layer.removeAllAnimations()
                self?.bloodOverlay.isHidden = true
            }
        }
        director.onInventory = { [weak self] hasFlashlight, hasTape in
            Self.onMain { self?.updateInventory(hasFlashlight: hasFlashlight, hasTape: hasTape) }
        }
        director.onFlashlightTaken = {
            Self.onMain {
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("-AppStoreScreenshot") { return }
                #endif
                SaveGameStore.saveFlashlight()
            }
        }
        director.onTapeTaken = {
            Self.onMain {
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("-AppStoreScreenshot") { return }
                #endif
                SaveGameStore.saveTape()
            }
        }
        director.onSpeakGlytcher = {
            Self.onMain { AudioManager.shared.speakGlytcher() }
        }
        director.onSpeakTV = {
            Self.onMain { AudioManager.shared.speakTV() }
        }
        director.onInteractHint = { [weak self] text in
            Self.onMain {
                self?.interactLabel.text = text
                self?.interactLabel.isHidden = (text == nil)
            }
        }
        director.onCutscene = { [weak self] kind, done in
            Self.onMain { self?.playStoryCutscene(kind, completion: done) }
        }
        director.onSaveProgress = { raw in
            if raw < 0 {
                SaveGameStore.markActiveFinished()
            } else {
                SaveGameStore.updateActive(objectiveRaw: raw)
            }
        }
        director.onActionButtons = { [weak self] buttons in
            Self.onMain {
                self?.jumpButton.isHidden = !buttons.jump
                self?.crouchButton.isHidden = !buttons.crouch
                self?.freezeButton.isHidden = !buttons.freeze
                self?.cutButton.isHidden = !buttons.cut
            }
        }
    }

    private func setupUI() {
        objectiveLabel.font = .systemFont(ofSize: 18, weight: .heavy)
        objectiveLabel.textColor = UIColor(red: 1.0, green: 0.3, blue: 0.3, alpha: 1)
        objectiveLabel.textAlignment = .center
        objectiveLabel.numberOfLines = 0
        styleShadow(objectiveLabel)
        objectiveLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(objectiveLabel)

        hudLabel.font = .systemFont(ofSize: 20, weight: .bold)
        hudLabel.textColor = .white
        hudLabel.textAlignment = .center
        hudLabel.numberOfLines = 0
        styleShadow(hudLabel)
        hudLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(hudLabel)

        messageLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        messageLabel.textColor = UIColor(red: 1.0, green: 0.95, blue: 0.6, alpha: 1)
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0
        messageLabel.alpha = 0
        styleShadow(messageLabel)
        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(messageLabel)

        hintLabel.text = L10n.tr("hud.controls")
        hintLabel.font = .systemFont(ofSize: 12, weight: .medium)
        hintLabel.textColor = UIColor(white: 0.7, alpha: 1)
        hintLabel.textAlignment = .center
        hintLabel.numberOfLines = 2
        hintLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(hintLabel)

        interactLabel.font = .systemFont(ofSize: 16, weight: .bold)
        interactLabel.textColor = UIColor(red: 0.5, green: 1.0, blue: 0.7, alpha: 1)
        interactLabel.textAlignment = .center
        interactLabel.numberOfLines = 0
        interactLabel.isHidden = true
        styleShadow(interactLabel)
        interactLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(interactLabel)

        inventoryView.backgroundColor = UIColor(white: 0, alpha: 0.55)
        inventoryView.layer.cornerRadius = 10
        inventoryView.layer.borderWidth = 1
        inventoryView.layer.borderColor = UIColor(white: 1, alpha: 0.3).cgColor
        inventoryView.isUserInteractionEnabled = false
        inventoryView.accessibilityIdentifier = "inventory"
        inventoryView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(inventoryView)
        inventorySlot.contentMode = .scaleAspectFit
        inventorySlot.image = UIImage(systemName: "flashlight.on.fill")
        inventoryLabel.font = .systemFont(ofSize: 12, weight: .bold)
        inventoryLabel.textColor = .white
        inventoryLabel.numberOfLines = 2
        let invStack = UIStackView(arrangedSubviews: [inventorySlot, inventoryLabel])
        invStack.spacing = 8
        invStack.alignment = .center
        invStack.translatesAutoresizingMaskIntoConstraints = false
        inventoryView.addSubview(invStack)
        NSLayoutConstraint.activate([
            inventorySlot.widthAnchor.constraint(equalToConstant: 22),
            inventorySlot.heightAnchor.constraint(equalToConstant: 26),
            invStack.topAnchor.constraint(equalTo: inventoryView.topAnchor, constant: 6),
            invStack.bottomAnchor.constraint(equalTo: inventoryView.bottomAnchor, constant: -6),
            invStack.leadingAnchor.constraint(equalTo: inventoryView.leadingAnchor, constant: 10),
            invStack.trailingAnchor.constraint(equalTo: inventoryView.trailingAnchor, constant: -10),
            inventoryView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 14),
            inventoryView.topAnchor.constraint(equalTo: hudLabel.bottomAnchor, constant: 10)
        ])
        updateInventory(hasFlashlight: false, hasTape: false)

        visionOverlay.isUserInteractionEnabled = false
        visionOverlay.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(visionOverlay)
        NSLayoutConstraint.activate([
            visionOverlay.topAnchor.constraint(equalTo: view.topAnchor),
            visionOverlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            visionOverlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            visionOverlay.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        crosshair.backgroundColor = UIColor(white: 1, alpha: 0.6)
        crosshair.frame = CGRect(x: 0, y: 0, width: 6, height: 6)
        crosshair.layer.cornerRadius = 3
        view.addSubview(crosshair)

        joyBase.backgroundColor = UIColor(white: 1, alpha: 0.12)
        joyBase.layer.borderColor = UIColor(white: 1, alpha: 0.4).cgColor
        joyBase.layer.borderWidth = 2
        joyBase.frame = CGRect(x: 0, y: 0, width: joyRadius * 2, height: joyRadius * 2)
        joyBase.layer.cornerRadius = joyRadius
        joyBase.isHidden = true
        view.addSubview(joyBase)

        joyKnob.backgroundColor = UIColor(white: 1, alpha: 0.35)
        joyKnob.frame = CGRect(x: 0, y: 0, width: 50, height: 50)
        joyKnob.layer.cornerRadius = 25
        joyKnob.isHidden = true
        view.addSubview(joyKnob)

        jumpscareView.backgroundColor = .clear
        jumpscareView.isHidden = true
        jumpscareView.isUserInteractionEnabled = false
        jumpscareView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(jumpscareView)
        jumpscareLabel.font = .systemFont(ofSize: 34, weight: .black)
        jumpscareLabel.textColor = .red
        jumpscareLabel.textAlignment = .center
        jumpscareLabel.numberOfLines = 0
        jumpscareLabel.translatesAutoresizingMaskIntoConstraints = false
        jumpscareView.addSubview(jumpscareLabel)
        pinCenter(jumpscareLabel, in: jumpscareView)

        deathView.backgroundColor = .black
        deathView.isHidden = true
        deathView.isUserInteractionEnabled = false
        deathView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(deathView)
        deathLabel.text = L10n.tr("hud.death")
        deathLabel.textColor = .white
        deathLabel.font = .systemFont(ofSize: 26, weight: .heavy)
        deathLabel.textColor = .white
        deathLabel.textAlignment = .center
        deathLabel.numberOfLines = 0
        deathLabel.translatesAutoresizingMaskIntoConstraints = false
        deathView.addSubview(deathLabel)
        pinCenter(deathLabel, in: deathView)

        winView.backgroundColor = .black

        bloodOverlay.backgroundColor = .clear
        bloodOverlay.isUserInteractionEnabled = false
        bloodOverlay.isHidden = true
        bloodOverlay.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bloodOverlay)

        blackoutView.backgroundColor = .black
        blackoutView.isHidden = true
        blackoutView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(blackoutView)
        blackoutLabel.font = .systemFont(ofSize: 26, weight: .heavy)
        blackoutLabel.textColor = .white
        blackoutLabel.textAlignment = .center
        blackoutLabel.numberOfLines = 0
        blackoutLabel.translatesAutoresizingMaskIntoConstraints = false
        blackoutView.addSubview(blackoutLabel)
        pinCenter(blackoutLabel, in: blackoutView)
        winView.isHidden = true
        winView.isUserInteractionEnabled = false
        winView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(winView)
        let winLabel = makeOverlayLabel(L10n.tr("hud.win"))
        winLabel.textColor = UIColor(red: 0.6, green: 1.0, blue: 0.7, alpha: 1)
        winView.addSubview(winLabel)
        pinCenter(winLabel, in: winView)
        self.winLabel = winLabel

        setupActionButtons()
        setupPauseButton()
        setGameplayHUDHidden(true)

        NSLayoutConstraint.activate([
            objectiveLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            objectiveLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            objectiveLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -116),

            hudLabel.topAnchor.constraint(equalTo: objectiveLabel.bottomAnchor, constant: 8),
            hudLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            hudLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            messageLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            messageLabel.topAnchor.constraint(equalTo: view.centerYAnchor, constant: 70),
            messageLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            messageLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),

            interactLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            interactLabel.bottomAnchor.constraint(equalTo: hintLabel.topAnchor, constant: -10),
            interactLabel.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -32),

            hintLabel.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -10),
            hintLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            hintLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            jumpscareView.topAnchor.constraint(equalTo: view.topAnchor),
            jumpscareView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            jumpscareView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            jumpscareView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bloodOverlay.topAnchor.constraint(equalTo: view.topAnchor),
            bloodOverlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            bloodOverlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bloodOverlay.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            blackoutView.topAnchor.constraint(equalTo: view.topAnchor),
            blackoutView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            blackoutView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            blackoutView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            deathView.topAnchor.constraint(equalTo: view.topAnchor),
            deathView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            deathView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            deathView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            winView.topAnchor.constraint(equalTo: view.topAnchor),
            winView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            winView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            winView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    private func setupActionButtons() {
        func styleAction(_ b: UIButton, title: String, color: UIColor) {
            b.setTitle(title, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 14, weight: .bold)
            b.setTitleColor(.white, for: .normal)
            b.backgroundColor = color
            b.layer.cornerRadius = 10
            b.isHidden = true
            b.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(b)
            b.widthAnchor.constraint(equalToConstant: 108).isActive = true
            b.heightAnchor.constraint(equalToConstant: 44).isActive = true
        }
        styleAction(jumpButton, title: L10n.tr("btn.jump"), color: UIColor(red: 0.1, green: 0.45, blue: 0.85, alpha: 0.92))
        styleAction(crouchButton, title: L10n.tr("btn.crouch"), color: UIColor(red: 0.35, green: 0.35, blue: 0.15, alpha: 0.92))
        styleAction(freezeButton, title: L10n.tr("btn.freeze"), color: UIColor(red: 0.15, green: 0.45, blue: 0.9, alpha: 0.92))
        styleAction(cutButton, title: L10n.tr("btn.cut"), color: UIColor(red: 0.7, green: 0.1, blue: 0.15, alpha: 0.92))

        jumpButton.addTarget(self, action: #selector(tapJump), for: .touchUpInside)
        crouchButton.addTarget(self, action: #selector(tapCrouch), for: .touchUpInside)
        freezeButton.addTarget(self, action: #selector(tapFreeze), for: .touchUpInside)
        cutButton.addTarget(self, action: #selector(tapCut), for: .touchUpInside)

        NSLayoutConstraint.activate([
            jumpButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            jumpButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -56),
            crouchButton.trailingAnchor.constraint(equalTo: jumpButton.trailingAnchor),
            crouchButton.bottomAnchor.constraint(equalTo: jumpButton.topAnchor, constant: -10),
            freezeButton.trailingAnchor.constraint(equalTo: jumpButton.trailingAnchor),
            freezeButton.bottomAnchor.constraint(equalTo: jumpButton.bottomAnchor),
            cutButton.trailingAnchor.constraint(equalTo: jumpButton.trailingAnchor),
            cutButton.bottomAnchor.constraint(equalTo: jumpButton.bottomAnchor)
        ])
    }

    private func setupPauseButton() {
        pauseButton.setTitle(L10n.tr("btn.pause"), for: .normal)
        pauseButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .bold)
        pauseButton.setTitleColor(.white, for: .normal)
        pauseButton.backgroundColor = UIColor(red: 0.15, green: 0.15, blue: 0.18, alpha: 0.92)
        pauseButton.layer.cornerRadius = 10
        pauseButton.isHidden = true
        pauseButton.translatesAutoresizingMaskIntoConstraints = false
        pauseButton.addTarget(self, action: #selector(tapPause), for: .touchUpInside)
        view.addSubview(pauseButton)
        NSLayoutConstraint.activate([
            pauseButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            pauseButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            pauseButton.widthAnchor.constraint(equalToConstant: 92),
            pauseButton.heightAnchor.constraint(equalToConstant: 40)
        ])
    }

    @objc private func tapJump() { director.tapJump() }
    @objc private func tapCrouch() { director.tapCrouch() }
    @objc private func tapFreeze() { director.tapFreeze() }
    @objc private func tapCut() { director.tapCut() }
    @objc private func tapPause() { pauseGame() }

    private func setGameplayHUDHidden(_ hidden: Bool) {
        objectiveLabel.isHidden = hidden
        hudLabel.isHidden = hidden
        hintLabel.isHidden = hidden
        crosshair.isHidden = hidden
        inventoryView.isHidden = hidden
        interactLabel.isHidden = hidden || interactLabel.text == nil
        pauseButton.isHidden = hidden || isPaused
    }

    private func updateInventory(hasFlashlight: Bool, hasTape: Bool) {
        self.hasFlashlight = hasFlashlight
        self.hasTape = hasTape
        let empty = !hasFlashlight && !hasTape
        inventorySlot.tintColor = empty ? UIColor(white: 0.4, alpha: 1) : .systemYellow
        var names: [String] = []
        if hasFlashlight { names.append(L10n.tr("item.flashlight")) }
        if hasTape { names.append(L10n.tr("item.tape")) }
        inventoryLabel.text = L10n.tr("hud.inventory") + "\n" + (empty ? L10n.tr("item.empty") : names.joined(separator: " + "))
    }

    private func applyVision() {
        world.player.applyVision()
        let v = GameSettings.vision
        if v < 1 {
            visionOverlay.backgroundColor = UIColor.black.withAlphaComponent(CGFloat((1 - v) * 0.55))
        } else if v > 1 {
            visionOverlay.backgroundColor = UIColor.white.withAlphaComponent(CGFloat((v - 1) * 0.22))
        } else {
            visionOverlay.backgroundColor = .clear
        }
        view.insertSubview(visionOverlay, aboveSubview: sceneView)
        if let menuView { view.bringSubviewToFront(menuView) }
        if let pauseMenu { view.bringSubviewToFront(pauseMenu) }
        view.bringSubviewToFront(pauseButton)
    }

    @objc private func settingsChanged() {
        applyVision()
        refreshLanguage()
    }

    private func refreshLanguage() {
        hintLabel.text = L10n.tr("hud.controls")
        deathLabel.text = L10n.tr("hud.death")
        winLabel?.text = L10n.tr("hud.win")
        jumpButton.setTitle(L10n.tr("btn.jump"), for: .normal)
        crouchButton.setTitle(L10n.tr("btn.crouch"), for: .normal)
        freezeButton.setTitle(L10n.tr("btn.freeze"), for: .normal)
        cutButton.setTitle(L10n.tr("btn.cut"), for: .normal)
        pauseButton.setTitle(L10n.tr("btn.pause"), for: .normal)
        updateInventory(hasFlashlight: hasFlashlight, hasTape: hasTape)
        menuView?.refreshLanguage()
        pauseMenu?.reload()
        if gameStarted { director.refreshLanguage() }
    }

    private func pauseGame() {
        guard gameStarted, !isPaused, deathView.isHidden, winView.isHidden, blackoutView.isHidden else { return }
        guard !director.isPlayingCutscene else { return }
        isPaused = true
        resetInput()
        pauseButton.isHidden = true
        AudioManager.shared.pauseMusic()
        let menu = PauseMenuView(frame: view.bounds)
        menu.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        menu.onContinue = { [weak self] in self?.resumeGame() }
        menu.onItems = { [weak self] in
            guard let self else { return }
            self.pauseMenu?.showItems(flashlight: self.hasFlashlight, tape: self.hasTape)
        }
        menu.onRestartCheckpoint = { [weak self] in self?.restartCheckpoint() }
        menu.onLeave = { [weak self] in self?.leaveGame() }
        menu.settingsPanel.onLanguageChanged = { [weak self] in self?.refreshLanguage() }
        view.addSubview(menu)
        pauseMenu = menu
    }

    private func resumeGame() {
        isPaused = false
        pauseMenu?.removeFromSuperview()
        pauseMenu = nil
        lastTime = 0
        AudioManager.shared.resumeMusic()
        setGameplayHUDHidden(!gameStarted)
    }

    private func restartCheckpoint() {
        resumeGame()
        director.restartCheckpoint()
        showMessage(L10n.tr("msg.checkpoint"))
    }

    private func leaveGame() {
        isPaused = false
        pauseMenu?.removeFromSuperview()
        pauseMenu = nil
        resetInput()
        AudioManager.shared.stopSpeech()
        AudioManager.shared.stopMusic()
        gameStarted = false
        setGameplayHUDHidden(true)
        deathView.isHidden = true
        winView.isHidden = true
        blackoutView.isHidden = true
        showMainMenu()
        AudioManager.shared.startMusic()
    }

    // MARK: Menu / intro / cutscenes

    private func showMainMenu() {
        menuView?.removeFromSuperview()
        let menu = MainMenuView(frame: view.bounds)
        menu.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        menu.refreshContinue()
        menu.onNewGame = { [weak self] in self?.beginNewGame() }
        menu.onContinueSlot = { [weak self] slot in self?.beginContinue(slot: slot) }
        menu.onSettings = { }
        menu.onLanguageChanged = { [weak self] in self?.refreshLanguage() }
        view.addSubview(menu)
        menuView = menu
        setGameplayHUDHidden(true)
        gameStarted = false
    }

    private func beginNewGame() {
        menuView?.removeFromSuperview()
        menuView = nil
        _ = SaveGameStore.createNewGame()
        playIntro { [weak self] in
            self?.startGameplay(at: nil)
        }
    }

    private func beginContinue(slot: SaveGameStore.Slot) {
        menuView?.removeFromSuperview()
        menuView = nil
        SaveGameStore.setActive(id: slot.id)
        startGameplay(at: slot.objectiveRaw, flashlight: slot.flashlight == true, tape: slot.tape == true)
    }

    private func startGameplay(at objectiveRaw: Int?, quiet: Bool = false, flashlight: Bool = false, tape: Bool = false) {
        gameStarted = true
        isPaused = false
        setGameplayHUDHidden(false)
        AudioManager.shared.startMusic()
        director.start(at: objectiveRaw, flashlight: flashlight, tape: tape)
        applyVision()
        if !quiet {
            if objectiveRaw != nil {
                showMessage(L10n.tr("hud.continue"))
            } else {
                showMessage(L10n.tr("hud.start_hint"))
            }
        }
        if displayLink == nil {
            let link = CADisplayLink(target: self, selector: #selector(step(_:)))
            link.add(to: .main, forMode: .common)
            displayLink = link
        }
        lastTime = 0
    }

    private func playIntro(completion: @escaping () -> Void) {
        let red = UIColor(red: 0.25, green: 0, blue: 0, alpha: 1)
        cutscenes.play(on: view, beats: [
            .init(title: L10n.tr("intro.expert.title"),
                  body: L10n.tr("intro.expert.body"),
                  duration: 7.0,
                  background: UIColor(red: 0.04, green: 0.04, blue: 0.06, alpha: 1)),
            .init(title: L10n.tr("intro.city.title"),
                  body: L10n.tr("intro.city.body"),
                  duration: 4.5,
                  background: UIColor(red: 0.05, green: 0.02, blue: 0.08, alpha: 1)),
            .init(title: L10n.tr("intro.feeds.title"),
                  body: L10n.tr("intro.feeds.body"),
                  duration: 4.0,
                  background: red),
            .init(title: L10n.tr("intro.escape.title"),
                  body: L10n.tr("intro.escape.body"),
                  duration: 4.5,
                  background: UIColor(red: 0.02, green: 0.05, blue: 0.12, alpha: 1))
        ], completion: completion)
    }

    private func playStoryCutscene(_ kind: GameDirector.CutsceneKind, completion: @escaping () -> Void) {
        let beats: [CutscenePlayer.Beat]
        switch kind {
        case .wakeVillage:
            beats = [
                .init(title: L10n.tr("cut.wake.title"),
                      body: L10n.tr("cut.wake.body"),
                      duration: 4.0,
                      background: UIColor(red: 0.08, green: 0.1, blue: 0.05, alpha: 1))
            ]
        case .redTakesRock:
            beats = [
                .init(title: L10n.tr("cut.rock.title"),
                      body: L10n.tr("cut.rock.body"),
                      duration: 3.2,
                      background: UIColor(red: 0.12, green: 0.05, blue: 0.02, alpha: 1)),
                .init(title: L10n.tr("cut.falls.title"),
                      body: L10n.tr("cut.falls.body"),
                      duration: 3.5,
                      background: UIColor(red: 0.05, green: 0.05, blue: 0.12, alpha: 1)),
                .init(title: L10n.tr("cut.hole.title"),
                      body: L10n.tr("cut.hole.body"),
                      duration: 3.8,
                      background: UIColor(red: 0.35, green: 0, blue: 0, alpha: 1))
            ]
        case .redBreaksDoor:
            beats = [
                .init(title: L10n.tr("cut.door.title"),
                      body: L10n.tr("cut.door.body"),
                      duration: 4.2,
                      background: UIColor(red: 0.3, green: 0.02, blue: 0.02, alpha: 1))
            ]
        case .sonnelvesCeiling:
            beats = [
                .init(title: L10n.tr("cut.son.title"),
                      body: L10n.tr("cut.son.body"),
                      duration: 4.5,
                      background: UIColor(white: 0.92, alpha: 1))
            ]
        case .escapeVillage:
            beats = [
                .init(title: L10n.tr("cut.escape.title"),
                      body: L10n.tr("cut.escape.body"),
                      duration: 4.5,
                      background: UIColor(red: 0.08, green: 0.02, blue: 0.02, alpha: 1))
            ]
        case .glytcherAppears:
            beats = [
                .init(title: L10n.tr("cut.cave.title"),
                      body: L10n.tr("cut.cave.body"),
                      duration: 4.0,
                      background: UIColor(red: 0.05, green: 0.15, blue: 0.08, alpha: 1)),
                .init(title: L10n.tr("cut.water.title"),
                      body: L10n.tr("cut.water.body"),
                      duration: 4.0,
                      background: UIColor(red: 0.05, green: 0.1, blue: 0.3, alpha: 1))
            ]
        case .bossIntro:
            beats = [
                .init(title: L10n.tr("cut.boss.title"),
                      body: L10n.tr("cut.boss.body"),
                      duration: 4.0,
                      background: UIColor(red: 0.2, green: 0.05, blue: 0.25, alpha: 1)),
                .init(title: L10n.tr("cut.seal.title"),
                      body: L10n.tr("cut.seal.body"),
                      duration: 4.2,
                      background: UIColor(red: 0.1, green: 0.1, blue: 0.12, alpha: 1))
            ]
        }
        cutscenes.play(on: view, beats: beats, completion: completion)
    }

    private func styleShadow(_ label: UILabel) {
        label.layer.shadowColor = UIColor.black.cgColor
        label.layer.shadowRadius = 3
        label.layer.shadowOpacity = 1
        label.layer.shadowOffset = CGSize(width: 0, height: 1)
    }

    private func makeOverlayLabel(_ text: String) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: 26, weight: .heavy)
        l.textColor = .white
        l.textAlignment = .center
        l.numberOfLines = 0
        l.translatesAutoresizingMaskIntoConstraints = false
        return l
    }

    private func pinCenter(_ label: UILabel, in container: UIView) {
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 30),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -30)
        ])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        crosshair.center = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
    }

    // MARK: Game loop

    @objc private func step(_ link: CADisplayLink) {
        guard gameStarted, !isPaused else { return }
        pauseButton.isHidden = director.isPlayingCutscene || !deathView.isHidden || !winView.isHidden
        if lastTime == 0 { lastTime = link.timestamp; return }
        let dt = Float(min(0.05, link.timestamp - lastTime))
        lastTime = link.timestamp
        director.update(dt: dt, move: moveInput)
    }

    // MARK: UI reactions

    private static func onMain(_ work: @escaping () -> Void) {
        if Thread.isMainThread {
            work()
        } else {
            DispatchQueue.main.async(execute: work)
        }
    }

    private func showMessage(_ text: String) {
        messageLabel.text = text
        messageLabel.alpha = 1
        clearMessageWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            UIView.animate(withDuration: 0.6) { self?.messageLabel.alpha = 0 }
        }
        clearMessageWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4, execute: work)
    }

    private func playKillThenDeath(killedBy: Killer) {
        resetInput()
        pauseButton.isHidden = true
        playKillScene(killedBy: killedBy) { [weak self] in
            self?.showDeath()
        }
    }

    private func playKillScene(killedBy: Killer, completion: @escaping () -> Void) {
        jumpscareView.backgroundColor = UIColor.black.withAlphaComponent(0.0)
        jumpscareLabel.textColor = .white
        switch killedBy {
        case .godRed:
            jumpscareLabel.text = L10n.tr("scare.red_eat")
            playRedEatKill()
        case .sonnelves:
            jumpscareLabel.text = L10n.tr("scare.son_heart")
            playSonnelvesHeartKill()
        case .glytcher:
            jumpscareLabel.text = L10n.tr("scare.glytcher_void")
            playGlytcherVoidKill()
        case .glitch:
            jumpscareLabel.text = L10n.tr("scare.glitch")
        case .electric:
            jumpscareLabel.text = L10n.tr("scare.electric")
        case .hole:
            jumpscareLabel.text = L10n.tr("scare.hole")
        case .timeout:
            jumpscareLabel.text = L10n.tr("scare.timeout")
            playRedEatKill()
        case .lava:
            jumpscareView.backgroundColor = UIColor(red: 0.9, green: 0.25, blue: 0, alpha: 0.55)
            jumpscareLabel.text = L10n.tr("scare.lava")
        case .damage:
            jumpscareView.backgroundColor = UIColor(red: 0.4, green: 0, blue: 0, alpha: 0.6)
            jumpscareLabel.text = L10n.tr("scare.damage")
        }
        jumpscareView.alpha = 0
        jumpscareView.isHidden = false
        UIView.animate(withDuration: 0.25) { self.jumpscareView.alpha = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            self.jumpscareView.isHidden = true
            self.world.scene.rootNode.childNode(withName: "killHead", recursively: true)?.removeFromParentNode()
            self.world.scene.rootNode.childNode(withName: "killHeart", recursively: true)?.removeFromParentNode()
            self.world.scene.background.contents = UIColor(red: 0.02, green: 0.02, blue: 0.06, alpha: 1)
            completion()
        }
    }

    private func placeKillerInFront(_ node: SCNNode) {
        node.isHidden = false
        let target = world.player.position + world.player.forward * 1.7
        node.simdPosition = SIMD3<Float>(target.x, world.player.position.y, target.z)
        let dx = world.player.position.x - target.x
        let dz = world.player.position.z - target.z
        node.eulerAngles = SCNVector3(0, atan2(dx, dz), 0)
    }

    private func playRedEatKill() {
        placeKillerInFront(world.godRed.node)
        let head = Props.playerHead()
        let start = world.player.cameraNode.presentation.worldPosition
        head.position = start
        world.scene.rootNode.addChildNode(head)
        let mouth = world.godRed.node.simdPosition + SIMD3<Float>(0, 2.9, 0) + world.player.forward * -0.4
        head.runAction(SCNAction.sequence([
            SCNAction.wait(duration: 0.35),
            SCNAction.move(to: SCNVector3(mouth.x, mouth.y, mouth.z), duration: 0.7),
            SCNAction.scale(to: 0.15, duration: 0.35),
            SCNAction.fadeOut(duration: 0.2)
        ]))
        world.godRed.node.runAction(SCNAction.sequence([
            SCNAction.moveBy(x: 0, y: 0.15, z: 0, duration: 0.2),
            SCNAction.rotateBy(x: 0.35, y: 0, z: 0, duration: 0.25),
            SCNAction.rotateBy(x: -0.35, y: 0, z: 0, duration: 0.25)
        ]))
    }

    private func playSonnelvesHeartKill() {
        placeKillerInFront(world.sonnelves.node)
        let heart = Props.playerHeart()
        let start = world.player.position + SIMD3<Float>(0, 1.3, 0) + world.player.forward * 0.4
        heart.simdPosition = start
        world.scene.rootNode.addChildNode(heart)
        let hand = world.sonnelves.node.simdPosition + SIMD3<Float>(0, 2.1, 0)
        heart.runAction(SCNAction.sequence([
            SCNAction.wait(duration: 0.25),
            SCNAction.move(to: SCNVector3(hand.x, hand.y, hand.z), duration: 0.8),
            SCNAction.group([
                SCNAction.moveBy(x: 0, y: 0.6, z: 0, duration: 0.4),
                SCNAction.scale(to: 1.4, duration: 0.4)
            ])
        ]))
        world.sonnelves.node.runAction(SCNAction.sequence([
            SCNAction.moveBy(x: 0, y: 0, z: 0.2, duration: 0.3),
            SCNAction.rotateBy(x: 0.2, y: 0.3, z: 0, duration: 0.4)
        ]))
    }

    private func playGlytcherVoidKill() {
        placeKillerInFront(world.glytcher.node)
        world.scene.background.contents = UIColor.black
        world.glytcher.node.runAction(SCNAction.moveBy(x: 0, y: 0.8, z: 0, duration: 0.4))
        world.player.cameraNode.runAction(SCNAction.sequence([
            SCNAction.wait(duration: 0.35),
            SCNAction.moveBy(x: 0, y: -10, z: 0, duration: 1.3)
        ]))
    }

    private func showDeath() {
        resetInput()
        bloodOverlay.layer.removeAllAnimations()
        bloodOverlay.isHidden = true
        deathView.alpha = 0
        deathView.isHidden = false
        UIView.animate(withDuration: 0.4) { self.deathView.alpha = 1 }
    }

    private func playWinBlackout() {
        resetInput()
        setGameplayHUDHidden(true)
        pauseButton.isHidden = true
        blackoutLabel.text = L10n.tr("hud.win_black")
        blackoutLabel.font = .systemFont(ofSize: 21, weight: .heavy)
        blackoutLabel.isUserInteractionEnabled = false
        blackoutView.alpha = 0
        blackoutView.isHidden = false
        view.bringSubviewToFront(blackoutView)
        UIView.animate(withDuration: 0.8) { self.blackoutView.alpha = 1 }
        let tap = UITapGestureRecognizer(target: self, action: #selector(finishWinBlackout))
        blackoutView.gestureRecognizers?.forEach { blackoutView.removeGestureRecognizer($0) }
        blackoutView.addGestureRecognizer(tap)
        DispatchQueue.main.asyncAfter(deadline: .now() + 16) { [weak self] in
            self?.finishWinBlackout()
        }
    }

    @objc private func finishWinBlackout() {
        guard !blackoutView.isHidden, director.objective == .won else { return }
        blackoutView.isHidden = true
        setGameplayHUDHidden(false)
        _ = SaveGameStore.createNewGame()
        director.restart()
    }

    private func flashBloodMarks(health: Int) {
        bloodOverlay.subviews.forEach { $0.removeFromSuperview() }
        bloodOverlay.isHidden = false
        let spots = [
            CGRect(x: 0, y: 0, width: 90, height: 140),
            CGRect(x: view.bounds.width - 80, y: 40, width: 80, height: 160),
            CGRect(x: 20, y: view.bounds.height - 180, width: 110, height: 120),
            CGRect(x: view.bounds.width - 120, y: view.bounds.height - 160, width: 100, height: 130)
        ]
        for rect in spots {
            let blot = UIView(frame: rect)
            blot.backgroundColor = UIColor(red: 0.45, green: 0, blue: 0, alpha: 0.72)
            blot.layer.cornerRadius = 40
            bloodOverlay.addSubview(blot)
        }
        bloodOverlay.layer.removeAllAnimations()
        bloodOverlay.alpha = 1
        UIView.animate(withDuration: 1.4, delay: 0.4, options: [.beginFromCurrentState], animations: {
            self.bloodOverlay.alpha = health <= 1 ? 0.55 : 0.3
        })
    }

    private func resetInput() {
        moveTouch = nil
        lookTouch = nil
        tapTouch = nil
        moveInput = SIMD2<Float>(0, 0)
        joyBase.isHidden = true
        joyKnob.isHidden = true
    }

    // MARK: Touch handling

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        if menuView != nil || pauseMenu != nil { return }

        if !deathView.isHidden {
            deathView.isHidden = true
            director.revive()
            return
        }
        if !winView.isHidden {
            winView.isHidden = true
            _ = SaveGameStore.createNewGame()
            director.restart()
            showMessage(L10n.tr("hud.new_game"))
            return
        }

        guard gameStarted, !isPaused else { return }

        for touch in touches {
            if touch.view is UIControl { continue }
            let loc = touch.location(in: view)

            if tapTouch == nil {
                tapTouch = touch
                tapStart = loc
            }

            if loc.x < view.bounds.midX {
                if moveTouch == nil {
                    moveTouch = touch
                    moveOrigin = loc
                    showJoystick(at: loc)
                } else if lookTouch == nil {
                    lookTouch = touch
                }
            } else {
                if lookTouch == nil {
                    lookTouch = touch
                } else if moveTouch == nil {
                    moveTouch = touch
                    moveOrigin = loc
                    showJoystick(at: loc)
                }
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard gameStarted, !isPaused, menuView == nil, pauseMenu == nil else { return }
        for touch in touches {
            let loc = touch.location(in: view)
            if touch == moveTouch {
                var offset = CGPoint(x: loc.x - moveOrigin.x, y: loc.y - moveOrigin.y)
                let dist = hypot(offset.x, offset.y)
                if dist > joyRadius {
                    offset.x = offset.x / dist * joyRadius
                    offset.y = offset.y / dist * joyRadius
                }
                joyKnob.center = CGPoint(x: moveOrigin.x + offset.x, y: moveOrigin.y + offset.y)
                moveInput = SIMD2<Float>(Float(offset.x / joyRadius), Float(-offset.y / joyRadius))
            } else if touch == lookTouch || (moveTouch != nil && touch != moveTouch && touch != tapTouch) {
                // Second finger always looks — even while the run stick is held.
                if lookTouch == nil { lookTouch = touch }
                let prev = touch.previousLocation(in: view)
                let dx = Float(loc.x - prev.x)
                let dy = Float(loc.y - prev.y)
                world.player.look(dx: dx, dy: dy)
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        endTouches(touches)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        endTouches(touches)
    }

    private func endTouches(_ touches: Set<UITouch>) {
        for touch in touches {
            if touch == tapTouch {
                let loc = touch.location(in: view)
                let dist = hypot(loc.x - tapStart.x, loc.y - tapStart.y)
                if dist < 18, gameStarted, director.canTapInteract() {
                    director.tryInteract()
                }
                tapTouch = nil
            }
            if touch == moveTouch {
                moveTouch = nil
                moveInput = SIMD2<Float>(0, 0)
                joyBase.isHidden = true
                joyKnob.isHidden = true
            } else if touch == lookTouch {
                lookTouch = nil
            }
        }
    }

    private func showJoystick(at point: CGPoint) {
        joyBase.center = point
        joyKnob.center = point
        joyBase.isHidden = false
        joyKnob.isHidden = false
    }

    override var prefersStatusBarHidden: Bool { true }
}
