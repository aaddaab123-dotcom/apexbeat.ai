//
//  PodcastView.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 28/03/2026.
//

import SwiftUI

struct PodcastSectionView: View {
    let lesson: Lesson
    @State private var audioManager = AudioPlayerManager()
    @State private var meshPhase: Float = 0
    @State private var noiseOffset: Int = 0

    var body: some View {
        VStack(spacing: 28) {
            artworkCard
            episodeTitle

            if audioManager.isLoadingAudio {
                ProgressView("Loading audio...")
                    .padding(.vertical, 20)
            } else if !audioManager.hasAudio {
                ContentUnavailableView(
                    "No Audio Available",
                    systemImage: "headphones",
                    description: Text("Audio podcast is not available for this topic yet.")
                )
            } else {
                progressSection
                playbackControls
                optionsBar
            }
        }
        .padding()
        .padding(.bottom, 40)
        .task {
            await audioManager.fetchAudioFiles(for: lesson.id)
        }
        .task(id: audioManager.isPlaying) {
            guard audioManager.isPlaying else { return }
            while !Task.isCancelled {
                meshPhase += Float(1.0 / 30.0)
                noiseOffset = Int(meshPhase * 8)
                try? await Task.sleep(for: .seconds(1.0 / 30.0))
            }
        }
        .onDisappear {
            audioManager.stopPlayback()
        }
    }

    // MARK: - Artwork Card

    private var artworkCard: some View {
        ZStack {
            MeshGradient(width: 3, height: 3,
                points: waveMeshPoints(phase: meshPhase),
                colors: [
                    Color("SolidColor"),                Color("AccentColor").opacity(0.8), Color("AccentColor"),
                    Color("AccentColor").opacity(0.6),  Color("SolidColor"),               Color("AccentColor").opacity(0.7),
                    Color("AccentColor").opacity(0.9),  Color("SolidColor"),               Color("SecondaryColor").opacity(0.35)
                ]
            )
            .clipShape(RoundedRectangle(cornerRadius: 20))

            GeometryReader { geo in
                ZStack {
                    Circle()
                        .stroke(.white.opacity(0.06), lineWidth: 1)
                        .frame(width: 140, height: 140)
                        .position(x: geo.size.width * 0.78, y: geo.size.height * 0.28)

                    Circle()
                        .stroke(.white.opacity(0.04), lineWidth: 1.5)
                        .frame(width: 180, height: 180)
                        .position(x: geo.size.width * 0.25, y: geo.size.height * 0.6)

                    Circle()
                        .stroke(.white.opacity(0.05), lineWidth: 1)
                        .frame(width: 90, height: 90)
                        .position(x: geo.size.width * 0.6, y: geo.size.height * 0.8)
                }
            }

            NoiseTexture(grain: 2, offset: noiseOffset, intensity: 0.07)
                .clipShape(RoundedRectangle(cornerRadius: 20))

            VStack(spacing: 10) {
                Image(systemName: "waveform")
                    .font(.system(size: 48, weight: .light))
                    .foregroundStyle(.white.opacity(0.25))
                    .symbolEffect(.variableColor.iterative, options: .repeating, isActive: audioManager.isPlaying)

                Text(lesson.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.45))
            }
        }
        .frame(height: 220)
        .shadow(color: Color("AccentColor").opacity(0.15), radius: 20, y: 10)
    }

    private func waveMeshPoints(phase: Float) -> [SIMD2<Float>] {
        let t = phase
        return [
            .init(0, 0),
            .init(0.5 + 0.10 * sin(t * 3.0), 0),
            .init(1, 0),
            .init(0, 0.5 + 0.15 * sin(t * 2.5)),
            .init(0.5 + 0.15 * cos(t * 2.0), 0.5 + 0.15 * sin(t * 3.0)),
            .init(1, 0.5 + 0.12 * cos(t * 2.8)),
            .init(0, 1),
            .init(0.5 + 0.10 * cos(t * 2.2), 1),
            .init(1, 1)
        ]
    }

    // MARK: - Episode Title

    private var episodeTitle: some View {
        VStack(spacing: 4) {
            Text(audioManager.topicAudio?.title ?? lesson.title)
                .font(.title3.weight(.heavy))
            if let category = audioManager.topicAudio?.category {
                Text(category)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
    }

    // MARK: - Progress Section

    private var progressSection: some View {
        VStack(spacing: 4) {
            Slider(
                value: Binding(
                    get: { audioManager.currentTime },
                    set: { audioManager.seek(to: $0) }
                ),
                in: 0...max(audioManager.duration, 1)
            )
            .tint(Color("AccentColor"))

            HStack {
                Text(formatTime(audioManager.currentTime))
                Spacer()
                Text(audioManager.duration > 0 ? formatTime(audioManager.duration) : "--:--")
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Playback Controls

    private var playbackControls: some View {
        HStack(spacing: 40) {
            Button {
                audioManager.skipBackward(15)
            } label: {
                Image(systemName: "gobackward.15")
                    .font(.title2)
            }
            .foregroundStyle(.primary)
            .disabled(!audioManager.hasPlayer)

            Button {
                Task { await audioManager.togglePlayback() }
            } label: {
                Group {
                    if audioManager.isLoadingPresigned {
                        ProgressView()
                            .frame(width: 60, height: 60)
                    } else {
                        Image(systemName: audioManager.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                            .font(.system(size: 60))
                            .contentTransition(.symbolEffect(.replace))
                    }
                }
            }
            .foregroundStyle(Color("AccentColor"))

            Button {
                audioManager.skipForward(30)
            } label: {
                Image(systemName: "goforward.30")
                    .font(.title2)
            }
            .foregroundStyle(.primary)
            .disabled(!audioManager.hasPlayer)
        }
    }

    // MARK: - Options Bar

    private var optionsBar: some View {
        HStack {
            Menu {
                ForEach([0.5, 0.75, 1.0, 1.25, 1.5, 2.0], id: \.self) { speed in
                    Button {
                        audioManager.setPlaybackSpeed(speed)
                    } label: {
                        HStack {
                            Text(speed == 1.0 ? "Normal" : String(format: "%.2gx", speed))
                            if audioManager.playbackSpeed == speed {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                Text(String(format: "%.2gx", audioManager.playbackSpeed))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Color(.tertiarySystemFill))
                    .clipShape(Capsule())
            }

            Spacer()

            if audioManager.availableLanguages.count > 1 {
                Menu {
                    ForEach(audioManager.availableLanguages, id: \.self) { lang in
                        Button {
                            Task { await audioManager.switchLanguage(to: lang) }
                        } label: {
                            HStack {
                                Text(lang.capitalized)
                                if audioManager.selectedLanguage == lang {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    Label(audioManager.selectedLanguage.capitalized, systemImage: "globe")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Color(.tertiarySystemFill))
                        .clipShape(Capsule())
                }
            } else {
                Label(audioManager.selectedLanguage.capitalized, systemImage: "globe")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Color(.tertiarySystemFill))
                    .clipShape(Capsule())
            }

            Spacer()

            if let error = audioManager.errorMessage {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.yellow)
                    .help(error)
            }
        }
    }

    // MARK: - Helpers

    private func formatTime(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite && seconds >= 0 else { return "0:00" }
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%d:%02d", mins, secs)
    }
}

#Preview {
    NavigationStack {
        ScrollView {
            PodcastSectionView(lesson: Lesson.samples[0])
        }
    }
}
