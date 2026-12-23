import StoreKit
import SwiftUI

/// Ủng hộ tác giả (tự nguyện). Trước khi trả tiền có một câu hỏi dành cho người lớn để trẻ không bấm nhầm.
struct SupportView: View {
    @State private var jar = TipJar.shared
    @State private var pending: Product?
    #if DEBUG
    private let demo = ProcessInfo.processInfo.arguments.contains("-demoTips")
    #else
    private let demo = false
    #endif

    var body: some View {
        ZStack {
            PlayfulBackground()
            ScrollView {
                VStack(spacing: 16) {
                    Panel(padding: 20) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Gửi ba mẹ").font(.kid(24, .black)).foregroundStyle(Theme.ink)
                            Text("Cửu Chương Vui miễn phí và không có quảng cáo. Nếu app giúp ích cho con, ba mẹ có thể ủng hộ một khoản nhỏ để tác giả có thêm động lực làm thêm nhiều app học tập hữu ích.")
                                .font(.kid(17, .semibold)).foregroundStyle(Theme.ink)
                            Text("Ủng hộ là tự nguyện và không mở khoá thêm gì: mọi tính năng vẫn miễn phí.")
                                .font(.kid(15, .semibold)).foregroundStyle(Theme.inkSoft)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if jar.thanks > 0 || jar.tipCount > 0 { thankYou }

                    if jar.isLoading && !demo {
                        ProgressView().padding(30)
                    } else if jar.loadFailed && !demo {
                        VStack(spacing: 12) {
                            Text("Chưa tải được các gói ủng hộ. Ba mẹ kiểm tra kết nối mạng rồi thử lại nhé.")
                                .font(.kid(16, .semibold)).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
                            Button("Thử lại") { Task { await jar.load() } }
                                .font(.kid(17, .bold))
                                .buttonStyle(ChunkyButtonStyle.plain)
                        }
                        .padding(.vertical, 8)
                    } else {
                        ForEach(Array(jar.products.enumerated()), id: \.element.id) { index, product in
                            tipButton(product.displayName, product.displayPrice, busy: jar.purchasingID == product.id, index: index) {
                                pending = product
                            }
                        }
                        #if DEBUG
                        if jar.products.isEmpty, ProcessInfo.processInfo.arguments.contains("-demoTips") {
                            // Chỉ để chụp màn hình khi không kết nối App Store
                            ForEach(Array(Self.demoTips.enumerated()), id: \.offset) { index, tip in
                                tipButton(tip.0, tip.1, busy: false, index: index) {}
                            }
                        }
                        #endif
                    }

                    Text("Thanh toán qua App Store bằng tài khoản Apple của ba mẹ.")
                        .font(.kid(13, .semibold)).foregroundStyle(Theme.inkSoft)
                        .multilineTextAlignment(.center)
                }
                .padding(20)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            ConfettiView(trigger: jar.thanks).ignoresSafeArea().allowsHitTesting(false)
        }
        .kidNavTitle("Ủng hộ tác giả")
        .task { await jar.load() }
        .sheet(item: $pending) { product in
            GrownUpCheck {
                pending = nil
                Task { await jar.buy(product) }
            } onCancel: {
                pending = nil
            }
            .presentationDetents([.medium, .large])
        }
        .onChange(of: jar.thanks) { _, _ in SoundFX.shared.play(.fanfare) }
    }

    private var thankYou: some View {
        Panel(padding: 18) {
            VStack(spacing: 6) {
                Text("Cảm ơn ba mẹ rất nhiều!").font(.kid(22, .black)).foregroundStyle(Theme.green)
                Text(jar.tipCount > 1 ? "Ba mẹ đã ủng hộ \(jar.tipCount) lần. Tác giả sẽ cố gắng làm thêm nhiều app hay." :
                        "Sự ủng hộ của ba mẹ giúp tác giả làm thêm nhiều app hay.")
                    .font(.kid(16, .semibold)).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
        .transition(.scale.combined(with: .opacity))
    }

    #if DEBUG
    static let demoTips = [("Ủng hộ: ly trà đá", "22.000 ₫"), ("Ủng hộ: ly cà phê", "49.000 ₫"), ("Ủng hộ: bữa trưa", "99.000 ₫")]
    #endif

    private func tipButton(_ name: String, _ price: String, busy: Bool, index: Int, action: @escaping () -> Void) -> some View {
        let styles = [ChunkyButtonStyle.primary, .accent, ChunkyButtonStyle(color: Theme.ink, edgeColor: .black)]
        return Button {
            SoundFX.shared.play(.tap)
            action()
        } label: {
            HStack {
                Text(name).font(.kid(21, .black))
                Spacer()
                if busy {
                    ProgressView().tint(.white)
                } else {
                    Text(price).font(.kid(20, .heavy))
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 18)
        }
        .buttonStyle(styles[min(index, 2)])
        .disabled(jar.purchasingID != nil)
    }
}

extension Product: @retroactive Identifiable {}

/// Câu hỏi dành cho người lớn: gõ lại một số được viết bằng chữ (4 chữ số).
struct GrownUpCheck: View {
    let onPass: () -> Void
    let onCancel: () -> Void
    @State private var target = GrownUpCheck.randomNumber()
    @State private var input = ""
    @State private var wrong = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 16) {
            Text("Dành cho người lớn").font(.kid(24, .black)).foregroundStyle(Theme.ink)
            Text("Để tiếp tục, hãy nhập số sau bằng chữ số:").font(.kid(16, .semibold)).foregroundStyle(Theme.inkSoft)
            Text(Self.words(target)).font(.kid(22, .heavy)).foregroundStyle(Theme.green).multilineTextAlignment(.center)
            TextField("", text: $input)
                .keyboardType(.numberPad)
                .font(.kid(30, .black))
                .multilineTextAlignment(.center)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 14).fill(.white))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(wrong ? Theme.coral : Theme.ink, lineWidth: 2))
                .focused($focused)
                .frame(maxWidth: 260)
            if wrong {
                Text("Chưa đúng, thử lại nhé.").font(.kid(15, .bold)).foregroundStyle(Theme.coral)
            }
            HStack(spacing: 12) {
                Button("Huỷ", action: onCancel)
                    .font(.kid(18, .bold)).buttonStyle(ChunkyButtonStyle.plain)
                Button("Tiếp tục") {
                    if Int(input) == target {
                        onPass()
                    } else {
                        wrong = true
                        input = ""
                        target = Self.randomNumber()
                    }
                }
                .font(.kid(18, .bold)).buttonStyle(ChunkyButtonStyle.primary)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.cream)
        .onAppear { focused = true }
    }

    /// Số 4 chữ số, các chữ số đều khác 0 và hàng chục từ 2 trở lên (để cách đọc không có "linh", "mười").
    static func randomNumber() -> Int {
        (1...9).randomElement()! * 1000 + (1...9).randomElement()! * 100 + (2...9).randomElement()! * 10 + (1...9).randomElement()!
    }

    static func words(_ n: Int) -> String {
        let u = ["không", "một", "hai", "ba", "bốn", "năm", "sáu", "bảy", "tám", "chín"]
        let a = n / 1000, b = n / 100 % 10, c = n / 10 % 10, d = n % 10
        let last = d == 1 ? "mốt" : d == 5 ? "lăm" : d == 4 ? "tư" : u[d]
        return "\(u[a]) nghìn \(u[b]) trăm \(u[c]) mươi \(last)"
    }
}
