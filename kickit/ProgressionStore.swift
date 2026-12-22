//
//  ProgressionStore.swift
//  kickit
//
//  Local unlock/progression for characters and music tracks.
//  Swap `spriteAssetName` / `resourceName` when custom art or MP3s land.
//

import Foundation
import Combine

// MARK: - Unlockables

struct PlayableCharacter: Identifiable, Equatable {
    let id: String
    let name: String
    /// Emoji fallback used by GameScene today. Replace via `spriteAssetName` later.
    let emoji: String
    /// Optional Assets.xcassets image name for a future SKSpriteNode skin.
    let spriteAssetName: String?
    let unlockHint: String
    let requirement: UnlockRequirement
}

struct MusicTrack: Identifiable, Equatable {
    let id: String
    let name: String
    /// Bundle resource name without extension. Nil = silence.
    /// Swap this (or drop in a dedicated MP3) when custom tracks land.
    let resourceName: String?
    let fileExtension: String
    /// Playback rate for AVAudioPlayer (`enableRate = true`). 1.0 = normal.
    let playbackRate: Float
    let unlockHint: String
    let requirement: UnlockRequirement
}

enum UnlockRequirement: Equatable {
    case always
    case bestScore(Int)
    case bestTimeSeconds(TimeInterval)
    case totalRuns(Int)
    case totalPoints(Int)

    var hint: String {
        switch self {
        case .always:
            return "Unlocked"
        case .bestScore(let score):
            return "Reach a best score of \(score)"
        case .bestTimeSeconds(let seconds):
            return "Survive \(Int(seconds))s in one run"
        case .totalRuns(let runs):
            return "Finish \(runs) runs"
        case .totalPoints(let points):
            return "Earn \(points) total points"
        }
    }
}

// MARK: - Store

final class ProgressionStore: ObservableObject {
    static let shared = ProgressionStore()

    // UserDefaults keys
    private enum Key {
        static let bestScore = "bestScore"
        static let bestTimeInterval = "bestTimeInterval"
        static let bestTimeLegacy = "bestTime"
        static let totalRuns = "totalRuns"
        static let totalPoints = "totalPoints"
        static let selectedCharacter = "selectedCharacterID"
        static let selectedMusic = "selectedMusicTrackID"
    }

    @Published private(set) var bestScore: Int
    @Published private(set) var bestTimeInterval: TimeInterval
    @Published private(set) var totalRuns: Int
    @Published private(set) var totalPoints: Int
    @Published var selectedCharacterID: String {
        didSet { UserDefaults.standard.set(selectedCharacterID, forKey: Key.selectedCharacter) }
    }
    @Published var selectedMusicTrackID: String {
        didSet { UserDefaults.standard.set(selectedMusicTrackID, forKey: Key.selectedMusic) }
    }
    @Published private(set) var newlyUnlockedIDs: [String] = []

    let characters: [PlayableCharacter] = [
        PlayableCharacter(
            id: "shadow",
            name: "Shadow",
            emoji: "🥷🏾",
            spriteAssetName: nil,
            unlockHint: "Starter",
            requirement: .always
        ),
        PlayableCharacter(
            id: "runner",
            name: "Runner",
            emoji: "🏃",
            spriteAssetName: nil,
            unlockHint: UnlockRequirement.bestScore(25).hint,
            requirement: .bestScore(25)
        ),
        PlayableCharacter(
            id: "mogul",
            name: "Mogul",
            emoji: "🤵",
            spriteAssetName: nil,
            unlockHint: UnlockRequirement.bestScore(50).hint,
            requirement: .bestScore(50)
        ),
        PlayableCharacter(
            id: "ghost",
            name: "Ghost",
            emoji: "👻",
            spriteAssetName: nil,
            unlockHint: UnlockRequirement.bestTimeSeconds(45).hint,
            requirement: .bestTimeSeconds(45)
        ),
        PlayableCharacter(
            id: "legend",
            name: "Legend",
            emoji: "👑",
            spriteAssetName: nil,
            unlockHint: UnlockRequirement.totalPoints(200).hint,
            requirement: .totalPoints(200)
        )
    ]

    let musicTracks: [MusicTrack] = [
        MusicTrack(
            id: "classic",
            name: "Classic",
            resourceName: "backgroundMusic",
            fileExtension: "mp3",
            playbackRate: 1.0,
            unlockHint: "Starter",
            requirement: .always
        ),
        MusicTrack(
            id: "afterhours",
            name: "After Hours",
            // Existing alternate MP3 in the bundle — rename/swap freely later.
            resourceName: "ssstik.io_1707009166623",
            fileExtension: "mp3",
            playbackRate: 1.0,
            unlockHint: UnlockRequirement.totalRuns(5).hint,
            requirement: .totalRuns(5)
        ),
        MusicTrack(
            id: "munyun",
            name: "Munyun (Sped Up)",
            // Distinct mode of the main theme at 1.15x. Swap resourceName for a custom MP3 later.
            resourceName: "backgroundMusic",
            fileExtension: "mp3",
            playbackRate: 1.15,
            unlockHint: UnlockRequirement.bestScore(40).hint,
            requirement: .bestScore(40)
        )
    ]

