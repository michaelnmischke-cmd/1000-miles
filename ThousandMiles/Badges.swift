import SwiftUI

// MARK: - Model

/// Something you earn this year: a mileage milestone, a streak, or a big day.
struct Badge: Identifiable, Hashable {
    enum Kind: Hashable { case milestone, streak, bigDay }

    let id: String
    let kind: Kind
    let title: String
    let detail: String
    let symbol: String
    /// When it was earned, or nil while it's still locked.
    let earnedOn: Date?
    /// 0 to 1 toward earning it.
    let progress: Double
    /// Shown under a locked badge, like "62 of 100 mi".
    let progressText: String
    /// For milestones: the miles it stands for.
    var miles: Double = 0
    var isSummit = false

    var isEarned: Bool { earnedOn != nil }
}

extension TrailInsights {
    static let milestoneMiles: [Double] = [100, 250, 500, 750, 1000]
    static let streakLengths = [3, 7, 14, 30, 60, 100]
    static let bigDayMiles: [Double] = [5, 10, 13.1]

    var badges: [Badge] { milestoneBadges + streakBadges + bigDayBadges }

    var milestoneBadges: [Badge] {
        let symbols = ["figure.walk", "shoeprints.fill", "mountain.2.fill", "binoculars.fill", "flag.checkered", "trophy.fill"]
        let marks = Array(Set(Self.milestoneMiles + [goal])).sorted()
        return marks.enumerated().map { index, miles in
            let summit = abs(miles - goal) < 0.5
            return Badge(
                id: "miles-\(Int(miles))",
                kind: .milestone,
                title: summit ? "Summit" : "\(miles.wholeText) miles",
                detail: summit
                    ? "Reached your \(goal.wholeText) mile goal"
                    : "Walked \(miles.wholeText) miles this year",
                symbol: summit ? "flag.checkered" : symbols[min(index, symbols.count - 1)],
                earnedOn: dateReached(miles),
                progress: min(total / miles, 1),
                progressText: "\(min(total, miles).wholeText) of \(miles.wholeText) mi",
                miles: miles,
                isSummit: summit
            )
        }
    }

    var streakBadges: [Badge] {
        let best = bestStreak
        return Self.streakLengths.map { length in
            Badge(
                id: "streak-\(length)",
                kind: .streak,
                title: "\(length)-day streak",
                detail: "Hit your \(dailyTarget.milesText) mi target \(length) days in a row",
                symbol: length >= 30 ? "flame.circle.fill" : "flame.fill",
                earnedOn: dayStreakReached(length),
                progress: min(Double(best) / Double(length), 1),
                progressText: "Best so far: \(best) \(best == 1 ? "day" : "days")",
                miles: Double(length)
            )
        }
    }

    var bigDayBadges: [Badge] {
        let best = bestDay?.miles ?? 0
        return Self.bigDayMiles.map { miles in
            let isHalf = miles > 13
            return Badge(
                id: "day-\(miles)",
                kind: .bigDay,
                title: isHalf ? "Half marathon day" : "\(miles.wholeText)-mile day",
                detail: isHalf ? "Walked or ran 13.1 miles in one day" : "Walked or ran \(miles.wholeText) miles in one day",
                symbol: isHalf ? "rosette" : (miles >= 10 ? "bolt.circle.fill" : "bolt.fill"),
                earnedOn: firstDay(atLeast: miles),
                progress: min(best / miles, 1),
                progressText: "Best day: \(best.milesText) mi"
            )
        }
    }
}

/// Remembers which badges have already been celebrated this year,
/// so each celebration shows once.
enum CelebrationLedger {
    /// Returns the badge to celebrate now, if any, and marks every earned badge as seen.
    /// The first time it runs in a year it celebrates only your highest milestone so far,
    /// instead of every badge at once.
    static func badgeToCelebrate(from badges: [Badge], year: Int, defaults: UserDefaults = .standard) -> Badge? {
        let key = "celebratedBadges.\(year)"
        let earned = badges.filter(\.isEarned)
        guard !earned.isEmpty else { return nil }
        let earnedIDs = Set(earned.map(\.id))

        guard let saved = defaults.stringArray(forKey: key) else {
            defaults.set(Array(earnedIDs), forKey: key)
            return earned.filter { $0.kind == .milestone }.last
        }

        let fresh = earned.filter { !saved.contains($0.id) }
        guard !fresh.isEmpty else { return nil }
        defaults.set(Array(Set(saved).union(earnedIDs)), forKey: key)
        return fresh.filter { $0.kind == .milestone }.last
            ?? fresh.filter { $0.kind == .streak }.last
            ?? fresh.last
    }
}

// MARK: - Badge patch

/// A round trail patch. Locked badges are dashed with a lock.
struct BadgePatch: View {
    let badge: Badge
    var size: CGFloat = 60

