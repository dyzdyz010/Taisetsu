import SwiftUI
import TaisetsuCore

struct AnniversaryHeroCard: View {
    @Environment(\.locale) private var locale
    let presentation: AnniversaryPresentation

    var body: some View {
        let accent = CategoryStyle.color(for: presentation.record.category?.colorToken ?? "blue")
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(
                    presentation.record.category?.name
                        ?? AppLocalization.string("Nearest Important Day", locale: locale),
                    systemImage: presentation.record.category?.symbolName ?? "calendar"
                )
                .font(.subheadline.weight(.semibold))
                Spacer()
                if presentation.record.isPinned {
                    Image(systemName: "pin.fill")
                        .accessibilityLabel("Pinned")
                }
            }
            Text(presentation.record.title)
                .font(.title2.weight(.bold))
                .lineLimit(2)
            Text(
                AnniversaryFormatters.relative(
                    presentation.occurrence,
                    mode: presentation.record.displayMode,
                    locale: locale
                )
            )
            .font(.system(.largeTitle, design: .rounded, weight: .bold))
            .minimumScaleFactor(0.65)
            if let next = presentation.occurrence.next {
                Text(AnniversaryFormatters.date(next, isAllDay: presentation.record.isAllDay))
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
        .foregroundStyle(.white)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [accent, accent.opacity(0.68)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}

/// Compact spotlight row used in regular-width split layouts so the sidebar does not duplicate
/// the full-bleed hero header already displayed in the adjacent detail column.
struct AnniversaryCompactHighlightRow: View {
    @Environment(\.locale) private var locale
    let presentation: AnniversaryPresentation
    let isSelected: Bool

    var body: some View {
        let accent = CategoryStyle.color(for: presentation.record.category?.colorToken ?? "blue")
        let progress = AnniversaryInsights.cycleProgress(for: presentation.occurrence)

        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(accent)
                .frame(width: 4)
                .padding(.vertical, 2)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: presentation.record.category?.symbolName ?? "calendar")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(accent)
                    Text(
                        presentation.record.category?.name
                            ?? AppLocalization.string("Nearest Important Day", locale: locale)
                    )
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    Spacer()
                    if let progress {
                        Text(progress, format: .percent.precision(.fractionLength(0)))
                            .font(.caption2.monospacedDigit().weight(.semibold))
                            .foregroundStyle(accent)
                    }
                    if presentation.record.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .accessibilityLabel("Pinned")
                    }
                }
                Text(presentation.record.title)
                    .font(.headline)
                    .lineLimit(1)
                HStack(alignment: .firstTextBaseline) {
                    Text(
                        AnniversaryFormatters.relative(
                            presentation.occurrence,
                            mode: presentation.record.displayMode,
                            locale: locale
                        )
                    )
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(accent)
                    Spacer()
                    if let next = presentation.occurrence.next {
                        Text(next, format: .dateTime.month().day())
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                if let progress {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(accent.opacity(0.16))
                            Capsule()
                                .fill(accent)
                                .frame(width: max(6, geo.size.width * progress))
                        }
                    }
                    .frame(height: 4)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(accent.opacity(isSelected ? 0.14 : 0.08))
        )
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(accent.opacity(0.65), lineWidth: 1.5)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
