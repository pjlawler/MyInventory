import SwiftUI

struct TagChipView: View {
    let name: String
    let color: TagColor
    var isSelected: Bool = false

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color.swiftUIColor)
                .frame(width: 10, height: 10)
            Text(name)
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule(style: .continuous)
                .fill(isSelected
                    ? color.swiftUIColor.opacity(0.18)
                    : chipBackground)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(
                    isSelected ? color.swiftUIColor.opacity(0.6) : Color.clear,
                    lineWidth: 1
                )
        )
    }

    private var chipBackground: Color {
#if canImport(UIKit)
        Color(uiColor: .secondarySystemBackground)
#else
        Color.secondary.opacity(0.15)
#endif
    }
}
