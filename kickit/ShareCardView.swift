//
//  ShareCardView.swift
//  kickit
//
//  Minimal editorial share card for Stories / TikTok / X.
//

import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct ShareCardPayload: Identifiable, Equatable {
    let id = UUID()
    let score: Int
    let timeFormatted: String
    let bestScore: Int
    let bestTimeFormatted: String
    let isNewBestScore: Bool
    let isNewBestTime: Bool

    var headline: String {
        if isNewBestScore && isNewBestTime { return "New personal bests" }
        if isNewBestScore { return "New best score" }
        if isNewBestTime { return "New best time" }
        return "Run complete"
    }
}

struct ShareCardView: View {
    let payload: ShareCardPayload

    private let cream = Color(red: 0.97, green: 0.96, blue: 0.94)
    private let ink = Color(red: 0.10, green: 0.10, blue: 0.10)
    private let muted = Color(red: 0.42, green: 0.42, blue: 0.40)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("kickit.")
                .font(.system(size: 42, weight: .bold, design: .monospaced))
                .foregroundStyle(ink)
                .padding(.bottom, 8)

            Text("chase the money")
                .font(.system(size: 14, weight: .medium, design: .monospaced))
                .tracking(1.5)
                .foregroundStyle(muted)
                .padding(.bottom, 36)

            Text(payload.headline)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .tracking(1.2)
                .textCase(.uppercase)
                .foregroundStyle(muted)
                .padding(.bottom, 18)

            HStack(alignment: .firstTextBaseline, spacing: 28) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Score")
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(muted)
                    Text("\(payload.score)")
                        .font(.system(size: 48, weight: .bold, design: .serif))
                        .foregroundStyle(ink)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Time")
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(muted)
                    Text(payload.timeFormatted)
                        .font(.system(size: 28, weight: .semibold, design: .monospaced))
                        .foregroundStyle(ink)
                }

                Spacer(minLength: 0)
            }

            Spacer(minLength: 24)

            Rectangle()
                .fill(ink.opacity(0.12))
                .frame(height: 1)
                .padding(.bottom, 16)

            HStack {
                Text("Best \(payload.bestScore)  ·  \(payload.bestTimeFormatted)")
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(muted)
                Spacer()
                Text("kickit")
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(ink)
            }
        }
        .padding(36)
        .frame(width: 390, height: 520, alignment: .topLeading)
        .background(cream)
    }
}

enum ShareCardRenderer {
    @MainActor
    static func renderImage(for payload: ShareCardPayload) -> UIImage? {
        let view = ShareCardView(payload: payload)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 3
        return renderer.uiImage
    }
}

/// SwiftUI wrapper used when sharing from a SwiftUI context (ShareLink).
struct ShareCardShareSheet: View {
    let payload: ShareCardPayload
    @Environment(\.dismiss) private var dismiss

    @State private var renderedImage: UIImage?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 28) {
                    ShareCardView(payload: payload)
                        .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
                        .shadow(color: .black.opacity(0.08), radius: 18, y: 8)
                        .frame(maxWidth: 390)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 16)

                    if let renderedImage,
                       let data = renderedImage.pngData() {
                        let file = ShareableImage(data: data, filename: "kickit-score.png")
                        ShareLink(
                            item: file,
                            preview: SharePreview("kickit.", image: Image(uiImage: renderedImage))
                        ) {
                            Text("Share card")
                                .font(.system(size: 16, weight: .semibold, design: .monospaced))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .foregroundStyle(Color(red: 0.97, green: 0.96, blue: 0.94))
                                .background(Color(red: 0.10, green: 0.10, blue: 0.10))
                        }
                        .padding(.horizontal, 28)
                    }

                    Button("Close") { dismiss() }
                        .font(.system(size: 14, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color(red: 0.42, green: 0.42, blue: 0.40))
                        .padding(.bottom, 8)

                    Button("Main Menu") {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                            NotificationCenter.default.post(name: .requestReturnToMainMenu, object: nil)
                        }
                    }
                    .font(.system(size: 14, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Color(red: 0.10, green: 0.10, blue: 0.10))
                    .padding(.bottom, 24)
                }
                .padding(.top, 24)
                .frame(maxWidth: .infinity)
            }
            .background(Color(red: 0.97, green: 0.96, blue: 0.94).ignoresSafeArea())
            .navigationTitle("Share")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Menu") {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                            NotificationCenter.default.post(name: .requestReturnToMainMenu, object: nil)
                        }
                    }
                    .font(.system(size: 15, weight: .semibold, design: .monospaced))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .font(.system(size: 15, weight: .semibold, design: .monospaced))
                }
            }
        }
        .presentationDragIndicator(.visible)
        .onAppear {
            renderedImage = ShareCardRenderer.renderImage(for: payload)
        }
    }
}

private struct ShareableImage: Transferable {
    let data: Data
    let filename: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .png) { image in
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(image.filename)
            try image.data.write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}
