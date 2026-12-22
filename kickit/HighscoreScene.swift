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

    override func didMove(to view: SKView) {
        backgroundColor = .black
        removeAllChildren()
        buildUI()
    }

    private func buildUI() {
        let title = label("kickit.", size: 35, color: .white, name: nil)
        title.position = CGPoint(x: size.width / 2, y: size.height / 2 + 140)
        addChild(title)

        let subtitle = label("high scores", size: 20, color: .green, name: nil)
        subtitle.position = CGPoint(x: size.width / 2, y: size.height / 2 + 110)
        addChild(subtitle)

        let bestScore = label("best score  \(store.bestScore)", size: 16, color: .white, name: nil)
        bestScore.position = CGPoint(x: size.width / 2, y: size.height / 2 + 40)
        addChild(bestScore)

        let bestTime = label("best time  \(store.bestTimeFormatted)", size: 16, color: .white, name: nil)
        bestTime.position = CGPoint(x: size.width / 2, y: size.height / 2 + 10)
        addChild(bestTime)

        let runs = label("runs  \(store.totalRuns)   ·   points  \(store.totalPoints)", size: 14, color: .darkGray, name: nil)
        runs.position = CGPoint(x: size.width / 2, y: size.height / 2 - 20)
        addChild(runs)

        addChild(makeTappableButton(text: "time leaderboard", name: "timeBoard", y: size.height / 2 - 80))
        addChild(makeTappableButton(text: "score leaderboard", name: "scoreBoard", y: size.height / 2 - 130))
        addChild(makeTappableButton(text: "back", name: "back", y: size.height / 2 - 190))
    }

    private func label(_ text: String, size: CGFloat, color: UIColor, name: String?) -> SKLabelNode {
        let node = SKLabelNode(text: text)
        node.fontName = "CourierNewPS-BoldMT"
        node.fontSize = size
        node.fontColor = color
        node.name = name
        return node
    }

    /// Label + invisible hit pad so small text stays easy to tap.
    private func makeTappableButton(text: String, name: String, y: CGFloat) -> SKNode {
        let container = SKNode()
        container.name = name
        container.position = CGPoint(x: size.width / 2, y: y)
        container.zPosition = 10

        let hitPad = SKShapeNode(rectOf: CGSize(width: min(size.width * 0.8, 280), height: 44), cornerRadius: 4)
        hitPad.fillColor = .clear
        hitPad.strokeColor = .clear
        hitPad.name = name
        container.addChild(hitPad)

        let textNode = label(text, size: 20, color: .darkGray, name: name)
        textNode.verticalAlignmentMode = .center
        container.addChild(textNode)

        return container
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let nodes = nodes(at: touch.location(in: self))

        for node in nodes {
            switch node.name {
            case "timeBoard":
                GameCenterManager.shared.showBestTimeLeaderboard()
                return
            case "scoreBoard":
                GameCenterManager.shared.showBestScoreLeaderboard()
                return
            case "back":
                returnToMainMenu()
                return
            default:
                break
            }
        }
    }

    private func returnToMainMenu() {
        let menu = MainMenuScene(size: size)
        menu.scaleMode = .resizeFill
        view?.presentScene(menu, transition: .flipHorizontal(withDuration: 0.5))
    }
}
