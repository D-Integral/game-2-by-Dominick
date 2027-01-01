//
//  MainMenuView.swift
//  lego-morts-one-3d
//
//  Title screen: New Game / Continue / Settings over a horror city art panel.
//  Continue lists every playthrough you can resume.
//

import UIKit

final class MainMenuView: UIView {

    var onNewGame: (() -> Void)?
    var onContinueSlot: ((SaveGameStore.Slot) -> Void)?
    var onSettings: (() -> Void)?
    var onLanguageChanged: (() -> Void)?

    private let artView = MenuArtView()
    private let titleLabel = UILabel()
    private let creatorLabel = UILabel()
    private let newGameButton = UIButton(type: .system)
    private let continueButton = UIButton(type: .system)
    private let settingsButton = UIButton(type: .system)
    private let settingsPanel = SettingsPanelView()
    private let savesPanel = UIView()
    private let savesHeader = UILabel()
    private let savesSubtitle = UILabel()
    private let savesBack = UIButton(type: .system)
    private let savesStack = UIStackView()
    private let savesScroll = UIScrollView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        setup()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func refreshContinue() {
        let has = !SaveGameStore.continuableSlots().isEmpty
        continueButton.isEnabled = has
        continueButton.alpha = has ? 1 : 0.35
    }

    func refreshLanguage() {
        titleLabel.text = L10n.tr("game.title")
        creatorLabel.text = L10n.tr("game.creator")
        newGameButton.setTitle(L10n.tr("menu.new_game"), for: .normal)
        continueButton.setTitle(L10n.tr("menu.continue"), for: .normal)
        settingsButton.setTitle(L10n.tr("menu.settings"), for: .normal)
        savesHeader.text = L10n.tr("menu.saves.title")
        savesSubtitle.text = L10n.tr("menu.saves.subtitle")
        savesBack.setTitle(L10n.tr("menu.saves.back"), for: .normal)
        settingsPanel.reload()
        if !savesPanel.isHidden { rebuildSavesList() }
    }

