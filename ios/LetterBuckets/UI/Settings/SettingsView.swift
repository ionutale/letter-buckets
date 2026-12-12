import SwiftUI

/// The grown-ups area. Every control writes through `AppModel`, which applies
/// the change immediately and persists it, so leaving and reopening Settings
/// never loses a choice.
///
/// The reset is a deliberate three-second hold. It clears the active language
/// across all three worlds and restarts the coach marks, but keeps the language,
/// narrator, mode, mute and volumes (R20).
struct SettingsView: View {
    @ObservedObject var model: AppModel

    @State private var showsDownloads = false
    @State private var showsAbout = false
    @State private var showsLicenses = false

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()

            VStack(spacing: Theme.space2) {
                header
                    .padding(.top, Theme.space2)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: Theme.space3) {
                        section("Language") {
                            LanguagePicker(
                                selected: model.language,
                                onSelect: { model.setLanguage($0) }
                            )
                        }

                        section("Narrator") {
                            NarratorPicker(
                                voices: model.narratorVoices,
                                selected: model.progress.settings.voice,
                                onSelect: { voice in
                                    model.setNarrator(voice.id)
                                },
                                onPreview: { voice in
                                    model.previewNarrator(voice.id)
                                }
                            )
                        }

                        section("Game mode") {
                            ModePicker(
                                selected: model.mode,
                                onSelect: { model.setMode($0) }
                            )
                        }

                        section("Sound") {
                            sound
                        }

                        section("Downloads") {
                            downloadAllRow
                        }

                        section("For grown-ups") {
                            grownUps
                        }
                    }
                    .padding(.vertical, Theme.space2)
                    .frame(maxWidth: 480)
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, Theme.space4)
            .padding(.bottom, Theme.space2)
        }
        .sheet(isPresented: $showsDownloads) {
            DownloadWorldsView(model: model)
        }
        .sheet(isPresented: $showsAbout) {
            AboutView()
        }
        .sheet(isPresented: $showsLicenses) {
            LicensesView()
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: Theme.space3) {
            BackButton(identifier: "settings.back") { model.goBack() }

            VStack(alignment: .leading, spacing: 0) {
                Text("Settings")
                    .font(.nunito(24, weight: .black))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("settings.title")

                Text("For grown-ups")
                    .font(.nunito(12, weight: .bold))
                    .foregroundStyle(Theme.inkSoft)
            }

            Spacer(minLength: Theme.space2)
        }
    }

    // MARK: - Sound

    private var sound: some View {
        VStack(alignment: .leading, spacing: Theme.space3) {
            Toggle(
                "Sound",
                isOn: Binding(
                    get: { !model.isMuted },
                    set: { model.setMuted(!$0) }
                )
            )
            .font(.nunito(16, weight: .heavy))
            .tint(Theme.sage)
            .accessibilityIdentifier("settings.sound.toggle")
            .accessibilityHint("Turns all music, voices and effects on or off.")

            VolumeSlider(
                title: "Music",
                identifier: "settings.volume.music",
                value: model.volumes.music,
                onChange: { value in
                    var volumes = model.volumes
                    volumes.music = value
                    model.setVolumes(volumes)
                }
            )

            VolumeSlider(
                title: "Voice",
                identifier: "settings.volume.voice",
                value: model.volumes.voice,
                onChange: { value in
                    var volumes = model.volumes
                    volumes.voice = value
                    model.setVolumes(volumes)
                }
            )

            VolumeSlider(
                title: "Sound effects",
                identifier: "settings.volume.sfx",
                value: model.volumes.sfx,
                onChange: { value in
                    var volumes = model.volumes
                    volumes.sfx = value
                    model.setVolumes(volumes)
                }
            )

            if model.isMuted {
                Text("Sound is off. Turn it back on to hear the words again.")
                    .font(.nunito(12, weight: .semibold))
                    .foregroundStyle(Theme.inkSoft)
            }
        }
    }

    // MARK: - Downloads

    private var downloadAllRow: some View {
        Button(action: { showsDownloads = true }) {
            HStack(spacing: Theme.space3) {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Theme.ochre)
                    .frame(width: 44, height: 44)
                    .background(Theme.paper, in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text("Download all worlds")
                        .font(.nunito(16, weight: .heavy))
                        .foregroundStyle(Theme.ink)

                    Text(downloadSummary)
                        .font(.nunito(12, weight: .semibold))
                        .foregroundStyle(Theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("settings.downloadStatus")
                }

                Spacer(minLength: Theme.space2)

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Theme.inkSoft)
            }
            .padding(Theme.space3)
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
            .background(Theme.paper, in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                    .strokeBorder(Theme.border, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings.downloadAll")
        .accessibilityLabel("Download all worlds, for grown-ups, \(downloadSummary)")
    }

    /// R31: a dismissed home card is recoverable here, so the row never hides a
    /// paused, failed or ready world behind an extra tap.
    private var downloadSummary: String {
        let worldTwo = summary(for: .p2)
        let worldThree = summary(for: .p3)
        return "World 2: \(worldTwo). World 3: \(worldThree)."
    }

    private func summary(for world: WorldID) -> String {
        switch model.packStatus(for: world) {
        case .ready:
            "ready"
        case .missing:
            "needs preparing"
        case .downloading:
            "downloading"
        case .failed:
            "stopped"
        }
    }

    // MARK: - Grown-ups

    private var grownUps: some View {
        VStack(alignment: .leading, spacing: Theme.space3) {
            GameCenterRow(
                isAuthenticated: model.gameCenter?.isAuthenticated ?? false,
                onConnect: {
                    Task { await model.presentGameCenterAchievements() }
                },
                onPresent: {
                    Task { await model.presentGameCenterAchievements() }
                }
            )

            VStack(alignment: .leading, spacing: Theme.space2) {
                Text("Reset progress")
                    .font(.nunito(16, weight: .heavy))
                    .foregroundStyle(Theme.ink)

                Text(
                    "Hold for three seconds to clear this language's progress. Language, narrator, mode and sound stay."
                )
                .font(.nunito(12, weight: .semibold))
                .foregroundStyle(Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

                ResetHoldButton { model.resetProgress() }
            }

            linkRow(
                title: "How to play",
                systemImage: "hand.point.up.left.fill",
                identifier: "settings.howToPlay",
                action: { model.replayHowToPlay() }
            )

            linkRow(
                title: "About",
                systemImage: "heart.text.square.fill",
                identifier: "settings.about",
                action: { showsAbout = true }
            )

            linkRow(
                title: "Licenses",
                systemImage: "doc.text.fill",
                identifier: "settings.licenses",
                action: { showsLicenses = true }
            )
        }
    }

    private func linkRow(
        title: LocalizedStringKey,
        systemImage: String,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: Theme.space3) {
                Image(systemName: systemImage)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.inkSoft)
                    .frame(width: 44, height: 44)
                    .background(Theme.paper, in: Circle())

                Text(title)
                    .font(.nunito(16, weight: .heavy))
                    .foregroundStyle(Theme.ink)

                Spacer(minLength: Theme.space2)

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Theme.inkSoft)
            }
            .padding(Theme.space3)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(Theme.paper, in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                    .strokeBorder(Theme.border, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    // MARK: - Card

    private func section<Content: View>(
        _ title: LocalizedStringKey,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: Theme.space3) {
            Text(title)
                .font(.nunito(18, weight: .black))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)

            content()
        }
        .padding(Theme.space4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.paperDeep, in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .strokeBorder(Theme.border, lineWidth: 2)
        )
    }
}
