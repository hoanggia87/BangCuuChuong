import SwiftUI

/// Màn chọn: "Tuần này / Mọi thời điểm" + thẻ Tổng 9 bảng + 9 thẻ bảng nhân (kèm kỷ lục của mình).
struct RankingHubView: View {
    @Environment(ChallengeStore.self) private var records
    @State private var weekly = true
    @State private var syncedAfterSignIn = false
    private var gameCenter: GameCenter { .shared }
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)

    var body: some View {
        ZStack {
            PlayfulBackground()
            ScrollView {
                VStack(spacing: 16) {
                    TitleText(text: "Ai nhanh nhất?", size: 32)
                    PillPicker(options: [(true, "Tuần này"), (false, "Mọi thời điểm")], selection: $weekly, columns: 2)

                    NavigationLink(value: Route.board(table: 0, weekly: weekly)) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Tổng 9 bảng").font(.kid(26, .black))
                            Text(totalLine).font(.kid(15, .semibold)).opacity(0.9)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 20).padding(.vertical, 16)
                    }
                    .buttonStyle(ChunkyButtonStyle(color: Theme.ink, edgeColor: .black))

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(ChallengeBook.tables, id: \.self) { n in
                            NavigationLink(value: Route.board(table: n, weekly: weekly)) {
                                VStack(spacing: 4) {
                                    HStack(spacing: 4) {
                                        Text("×").foregroundStyle(Theme.green)
                                        Text("\(n)").foregroundStyle(Theme.ink)
                                    }
                                    .font(.kid(32, .black))
                                    Text(time(n).map(RaceTime.format) ?? "Chưa thi")
                                        .font(.kid(14, .bold)).monospacedDigit()
                                        .foregroundStyle(time(n) == nil ? Theme.inkSoft : Theme.green)
                                        .lineLimit(1).minimumScaleFactor(0.7)
                                }
                                .padding(.vertical, 14)
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(ChunkyButtonStyle.plain)
                        }
                    }

                    Text("Chạm vào một bảng để xem xếp hạng và thi. Thời gian trên thẻ là kỷ lục của bạn\(weekly ? " trong tuần này" : "").")
                        .font(.kid(14, .semibold)).foregroundStyle(Theme.ink.opacity(0.75))
                        .multilineTextAlignment(.center)

                    if !gameCenter.isSignedIn && !RankingView.demo {
                        Panel(padding: 16) {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Đăng nhập Game Center để có tên trên bảng xếp hạng. Chưa đăng nhập vẫn thi được, kỷ lục lưu trên máy.")
                                    .font(.kid(15, .semibold)).foregroundStyle(Theme.ink)
                                Button { gameCenter.signIn() } label: {
                                    Text(gameCenter.status == .signingIn ? "Đang kết nối…" : "Đăng nhập Game Center")
                                        .font(.kid(18, .black)).padding(.vertical, 10).frame(maxWidth: .infinity)
                                }
                                .buttonStyle(ChunkyButtonStyle.primary)
                            }
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
        }
        .kidNavTitle("Thi đấu & xếp hạng")
        .onAppear { if !RankingView.demo { gameCenter.signIn() } }
        .onChange(of: gameCenter.status) { _, status in
            if status == .signedIn, !syncedAfterSignIn {
                syncedAfterSignIn = true
                Task { try? await gameCenter.submit(records.allSubmissions()) }
            }
        }
    }

    private func time(_ table: Int) -> Int? { weekly ? records.weekBest(table) : records.best(table) }

    private var totalLine: String {
        if let total = weekly ? records.weeklyTotal : records.total { return "Tổng của bạn: \(RaceTime.format(total))" }
        let done = ChallengeBook.tables.filter { time($0) != nil }.count
        return "Bạn đã thi \(done)/9 bảng\(weekly ? " tuần này" : ""). Đủ 9 bảng để vào bảng tổng!"
    }
}

/// Bảng xếp hạng của một bảng nhân (hoặc Tổng 9 bảng), tuần này hoặc mọi thời điểm.
struct RankingView: View {
    let selection: Int          // 0 = Tổng, 1…9 = bảng nhân
    let weekly: Bool
    @Environment(ChallengeStore.self) private var records
    @State private var board: RankBoard?
    @State private var loading = false
    @State private var errorText: String?
    @State private var challenge: ChallengeTarget?

    private struct ChallengeTarget: Identifiable { let table: Int; var id: Int { table } }
    private var gameCenter: GameCenter { .shared }

    init(table: Int, weekly: Bool) {
        self.selection = table
        self.weekly = weekly
    }

    private var leaderboardID: String {
        selection == 0 ? Leaderboards.total(weekly: weekly) : Leaderboards.table(selection, weekly: weekly)
    }

