@preconcurrency import GameKit
import Observation
import UIKit

/// Một dòng trên bảng xếp hạng.
struct RankRow: Identifiable {
    let id: String
    let rank: Int
    let name: String
    let time: Int
    let isLocal: Bool
    let player: GKPlayer?
}

struct RankBoard {
    var rows: [RankRow]
    var local: RankRow?
    var playerCount: Int
}

/// Đăng nhập Game Center, gửi điểm và tải bảng xếp hạng.
@MainActor @Observable
final class GameCenter {
    static let shared = GameCenter()

    enum Status: Equatable {
        case idle, signingIn, signedIn
        case unavailable(String)
    }

    private(set) var status: Status = .idle
    private(set) var playerName = ""
    @ObservationIgnored private var photoCache: [String: UIImage] = [:]
    @ObservationIgnored private var handlerInstalled = false

    private init() {}

    var isSignedIn: Bool { status == .signedIn }

    /// Gọi khi người dùng mở phần thi đấu / xếp hạng (không hỏi đăng nhập ngay lúc mở app).
    func signIn() {
        if GKLocalPlayer.local.isAuthenticated {
            markSignedIn()
            return
        }
        status = .signingIn
        guard !handlerInstalled else { return }
        handlerInstalled = true
        GKLocalPlayer.local.authenticateHandler = { viewController, error in
            Task { @MainActor in
                let gc = GameCenter.shared
                if let viewController {
                    gc.present(viewController)
                } else if GKLocalPlayer.local.isAuthenticated {
                    gc.markSignedIn()
                } else {
                    gc.status = .unavailable(error.map(Self.describe) ?? "Chưa đăng nhập Game Center.")
                }
            }
        }
    }

    private func markSignedIn() {
        status = .signedIn
        playerName = GKLocalPlayer.local.displayName
        GKAccessPoint.shared.isActive = false
    }

    func submit(_ entries: [(id: String, score: Int)]) async throws {
        guard isSignedIn else { return }
        for entry in entries {
            try await GKLeaderboard.submitScore(entry.score, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [entry.id])
        }
    }

    func load(_ id: String, top: Int = 50) async throws -> RankBoard {
        guard let board = try await GKLeaderboard.loadLeaderboards(IDs: [id]).first else {
            throw NSError(domain: "GameCenter", code: 1, userInfo: [NSLocalizedDescriptionKey: "Chưa có bảng xếp hạng này."])
        }
        let (localEntry, entries, total) = try await board.loadEntries(for: .global, timeScope: .allTime,
                                                                       range: NSRange(location: 1, length: top))
        let localID = GKLocalPlayer.local.gamePlayerID
        let rows = entries.map { row(from: $0, localID: localID) }
        return RankBoard(rows: rows, local: localEntry.map { row(from: $0, localID: localID) }, playerCount: total)
    }

    private func row(from entry: GKLeaderboard.Entry, localID: String) -> RankRow {
        RankRow(id: entry.player.gamePlayerID, rank: entry.rank, name: entry.player.displayName,
                time: entry.score, isLocal: entry.player.gamePlayerID == localID, player: entry.player)
    }

    func photo(for player: GKPlayer) async -> UIImage? {
        if let cached = photoCache[player.gamePlayerID] { return cached }
        let image = try? await player.loadPhoto(for: .small)
        if let image { photoCache[player.gamePlayerID] = image }
        return image
    }

    private func present(_ viewController: UIViewController) {
        let root = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)?.rootViewController
        var top = root
        while let presented = top?.presentedViewController { top = presented }
        top?.present(viewController, animated: true)
    }

    private static func describe(_ error: Error) -> String {
        let code = (error as NSError).code
        if code == GKError.Code.cancelled.rawValue { return "Bạn đã huỷ đăng nhập Game Center." }
        if code == GKError.Code.notAuthenticated.rawValue { return "Chưa đăng nhập Game Center." }
        return "Không kết nối được Game Center. Kiểm tra mạng rồi thử lại."
    }

    #if DEBUG
    /// Chỉ để xem giao diện khi không có Game Center (simulator): dữ liệu mẫu.
    static func demoBoard(seed: Int) -> RankBoard {
        let names = ["Minh Khang", "Bảo Anh", "Gia Huy", "Ngọc Hân", "Đức Minh", "Khánh Linh", "Tuấn Kiệt", "Phương Vy", "Hoàng Nam", "Thảo My"]
        let rows = names.enumerated().map { i, name in
            RankRow(id: "\(i)", rank: i + 1, name: name, time: 1180 + seed * 37 + i * 143 + i * i * 11, isLocal: i == 4, player: nil)
        }
        return RankBoard(rows: rows, local: rows[4], playerCount: 128)
    }
    #endif
}
