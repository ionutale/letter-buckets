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
    @State private var showsHowToPlay = false
    @State private var showsResetConfirmation = false

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()

            VStack(spacing: Theme.space2) {
                header
                    .padding(.top, Theme.space2)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: Theme.space3) {
                        section(L10n.string("language")) {
                            LanguagePicker(
                                selected: model.language,
                                onSelect: { model.setLanguage($0) }
                            )
                        }

                        if model.language == .it {
                            section(L10n.string("voice_choice")) {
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
                        }

                        section(L10n.string("mode")) {
                            ModePicker(
                                selected: model.mode,
                                onSelect: { model.setMode($0) }
                            )
                        }

                        section(L10n.string("sound")) {
                            sound
                        }

                        section(L10n.string("downloads")) {
                            downloadAllRow
                        }

                        section(L10n.string("for_grownups")) {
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
        .sheet(isPresented: $showsHowToPlay) {
            HowToPlayView()
        }
        .alert(L10n.string("reset_progress"), isPresented: $showsResetConfirmation) {
            Button(L10n.string("cancel"), role: .cancel) {}
            Button(L10n.string("reset_progress"), role: .destructive) {
                model.resetProgress()
            }
        } message: {
            Text(L10n.string("resetConfirmMessage"))
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: Theme.space3) {
            BackButton(identifier: "settings.back") { model.goBack() }

            VStack(alignment: .leading, spacing: 0) {
                Text(L10n.string("settings"))
                    .font(.nunito(24, weight: .black))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("settings.title")

                Text(L10n.string("for_grownups"))
                    .font(.nunito(12, weight: .bold))
                    .foregroundStyle(Theme.inkSoft)
            }

            Spacer(minLength: Theme.space2)
        }
    }

    // MARK: - Sound

    private var sound: some View {
        VStack(alignment: .leading, spacing: Theme.space3) {
            Toggle(isOn: Binding(
                get: { !model.isMuted },
                set: { model.setMuted(!$0) }
            )) {
                Text(L10n.string("sound"))
                    .font(.nunito(16, weight: .heavy))
                    .foregroundStyle(Theme.ink)
            }
            .tint(Theme.sage)
            .accessibilityIdentifier("settings.sound.toggle")
            .accessibilityHint(L10n.string("soundToggleHint"))

            VolumeSlider(
                title: L10n.string("music"),
                identifier: "settings.volume.music",
                value: model.volumes.music,
                onChange: { value in
                    var volumes = model.volumes
                    volumes.music = value
                    model.setVolumes(volumes)
                }
            )

            VolumeSlider(
                title: L10n.string("voice"),
                identifier: "settings.volume.voice",
                value: model.volumes.voice,
                onChange: { value in
                    var volumes = model.volumes
                    volumes.voice = value
                    model.setVolumes(volumes)
                }
            )

            VolumeSlider(
                title: L10n.string("sfx"),
                identifier: "settings.volume.sfx",
                value: model.volumes.sfx,
                onChange: { value in
                    var volumes = model.volumes
                    volumes.sfx = value
                    model.setVolumes(volumes)
                }
            )

            if model.isMuted {
                Text(L10n.string("soundOffNote"))
                    .font(.nunito(12, weight: .semibold))
                    .foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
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
                    Text(L10n.string("downloadAllWorlds"))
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
        .accessibilityLabel(
            L10n.format(
                "labelValue",
                L10n.string("downloadAllWorldsGrownups"),
                downloadSummary
            )
        )
    }

    /// R31: a dismissed home card is recoverable here, so the row never hides a
    /// paused, failed or ready world behind an extra tap.
    private var downloadSummary: String {
        L10n.format(
            "downloadStatusSummary",
            summary(for: .p2),
            summary(for: .p3)
        )
    }

    private func summary(for world: WorldID) -> String {
        switch model.packStatus(for: world) {
        case .ready:
            L10n.string("summaryReady")
        case .missing:
            L10n.string("summaryNeedsPreparing")
        case .downloading:
            L10n.string("summaryDownloading")
        case .failed:
            L10n.string("summaryStopped")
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
                Text(L10n.string("reset_progress"))
                    .font(.nunito(16, weight: .heavy))
                    .foregroundStyle(Theme.ink)

                Text(L10n.string("resetProgressHint"))
                .font(.nunito(12, weight: .semibold))
                .foregroundStyle(Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

                ResetHoldButton { model.resetProgress() }

                Button {
                    showsResetConfirmation = true
                } label: {
                    Text(L10n.string("reset_progress"))
                        .font(.nunito(15, weight: .heavy))
                        .foregroundStyle(Theme.berry)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(Theme.paper, in: Capsule())
                        .overlay(Capsule().strokeBorder(Theme.berry.opacity(0.45), lineWidth: 2))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.reset.accessible")
                .accessibilityHint(L10n.string("resetAccessibleHint"))
            }

            linkRow(
                title: L10n.string("how_to_play"),
                systemImage: "hand.point.up.left.fill",
                identifier: "settings.howToPlay",
                action: { showsHowToPlay = true }
            )

            linkRow(
                title: L10n.string("about"),
                systemImage: "heart.text.square.fill",
                identifier: "settings.about",
                action: { showsAbout = true }
            )

            linkRow(
                title: L10n.string("licenses"),
                systemImage: "doc.text.fill",
                identifier: "settings.licenses",
                action: { showsLicenses = true }
            )
        }
    }

    private func linkRow(
        title: String,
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
        _ title: String,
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
