import SwiftUI

struct WorkBalanceBottomActionBar: View {
    private let title: Text
    private let systemImage: String
    private let isDisabled: Bool
    private let action: () -> Void

    init(
        title: LocalizedStringKey,
        systemImage: String,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = Text(title)
        self.systemImage = systemImage
        self.isDisabled = isDisabled
        self.action = action
    }

    init(
        title: String,
        systemImage: String,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = Text(title)
        self.systemImage = systemImage
        self.isDisabled = isDisabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Label {
                title
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(.center)
            } icon: {
                Image(systemName: systemImage)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
        }
        .buttonStyle(.borderedProminent)
        .disabled(isDisabled)
        .padding(.horizontal, 32)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .background(.bar)
    }
}
