import SwiftUI

/// An editable number of minutes.
struct MinutesField: View {
    let title: String
    let value: Int
    let range: ClosedRange<Int>
    let onChange: (Int) -> Void

    @State private var text = ""
    @FocusState private var isEditing: Bool

    var body: some View {
        TextField(title, text: $text)
            .labelsHidden()
            .textFieldStyle(.plain)
            .multilineTextAlignment(.center)
            .monospacedDigit()
            .frame(width: 44, height: 26)
            .background(Color.control, in: RoundedRectangle(cornerRadius: 7))
            .overlay {
                if isEditing { RoundedRectangle(cornerRadius: 7).strokeBorder(Color.tomato, lineWidth: 1.5) }
            }
            .focused($isEditing)
            .onAppear { text = String(value) }
            // Applied while typing, so clicking a button never uses an outdated number.
            .onChange(of: text) {
                guard let typed = Int(text) else { return }
                onChange(min(max(typed, range.lowerBound), range.upperBound))
                if !range.contains(typed) { text = String(min(max(typed, range.lowerBound), range.upperBound)) }
            }
            .onChange(of: value) {
                if Int(text) != value { text = String(value) }
            }
            .onChange(of: isEditing) {
                if !isEditing { text = String(value) }
            }
    }
}
