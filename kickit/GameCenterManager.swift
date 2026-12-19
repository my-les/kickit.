import GameKit
import SwiftUI

/// Game Center integration for Kickit.
///
/// Leaderboard IDs (App Store Connect):
/// - `002` best survival time — submit milliseconds survived.
///   Configure as **Integer**, sort **High to Low** (longest run ranks first).
///   Do **not** use Elapsed Time (Low to High); that format ranks short deaths first.
/// - `004` best score — Integer, High to Low.
final class GameCenterManager: NSObject, ObservableObject, GKGameCenterControllerDelegate {

    static let shared = GameCenterManager()

    @Published var isAuthenticated = false
    @Published var leaderboards: [GKLeaderboard] = []
    @Published var leaderboardEntries: [GKLeaderboard.Entry] = []

    let bestTimeLeaderboardID = "002"
    let bestScoreLeaderboardID = "004"

    /// Pending submissions if a report happens before auth completes.
    private var pendingTimeMilliseconds: Int?
    private var pendingBestScore: Int?

    override init() {
        super.init()
        authenticatePlayer()
    }

    func authenticatePlayer() {
        GKLocalPlayer.local.authenticateHandler = { [weak self] viewController, error in
            guard let self else { return }

            if let viewController {
                self.present(viewController: viewController)
                return
            }

            if let error {
                print("Game Center auth error: \(error.localizedDescription)")
                self.isAuthenticated = false
                return
            }

            self.isAuthenticated = GKLocalPlayer.local.isAuthenticated

            if self.isAuthenticated {
                self.loadLeaderboards()
                self.flushPendingScores()
                self.syncLocalBestsIfNeeded()
            }
        }
    }

    // MARK: - Reporting

    /// Survival best time: longer is better. Value is milliseconds survived.
    func reportBestTime(_ time: TimeInterval) {
        guard time > 0 else { return }
        let timeInMilliseconds = Int((time * 1000).rounded())

        guard GKLocalPlayer.local.isAuthenticated else {
            pendingTimeMilliseconds = max(pendingTimeMilliseconds ?? 0, timeInMilliseconds)
            print("Game Center not authenticated — queued best time \(timeInMilliseconds)ms")
            return
        }

        submit(score: timeInMilliseconds, to: bestTimeLeaderboardID)
    }

    func reportBestScore(_ score: Int) {
        guard score > 0 else { return }

        guard GKLocalPlayer.local.isAuthenticated else {
            pendingBestScore = max(pendingBestScore ?? 0, score)
            print("Game Center not authenticated — queued best score \(score)")
            return
        }

        submit(score: score, to: bestScoreLeaderboardID)
    }

    private func submit(score: Int, to leaderboardID: String) {
        GKLeaderboard.submitScore(
            score,
            context: 0,
            player: GKLocalPlayer.local,
            leaderboardIDs: [leaderboardID]
        ) { error in
            if let error {
                print("Error submitting score to \(leaderboardID): \(error.localizedDescription)")
            } else {
                print("Score \(score) submitted to \(leaderboardID)")
            }
        }
    }

    private func flushPendingScores() {
        if let time = pendingTimeMilliseconds {
            submit(score: time, to: bestTimeLeaderboardID)
            pendingTimeMilliseconds = nil
        }
        if let score = pendingBestScore {
            submit(score: score, to: bestScoreLeaderboardID)
            pendingBestScore = nil
        }
    }

    /// Push local UserDefaults bests up to Game Center after login (fixes desync).
    private func syncLocalBestsIfNeeded() {
        let store = ProgressionStore.shared
        if store.bestTimeInterval > 0 {
            reportBestTime(store.bestTimeInterval)
        }
        if store.bestScore > 0 {
            reportBestScore(store.bestScore)
        }
    }

    // MARK: - Leaderboards UI

    func loadLeaderboards() {
        GKLeaderboard.loadLeaderboards(IDs: [bestTimeLeaderboardID, bestScoreLeaderboardID]) { [weak self] leaderboards, error in
            if let error {
                print("Error loading leaderboards: \(error.localizedDescription)")
                return
            }
            self?.leaderboards = leaderboards ?? []
        }
    }

    func loadLeaderboardEntries(for leaderboardID: String) {
        guard let leaderboard = leaderboards.first(where: { $0.baseLeaderboardID == leaderboardID }) else {
            // Try loading the specific board first, then entries.
            GKLeaderboard.loadLeaderboards(IDs: [leaderboardID]) { [weak self] boards, _ in
                guard let board = boards?.first else { return }
                self?.leaderboards = boards ?? []
                self?.fetchEntries(from: board)
            }
            return
        }
        fetchEntries(from: leaderboard)
    }

    private func fetchEntries(from leaderboard: GKLeaderboard) {
        leaderboard.loadEntries(for: .global, timeScope: .allTime, range: NSRange(location: 1, length: 10)) { [weak self] _, entries, _, error in
            if let error {
                print("Error loading leaderboard entries: \(error.localizedDescription)")
                return
            }
            self?.leaderboardEntries = entries ?? []
        }
    }

    func showLeaderboard(for leaderboardID: String) {
        guard GKLocalPlayer.local.isAuthenticated else {
            authenticatePlayer()
            return
        }

        let viewController = GKGameCenterViewController(
            leaderboardID: leaderboardID,
            playerScope: .global,
            timeScope: .allTime
        )
        viewController.gameCenterDelegate = self
        present(viewController: viewController)
    }

    func showBestTimeLeaderboard() {
        showLeaderboard(for: bestTimeLeaderboardID)
    }

    func showBestScoreLeaderboard() {
        showLeaderboard(for: bestScoreLeaderboardID)
    }

    private func present(viewController: UIViewController) {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let rootViewController = windowScene.windows.first?.rootViewController else {
            return
        }

        var presenter = rootViewController
        while let presented = presenter.presentedViewController {
            presenter = presented
        }
        presenter.present(viewController, animated: true)
    }

    func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
        gameCenterViewController.dismiss(animated: true)
    }
}