    private var fill: Color {
        switch badge.kind {
        case .milestone: return badge.isSummit ? Theme.trail : Theme.signWood
        case .streak: return Theme.trail
        case .bigDay: return Theme.forest
        }
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(badge.isEarned ? fill : Theme.track)
            Circle()
                .strokeBorder(
                    badge.isEarned ? Theme.signText : Theme.path,
                    style: StrokeStyle(lineWidth: max(size / 30, 1.5), dash: badge.isEarned ? [] : [3, 3])
                )
                .padding(size * 0.07)
            Image(systemName: badge.isEarned ? badge.symbol : "lock.fill")
                .font(.system(size: size * (badge.isEarned ? 0.36 : 0.28), weight: .bold))
                .foregroundStyle(badge.isEarned ? (badge.kind == .milestone && !badge.isSummit ? Theme.blaze : Theme.signText) : Theme.inkMuted)
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel(badge.title)
        .accessibilityValue(badge.isEarned ? "Earned" : "Locked, \(badge.progressText)")
    }
}

// MARK: - Progress screen section

struct BadgesSection: View {
    let insights: TrailInsights
    @State private var replaying: Badge?

    /// Newest earned badges first, then the two closest to unlocking.
    private var highlighted: [Badge] {
        let all = insights.badges
        let earned = all.filter(\.isEarned).sorted { ($0.earnedOn ?? .distantPast) > ($1.earnedOn ?? .distantPast) }
        let next = all.filter { !$0.isEarned }.sorted { $0.progress > $1.progress }.prefix(2)
        return Array(earned.prefix(6)) + next
    }

