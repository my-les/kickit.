import Foundation
import SpriteKit
import UIKit
import GameKit
import AVFoundation

class GameScene: SKScene {

    enum ScreenEdge: Int {
        case top = 0, right, bottom, left
    }

    enum GameState {
        case ready, playing, gameOver
    }

    private let radius: CGFloat = 10
    /// Fixed collision size so emoji skins do not change the hitbox.
    private let playerHitboxSize: CGFloat = 28
    private let playerAnimationDuration = 0.3
    private let enemySpeed: CGFloat = 5 // points per second

    private var level: Int = 1
    private var enemiesPerLevel: Int = 1
    private let levelThreshold: Int = 10

    private var lives = 3
    private var heartNodes: [SKSpriteNode] = []
    private var isInvincible = false
    private var player: SKLabelNode!
    private var enemies: [SKLabelNode] = []
    private var gameState: GameState = .ready

    private var startTime: TimeInterval = 0
    private var elapsedTime: TimeInterval = 0

    private var clockLabel: SKLabelNode!
    private var bestTimeLabel: SKLabelNode!
    private var tapToStartLabel: SKLabelNode!
    private var backgroundMusicPlayer: AVAudioPlayer?

    private var score: Int = 0
    private var scoreLabel: SKLabelNode!

    private var bestScore: Int = 0
    private var bestScoreLabel: SKLabelNode!

    private weak var gameCenterManager: GameCenterManager?

    private var levelLabel: SKLabelNode!
    private var pauseButton: SKSpriteNode!
    private var menuButton: SKLabelNode!
    private var isGamePaused: Bool = false

    private let baseEnemySpeed: CGFloat = 5
    private let maxEnemySpeed: CGFloat = 8
    private let baseSpawnInterval: TimeInterval = 3.0
    private let minSpawnInterval: TimeInterval = 1.0

    private var saladPowerUp: SKLabelNode?
    private let saladSpawnChance: Double = 0.50 // 5% chance per level

    // Initialize with GameCenterManager
    init(gameCenterManager: GameCenterManager) {
        self.gameCenterManager = gameCenterManager
        super.init(size: CGSize(width: 300, height: 600))
    }

