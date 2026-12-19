//
//  HighscoreScene.swift
//  kickit
//
//  Local bests + Game Center leaderboard entry points.
//

import Foundation
import SpriteKit
import GameKit

final class HighscoreScene: SKScene {

    private let store = ProgressionStore.shared
    private let ink = UIColor(white: 0.12, alpha: 1)
    private let muted = UIColor(white: 0.45, alpha: 1)
    private let cream = UIColor(red: 0.97, green: 0.96, blue: 0.94, alpha: 1)

    override func didMove(to view: SKView) {
        backgroundColor = cream
        removeAllChildren()
        buildUI()
    }

    private func buildUI() {
        let title = label("kickit.", size: 32, color: ink, name: nil)
        title.fontName = "Georgia-Bold"
        title.position = CGPoint(x: size.width / 2, y: size.height * 0.78)
        addChild(title)

        let subtitle = label("HIGH SCORES", size: 12, color: muted, name: nil)
        subtitle.fontName = "CourierNewPS-BoldMT"
        subtitle.position = CGPoint(x: size.width / 2, y: size.height * 0.72)
        addChild(subtitle)

        let bestScore = label("Best score  \(store.bestScore)", size: 16, color: ink, name: nil)
        bestScore.position = CGPoint(x: size.width / 2, y: size.height * 0.58)
        addChild(bestScore)

        let bestTime = label("Best time  \(store.bestTimeFormatted)", size: 16, color: ink, name: nil)
        bestTime.position = CGPoint(x: size.width / 2, y: size.height * 0.52)
        addChild(bestTime)

        let runs = label("Runs  \(store.totalRuns)   ·   Points  \(store.totalPoints)", size: 13, color: muted, name: nil)
        runs.position = CGPoint(x: size.width / 2, y: size.height * 0.46)
        addChild(runs)

        addChild(button(text: "time leaderboard", name: "timeBoard", y: size.height * 0.34))
        addChild(button(text: "score leaderboard", name: "scoreBoard", y: size.height * 0.26))
        addChild(button(text: "back", name: "back", y: size.height * 0.14))
    }

    private func label(_ text: String, size: CGFloat, color: UIColor, name: String?) -> SKLabelNode {
        let node = SKLabelNode(text: text)
        node.fontName = "CourierNewPS-BoldMT"
        node.fontSize = size
        node.fontColor = color
        node.name = name
        return node
    }

    private func button(text: String, name: String, y: CGFloat) -> SKLabelNode {
        let node = label(text, size: 16, color: ink, name: name)
        node.position = CGPoint(x: size.width / 2, y: y)
        return node
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let nodes = nodes(at: touch.location(in: self))

        for node in nodes {
            switch node.name {
            case "timeBoard":
                GameCenterManager.shared.showBestTimeLeaderboard()
            case "scoreBoard":
                GameCenterManager.shared.showBestScoreLeaderboard()
            case "back":
                let menu = MainMenuScene(size: size)
                menu.scaleMode = .resizeFill
                view?.presentScene(menu, transition: .fade(withDuration: 0.35))
            default:
                break
            }
        }
    }
}