    var body: some View {
        let streak = insights.currentStreak
        let earnedCount = insights.badges.filter(\.isEarned).count
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Eyebrow("Badges & streaks")
                Spacer()
                NavigationLink {
                    BadgesScreen(insights: insights)
                } label: {
                    Text("See all")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.trail)
                }
            }

            HStack {
                stat(value: "\(streak)", label: "day streak", icon: "flame.fill", color: streak > 0 ? Theme.trail : Theme.inkMuted)
                stat(value: "\(insights.bestStreak)", label: "best streak", icon: "crown.fill", color: Theme.inkMuted)
                stat(value: "\(earnedCount)/\(insights.badges.count)", label: "badges", icon: "seal.fill", color: Theme.forest)
            }

            if streak > 0 && !insights.hitTargetToday {
                Label("Walk \(insights.leftToday.milesText) more mi today to keep your streak going.", systemImage: "flame")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.trail)
            } else if streak == 0 && !insights.hitTargetToday {
                Label("Walk \(insights.leftToday.milesText) more mi today to start a streak.", systemImage: "flame")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkMuted)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(highlighted) { badge in
                        Button {
                            if badge.isEarned { replaying = badge }
                        } label: {
                            VStack(spacing: 6) {
                                BadgePatch(badge: badge, size: 56)
                                Text(badge.title)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(badge.isEarned ? Theme.ink : Theme.inkMuted)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                                    .frame(width: 68)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .card()
        .fullScreenCover(item: $replaying) { badge in
            CelebrationView(badge: badge, insights: insights)
        }
    }

    private func stat(value: String, label: String, icon: String, color: Color) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(color)
                Text(value)
                    .font(Theme.display(28, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
            }
            Text(label.uppercased())
                .font(.system(size: 9, weight: .bold))
                .tracking(1)
                .foregroundStyle(Theme.inkMuted)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - All badges

struct BadgesScreen: View {
    let insights: TrailInsights
    @State private var replaying: Badge?

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 12, alignment: .top)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                group("Milestones", insights.milestoneBadges)
                group("Streaks", insights.streakBadges,
                      footer: "A streak counts days you walk at least \(insights.dailyTarget.milesText) mi, the daily pace for your goal.")
                group("Big days", insights.bigDayBadges)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background {
            ZStack {
                Theme.paper
                TopoBackground()
            }
            .ignoresSafeArea()
        }
        .navigationTitle("Badges")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .fullScreenCover(item: $replaying) { badge in
            CelebrationView(badge: badge, insights: insights)
        }
    }

    private func group(_ title: String, _ badges: [Badge], footer: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Eyebrow(title)
            LazyVGrid(columns: columns, spacing: 18) {
                ForEach(badges) { badge in
                    Button {
                        if badge.isEarned { replaying = badge }
                    } label: {
                        VStack(spacing: 6) {
                            BadgePatch(badge: badge, size: 64)
                            Text(badge.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.ink)
                                .multilineTextAlignment(.center)
                            Text(badge.earnedOn.map { "Earned \($0.formatted(.dateTime.month(.abbreviated).day()))" } ?? badge.progressText)
                                .font(.caption2)
                                .foregroundStyle(Theme.inkMuted)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
            }
            if let footer {
                Text(footer)
                    .font(.caption)
                    .foregroundStyle(Theme.inkMuted)
            }
        }
        .card()
    }
}

// MARK: - Celebration

/// Shows a full-screen celebration the first time a new badge is earned.
struct CelebratesNewBadges: ViewModifier {
    let insights: TrailInsights
    @State private var celebrating: Badge?

    func body(content: Content) -> some View {
        content
            .onChange(of: insights.total, initial: true) { _, _ in check() }
            .onChange(of: insights.goal) { _, _ in check() }
            .fullScreenCover(item: $celebrating) { badge in
                CelebrationView(badge: badge, insights: insights)
            }
    }

    private func check() {
        guard insights.total > 0, celebrating == nil else { return }
        celebrating = CelebrationLedger.badgeToCelebrate(from: insights.badges, year: insights.year)
    }
}

extension View {
    func celebratesNewBadges(_ insights: TrailInsights) -> some View {
        modifier(CelebratesNewBadges(insights: insights))
    }
}

struct CelebrationView: View {
    let badge: Badge
    let insights: TrailInsights

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    static let songURL = URL(string: "https://www.youtube.com/watch?v=tbNlMtqrYS0")!

    private var headline: String {
        switch badge.kind {
        case .milestone: return badge.isSummit ? "SUMMIT!" : "MILE \(badge.miles.wholeText)"
        case .streak: return badge.title.uppercased()
        case .bigDay: return badge.title.uppercased()
        }
    }

    private var message: String {
        switch badge.kind {
        case .milestone:
            if badge.isSummit {
                return "You reached your \(insights.goal.wholeText) mile goal for \(String(insights.year)). Everything from here is bonus miles."
            }
            let left = max(insights.goal - badge.miles, 0)
            return "You've walked \(badge.miles.wholeText) miles in \(String(insights.year)). \(left.wholeText) to go to the summit."
        case .streak:
            return "You hit your \(insights.dailyTarget.milesText) mile target \(Int(badge.miles)) days in a row. Keep it going."
        case .bigDay:
            return "\(badge.detail). That's a big day on the trail."
        }
    }

    private var shareText: String {
        switch badge.kind {
        case .milestone:
            return badge.isSummit
                ? "I reached my \(insights.goal.wholeText) mile goal on 1000 Miles!"
                : "I just passed \(badge.miles.wholeText) miles this year on 1000 Miles."
        case .streak, .bigDay:
            return "New badge on 1000 Miles: \(badge.title)."
        }
    }

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            TopoBackground().ignoresSafeArea()
            if !reduceMotion { ConfettiView() }

            VStack(spacing: 18) {
                Spacer()
                BadgePatch(badge: badge, size: 150)
                    .scaleEffect(appeared ? 1 : 0.4)
                    .rotationEffect(.degrees(appeared ? 0 : -20))
                Eyebrow("New badge", color: Theme.trail)
                Text(headline)
                    .font(Theme.display(56))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.6)
                    .lineLimit(2)
                Text(message)
                    .font(.body)
                    .foregroundStyle(Theme.inkMuted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                Spacer()

                VStack(spacing: 10) {
                    if badge.kind == .milestone {
                        Button {
                            openURL(Self.songURL)
                        } label: {
                            Label("Play the song", systemImage: "music.note")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .foregroundStyle(.white)
                                .background(Theme.trail, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                    ShareLink(item: shareText) {
                        Label("Share", systemImage: "square.and.arrow.up")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .foregroundStyle(Theme.ink)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(Theme.ink, lineWidth: 1.5)
                            )
                    }
                    Button("Keep climbing") { dismiss() }
                        .font(.headline)
                        .foregroundStyle(Theme.inkMuted)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            }
        }
        .sensoryFeedback(.success, trigger: appeared)
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.55)) { appeared = true }
        }
    }
}

/// Falling bits of confetti in the trail colors. Runs for a few seconds.
struct ConfettiView: View {
    private struct Piece {
        let x: Double
        let delay: Double
        let speed: Double
        let size: Double
        let spin: Double
        let sway: Double
        let color: Int
    }

    @State private var start = Date()
    @State private var pieces: [Piece] = (0..<80).map { _ in
        Piece(
            x: .random(in: 0...1),
            delay: .random(in: 0...1.2),
            speed: .random(in: 0.7...1.3),
            size: .random(in: 7...13),
            spin: .random(in: -6...6),
            sway: .random(in: 0...6.28),
            color: .random(in: 0..<4)
        )
    }

    private let colors = [Theme.trail, Theme.blaze, Theme.forest, Theme.signWood]

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSince(start)
                for piece in pieces {
                    let local = t - piece.delay
                    guard local > 0 else { continue }
                    let y = -20 + local * piece.speed * Double(size.height) / 3.2
                    guard y < Double(size.height) + 20 else { continue }
                    let x = piece.x * Double(size.width) + sin(local * 2 + piece.sway) * 22
                    var c = context
                    c.translateBy(x: x, y: y)
                    c.rotate(by: .radians(local * piece.spin))
                    let rect = CGRect(x: -piece.size / 2, y: -piece.size / 4, width: piece.size, height: piece.size / 2)
                    c.fill(Path(rect), with: .color(colors[piece.color]))
                }
            }
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