    required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
    }

    override func didMove(to view: SKView) {
        backgroundColor = .black
        setupPlayer()
        setupLabels()
        updateLevel()
        prepareGame()
        playBackgroundMusic()
        setupPauseButton()

        bestScore = ProgressionStore.shared.bestScore

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleReturnToMainMenuRequest),
            name: .requestReturnToMainMenu,
            object: nil
        )
    }

    override func willMove(from view: SKView) {
        NotificationCenter.default.removeObserver(self, name: .requestReturnToMainMenu, object: nil)
    }

    @objc private func handleReturnToMainMenuRequest() {
        // Only act if we are still the presented scene.
        guard view?.scene === self else { return }
        returnToMainMenu()
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let location = touch.location(in: self)

        // Pause overlay must receive taps while gameplay is frozen (speed = 0).
        if isGamePaused {
            let tapped = nodes(at: location)
            if tapped.contains(where: { $0.name == "pauseResume" }) {
                togglePauseGame()
                return
            }
            if tapped.contains(where: { $0.name == "pauseMenu" }) {
                returnToMainMenu()
                return
            }
            if pauseButton.contains(location) {
                togglePauseGame()
                return
            }
            if isMenuControl(at: location) {
                returnToMainMenu()
                return
            }
            return
        }

        if isMenuControl(at: location) {
            returnToMainMenu()
            return
        }

        if pauseButton.contains(location) {
            togglePauseGame()
            return
        }

        switch gameState {
        case .ready:
            startGame()
        case .playing:
            movePlayer(to: location)
            moveEnemies(to: location)
        case .gameOver:
            break
        }
    }

    private func isMenuControl(at location: CGPoint) -> Bool {
        if menuButton != nil, menuButton.contains(location) {
            return true
        }
        return nodes(at: location).contains(where: { $0.name == "menuButton" || $0.name == "menuHitPad" })
    }

    override func update(_ currentTime: TimeInterval) {
        if gameState == .playing && !isGamePaused {
            if startTime == 0 {
                startTime = currentTime
            }
            elapsedTime = currentTime - startTime
            clockLabel.text = format(timeInterval: elapsedTime)
            checkCollisions()
            if score >= level * levelThreshold {
                increaseLevel()
            }
        }
    }

    private func setupPlayer() {
        let character = ProgressionStore.shared.selectedCharacter
        // Emoji skins by default; set PlayableCharacter.spriteAssetName for custom art.
        player = SKLabelNode(text: character.emoji)
        player.fontSize = 18
        player.position = CGPoint(x: size.width / 2, y: size.height / 2)
        if let asset = character.spriteAssetName, UIImage(named: asset) != nil {
            let sprite = SKSpriteNode(imageNamed: asset)
            sprite.size = CGSize(width: 28, height: 28)
            sprite.zPosition = 1
            player.addChild(sprite)
            player.text = ""
        }
        addChild(player)
    }

    private func increaseLevel() {
        level += 1
        enemiesPerLevel += 1
        updateLevel()
        print("Level \(level) started. More enemies incoming lil bitch!")
    }

    private func updateLevel() {
        // Update enemy generation rate or speed based on level
        removeAction(forKey: "enemyGenerator")

        let generateEnemyAction = SKAction.run { [weak self] in
            self?.generateEnemies(for: self?.level ?? 1)
        }
        let waitAction = SKAction.wait(forDuration: max(0.8 - 0.1 * Double(level), minSpawnInterval)) // Cap minimum spawn interval
        let sequenceAction = SKAction.sequence([generateEnemyAction, waitAction])
        let repeatAction = SKAction.repeatForever(sequenceAction)
        run(repeatAction, withKey: "enemyGenerator")

        updateGameSpeedAndSpawnRate(for: level)

        // Update the level label
        levelLabel.text = "Level: \(level)"

        // Try to spawn a salad power-up
        if Double.random(in: 0...1) < saladSpawnChance {
            spawnSaladPowerUp()
        }
    }

    private func spawnSaladPowerUp() {
        // Remove existing salad power-up if any
        saladPowerUp?.removeFromParent()
        
        let salad = SKLabelNode(text: "🥗")
        salad.fontSize = 16
        salad.position = randomPositionOutsideScreen()
        addChild(salad)
        saladPowerUp = salad

        let moveAction = SKAction.move(to: randomPositionInsideScreen(), duration: 10)
        let fadeOutAction = SKAction.fadeOut(withDuration: 2)
        let removeAction = SKAction.removeFromParent()
        let sequence = SKAction.sequence([moveAction, fadeOutAction, removeAction])
        
        salad.run(sequence) {
            self.saladPowerUp = nil
        }
    }

    private func randomPositionOutsideScreen() -> CGPoint {
        let side = Int.random(in: 0...3)
        switch side {
        case 0: return CGPoint(x: CGFloat.random(in: 0...size.width), y: size.height + 50)
        case 1: return CGPoint(x: CGFloat.random(in: 0...size.width), y: -50)
        case 2: return CGPoint(x: -50, y: CGFloat.random(in: 0...size.height))
        default: return CGPoint(x: size.width + 50, y: CGFloat.random(in: 0...size.height))
        }
    }

    private func randomPositionInsideScreen() -> CGPoint {
        return CGPoint(x: CGFloat.random(in: 50...(size.width - 50)),
                       y: CGFloat.random(in: 50...(size.height - 50)))
    }

    private func setupHearts() {
        for i in 0..<3 {
            let heart = SKSpriteNode(imageNamed: "heart")
            heart.position = CGPoint(x: 20 + (i * 20), y: Int(self.size.height) - 75)
            heart.size = CGSize(width: 12, height: 12)
            heart.zPosition = 100
            addChild(heart)
            heartNodes.append(heart)
        }
    }

    private func setupLabels() {
        clockLabel = SKLabelNode(text: "00:00.000")
        clockLabel.position = CGPoint(x: size.width / 2, y: size.height - 75)
        clockLabel.fontName = "CourierNewPS-BoldMT"
        clockLabel.fontColor = .white
        clockLabel.fontSize = 19
        addChild(clockLabel)

        scoreLabel = SKLabelNode(text: "0")
        scoreLabel.position = CGPoint(x: size.width / 2, y: size.height - 95)
        scoreLabel.fontName = "CourierNewPS-BoldMT"
        scoreLabel.fontSize = 16
        scoreLabel.fontColor = .white
        addChild(scoreLabel)

        tapToStartLabel = SKLabelNode(text: "Tap to Start")
        tapToStartLabel.position = CGPoint(x: size.width / 2, y: size.height / 4)
        tapToStartLabel.fontName = "CourierNewPS-BoldMT"
        tapToStartLabel.fontColor = .white
        tapToStartLabel.fontSize = 19
        addChild(tapToStartLabel)

        levelLabel = SKLabelNode(text: "Level: 1")
        levelLabel.position = CGPoint(x: size.width - 20, y: size.height - 75)
        levelLabel.fontName = "CourierNewPS-BoldMT"
        levelLabel.fontSize = 14  // Smaller than the score label
        levelLabel.fontColor = .white
        levelLabel.horizontalAlignmentMode = .right
        addChild(levelLabel)

        bestTimeLabel = SKLabelNode(text: "Best: \(ProgressionStore.shared.bestTimeFormatted)")
        bestTimeLabel.position = CGPoint(x: size.width / 2, y: size.height - 115)
        bestTimeLabel.fontName = "CourierNewPS-BoldMT"
        bestTimeLabel.fontSize = 12
        bestTimeLabel.fontColor = .lightGray
        addChild(bestTimeLabel)
    }

    private func prepareGame() {
        gameState = .ready
        startTime = 0
        elapsedTime = 0
        clockLabel.text = "00:00.000"
        score = 0
        scoreLabel.text = "Score: 0"
        bestTimeLabel?.text = "Best: \(ProgressionStore.shared.bestTimeFormatted)"
        tapToStartLabel.isHidden = false
        setupHearts()

        level = 1
        levelLabel.text = "Level: 1"
        enemiesPerLevel = 1  // Reset enemiesPerLevel

        // Remove all existing enemies
        for enemy in enemies {
            enemy.removeFromParent()
        }
        enemies.removeAll()

        // Remove any existing enemy generator action
        removeAction(forKey: "enemyGenerator")

        player.position = CGPoint(x: size.width / 2, y: size.height / 2)
    }

    private func startGame() {
        gameState = .playing
        startTime = 0
        elapsedTime = 0
        tapToStartLabel.isHidden = true

        // Remove any existing enemy generator action
        removeAction(forKey: "enemyGenerator")

        // Set up the initial enemy generator with appropriate timing
        let generateEnemyAction = SKAction.run { [weak self] in
            self?.generateEnemies(for: self?.level ?? 1)
        }
        let waitAction = SKAction.wait(forDuration: 3.0)
        let sequenceAction = SKAction.sequence([generateEnemyAction, waitAction])
        let repeatAction = SKAction.repeatForever(sequenceAction)
        run(repeatAction, withKey: "enemyGenerator")

        // Update game speed and spawn rate for the initial level
        updateGameSpeedAndSpawnRate(for: level)
    }

    private func setupPauseButton() {
        pauseButton = SKSpriteNode(imageNamed: "nodiddy")
        pauseButton.size = CGSize(width: 30, height: 30)
        pauseButton.position = CGPoint(x: size.width / 8, y: size.height / 8.5)
        pauseButton.zPosition = 10_000
        pauseButton.name = "pauseButton"
        addChild(pauseButton)

        menuButton = SKLabelNode(text: "menu")
        menuButton.fontName = "CourierNewPS-BoldMT"
        menuButton.fontSize = 14
        menuButton.fontColor = .lightGray
        menuButton.horizontalAlignmentMode = .right
        menuButton.verticalAlignmentMode = .center
        menuButton.position = CGPoint(x: size.width - 24, y: size.height / 8.5)
        menuButton.zPosition = 10_000
        menuButton.name = "menuButton"
        addChild(menuButton)

        let menuHit = SKShapeNode(rectOf: CGSize(width: 72, height: 44), cornerRadius: 4)
        menuHit.fillColor = .clear
        menuHit.strokeColor = .clear
        menuHit.position = .zero
        menuHit.zPosition = -1
        menuHit.name = "menuHitPad"
        menuButton.addChild(menuHit)
    }

    private func togglePauseGame() {
        if gameState == .ready && !isGamePaused {
            return
        }

        isGamePaused = !isGamePaused

        if isGamePaused {
            pauseGame()
        } else {
            resumeGame()
        }
    }

    private func pauseGame() {
        pauseButton.texture = SKTexture(imageNamed: "diddy")

        // Do NOT set `self.isPaused = true` — that blocks touch delivery and
        // makes interactive pause UI unreliable. Freeze actions via speed instead.
        self.speed = 0
        physicsWorld.speed = 0
        backgroundMusicPlayer?.pause()

        childNode(withName: "pausedOverlay")?.removeFromParent()

        let overlay = SKNode()
        overlay.name = "pausedOverlay"
        overlay.zPosition = 20_000
        overlay.alpha = 1.0
        overlay.isHidden = false
        overlay.isPaused = false

        let dim = SKShapeNode(rectOf: CGSize(width: max(size.width, 1) * 2, height: max(size.height, 1) * 2))
        dim.fillColor = UIColor.black.withAlphaComponent(0.72)
        dim.strokeColor = .clear
        dim.position = CGPoint(x: size.width / 2, y: size.height / 2)
        dim.zPosition = 0
        dim.name = "pauseDim"
        overlay.addChild(dim)

        let pausedLabel = SKLabelNode(text: "Pause")
        pausedLabel.fontName = "CourierNewPS-BoldMT"
        pausedLabel.fontSize = 40
        pausedLabel.fontColor = .white
        pausedLabel.verticalAlignmentMode = .center
        pausedLabel.horizontalAlignmentMode = .center
        pausedLabel.position = CGPoint(x: size.width / 2, y: size.height / 2 + 70)
        pausedLabel.zPosition = 2
        pausedLabel.alpha = 1.0
        pausedLabel.name = "pausedLabel"
        overlay.addChild(pausedLabel)

        overlay.addChild(makePauseActionButton(
            text: "resume",
            name: "pauseResume",
            color: UIColor(red: 0.20, green: 0.80, blue: 0.35, alpha: 1),
            y: size.height / 2 + 10
        ))
        overlay.addChild(makePauseActionButton(
            text: "main menu",
            name: "pauseMenu",
            color: .white,
            y: size.height / 2 - 50
        ))

        addChild(overlay)
        pauseButton.zPosition = 20_001
        menuButton.zPosition = 20_001
    }

    private func makePauseActionButton(text: String, name: String, color: UIColor, y: CGFloat) -> SKNode {
        let container = SKNode()
        container.position = CGPoint(x: size.width / 2, y: y)
        container.zPosition = 3
        container.name = name
        container.alpha = 1.0
        container.isHidden = false
        container.isPaused = false

        let pad = SKShapeNode(rectOf: CGSize(width: 220, height: 48), cornerRadius: 6)
        pad.fillColor = UIColor.white.withAlphaComponent(0.10)
        pad.strokeColor = color.withAlphaComponent(0.95)
        pad.lineWidth = 1.5
        pad.zPosition = 0
        pad.name = name
        container.addChild(pad)

        let label = SKLabelNode(text: text)
        label.fontName = "CourierNewPS-BoldMT"
        label.fontSize = 22
        label.fontColor = color
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center
        label.zPosition = 1
        label.alpha = 1.0
        label.name = name
        container.addChild(label)
        return container
    }

    private func resumeGame() {
        pauseButton.texture = SKTexture(imageNamed: "nodiddy")
        self.speed = 1
        physicsWorld.speed = 1
        self.isPaused = false
        childNode(withName: "pausedOverlay")?.removeFromParent()
        backgroundMusicPlayer?.play()
        pauseButton.zPosition = 10_000
        menuButton.zPosition = 10_000
    }

    private func gameOver() {
        gameState = .gameOver
        removeAction(forKey: "enemyGenerator")

        // Clear any pause freeze so the game-over alert / share flow can run cleanly.
        isGamePaused = false
        self.speed = 1
        physicsWorld.speed = 1
        self.isPaused = false
        childNode(withName: "pausedOverlay")?.removeFromParent()

        let result = ProgressionStore.shared.recordRun(score: score, time: elapsedTime)
        bestScore = result.isNewBestScore ? score : ProgressionStore.shared.bestScore
        bestTimeLabel?.text = "Best: \(ProgressionStore.shared.bestTimeFormatted)"

        // Only push new personal bests to Game Center (queued if not authenticated yet).
        if result.isNewBestTime {
            GameCenterManager.shared.reportBestTime(elapsedTime)
        }
        if result.isNewBestScore {
            GameCenterManager.shared.reportBestScore(score)
        }

        showAlert(runResult: result)
        prepareGame()
    }

    private func showAlert(runResult: RunResult) {
        guard let root = self.view?.window?.rootViewController else { return }

        var presenter = root
        while let presented = presenter.presentedViewController {
            presenter = presented
        }

        let bestLine = "Best score: \(ProgressionStore.shared.bestScore)\nBest time: \(ProgressionStore.shared.bestTimeFormatted)"
        var message = "Your score: \(runResult.score)\nTime: \(format(timeInterval: runResult.time))\n\(bestLine)"
        if !runResult.newlyUnlockedIDs.isEmpty {
            message += "\n\nNew unlock\(runResult.newlyUnlockedIDs.count > 1 ? "s" : "") ready in Unlocks."
        }

        let title = runResult.isPersonalBest ? "Personal Best" : "Crashed Out"
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)

        let payload = ShareCardPayload(
            score: runResult.score,
            timeFormatted: ProgressionStore.format(timeInterval: runResult.time),
            bestScore: ProgressionStore.shared.bestScore,
            bestTimeFormatted: ProgressionStore.shared.bestTimeFormatted,
            isNewBestScore: runResult.isNewBestScore,
            isNewBestTime: runResult.isNewBestTime
        )

        let shareAction = UIAlertAction(title: "Share Card", style: .default) { _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                NotificationCenter.default.post(name: .presentShareCard, object: payload)
            }
        }

        let retryAction = UIAlertAction(title: "Try Again", style: .default) { _ in
            self.startGame()
        }

        alert.addAction(shareAction)
        alert.addAction(retryAction)
        alert.addAction(UIAlertAction(title: "Main Menu", style: .default) { _ in
            self.returnToMainMenu()
        })

        // Prefer sharing on a new personal best.
        if runResult.isPersonalBest {
            alert.preferredAction = shareAction
        }

        presenter.present(alert, animated: true)
    }

    private func returnToMainMenu() {
        isGamePaused = false
        self.speed = 1
        physicsWorld.speed = 1
        self.isPaused = false
        childNode(withName: "pausedOverlay")?.removeFromParent()

        removeAction(forKey: "enemyGenerator")
        removeAllActions()
        backgroundMusicPlayer?.stop()
        backgroundMusicPlayer = nil

        if let root = view?.window?.rootViewController, root.presentedViewController != nil {
            root.dismiss(animated: false)
        }

        let mainMenuScene = MainMenuScene(size: size)
        mainMenuScene.scaleMode = .resizeFill
        view?.presentScene(mainMenuScene, transition: .flipHorizontal(withDuration: 0.5))
    }

    private func generateEnemies(for level: Int) {
        let enemyTypes = getEnemyEmojis(for: level)
        // add cash aspect

        for _ in 0..<enemiesPerLevel {
            let screenEdge = ScreenEdge(rawValue: Int.random(in: 0...3))!
            var position: CGPoint = .zero

            switch screenEdge {
            case .left:
                position = CGPoint(x: 0, y: CGFloat.random(in: 0...size.height))
            case .right:
                position = CGPoint(x: size.width, y: CGFloat.random(in: 0...size.height))
            case .top:
                position = CGPoint(x: CGFloat.random(in: 0...size.width), y: size.height)
            case .bottom:
                position = CGPoint(x: CGFloat.random(in: 0...size.width), y: 0)
            }

            let randomIndex = Int.random(in: 0..<enemyTypes.count)
            let emojiNode = SKLabelNode(text: enemyTypes[randomIndex])
            emojiNode.fontSize = 14
            emojiNode.position = position
            addChild(emojiNode)

            let duration = getEnemyDuration(enemy: emojiNode)
            let moveAction = SKAction.move(to: player.position, duration: duration)
            emojiNode.run(moveAction)

            enemies.append(emojiNode)
        }
    }

    private func getEnemyEmojis(for level: Int) -> [String] {
        switch level {
        case 1...2:
            return ["🚔", "💵"] // Basic enemies
        case 3...5:
            return ["🍟", "💵", "🍔"] // Introduce more difficult enemies gradually
        case 6...8:
            return ["📱", "💵", "💔", "🍸"] // Add another enemy type
        case 9...:
            return ["💔", "💵", "🥡", "🍸", "📱"] // Full set of enemies
        default:
            return ["🍟", "💵"] // Fallback to basic enemies
        }
    }

    private func getEnemyDuration(enemy: SKNode) -> TimeInterval {
        let dx = player.position.x - enemy.position.x
        let dy = player.position.y - enemy.position.y
        return TimeInterval(sqrt(dx * dx + dy * dy) / enemySpeed)
    }

    private func movePlayer(to location: CGPoint) {
        let moveAction = SKAction.move(to: location, duration: playerAnimationDuration)
        player.run(moveAction)
    }

    private func moveEnemies(to location: CGPoint) {
        for enemy in enemies {
            let duration = getEnemyDuration(enemy: enemy)
            let moveAction = SKAction.move(to: location, duration: duration)
            enemy.run(moveAction)
        }
    }

    private func format(timeInterval: TimeInterval) -> String {
        let interval = Int(timeInterval)
        let seconds = interval % 60
        let minutes = (interval / 60) % 60
        let milliseconds = Int(timeInterval * 1000) % 1000
        return String(format: "%02d:%02d.%03d", minutes, seconds, milliseconds)
    }


    private var playerHitbox: CGRect {
        CGRect(
            x: player.position.x - playerHitboxSize / 2,
            y: player.position.y - playerHitboxSize / 2,
            width: playerHitboxSize,
            height: playerHitboxSize
        )
    }

    private func checkCollisions() {
        var enemiesToRemove: [SKLabelNode] = []

        for enemy in enemies {
            // Check collision with player
            if playerHitbox.intersects(enemy.frame) {
                if enemy.text == "💵" { // Dollar bill emoji
                    updateScoreForDollarBill()
                    showCash(at: enemy.position)
                    triggerWinningHaptic()
                    playMoneySound()
                    enemiesToRemove.append(enemy)
                } else {
                    showCrash(at: player.position)
                    triggerHaptic()
                    playCollisionSound()
                    enemiesToRemove.append(enemy)
                    if !isInvincible {
                        loseLife()
                    }
                    break
                }
            }

            // Check collision between enemies
            for otherEnemy in enemies where enemy != otherEnemy && enemy.frame.intersects(otherEnemy.frame) {
                if enemy.text == otherEnemy.text {
                    updateScore()
                    showCash(at: enemy.position)
                    triggerWinningHaptic()
                    enemiesToRemove.append(enemy)
                    enemiesToRemove.append(otherEnemy)
                    break
                }
            }
        }

        // Check collision with salad power-up
        if let salad = saladPowerUp, playerHitbox.intersects(salad.frame) {
            collectSaladPowerUp()
        }

        // Remove collided enemies
        for enemy in enemiesToRemove {
            enemy.removeFromParent()
            if let index = enemies.firstIndex(of: enemy) {
                enemies.remove(at: index)
            }
        }
    }

    private func loseLife() {
        if lives > 0 {
            lives -= 1
            let heartToRemove = heartNodes[lives]
            heartToRemove.removeFromParent()
            heartNodes.remove(at: lives)

            if lives > 0 {
                triggerInvincibility()
            } else {
                gameOver()
                lives = 3
            }
        }
    }

    private func triggerInvincibility() {
        isInvincible = true
        let waitAction = SKAction.wait(forDuration: 1.0) // 1 second invincibility
        let resetInvincibilityAction = SKAction.run { [weak self] in
            self?.isInvincible = false
        }
        let sequence = SKAction.sequence([waitAction, resetInvincibilityAction])
        run(sequence)
    }

    private func playCollisionSound() {
        let soundAction = SKAction.playSoundFileNamed("opp.mp3", waitForCompletion: false)
        self.run(soundAction)
    }

    private func playMoneySound() {
        let soundAction = SKAction.playSoundFileNamed("money.mp3", waitForCompletion: false)
        self.run(soundAction)
    }

    private func updateScoreForDollarBill() {
        score += 1
        scoreLabel.text = "Score: \(score)"
    }

    private func updateScore() {
        score += 2
        scoreLabel.text = "Score: \(score)"
    }

    private func triggerWinningHaptic() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
    }

    private func showCash(at position: CGPoint) {
        let cashLabel = SKLabelNode(text: "💰")
        cashLabel.position = position
        cashLabel.fontSize = 35
        cashLabel.zPosition = 1
        addChild(cashLabel)

        let fadeOut = SKAction.fadeOut(withDuration: 0.5)
        let remove = SKAction.removeFromParent()
        let sequence = SKAction.sequence([fadeOut, remove])
        cashLabel.run(sequence)
    }

    private func showCrash(at position: CGPoint) {
        let crashLabel = SKLabelNode(text: "💥")
        crashLabel.position = position
        crashLabel.fontSize = 35
        crashLabel.zPosition = 1
        addChild(crashLabel)

        let fadeOut = SKAction.fadeOut(withDuration: 0.5)
        let remove = SKAction.removeFromParent()
        let sequence = SKAction.sequence([fadeOut, remove])
        crashLabel.run(sequence)
    }

    private func triggerHaptic() {
        let generator = UIImpactFeedbackGenerator(style: .heavy)
        generator.impactOccurred()
    }

    private func playBackgroundMusic() {
        backgroundMusicPlayer?.stop()
        backgroundMusicPlayer = nil

        let track = ProgressionStore.shared.selectedMusicTrack
        guard let resource = track.resourceName,
              let musicURL = Bundle.main.url(forResource: resource, withExtension: track.fileExtension) else {
            print("No music resource for track \(track.id)")
            return
        }

        do {
            let player = try AVAudioPlayer(contentsOf: musicURL)
            player.enableRate = true
            player.rate = track.playbackRate
            player.numberOfLoops = -1
            player.prepareToPlay()
            player.play()
            backgroundMusicPlayer = player
        } catch {
            print("Could not load background music: \(error)")
        }
    }

    private func updateGameSpeedAndSpawnRate(for level: Int) {
        // Calculate speed multiplier with a more gradual increase
        let speedMultiplier = min(1 + (CGFloat(level) * 0.05), maxEnemySpeed / baseEnemySpeed)

        // Calculate spawn interval with a more gradual decrease
        let spawnInterval = max(baseSpawnInterval - (TimeInterval(level) * 0.05), minSpawnInterval)

        // Adjust enemy speed based on the calculated speed multiplier
        adjustEnemySpeed(to: baseEnemySpeed * speedMultiplier)

        // Adjust enemy spawn rate (frequency) based on the calculated spawn interval
        adjustEnemySpawnRate(to: spawnInterval)

        // Adjust enemies per level
        enemiesPerLevel = min(1 + (level / 5), 4) // Cap at 4 enemies per spawn, increase every 5 levels
    }

    // Function to adjust enemy speed
    private func adjustEnemySpeed(to speed: CGFloat) {
        for enemy in enemies {
            enemy.speed = speed
        }
    }

    // Function to adjust the enemy spawn rate
    private func adjustEnemySpawnRate(to interval: TimeInterval) {
        removeAction(forKey: "enemyGenerator")

        let generateEnemyAction = SKAction.run { [weak self] in
            self?.generateEnemies(for: self?.level ?? 1)
        }
        let waitAction = SKAction.wait(forDuration: interval)
        let sequenceAction = SKAction.sequence([generateEnemyAction, waitAction])
        let repeatAction = SKAction.repeatForever(sequenceAction)
        run(repeatAction, withKey: "enemyGenerator")
    }

    // Use a more efficient way to remove enemies
    private func removeEnemy(_ enemy: SKLabelNode) {
        enemy.removeFromParent()
        if let index = enemies.firstIndex(of: enemy) {
            enemies.remove(at: index)
        }
    }

    private func collectSaladPowerUp() {
        saladPowerUp?.removeFromParent()
        saladPowerUp = nil
        
        if lives < 3 {
            lives += 1
            updateHeartDisplay()
            playSaladCollectionSound()
            showSaladCollectionEffect()
        }
    }

    private func updateHeartDisplay() {
        // Remove all existing hearts
        for heart in heartNodes {
            heart.removeFromParent()
        }
        heartNodes.removeAll()

        // Add hearts based on current lives
        for i in 0..<lives {
            let heart = SKSpriteNode(imageNamed: "heart")
            heart.position = CGPoint(x: 20 + (i * 20), y: Int(self.size.height) - 75)
            heart.size = CGSize(width: 12, height: 12)
            heart.zPosition = 100
            addChild(heart)
            heartNodes.append(heart)
        }
    }

    private func playSaladCollectionSound() {
        let soundAction = SKAction.playSoundFileNamed("munch.mp3", waitForCompletion: false)
        self.run(soundAction)
    }

    private func showSaladCollectionEffect() {
        let effectNode = SKLabelNode(text: "+1 Life!")
        effectNode.fontSize = 20
        effectNode.fontName = "CourierNewPS-BoldMT"
        effectNode.fontColor = .green
        effectNode.position = player.position.applying(CGAffineTransform(translationX: 0, y: 30))
        addChild(effectNode)

        let moveUp = SKAction.moveBy(x: 0, y: 40, duration: 0.8)
        let fadeOut = SKAction.fadeOut(withDuration: 0.8)
        let group = SKAction.group([moveUp, fadeOut])
        let remove = SKAction.removeFromParent()
        let sequence = SKAction.sequence([group, remove])
        
        effectNode.run(sequence)
    }

    // Properly clean up resources in deinit
    deinit {
        print("GameScene is being deinitialized")
        removeAllActions()
        removeAllChildren()
        backgroundMusicPlayer?.stop()
        backgroundMusicPlayer = nil
    }
}
