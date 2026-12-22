//
//  MainMenu.swift
//  kickit
//
//  Created by myle$ on 8/12/24.
//

import SpriteKit

extension Notification.Name {
    static let showUnlockables = Notification.Name("showUnlockables")
    static let showMenu = Notification.Name("showMenu")
}

class MainMenuScene: SKScene {

    override func didMove(to view: SKView) {
        backgroundColor = .black
        removeAllChildren()

        // Create the title label (original styling)
        let titleLabel = SKLabelNode(text: "kickit.")
        titleLabel.fontName = "CourierNewPS-BoldMT"
        titleLabel.fontSize = 35
        titleLabel.fontColor = .white
        titleLabel.position = CGPoint(x: size.width / 2, y: size.height / 2 + 100)
        addChild(titleLabel)

        // Create the subtitle (original styling)
        let subtitleLabel = SKLabelNode(text: "chase the money")
        subtitleLabel.fontName = "CourierNewPS-BoldMT"
        subtitleLabel.fontSize = 20
        subtitleLabel.fontColor = .green
        subtitleLabel.position = CGPoint(x: size.width / 2, y: size.height / 2 + 80)
        addChild(subtitleLabel)

        // Create the Play button
        let playButton = createButton(withText: "play", name: "playButton", position: CGPoint(x: size.width / 2, y: size.height / 2))
        addChild(playButton)

        // Unlocks (new) — same button style as the original menu
        let unlocksButton = createButton(withText: "unlocks", name: "unlocksButton", position: CGPoint(x: size.width / 2, y: size.height / 2 - 60))
        addChild(unlocksButton)

        // Create the High Scores button
        let highScoresButton = createButton(withText: "high scores", name: "highScoresButton", position: CGPoint(x: size.width / 2, y: size.height / 2 - 120))
        addChild(highScoresButton)

        // Create the About button
        let aboutButton = createButton(withText: "about", name: "aboutButton", position: CGPoint(x: size.width / 2, y: size.height / 2 - 180))
        addChild(aboutButton)
    }

    private func createButton(withText text: String, name: String, position: CGPoint) -> SKLabelNode {
        let button = SKLabelNode(text: text)
        button.fontName = "CourierNewPS-BoldMT"
        button.fontSize = 20
        button.fontColor = .darkGray
        button.position = position
        button.name = name
        return button
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let location = touch.location(in: self)
        let nodes = nodes(at: location)

        for node in nodes {
            switch node.name {
            case "playButton":
                let game = GameScene(gameCenterManager: GameCenterManager.shared)
                game.size = size
                game.scaleMode = .resizeFill
                view?.presentScene(game, transition: .flipHorizontal(withDuration: 0.5))

            case "unlocksButton":
                NotificationCenter.default.post(name: .showUnlockables, object: nil)

            case "aboutButton":
                showAlert(
                    withTitle: "about",
                    message: """
                    thank you for your support.

                    this game is a friendly reminder to chase a check and avoid distractions :)

                    1) tap where you want to go on screen...

                    2) kick it from the opps

                    3) get the munyun...

                    hint: try to get the opps to collide.

                    oh & $happybirthdaymyles if you wanna buy me coffee lol

                    developed by @visionsofbillions

                    bro @jptrsick produced the music
                    """
                )

            case "highScoresButton":
                let scores = HighscoreScene(size: size)
                scores.scaleMode = .resizeFill
                view?.presentScene(scores, transition: .flipHorizontal(withDuration: 0.5))

            default:
                break
            }
        }
    }

    private func showAlert(withTitle title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))

        guard let root = view?.window?.rootViewController else { return }
        var presenter = root
        while let presented = presenter.presentedViewController {
            presenter = presented
        }
        presenter.present(alert, animated: true)
    }
}
