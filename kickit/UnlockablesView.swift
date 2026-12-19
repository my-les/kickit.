//
//  UnlockablesView.swift
//  kickit
//
//  Type-first unlock / selection UI for characters and music.
//

import SwiftUI

struct UnlockablesView: View {
    @ObservedObject private var store = ProgressionStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var segment: Segment = .characters

    private let cream = Color(red: 0.97, green: 0.96, blue: 0.94)
    private let ink = Color(red: 0.10, green: 0.10, blue: 0.10)
    private let muted = Color(red: 0.45, green: 0.45, blue: 0.43)

    enum Segment: String, CaseIterable {
        case characters = "Characters"
        case music = "Music"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    header

                    Picker("Section", selection: $segment) {
                        ForEach(Segment.allCases, id: \.self) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    statsRow

                    if segment == .characters {
                        charactersList
                    } else {
                        musicList
                    }
                }
                .padding(24)
            }
            .background(cream.ignoresSafeArea())
            .navigationTitle("Unlocks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Menu") { dismiss() }
                        .font(.system(size: 15, weight: .semibold, design: .monospaced))
                        .foregroundStyle(ink)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .font(.system(size: 15, weight: .semibold, design: .monospaced))
                        .foregroundStyle(ink)
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("kickit.")
                .font(.system(size: 34, weight: .bold, design: .monospaced))
                .foregroundStyle(ink)
            Text("Unlocks")
                .font(.system(size: 14, weight: .medium, design: .monospaced))
                .tracking(1.4)
                .textCase(.uppercase)
                .foregroundStyle(muted)
        }
    }

    private var statsRow: some View {
        HStack(spacing: 20) {
            stat(title: "Best", value: "\(store.bestScore)")
            stat(title: "Time", value: store.bestTimeFormatted)
            stat(title: "Runs", value: "\(store.totalRuns)")
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }

    private func stat(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(muted)
            Text(value)
                .font(.system(size: 16, weight: .semibold, design: .monospaced))
                .foregroundStyle(ink)
        }
    }

    private var charactersList: some View {
        VStack(spacing: 0) {
            ForEach(store.characters) { character in
                let unlocked = store.isUnlocked(characterID: character.id)
                Button {
                    guard unlocked else { return }
                    store.selectedCharacterID = character.id
                } label: {
                    row(
                        leading: Text(character.emoji).font(.system(size: 28)),
                        title: character.name,
                        subtitle: unlocked ? "Ready to play" : character.unlockHint,
                        selected: store.selectedCharacterID == character.id,
                        locked: !unlocked
                    )
                }
                .buttonStyle(.plain)
                .disabled(!unlocked)

                Divider().opacity(0.35)
            }
        }
    }

    private var musicList: some View {
        VStack(spacing: 0) {
            ForEach(store.musicTracks) { track in
                let unlocked = store.isUnlocked(musicID: track.id)
                Button {
                    guard unlocked else { return }
                    store.selectedMusicTrackID = track.id
                } label: {
                    row(
                        leading: Image(systemName: unlocked ? "music.note" : "lock")
                            .font(.system(size: 18, weight: .medium))
                            .frame(width: 28),
                        title: track.name,
                        subtitle: unlocked ? (track.resourceName ?? "Silent") : track.unlockHint,
                        selected: store.selectedMusicTrackID == track.id,
                        locked: !unlocked
                    )
                }
                .buttonStyle(.plain)
                .disabled(!unlocked)

                Divider().opacity(0.35)
            }
        }
    }

    private func row(
        leading: some View,
        title: String,
        subtitle: String,
        selected: Bool,
        locked: Bool
    ) -> some View {
        HStack(spacing: 16) {
            leading
                .opacity(locked ? 0.35 : 1)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 18, weight: .semibold, design: .serif))
                    .foregroundStyle(ink.opacity(locked ? 0.4 : 1))
                Text(subtitle)
                    .font(.system(size: 12, weight: .regular, design: .monospaced))
                    .foregroundStyle(muted)
            }

            Spacer()

            if selected && !locked {
                Text("Selected")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .tracking(0.8)
                    .textCase(.uppercase)
                    .foregroundStyle(ink)
            } else if locked {
                Text("Locked")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .tracking(0.8)
                    .textCase(.uppercase)
                    .foregroundStyle(muted.opacity(0.8))
            }
        }
        .padding(.vertical, 18)
        .contentShape(Rectangle())
    }
}
