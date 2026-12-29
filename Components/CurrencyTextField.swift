import SwiftUI

struct CurrencyTextField: View {
    let title: String
    @Binding var amount: Double
    @State private var text: String = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Text("Rp")
                .font(.body.weight(.semibold))
                .foregroundStyle(.secondary)

            TextField(title, text: $text)
                .keyboardType(.numberPad)
                .focused($isFocused)
                .font(.body.monospacedDigit())
                .onChange(of: text) { _, newValue in
                    let digits = newValue.filter(\.isNumber)
                    if let parsed = Double(digits) {
                        amount = parsed
                        let formatted = CurrencyFormatter.formatDigitsOnly(parsed)
                        if formatted != newValue {
                            text = formatted
                        }
                    } else {
                        amount = 0
                        if !newValue.isEmpty {
                            text = ""
                        }
                    }
                }
        }
        .onAppear {
            if amount > 0 {
                text = CurrencyFormatter.formatDigitsOnly(amount)
            }
        }
        .onChange(of: amount) { _, newValue in
            let expected = newValue > 0 ? CurrencyFormatter.formatDigitsOnly(newValue) : ""
            if text != expected {
                text = expected
            }
        }
    }
}
