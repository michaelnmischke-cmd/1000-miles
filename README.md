# 1000 Miles

An iPhone app that tracks the miles you walk and run each year, with the goal of reaching 1000.

So far: reads walking + running distance and steps from Apple Health (so WHOOP, Garmin, Oura and other trackers that sync to Health count), can read Fitbit steps directly ([setup](docs/fitbit-setup.md)), and shows your yearly progress on a trail map, a pace tracker, trail landmarks, badges and streaks with celebrations, evening and weekly reminders, history charts, a goal setting, and home screen and lock screen widgets. Friends, leaderboards and the song button come in later stages.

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
3. For the lock screen, see [Lock screen widgets](#lock-screen-widgets) below.
4. If you changed your goal in the app, touch and hold the widget, tap **Edit Widget**, and enter the same goal.

Widgets update every 15 minutes or so, and right away whenever you open the app.

### Lock screen widgets

There are three: a ring with your miles (circle), miles and percent with a bar (rectangle), and one line of text above the clock like "847 of 1,000 mi" (inline). To add them, touch and hold the lock screen, tap **Customize > Lock Screen**, then tap the widget area under the clock (for the circle and rectangle) or the date above the clock (for the inline one), and pick **1000 Miles**.

### Apple Watch app and complications

The Watch app shows a ring toward your goal plus today, this week, miles to go and whether you're ahead or behind. The complications come in four shapes: circle, corner, rectangle (also shows in the Smart Stack when you turn the Digital Crown) and one line of text.

The Watch only keeps about a week of Health data, so the iPhone sends your whole year to the Watch every time the iPhone app refreshes. Today's miles also keep updating from the Watch's own Health data in between. If the Watch says "Open 1000 Miles on your iPhone", do just that once.

The Watch app needs the paid Apple Developer Program, because the app and its complications share their numbers through an App Group, which free accounts can't use.

**One-time setup in Xcode**

1. Make sure the watchOS part of Xcode is installed: choose **Xcode > Settings… > Components** (called **Platforms** in older Xcode). If **watchOS** shows a **Get** button, click it and wait for the download. Without it, building the iPhone app stops with "watchOS is not installed".
2. In Xcode's left sidebar, click the blue **ThousandMiles** project icon at the top.
3. Under **Targets**, click **ThousandMilesWatch**, then the **Signing & Capabilities** tab. Next to **Team**, pick your paid team (the one that doesn't say "Personal Team").
4. Still on that tab, scroll to **App Groups** and make sure `group.app.thousandmiles` is ticked. If it's red, click the small round refresh arrow under the list.
5. Under **Targets**, click **ThousandMilesWatchWidgetExtension** and repeat steps 3 and 4.
6. If you changed the iPhone app's Bundle Identifier earlier, set **ThousandMilesWatch** to the same name plus `.watchkitapp` and **ThousandMilesWatchWidgetExtension** to the same name plus `.watchkitapp.widget`. Then open the **Build Settings** tab of **ThousandMilesWatch**, search for `WKCompanionAppBundleIdentifier`, and set it to the iPhone app's Bundle Identifier.

**Put it on your Watch**

1. Run the iPhone app on your iPhone as usual (Play button). The Watch app is built along with it.
2. On your iPhone, open the **Watch** app, scroll down to **Available Apps**, and tap **Install** next to 1000 Miles. (It may install by itself.)
3. On the Watch, open 1000 Miles and allow Health access when asked.
4. To add a complication, touch and hold the watch face, tap **Edit**, swipe to **Complications**, tap a spot, and pick **1000 Miles**.

**Try it in the Simulator**

At the top of Xcode, click the scheme menu (it says "ThousandMiles"), pick **ThousandMilesWatch**, choose an Apple Watch simulator in the device menu next to it, and press **Play**. The Simulator shows sample miles.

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
| `ThousandMiles/WatchSync.swift` | Sends this year's miles and the goal to the Apple Watch |
| `Shared/WatchSnapshot.swift` | What the iPhone sends to the Watch, and where the Watch saves it |
| `ThousandMilesWatch/` | The Apple Watch app |
| `ThousandMilesWatchWidget/` | Apple Watch complications and Smart Stack widget |
| `WatchShared/WatchMiles.swift` | Mixes the iPhone's year with the Watch's own recent Health data, plus Watch colors |
| `ThousandMiles/ProgressScreen.swift` | The main progress screen |
| `ThousandMiles/SettingsScreen.swift` | Goal setting |
| `ThousandMiles/OnboardingView.swift` | Welcome screen and Health permission |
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