    private func setup() {
        artView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(artView)

        titleLabel.text = L10n.tr("game.title")
        titleLabel.font = .systemFont(ofSize: 34, weight: .black)
        titleLabel.textColor = UIColor(red: 0.9, green: 0.1, blue: 0.1, alpha: 1)
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

        creatorLabel.text = L10n.tr("game.creator")
        creatorLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        creatorLabel.textColor = UIColor(white: 0.82, alpha: 1)
        creatorLabel.textAlignment = .center
        creatorLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(creatorLabel)

        newGameButton.setTitle(L10n.tr("menu.new_game"), for: .normal)
        style(newGameButton)
        newGameButton.addTarget(self, action: #selector(tapNew), for: .touchUpInside)

        continueButton.setTitle(L10n.tr("menu.continue"), for: .normal)
        style(continueButton)
        continueButton.addTarget(self, action: #selector(tapContinue), for: .touchUpInside)

        settingsButton.setTitle(L10n.tr("menu.settings"), for: .normal)
        style(settingsButton)
        settingsButton.addTarget(self, action: #selector(tapSettings), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [newGameButton, continueButton, settingsButton])
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        settingsPanel.isHidden = true
        settingsPanel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(settingsPanel)
        settingsPanel.onClose = { [weak self] in self?.closeSettings() }
        settingsPanel.onLanguageChanged = { [weak self] in
            self?.refreshLanguage()
            self?.onLanguageChanged?()
        }

        setupSavesPanel()

        NSLayoutConstraint.activate([
            artView.topAnchor.constraint(equalTo: topAnchor),
            artView.leadingAnchor.constraint(equalTo: leadingAnchor),
            artView.trailingAnchor.constraint(equalTo: trailingAnchor),
            artView.heightAnchor.constraint(equalTo: heightAnchor, multiplier: 0.55),

            titleLabel.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor, constant: 18),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),

            creatorLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            creatorLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            creatorLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),

            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.topAnchor.constraint(equalTo: artView.bottomAnchor, constant: 28),
            stack.widthAnchor.constraint(equalToConstant: 220),

            settingsPanel.centerXAnchor.constraint(equalTo: centerXAnchor),
            settingsPanel.centerYAnchor.constraint(equalTo: centerYAnchor),
            settingsPanel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 22),
            settingsPanel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -22)
        ])

        refreshContinue()
    }

    private func setupSavesPanel() {
        savesPanel.backgroundColor = UIColor(white: 0.06, alpha: 0.97)
        savesPanel.isHidden = true
        savesPanel.layer.cornerRadius = 14
        savesPanel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(savesPanel)

        savesHeader.text = L10n.tr("menu.saves.title")
        savesHeader.font = .systemFont(ofSize: 20, weight: .black)
        savesHeader.textColor = UIColor(red: 1, green: 0.3, blue: 0.3, alpha: 1)
        savesHeader.textAlignment = .center
        savesHeader.translatesAutoresizingMaskIntoConstraints = false
        savesPanel.addSubview(savesHeader)

        savesSubtitle.text = L10n.tr("menu.saves.subtitle")
        savesSubtitle.font = .systemFont(ofSize: 13, weight: .medium)
        savesSubtitle.textColor = UIColor(white: 0.7, alpha: 1)
        savesSubtitle.textAlignment = .center
        savesSubtitle.numberOfLines = 0
        savesSubtitle.translatesAutoresizingMaskIntoConstraints = false
        savesPanel.addSubview(savesSubtitle)

        savesScroll.translatesAutoresizingMaskIntoConstraints = false
        savesPanel.addSubview(savesScroll)

        savesStack.axis = .vertical
        savesStack.spacing = 10
        savesStack.translatesAutoresizingMaskIntoConstraints = false
        savesScroll.addSubview(savesStack)

        savesBack.setTitle(L10n.tr("menu.saves.back"), for: .normal)
        style(savesBack)
        savesBack.addTarget(self, action: #selector(closeSaves), for: .touchUpInside)
        savesBack.translatesAutoresizingMaskIntoConstraints = false
        savesPanel.addSubview(savesBack)

        NSLayoutConstraint.activate([
            savesPanel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            savesPanel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            savesPanel.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor, constant: 24),
            savesPanel.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor, constant: -24),

            savesHeader.topAnchor.constraint(equalTo: savesPanel.topAnchor, constant: 16),
            savesHeader.leadingAnchor.constraint(equalTo: savesPanel.leadingAnchor, constant: 12),
            savesHeader.trailingAnchor.constraint(equalTo: savesPanel.trailingAnchor, constant: -12),

            savesSubtitle.topAnchor.constraint(equalTo: savesHeader.bottomAnchor, constant: 6),
            savesSubtitle.leadingAnchor.constraint(equalTo: savesPanel.leadingAnchor, constant: 12),
            savesSubtitle.trailingAnchor.constraint(equalTo: savesPanel.trailingAnchor, constant: -12),

            savesScroll.topAnchor.constraint(equalTo: savesSubtitle.bottomAnchor, constant: 14),
            savesScroll.leadingAnchor.constraint(equalTo: savesPanel.leadingAnchor, constant: 12),
            savesScroll.trailingAnchor.constraint(equalTo: savesPanel.trailingAnchor, constant: -12),
            savesScroll.bottomAnchor.constraint(equalTo: savesBack.topAnchor, constant: -12),

            savesStack.topAnchor.constraint(equalTo: savesScroll.topAnchor),
            savesStack.leadingAnchor.constraint(equalTo: savesScroll.leadingAnchor),
            savesStack.trailingAnchor.constraint(equalTo: savesScroll.trailingAnchor),
            savesStack.bottomAnchor.constraint(equalTo: savesScroll.bottomAnchor),
            savesStack.widthAnchor.constraint(equalTo: savesScroll.widthAnchor),

            savesBack.centerXAnchor.constraint(equalTo: savesPanel.centerXAnchor),
            savesBack.bottomAnchor.constraint(equalTo: savesPanel.bottomAnchor, constant: -16),
            savesBack.widthAnchor.constraint(equalToConstant: 160)
        ])
    }

    private func rebuildSavesList() {
        savesStack.arrangedSubviews.forEach {
            savesStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        let slots = SaveGameStore.allSlots()
        if slots.isEmpty {
            let empty = UILabel()
            empty.text = L10n.tr("menu.saves.empty")
            empty.font = .systemFont(ofSize: 16, weight: .semibold)
            empty.textColor = UIColor(white: 0.65, alpha: 1)
            empty.textAlignment = .center
            empty.numberOfLines = 0
            savesStack.addArrangedSubview(empty)
            return
        }

        for (index, slot) in slots.enumerated() {
            let row = UIButton(type: .system)
            let date = SaveGameStore.formattedDate(slot.updatedAt)
            let status = slot.finished ? L10n.tr("menu.saves.won") : L10n.tr("menu.saves.continue")
            let label = slot.finished
                ? L10n.tr("save.completed_escaped")
                : SaveGameStore.title(for: GameDirector.Objective(rawValue: slot.objectiveRaw))
            row.setTitle("#\(index + 1)  \(label)\n\(date)  ·  \(status)", for: .normal)
            row.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
            row.titleLabel?.numberOfLines = 2
            row.titleLabel?.textAlignment = .center
            row.setTitleColor(slot.finished ? UIColor(white: 0.55, alpha: 1) : .white, for: .normal)
            row.backgroundColor = slot.finished
                ? UIColor(white: 0.18, alpha: 1)
                : UIColor(red: 0.45, green: 0.05, blue: 0.05, alpha: 1)
            row.layer.cornerRadius = 10
            row.contentEdgeInsets = UIEdgeInsets(top: 12, left: 10, bottom: 12, right: 10)
            row.isEnabled = !slot.finished
            row.alpha = slot.finished ? 0.55 : 1
            row.tag = index
            row.addTarget(self, action: #selector(tapSave(_:)), for: .touchUpInside)
            row.heightAnchor.constraint(greaterThanOrEqualToConstant: 64).isActive = true
            savesStack.addArrangedSubview(row)
        }
    }

    private func style(_ b: UIButton) {
        b.titleLabel?.font = .systemFont(ofSize: 20, weight: .bold)
        b.setTitleColor(.white, for: .normal)
        b.backgroundColor = UIColor(red: 0.45, green: 0.05, blue: 0.05, alpha: 1)
        b.layer.cornerRadius = 10
        b.heightAnchor.constraint(equalToConstant: 48).isActive = true
    }

    @objc private func tapNew() { onNewGame?() }

    @objc private func tapContinue() {
        rebuildSavesList()
        savesPanel.isHidden = false
    }

    @objc private func closeSaves() {
        savesPanel.isHidden = true
    }

    @objc private func tapSave(_ sender: UIButton) {
        let slots = SaveGameStore.allSlots()
        guard sender.tag >= 0, sender.tag < slots.count else { return }
        let slot = slots[sender.tag]
        guard !slot.finished else { return }
        onContinueSlot?(slot)
    }

    @objc private func tapSettings() {
        settingsPanel.reload()
        settingsPanel.isHidden = false
    }
    @objc private func closeSettings() { settingsPanel.isHidden = true }
}

/// Drawn menu art: dark city, humans, and GOD RED eating one of them.
final class MenuArtView: UIView {
    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        ctx.setFillColor(UIColor(red: 0.02, green: 0.02, blue: 0.06, alpha: 1).cgColor)
        ctx.fill(rect)

        ctx.setFillColor(UIColor(white: 0.85, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: rect.width * 0.72, y: 36, width: 54, height: 54))

        let houseColors: [UIColor] = [
            UIColor(red: 0.5, green: 0.12, blue: 0.12, alpha: 1),
            UIColor(red: 0.15, green: 0.25, blue: 0.45, alpha: 1),
            UIColor(red: 0.2, green: 0.4, blue: 0.2, alpha: 1),
            UIColor(red: 0.45, green: 0.35, blue: 0.12, alpha: 1)
        ]
        for i in 0..<6 {
            let x = 20 + CGFloat(i) * (rect.width / 6.2)
            let h = 70 + CGFloat((i * 17) % 40)
            let y = rect.height * 0.42 - h
            ctx.setFillColor(houseColors[i % houseColors.count].cgColor)
            ctx.fill(CGRect(x: x, y: y, width: 48, height: h))
            ctx.setFillColor(UIColor(white: 0.12, alpha: 1).cgColor)
            ctx.move(to: CGPoint(x: x - 4, y: y))
            ctx.addLine(to: CGPoint(x: x + 24, y: y - 22))
            ctx.addLine(to: CGPoint(x: x + 52, y: y))
            ctx.closePath()
            ctx.fillPath()
            ctx.setFillColor(UIColor(red: 1, green: 0.8, blue: 0.3, alpha: 0.85).cgColor)
            ctx.fill(CGRect(x: x + 10, y: y + h * 0.35, width: 10, height: 10))
            ctx.fill(CGRect(x: x + 28, y: y + h * 0.35, width: 10, height: 10))
        }

        ctx.setFillColor(UIColor(white: 0.07, alpha: 1).cgColor)
        ctx.fill(CGRect(x: 0, y: rect.height * 0.42, width: rect.width, height: rect.height * 0.58))

        for i in 0..<4 {
            let hx = 40 + CGFloat(i) * 55
            let hy = rect.height * 0.62
            ctx.setFillColor(UIColor(red: 0.2, green: 0.45, blue: 0.85, alpha: 1).cgColor)
            ctx.fill(CGRect(x: hx, y: hy, width: 18, height: 28))
            ctx.setFillColor(UIColor(red: 0.98, green: 0.82, blue: 0.25, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: hx + 2, y: hy - 14, width: 14, height: 14))
        }

        let rx = rect.width * 0.58
        let ry = rect.height * 0.52
        ctx.setFillColor(UIColor(red: 0.75, green: 0.05, blue: 0.05, alpha: 1).cgColor)
        ctx.fill(CGRect(x: rx, y: ry, width: 90, height: 110))
        ctx.setFillColor(UIColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: rx + 18, y: ry + 18, width: 16, height: 16))
        ctx.fillEllipse(in: CGRect(x: rx + 52, y: ry + 18, width: 16, height: 16))
        ctx.fillEllipse(in: CGRect(x: rx + 18, y: ry + 42, width: 16, height: 16))
        ctx.fillEllipse(in: CGRect(x: rx + 52, y: ry + 42, width: 16, height: 16))
        ctx.setFillColor(UIColor.black.cgColor)
        ctx.fill(CGRect(x: rx + 20, y: ry + 70, width: 50, height: 18))
        ctx.setFillColor(UIColor(red: 0.98, green: 0.82, blue: 0.25, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: rx + 34, y: ry + 72, width: 14, height: 14))
        ctx.setFillColor(UIColor(red: 0.6, green: 0.1, blue: 0.1, alpha: 0.55).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
    }
}
