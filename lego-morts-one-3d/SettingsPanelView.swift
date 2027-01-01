//
//  SettingsPanelView.swift
//  lego-morts-one-3d
//
//  Vision, music, and language. Used from the title screen and from Pause.
//

import UIKit

final class SettingsPanelView: UIView {

    var onClose: (() -> Void)?
    var onLanguageChanged: (() -> Void)?

    private let titleLabel = UILabel()
    private let visionLabel = UILabel()
    private let visionSlider = UISlider()
    private let musicSwitch = UISwitch()
    private let musicLabel = UILabel()
    private let volumeSlider = UISlider()
    private let languageLabel = UILabel()
    private let englishButton = UIButton(type: .system)
    private let frenchButton = UIButton(type: .system)
    private let closeButton = UIButton(type: .system)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(white: 0.07, alpha: 0.97)
        layer.cornerRadius = 16
        setup()
        reload()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func reload() {
        titleLabel.text = L10n.tr("menu.settings")
        visionLabel.text = L10n.tr("settings.vision")
        musicLabel.text = L10n.tr("settings.music")
        languageLabel.text = L10n.tr("settings.language")
        closeButton.setTitle(L10n.tr("settings.close"), for: .normal)
        englishButton.setTitle("English", for: .normal)
        frenchButton.setTitle("Français", for: .normal)
        visionSlider.value = GameSettings.vision
        musicSwitch.isOn = GameSettings.musicOn
        volumeSlider.value = GameSettings.musicVolume
        paintLanguageButtons()
    }

    private func setup() {
        titleLabel.font = .systemFont(ofSize: 22, weight: .black)
        titleLabel.textColor = UIColor(red: 0.95, green: 0.25, blue: 0.25, alpha: 1)
        titleLabel.textAlignment = .center

        for label in [visionLabel, musicLabel, languageLabel] {
            label.font = .systemFont(ofSize: 15, weight: .semibold)
            label.textColor = .white
        }

        visionSlider.minimumValue = 0.6
        visionSlider.maximumValue = 1.8
        visionSlider.addTarget(self, action: #selector(visionChanged), for: .valueChanged)

        musicSwitch.onTintColor = UIColor(red: 0.2, green: 0.7, blue: 0.35, alpha: 1)
        musicSwitch.addTarget(self, action: #selector(musicChanged), for: .valueChanged)

        volumeSlider.minimumValue = 0
        volumeSlider.maximumValue = 1
        volumeSlider.addTarget(self, action: #selector(volumeChanged), for: .valueChanged)

        styleLang(englishButton)
        styleLang(frenchButton)
        englishButton.addTarget(self, action: #selector(pickEnglish), for: .touchUpInside)
        frenchButton.addTarget(self, action: #selector(pickFrench), for: .touchUpInside)

        closeButton.setTitleColor(.white, for: .normal)
        closeButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .bold)
        closeButton.backgroundColor = UIColor(red: 0.55, green: 0.1, blue: 0.1, alpha: 1)
        closeButton.layer.cornerRadius = 10
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)

        let musicRow = UIStackView(arrangedSubviews: [musicLabel, musicSwitch])
        musicRow.axis = .horizontal
        musicRow.alignment = .center

        let langRow = UIStackView(arrangedSubviews: [englishButton, frenchButton])
        langRow.axis = .horizontal
        langRow.spacing = 10
        langRow.distribution = .fillEqually

        let stack = UIStackView(arrangedSubviews: [
            titleLabel, visionLabel, visionSlider, musicRow, volumeSlider,
            languageLabel, langRow, closeButton
        ])
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 18),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -18),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 18),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -18),
            closeButton.heightAnchor.constraint(equalToConstant: 42),
            englishButton.heightAnchor.constraint(equalToConstant: 40),
            frenchButton.heightAnchor.constraint(equalToConstant: 40)
        ])
    }

    private func styleLang(_ button: UIButton) {
        button.setTitleColor(.white, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        button.layer.cornerRadius = 10
        button.layer.borderWidth = 2
    }

    private func paintLanguageButtons() {
        let en = GameSettings.language == "en"
        englishButton.backgroundColor = en ? UIColor(red: 0.15, green: 0.4, blue: 0.85, alpha: 1) : UIColor(white: 0.18, alpha: 1)
        frenchButton.backgroundColor = en ? UIColor(white: 0.18, alpha: 1) : UIColor(red: 0.15, green: 0.4, blue: 0.85, alpha: 1)
        englishButton.layer.borderColor = (en ? UIColor.white : UIColor.clear).cgColor
        frenchButton.layer.borderColor = (en ? UIColor.clear : UIColor.white).cgColor
    }

    @objc private func visionChanged() { GameSettings.vision = visionSlider.value }
    @objc private func musicChanged() { GameSettings.musicOn = musicSwitch.isOn }
    @objc private func volumeChanged() { GameSettings.musicVolume = volumeSlider.value }
    @objc private func pickEnglish() { setLanguage("en") }
    @objc private func pickFrench() { setLanguage("fr") }

    private func setLanguage(_ code: String) {
        GameSettings.language = code
        reload()
        onLanguageChanged?()
    }

    @objc private func closeTapped() { onClose?() }
}
