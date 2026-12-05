# 1000 Miles

An iPhone app that tracks the miles you walk and run each year, with the goal of reaching 1000.

So far: reads walking + running distance and steps from Apple Health (so WHOOP, Garmin, Oura and other trackers that sync to Health count), can read Fitbit steps directly ([setup](docs/fitbit-setup.md)), and shows your yearly progress on a trail map, a pace tracker, trail landmarks, badges and streaks with celebrations, evening and weekly reminders, history charts, side trails (hand-logged goals like 500 pull-ups), the song button, a goal setting, and home screen and lock screen widgets.

Groups: sign in with Apple, start a group, and share its 6-letter code. Everyone in the group shows up as an emoji on your trail, with week / month / year leaderboards for miles and for any side trail you share (like pull-ups), plus high fives, group challenges (weekend, 7-day or month races) and a cheers feed with emoji reactions. **Setting this up (Firebase, paid Apple account, TestFlight): [docs/social-setup.md](docs/social-setup.md).**

## Run it on your iPhone

You need: a Mac with Xcode, your iPhone, and a USB cable. A free Apple ID is enough for now.

### 1. Get the code onto your Mac

1. Install [GitHub Desktop](https://desktop.github.com) and sign in with your GitHub account.
2. Choose **File > Clone Repository**, pick `1000-miles`, and clone it (the default folder is fine).
3. Later, when there's new code, open GitHub Desktop and click **Fetch origin**, then **Pull origin**.

### 2. Open the project

1. In GitHub Desktop, choose **Repository > Show in Finder**.
2. Double-click `ThousandMiles.xcodeproj`. Xcode opens.

### 3. Sign the app (one time, for each of the two targets)

1. In Xcode's left sidebar, click the blue **ThousandMiles** project icon at the top.
2. Under **Targets**, click **ThousandMiles**, then the **Signing & Capabilities** tab.
3. Next to **Team**, choose **Add an Account…** and sign in with your Apple ID. Then pick **(Your Name) (Personal Team)**.
4. Under **Targets**, click **ThousandMilesWidgetExtension** and pick the same Team there.
5. If Xcode says the bundle identifier is not available, change **Bundle Identifier** to something unique, such as `app.thousandmiles.yourname`, and give the widget the same name plus `.widget` (for example `app.thousandmiles.yourname.widget`).

### 4. Get your iPhone ready (one time)

1. Plug your iPhone into the Mac and tap **Trust** on the phone.
2. On the iPhone, open **Settings > Privacy & Security > Developer Mode**, turn it on, and restart when asked.

### 5. Run it

1. At the top of Xcode, click the device menu (next to "ThousandMiles") and pick your iPhone.
2. Press the **Play** button (or Command-R).
3. The first time, your iPhone may say "Untrusted Developer". Open **Settings > General > VPN & Device Management**, tap your Apple ID, and tap **Trust**. Then press Play again.
4. In the app, tap **Connect Apple Health** and allow **Walking + Running Distance**.

With a free Apple ID, the app stops opening after 7 days. Just plug in and press Play again. This goes away once you join the Apple Developer Program.

### Add the widgets

1. On your Home Screen, touch and hold an empty spot until the apps jiggle, then tap **Edit > Add Widget** (or the **+** in the corner).
2. Search for **1000 Miles**, pick the small or medium size, and tap **Add Widget**.
3. For the lock screen, touch and hold the lock screen, tap **Customize > Lock Screen**, tap the widget area under the clock, and add **1000 Miles**.
4. If you changed your goal in the app, touch and hold the widget, tap **Edit Widget**, and enter the same goal.

Widgets update every 15 minutes or so, and right away whenever you open the app.

### Getting new versions without conflicts

Choosing your Team changes a project file on your Mac, which can clash with my updates. Before pulling new code, open GitHub Desktop. If it lists changed files, type `My signing settings` in the **Summary** box, click **Commit to main**, then click **Pull origin**, then **Push origin**.

### Try it without your phone

Pick any iPhone simulator from the device menu and press Play. Make sure a Team is selected (step 3) first, because Apple Health only works when the app is signed. The Simulator has no real steps, so the app shows sample miles.

## Project layout

| Path | What it is |
| --- | --- |
| `ThousandMiles/ThousandMilesApp.swift` | App start, tabs, refreshing when the app opens |
| `ThousandMiles/HealthStore.swift` | Asks for Health access and keeps the app's miles up to date |
| `Shared/MileageReader.swift` | Reads distance and steps from Apple Health (used by the app and widgets) |
| `ThousandMiles/StepSources/` | Settings > Step sources, and the Fitbit connection (through the Google Health API). Setup: `docs/fitbit-setup.md` |
| `Shared/YearProgress.swift` | Pace, miles left, weekly totals, milestones |
| `ThousandMiles/SideTrails.swift` | Side trails: extra goals like 500 pull-ups, with +1/+5/+10 logging |
| `ThousandMiles/GoalsStore.swift` | Saves your extra goals on the iPhone |
| `Shared/CustomGoal.swift` | What a goal and a logged entry are |
| `Shared/TrailInsights.swift` | Pace, streaks and history math (ahead/behind, catch-up pace, best days) |
| `Shared/ReminderScheduler.swift` | Evening nudge and weekly summary notifications |
| `ThousandMiles/PaceSection.swift` | Pace card on the Progress screen |
| `ThousandMiles/Badges.swift` | Badges, streaks and the full-screen celebration |
| `ThousandMiles/Landmarks.swift` | Trail landmarks from Trailhead to Summit |
| `ThousandMiles/HistoryScreen.swift` | History charts: days, weeks, months, best days |
| `ThousandMiles/RemindersSettings.swift` | Reminder switches in Settings and the one-time prompt |
| `ThousandMilesWidget/ThousandMilesWidget.swift` | Home screen and lock screen widgets |
| `ThousandMiles/ProgressScreen.swift` | The main progress screen |
| `ThousandMiles/SettingsScreen.swift` | Goal setting |
| `ThousandMiles/OnboardingView.swift` | Welcome screen and Health permission |
| `ThousandMiles/Social/SocialStore.swift` | Sign-in, groups, sharing totals, high fives (Firebase) |
| `ThousandMiles/Social/FriendsScreen.swift` | Friends tab: sign in, your groups, start or join a group |
| `ThousandMiles/Social/GroupScreen.swift` | One group: everyone on the trail, leaderboard, invite |
| `ThousandMiles/Social/ChallengesSection.swift` | Group challenges: start one, live standings, winners |
| `ThousandMiles/Social/FeedSection.swift` | Group cheers with emoji reactions |
| `ThousandMiles/Social/SocialModels.swift` | What a group, a member's totals and a high five are |
| `firestore.rules` | Who can see and change what in the database |
| `Shared/Theme.swift` | Colors, fonts and card style |
| `Shared/Palettes.swift` | The color schemes in Settings > Customize |
| `Shared/Customization.swift` | Saved look choices (colors, light/dark, scene, markers), shared with the widget |
| `Shared/TrailScene.swift` | Mountain, sky, trees and the trail markers |
| `ThousandMiles/CustomizeScreen.swift` | Settings > Customize |
| `Config/` | HealthKit settings for the app and the widget |

## Make the widget use your custom colors

Settings > Customize the look changes the app right away (colors, fonts, background, app icon, trail picture). Each home screen widget also has its own **Style** (Classic trail, Progress ring, Big number, Mountain): long-press the widget, tap **Edit Widget**, pick a Style. That part works without the paid account. The home screen widget can only see those choices once the app and widget share an App Group, which needs the paid Apple Developer account. Until then the widget keeps the original Trailhead look.

Once your paid account is active:

1. In Xcode, click the blue **ThousandMiles** project at the top of the left sidebar.
2. Under **Targets**, click **ThousandMiles**, then the **Signing & Capabilities** tab.
3. Click **+ Capability**, double-click **App Groups**, then click **+** under App Groups and type `group.app.thousandmiles`.
4. Under **Targets**, click **ThousandMilesWidgetExtension** and repeat step 3, ticking the same `group.app.thousandmiles`.
5. Run the app again, change a color in Settings > Customize, and the widget follows within a few seconds.
