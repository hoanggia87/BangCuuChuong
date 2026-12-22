#if DEBUG
import Foundation

/// Chỉ dùng khi quay video demo (bản debug, cờ -demoLog): ghi thời điểm mỗi âm thanh / câu đọc
/// vào Documents/demo-events.json để lúc dựng video chèn đúng tiếng vào đúng khoảnh khắc
/// (simulator không quay được âm thanh).
@MainActor
enum DemoLog {
    static let enabled = ProcessInfo.processInfo.arguments.contains("-demoLog")
    private static let start = Date()
    private static var events: [[String: Any]] = []

    static func begin() { mark("launch") }

    static func mark(_ event: String) {
        guard enabled else { return }
        events.append(["t": Date().timeIntervalSince(start), "e": event])
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("demo-events.json")
        if let data = try? JSONSerialization.data(withJSONObject: events) { try? data.write(to: url) }
    }
}
#endif
