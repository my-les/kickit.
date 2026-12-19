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

    private let cream = UIColor(red: 0.97, green: 0.96, blue: 0.94, alpha: 1)
    private let ink = UIColor(white: 0.12, alpha: 1)
    private let muted = UIColor(white: 0.45, alpha: 1)
    private let accent = UIColor(red: 0.12, green: 0.45, blue: 0.28, alpha: 1)

    override func didMove(to view: SKView) {
        backgroundColor = cream
        removeAllChildren()

        let titleLabel = SKLabelNode(text: "kickit.")
        titleLabel.fontName = "Georgia-Bold"
        titleLabel.fontSize = 42
        titleLabel.fontColor = ink
        titleLabel.position = CGPoint(x: size.width / 2, y: size.height / 2 + 120)
        addChild(titleLabel)

        let subtitleLabel = SKLabelNode(text: "chase the money")
        subtitleLabel.fontName = "CourierNewPS-BoldMT"
        subtitleLabel.fontSize = 14
        subtitleLabel.fontColor = accent
        subtitleLabel.position = CGPoint(x: size.width / 2, y: size.height / 2 + 88)
        addChild(subtitleLabel)

        addChild(createButton(withText: "play", name: "playButton", position: CGPoint(x: size.width / 2, y: size.height / 2 + 20)))
        addChild(createButton(withText: "unlocks", name: "unlocksButton", position: CGPoint(x: size.width / 2, y: size.height / 2 - 40)))
        addChild(createButton(withText: "high scores", name: "highScoresButton", position: CGPoint(x: size.width / 2, y: size.height / 2 - 100)))
        addChild(createButton(withText: "about", name: "aboutButton", position: CGPoint(x: size.width / 2, y: size.height / 2 - 160)))
    }

    private func createButton(withText text: String, name: String, position: CGPoint) -> SKLabelNode {
        let button = SKLabelNode(text: text)
        button.fontName = "CourierNewPS-BoldMT"
        button.fontSize = 18
        button.fontColor = ink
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
                view?.presentScene(game, transition: .fade(withDuration: 0.4))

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
                view?.presentScene(scores, transition: .fade(withDuration: 0.35))

            default:
                break
            }
        }
    }

    private func showAlert(withTitle title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))

        if let viewController = view?.window?.rootViewController {
            viewController.present(alert, animated: true)
        }
    }
}