    static var demo: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-demoRanking")
        #else
        false
        #endif
    }
    private var demo: Bool { Self.demo }

    var body: some View {
        ZStack {
            PlayfulBackground()
            ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 16) {
                    Text(weekly ? "Tuần này" : "Mọi thời điểm")
                        .font(.kid(15, .black)).foregroundStyle(.white)
                        .padding(.horizontal, 16).padding(.vertical, 7)
                        .background(Capsule().fill(Theme.green))
                        .overlay(Capsule().stroke(Theme.greenDark, lineWidth: 2))
                    content
                    Color.clear.frame(height: 1).id("bottom")
                }
                .padding(20)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            #if DEBUG
            .onAppear {
                guard ProcessInfo.processInfo.arguments.contains("-autoScroll") else { return }
                Task {
                    try? await Task.sleep(for: .milliseconds(3000))
                    withAnimation(.easeInOut(duration: 2.5)) { proxy.scrollTo("bottom", anchor: .bottom) }
                }
            }
            #endif
            }
        }
        .safeAreaInset(edge: .bottom) { bottomBar }
        .kidNavTitle(selection == 0 ? "Tổng 9 bảng" : "Bảng \(selection)")
        .onAppear {
            if !demo { gameCenter.signIn() }
            #if DEBUG
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-challenge"), i + 1 < args.count, let n = Int(args[i + 1]) {
                challenge = ChallengeTarget(table: n)
            }
            #endif
        }
        .task(id: "\(leaderboardID)|\(gameCenter.isSignedIn)") { await reload() }
        .fullScreenCover(item: $challenge, onDismiss: { Task { await reload() } }) { target in
            ChallengeView(table: target.table)
        }
    }

    // MARK: - Nội dung

    @ViewBuilder
    private var content: some View {
        if !gameCenter.isSignedIn && !demo {
            signInPanel
        } else if loading && board == nil {
            ProgressView().padding(40)
        } else if let errorText {
            message(errorText)
        } else if let board, !board.rows.isEmpty {
            VStack(spacing: 10) {
                Podium(rows: Array(board.rows.prefix(3)))
                    .padding(.bottom, 6)
                ForEach(board.rows.dropFirst(3)) { RankRowView(row: $0) }
                if let local = board.local, !board.rows.contains(where: \.isLocal) {
                    Text("…").font(.kid(20, .black)).foregroundStyle(Theme.inkSoft)
                    RankRowView(row: local)
                }
                Text("\(board.playerCount) người chơi · Tên hiển thị là biệt danh Game Center, đổi trong Cài đặt → Game Center.")
                    .font(.kid(14, .semibold)).foregroundStyle(Theme.inkSoft)
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)
            }
        } else {
            message(weekly ? "Tuần này chưa có ai trên bảng này. Thi ngay để đứng đầu!" : "Chưa có ai trên bảng này. Hãy là người đầu tiên!")
        }
    }

    private var signInPanel: some View {
        Panel(padding: 22) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Đăng nhập Game Center").font(.kid(22, .black)).foregroundStyle(Theme.ink)
                Text("Bảng xếp hạng dùng Game Center của Apple, đăng nhập bằng Apple ID trên máy. Tên hiển thị là biệt danh Game Center.")
                    .font(.kid(16, .semibold)).foregroundStyle(Theme.inkSoft)
                if case .unavailable(let reason) = gameCenter.status {
                    Text(reason + " Có thể đăng nhập trong Cài đặt → Game Center.")
                        .font(.kid(15, .bold)).foregroundStyle(Theme.coral)
                }
                Button { gameCenter.signIn() } label: {
                    Text(gameCenter.status == .signingIn ? "Đang kết nối…" : "Đăng nhập")
                        .font(.kid(20, .black)).padding(.vertical, 12).frame(maxWidth: .infinity)
                }
                .buttonStyle(ChunkyButtonStyle.primary)
                Text("Chưa đăng nhập vẫn thi được, kỷ lục được lưu trên máy.")
                    .font(.kid(14, .semibold)).foregroundStyle(Theme.inkSoft)
            }
        }
    }

    private func message(_ text: String) -> some View {
        Panel(padding: 22) {
            Text(text).font(.kid(17, .bold)).foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center).frame(maxWidth: .infinity)
        }
    }

    private func reload() async {
        errorText = nil
        #if DEBUG
        if demo {
            board = GameCenter.demoBoard(seed: selection + (weekly ? 0 : 10))
            if selection == 0, var b = board {
                b.rows = b.rows.map { RankRow(id: $0.id, rank: $0.rank, name: $0.name, time: $0.time * 9, isLocal: $0.isLocal, player: nil) }
                b.local = b.rows.first(where: \.isLocal)
                board = b
            }
            return
        }
        #endif
        guard gameCenter.isSignedIn else { return }
        loading = true
        defer { loading = false }
        do {
            board = try await gameCenter.load(leaderboardID)
        } catch {
            board = nil
            errorText = "Chưa tải được bảng xếp hạng. Kiểm tra mạng rồi thử lại."
        }
    }

    // MARK: - Thanh dưới

    private var bottomBar: some View {
        VStack(spacing: 8) {
            Text(summary)
                .font(.kid(15, .bold)).foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            Button {
                SoundFX.shared.play(.tap)
                challenge = ChallengeTarget(table: targetTable)
            } label: {
                Text("Thi bảng \(targetTable)").font(.kid(24, .black)).padding(.vertical, 14).frame(maxWidth: .infinity)
            }
            .buttonStyle(ChunkyButtonStyle.primary)
        }
        .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 4)
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity)
        .background(Theme.sun.opacity(0.95))
    }

    /// Bảng sẽ thi khi bấm nút: bảng đang xem, hoặc (ở mục Tổng) bảng đầu tiên chưa có kỷ lục.
    private var targetTable: Int {
        if selection > 0 { return selection }
        return ChallengeBook.tables.first { records.best($0) == nil } ?? 1
    }

    private var summary: String {
        if selection == 0 {
            if let total = weekly ? records.weeklyTotal : records.total {
                return "Tổng 9 bảng của bạn: \(RaceTime.format(total))"
            }
            let done = weekly ? ChallengeBook.tables.filter { records.weekBest($0) != nil }.count : records.book.completedTables
            return "Bạn đã có kỷ lục \(done)/9 bảng\(weekly ? " trong tuần" : ""). Thi đủ 9 bảng để vào bảng tổng!"
        }
        var best = (weekly ? records.weekBest(selection) : records.best(selection)).map(RaceTime.format)
        #if DEBUG
        if demo, let local = board?.local { best = RaceTime.format(local.time) }   // khớp với dòng "(bạn)" của dữ liệu mẫu
        #endif
        return best.map { "Kỷ lục bảng \(selection) của bạn\(weekly ? " tuần này" : ""): \($0)" } ?? "Bạn chưa thi bảng \(selection)\(weekly ? " trong tuần này" : "")."
    }
}

