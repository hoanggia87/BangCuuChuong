import SwiftUI

struct HomeView: View {
    @Environment(ProgressStore.self) private var progress
    @AppStorage(Prefs.soundOn) private var soundOn = true
    @AppStorage(Prefs.voiceOn) private var voiceOn = true

    var body: some View {
        ZStack {
            PlayfulBackground()
            ScrollView {
                VStack(spacing: 18) {
                    VStack(spacing: 2) {
                        TitleText(text: "CỬU CHƯƠNG", size: 44)
                        TitleText(text: "VUI HỌC BẢNG NHÂN", size: 22, color: Theme.ink)
                    }
                    .padding(.top, 24)

                    hero

                    NavigationLink(value: Route.learn) {
                        MenuLabel(title: "Học bảng", subtitle: "Xem, nghe và hiểu 9 bảng nhân")
                    }
                    .buttonStyle(ChunkyButtonStyle.primary)

                    NavigationLink(value: Route.practice(preset: nil)) {
                        MenuLabel(title: "Luyện tập", subtitle: "Mỗi lần một phép tính")
                    }
                    .buttonStyle(ChunkyButtonStyle.accent)

                    NavigationLink(value: Route.ranking) {
                        MenuLabel(title: "Thi đấu & xếp hạng", subtitle: "Ai thuộc bảng nhân nhanh nhất?")
                    }
                    .buttonStyle(ChunkyButtonStyle(color: Theme.ink, edgeColor: .black))

                    NavigationLink(value: Route.achievements) {
                        MenuLabel(title: "Thành tích", subtitle: "Đã thuộc được bao nhiêu phép tính?")
                    }
                    .buttonStyle(ChunkyButtonStyle.plain)

                    HStack(spacing: 10) {
                        TogglePill(isOn: $soundOn, title: "Âm thanh")
                        if Speaker.shared.hasVoice {
                            TogglePill(isOn: $voiceOn, title: "Giọng đọc")
                        }
                    }
                    .padding(.top, 4)

                    NavigationLink(value: Route.support) {
                        Text("Ủng hộ tác giả")
                            .font(.kid(15, .bold))
                            .foregroundStyle(Theme.ink)
                            .underline()
                            .padding(.vertical, 6)
                    }
                    .simultaneousGesture(TapGesture().onEnded { SoundFX.shared.play(.tap) })
                }
                .padding(20)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Trang chủ")
        .toolbar(.hidden, for: .navigationBar)
    }

    /// Thẻ minh hoạ giống màn luyện tập: 4 × 3 = ? và 3 hàng chấm.
    private var hero: some View {
        Panel(padding: 18) {
            VStack(spacing: 14) {
                HStack {
                    Text("Bảng nhân 4")
                        .font(.kid(15, .bold))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text("\(progress.totalStars)/27 sao")
                        .font(.kid(15, .bold))
                        .foregroundStyle(Theme.green)
                }
                HStack(spacing: 10) {
                    Text("4").foregroundStyle(Theme.ink)
                    Text("×").foregroundStyle(Theme.green)
                    Text("3").foregroundStyle(Theme.ink)
                    Text("=").foregroundStyle(Theme.green)
                    Text("?")
                        .foregroundStyle(Theme.ochre)
                        .frame(width: 64, height: 58)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.orangeSoft.opacity(0.5)))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.ochre, style: StrokeStyle(lineWidth: 2.5, dash: [7, 6])))
                }
                .font(.kid(46, .black))
                DotGroups(table: 4, times: 3, dot: 16)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 14).fill(.white))
            }
            .frame(maxWidth: .infinity)
        }
        .accessibilityHidden(true)
    }
}

private struct MenuLabel: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.kid(28, .black))
            Text(subtitle).font(.kid(15, .semibold)).opacity(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 22)
        .padding(.vertical, 16)
    }
}

private struct TogglePill: View {
    @Binding var isOn: Bool
    let title: String

    var body: some View {
        Button {
            isOn.toggle()
            SoundFX.shared.play(.tap)
        } label: {
            Text("\(title): \(isOn ? "Bật" : "Tắt")")
                .font(.kid(15, .bold))
                .foregroundStyle(isOn ? .white : Theme.ink)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(Capsule().fill(isOn ? Theme.green : Theme.cream))
                .overlay(Capsule().stroke(Theme.ink, lineWidth: 2))
        }
        .buttonStyle(PressScaleStyle())
    }
}