    private init() {
        let defaults = UserDefaults.standard
        bestScore = defaults.integer(forKey: Key.bestScore)
        totalRuns = defaults.integer(forKey: Key.totalRuns)
        totalPoints = defaults.integer(forKey: Key.totalPoints)

        if defaults.object(forKey: Key.bestTimeInterval) != nil {
            bestTimeInterval = defaults.double(forKey: Key.bestTimeInterval)
        } else if let legacy = defaults.string(forKey: Key.bestTimeLegacy),
                  let parsed = Self.parseFormattedTime(legacy) {
            // Migrate legacy string times → numeric interval.
            bestTimeInterval = parsed
            defaults.set(parsed, forKey: Key.bestTimeInterval)
        } else {
            bestTimeInterval = 0
        }

        selectedCharacterID = defaults.string(forKey: Key.selectedCharacter) ?? "shadow"
        selectedMusicTrackID = defaults.string(forKey: Key.selectedMusic) ?? "classic"

        // Clamp selection if a previously selected unlock is no longer valid.
        if !isUnlocked(characterID: selectedCharacterID) {
            selectedCharacterID = "shadow"
        }
        if !isUnlocked(musicID: selectedMusicTrackID) {
            selectedMusicTrackID = "classic"
        }
    }

    // MARK: - Accessors

    var selectedCharacter: PlayableCharacter {
        characters.first(where: { $0.id == selectedCharacterID }) ?? characters[0]
    }

    var selectedMusicTrack: MusicTrack {
        musicTracks.first(where: { $0.id == selectedMusicTrackID }) ?? musicTracks[0]
    }

    var bestTimeFormatted: String {
        Self.format(timeInterval: bestTimeInterval)
    }

    func isUnlocked(characterID: String) -> Bool {
        guard let character = characters.first(where: { $0.id == characterID }) else { return false }
        return meets(character.requirement)
    }

    func isUnlocked(musicID: String) -> Bool {
        guard let track = musicTracks.first(where: { $0.id == musicID }) else { return false }
        return meets(track.requirement)
    }

    func isUnlocked(_ requirement: UnlockRequirement) -> Bool {
        meets(requirement)
    }

    // MARK: - Run results

    /// Records a finished run. Returns flags for new personal bests + any fresh unlocks.
    @discardableResult
    func recordRun(score: Int, time: TimeInterval) -> RunResult {
        let previousUnlockIDs = currentlyUnlockedIDs()

        totalRuns += 1
        totalPoints += score
        UserDefaults.standard.set(totalRuns, forKey: Key.totalRuns)
        UserDefaults.standard.set(totalPoints, forKey: Key.totalPoints)

        var isNewBestScore = false
        var isNewBestTime = false

        if score > bestScore {
            bestScore = score
            UserDefaults.standard.set(bestScore, forKey: Key.bestScore)
            isNewBestScore = true
        }

        // Survival game: longer time is better.
        if time > bestTimeInterval {
            bestTimeInterval = time
            UserDefaults.standard.set(bestTimeInterval, forKey: Key.bestTimeInterval)
            UserDefaults.standard.set(Self.format(timeInterval: time), forKey: Key.bestTimeLegacy)
            isNewBestTime = true
        }

        let fresh = currentlyUnlockedIDs().subtracting(previousUnlockIDs)
        newlyUnlockedIDs = Array(fresh).sorted()

        return RunResult(
            score: score,
            time: time,
            isNewBestScore: isNewBestScore,
            isNewBestTime: isNewBestTime,
            newlyUnlockedIDs: newlyUnlockedIDs
        )
    }

    // MARK: - Helpers

    private func meets(_ requirement: UnlockRequirement) -> Bool {
        switch requirement {
        case .always:
            return true
        case .bestScore(let score):
            return bestScore >= score
        case .bestTimeSeconds(let seconds):
            return bestTimeInterval >= seconds
        case .totalRuns(let runs):
            return totalRuns >= runs
        case .totalPoints(let points):
            return totalPoints >= points
        }
    }

    private func currentlyUnlockedIDs() -> Set<String> {
        var ids = Set<String>()
        for character in characters where meets(character.requirement) {
            ids.insert(character.id)
        }
        for track in musicTracks where meets(track.requirement) {
            ids.insert(track.id)
        }
        return ids
    }

    static func format(timeInterval: TimeInterval) -> String {
        let interval = Int(timeInterval)
        let seconds = interval % 60
        let minutes = (interval / 60) % 60
        let milliseconds = Int((timeInterval * 1000).truncatingRemainder(dividingBy: 1000))
        return String(format: "%02d:%02d.%03d", minutes, seconds, milliseconds)
    }

    static func parseFormattedTime(_ value: String) -> TimeInterval? {
        // Expects MM:SS.mmm
        let parts = value.split(separator: ":")
        guard parts.count == 2 else { return nil }
        let minutePart = Double(parts[0]) ?? 0
        let secondParts = parts[1].split(separator: ".")
        guard secondParts.count == 2,
              let seconds = Double(secondParts[0]),
              let millis = Double(secondParts[1]) else { return nil }
        return minutePart * 60 + seconds + millis / 1000
    }
}

struct RunResult {
    let score: Int
    let time: TimeInterval
    let isNewBestScore: Bool
    let isNewBestTime: Bool
    let newlyUnlockedIDs: [String]

    var isPersonalBest: Bool { isNewBestScore || isNewBestTime }
}
