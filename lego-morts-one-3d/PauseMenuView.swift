//
//  PauseMenuView.swift
//  lego-morts-one-3d
//
//  Pause screen: Continue, Settings, Items, Restart at Checkpoint, Leave Game.
//

import UIKit

final class PauseMenuView: UIView {

    var onContinue: (() -> Void)?
    var onSettings: (() -> Void)?
    var onItems: (() -> Void)?
    var onRestartCheckpoint: (() -> Void)?
    var onLeave: (() -> Void)?

    private let titleLabel = UILabel()
    private let continueButton = UIButton(type: .system)
    private let settingsButton = UIButton(type: .system)
    private let itemsButton = UIButton(type: .system)
    private let restartButton = UIButton(type: .system)
    private let leaveButton = UIButton(type: .system)
    private let itemsPanel = UIView()
    private let itemsLabel = UILabel()
    let settingsPanel = SettingsPanelView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(white: 0, alpha: 0.82)
        setup()
        reload()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func reload() {
        titleLabel.text = L10n.tr("pause.title")
        continueButton.setTitle(L10n.tr("pause.continue"), for: .normal)
        settingsButton.setTitle(L10n.tr("pause.settings"), for: .normal)
        itemsButton.setTitle(L10n.tr("pause.items"), for: .normal)
        restartButton.setTitle(L10n.tr("pause.restart"), for: .normal)
        leaveButton.setTitle(L10n.tr("pause.leave"), for: .normal)
        settingsPanel.reload()
    }

    func showItems(flashlight: Bool, tape: Bool) {
        var lines = [L10n.tr("pause.items")]
        if flashlight { lines.append("• " + L10n.tr("item.flashlight")) }
        if tape { lines.append("• " + L10n.tr("item.tape")) }
        if !flashlight && !tape { lines.append(L10n.tr("item.empty")) }
        itemsLabel.text = lines.joined(separator: "\n")
        itemsPanel.isHidden = false
        settingsPanel.isHidden = true
    }

    func showSettings() {
        settingsPanel.isHidden = false
        itemsPanel.isHidden = true
        settingsPanel.reload()
    }

    func hidePanels() {
        settingsPanel.isHidden = true
        itemsPanel.isHidden = true
    }

    private func setup() {
        titleLabel.font = .systemFont(ofSize: 30, weight: .black)
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

        style(continueButton, color: UIColor(red: 0.15, green: 0.55, blue: 0.28, alpha: 1))
        style(settingsButton, color: UIColor(red: 0.18, green: 0.28, blue: 0.5, alpha: 1))
        style(itemsButton, color: UIColor(red: 0.4, green: 0.32, blue: 0.12, alpha: 1))
        style(restartButton, color: UIColor(red: 0.35, green: 0.22, blue: 0.45, alpha: 1))
        style(leaveButton, color: UIColor(red: 0.5, green: 0.1, blue: 0.1, alpha: 1))

        continueButton.addTarget(self, action: #selector(tapContinue), for: .touchUpInside)
        settingsButton.addTarget(self, action: #selector(tapSettings), for: .touchUpInside)
        itemsButton.addTarget(self, action: #selector(tapItems), for: .touchUpInside)
        restartButton.addTarget(self, action: #selector(tapRestart), for: .touchUpInside)
        leaveButton.addTarget(self, action: #selector(tapLeave), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [
            continueButton, settingsButton, itemsButton, restartButton, leaveButton
        ])
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        itemsPanel.backgroundColor = UIColor(white: 0.08, alpha: 0.97)
        itemsPanel.layer.cornerRadius = 14
        itemsPanel.isHidden = true
        itemsPanel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(itemsPanel)
        itemsLabel.font = .systemFont(ofSize: 18, weight: .semibold)
        itemsLabel.textColor = .white
        itemsLabel.numberOfLines = 0
        itemsLabel.textAlignment = .center
        itemsLabel.translatesAutoresizingMaskIntoConstraints = false
        itemsPanel.addSubview(itemsLabel)
        let closeItems = UITapGestureRecognizer(target: self, action: #selector(hideItems))
        itemsPanel.addGestureRecognizer(closeItems)

        settingsPanel.isHidden = true
        settingsPanel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(settingsPanel)
        settingsPanel.onClose = { [weak self] in self?.hidePanels() }

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor, constant: 36),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),

            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor, constant: 20),
            stack.widthAnchor.constraint(equalToConstant: 280),

            itemsPanel.centerXAnchor.constraint(equalTo: centerXAnchor),
            itemsPanel.centerYAnchor.constraint(equalTo: centerYAnchor),
            itemsPanel.widthAnchor.constraint(equalToConstant: 280),
            itemsPanel.heightAnchor.constraint(greaterThanOrEqualToConstant: 140),
            itemsLabel.topAnchor.constraint(equalTo: itemsPanel.topAnchor, constant: 20),
            itemsLabel.bottomAnchor.constraint(equalTo: itemsPanel.bottomAnchor, constant: -20),
            itemsLabel.leadingAnchor.constraint(equalTo: itemsPanel.leadingAnchor, constant: 16),
            itemsLabel.trailingAnchor.constraint(equalTo: itemsPanel.trailingAnchor, constant: -16),

            settingsPanel.centerXAnchor.constraint(equalTo: centerXAnchor),
            settingsPanel.centerYAnchor.constraint(equalTo: centerYAnchor),
            settingsPanel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 22),
            settingsPanel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -22)
        ])
    }

    private func style(_ button: UIButton, color: UIColor) {
        button.setTitleColor(.white, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 17, weight: .bold)
        button.titleLabel?.numberOfLines = 2
        button.titleLabel?.textAlignment = .center
        button.backgroundColor = color
        button.layer.cornerRadius = 12
        button.heightAnchor.constraint(equalToConstant: 50).isActive = true
    }

    @objc private func tapContinue() { onContinue?() }
    @objc private func tapSettings() {
        hidePanels()
        showSettings()
        onSettings?()
    }
    @objc private func tapItems() { onItems?() }
    @objc private func tapRestart() { onRestartCheckpoint?() }
    @objc private func tapLeave() { onLeave?() }
    @objc private func hideItems() { itemsPanel.isHidden = true }
}
