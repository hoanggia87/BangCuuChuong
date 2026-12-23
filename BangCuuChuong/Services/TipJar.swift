import Foundation
import Observation
import StoreKit

/// "Ủng hộ tác giả": 3 gói mua hàng trong ứng dụng loại tiêu hao. Không mở khoá gì, app vẫn miễn phí trọn vẹn.
@MainActor @Observable
final class TipJar {
    static let shared = TipJar()
    static let productIDs = [
        "vn.hoanggia.bangcuuchuong.tip.small",
        "vn.hoanggia.bangcuuchuong.tip.medium",
        "vn.hoanggia.bangcuuchuong.tip.large",
    ]
    private static let countKey = "tipCount"

    private(set) var products: [Product] = []
    private(set) var isLoading = false
    private(set) var loadFailed = false
    private(set) var purchasingID: String?
    /// Tăng mỗi lần ủng hộ thành công (để bắn pháo giấy, hiện lời cảm ơn).
    private(set) var thanks = 0
    private(set) var tipCount = UserDefaults.standard.integer(forKey: TipJar.countKey)

    @ObservationIgnored private var listener: Task<Void, Never>?

    /// Gọi khi mở app: nhận các giao dịch bị gián đoạn hoặc cần phụ huynh duyệt (Ask to Buy).
    func start() {
        guard listener == nil else { return }
        listener = Task { [weak self] in
            for await result in Transaction.updates { await self?.handle(result) }
        }
        Task { [weak self] in
            for await result in Transaction.unfinished { await self?.handle(result) }
        }
    }

    func load() async {
        guard products.isEmpty, !isLoading else { return }
        isLoading = true
        loadFailed = false
        let loaded = (try? await Product.products(for: Self.productIDs)) ?? []
        products = loaded.sorted { $0.price < $1.price }
        loadFailed = products.isEmpty
        isLoading = false
    }

    func buy(_ product: Product) async {
        guard purchasingID == nil else { return }
        purchasingID = product.id
        defer { purchasingID = nil }
        if case .success(let verification) = try? await product.purchase() {
            await handle(verification)
        }
    }

    private func handle(_ result: VerificationResult<Transaction>) async {
        guard case .verified(let transaction) = result else { return }
        if Self.productIDs.contains(transaction.productID), transaction.revocationDate == nil {
            tipCount += 1
            UserDefaults.standard.set(tipCount, forKey: Self.countKey)
            thanks += 1
        }
        await transaction.finish()
    }
}
