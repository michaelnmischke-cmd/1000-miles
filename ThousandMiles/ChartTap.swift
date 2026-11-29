import SwiftUI
import Charts

extension View {
    /// Lets people tap a bar in a date-based bar chart to pick it. Tapping the picked bar again,
    /// or tapping where there's no bar, clears the pick.
    ///
    /// - Parameters:
    ///   - selection: The start date of the picked bar, or nil when nothing is picked.
    ///   - snap: Turns the tapped date into the start date of the bar under the finger, or nil if there's none.
    func chartTapSelection(_ selection: Binding<Date?>, snap: @escaping (Date) -> Date?) -> some View {
        chartOverlay { proxy in
            GeometryReader { geometry in
                Rectangle()
                    .fill(.clear)
                    .contentShape(Rectangle())
                    .onTapGesture { location in
                        guard let plotFrame = proxy.plotFrame else { return }
                        let x = location.x - geometry[plotFrame].origin.x
                        let tapped = proxy.value(atX: x, as: Date.self).flatMap(snap)
                        withAnimation(.snappy(duration: 0.2)) {
                            selection.wrappedValue = (tapped == selection.wrappedValue) ? nil : tapped
                        }
                    }
            }
        }
        .sensoryFeedback(.selection, trigger: selection.wrappedValue)
    }
}

/// The little sign that floats above a tapped bar: "Nov 14" over "3.2 mi".
struct ChartCallout: View {
    let title: String
    let value: String

    var body: some View {
        VStack(spacing: 1) {
            Text(title.uppercased())
                .font(.system(size: 9, weight: .bold))
                .tracking(1)
                .foregroundStyle(Theme.inkMuted)
            Text(value)
                .font(Theme.display(20, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .stroke(Theme.track, lineWidth: 1)
        }
        .fixedSize()
    }
}

/// The start of the bar (day, week or month) that holds `date`, if that bar is in `starts`.
func barStart(for date: Date, in starts: [Date], unit: Calendar.Component, calendar: Calendar = .current) -> Date? {
    starts.first { calendar.isDate($0, equalTo: date, toGranularity: unit) }
}