// MARK: - Bục vinh quang

private struct Podium: View {
    let rows: [RankRow]

    var body: some View {
        HStack(alignment: .bottom, spacing: 10) {
            column(at: 1, height: 96, color: Color(hex: 0xC9D2DC))
            column(at: 0, height: 128, color: Theme.gold)
            column(at: 2, height: 76, color: Color(hex: 0xE08E45))
        }
    }

    @ViewBuilder
    private func column(at index: Int, height: CGFloat, color: Color) -> some View {
        if index < rows.count {
            let row = rows[index]
            VStack(spacing: 6) {
                Text(RaceTime.format(row.time)).font(.kid(15, .black)).monospacedDigit().foregroundStyle(Theme.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
                Avatar(row: row, size: index == 0 ? 78 : 64, ring: color)
                Text(row.name).font(.kid(15, .heavy)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.7)
                ZStack(alignment: .top) {
                    RoundedRectangle(cornerRadius: 16, style: .continuous).fill(color)
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.ink, lineWidth: 2.5))
                    Text("\(row.rank)").font(.kid(40, .black)).foregroundStyle(.white)
                        .shadow(color: Theme.ink.opacity(0.35), radius: 0, x: 0, y: 3)
                        .padding(.top, 8)
                }
                .frame(height: height)
            }
            .frame(maxWidth: .infinity)
        } else {
            Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
        }
    }
}

private struct RankRowView: View {
    let row: RankRow

    var body: some View {
        HStack(spacing: 12) {
            Text("\(row.rank)").font(.kid(20, .black)).monospacedDigit().foregroundStyle(Theme.ink)
                .frame(minWidth: 34)
            Avatar(row: row, size: 44, ring: row.isLocal ? Theme.gold : Theme.ink.opacity(0.2))
            Text(row.isLocal ? "\(row.name) (bạn)" : row.name)
                .font(.kid(18, .heavy)).foregroundStyle(Theme.ink).lineLimit(1)
            Spacer(minLength: 6)
            Text(RaceTime.format(row.time)).font(.kid(17, .black)).monospacedDigit().foregroundStyle(Theme.ink)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(row.isLocal ? Color(hex: 0xFCE7A6) : .white))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .stroke(row.isLocal ? Theme.gold : Theme.ink.opacity(0.15), lineWidth: row.isLocal ? 3 : 1.5))
    }
}

/// Ảnh đại diện Game Center, hoặc chữ cái đầu nếu không có ảnh.
private struct Avatar: View {
    let row: RankRow
    let size: CGFloat
    let ring: Color
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Circle().fill(Theme.cream)
                Text(String(row.name.prefix(1)).uppercased())
                    .font(.kid(size * 0.42, .black)).foregroundStyle(Theme.green)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().stroke(ring, lineWidth: size > 60 ? 4 : 3))
        .task(id: row.id) {
            if let player = row.player { image = await GameCenter.shared.photo(for: player) }
        }
    }
}
