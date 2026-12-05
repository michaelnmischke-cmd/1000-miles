# Turning on groups and getting the app to family

Groups need two things the code can't do for you: your paid Apple Developer account, and a free Firebase project (Google's service that keeps everyone's totals in sync). This takes about 20 minutes. Do part A any time; do part B once Apple emails you that your developer account is active.

## A. Create the Firebase project (free, no card)

1. Go to [console.firebase.google.com](https://console.firebase.google.com) and sign in with any Google account.
2. Click **Create a project** (or **Get started with a Firebase project**). Name it `1000 Miles`, click **Continue**.
3. When it asks about Google Analytics, turn it **off**, then click **Create project**. When it's done, click **Continue**.

### Add the iPhone app

1. On the project's home page, click the **iOS** (Apple) button under "Get started by adding Firebase to your app". If you don't see it, click the gear next to **Project Overview**, then **Project settings**, then **Add app** and pick iOS.
2. For **Apple bundle ID**, type `app.thousandmiles.ios`. (If you changed the bundle ID in Xcode, use what Xcode shows under ThousandMiles > Signing & Capabilities.) Leave the other boxes empty and click **Register app**.
3. Click **Download GoogleService-Info.plist**. It lands in your Downloads folder.
4. Click **Next**, **Next**, **Next**, then **Continue to console**. Skip every code step; that's already done.
5. In Finder, open the `1000-miles` folder (GitHub Desktop: **Repository > Show in Finder**), then open the **ThousandMiles** folder inside it (the one with `ProgressScreen.swift`). Drag **GoogleService-Info.plist** from Downloads into it. The file name must stay exactly `GoogleService-Info.plist`.

That file is on purpose left out of GitHub, so GitHub Desktop won't list it. Keep a copy somewhere safe.

### Turn on Sign in with Apple

1. In the left menu, click **Build > Authentication** (or **Security > Authentication**), then **Get started**.
2. On the **Sign-in method** tab, click **Apple**, switch **Enable** on, and click **Save**. Leave every other box empty.

### Create the database

1. In the left menu, click **Build > Firestore Database** (or **Databases & Storage > Firestore**), then **Create database**.
2. Keep the suggested location and the **Standard** edition, click **Next**, choose **Start in production mode**, and click **Create**.
3. Click the **Rules** tab. Select everything in the box and delete it.
4. Open [firestore.rules](../firestore.rules) on GitHub, click the **Copy raw file** button (two squares), and paste into the Rules box.
5. Click **Publish**.

These rules are what keep your family's totals private: only people in a group can see that group, and nobody can change anyone else's numbers.

## B. Switch Xcode to your paid account (after Apple's email)

1. Open `ThousandMiles.xcodeproj`. Click the blue **ThousandMiles** icon, then **Targets > ThousandMiles > Signing & Capabilities**.
2. Next to **Team**, pick your name without "(Personal Team)". Do the same for **ThousandMilesWidgetExtension**.
3. You should see **Sign in with Apple** and **HealthKit** listed under the team. If Xcode shows a red error about the bundle ID, click **Try Again**. If it still fails, tell me what it says.
4. Press **Play** with your iPhone selected. Go to the **Friends** tab, sign in with Apple, pick a name and emoji, and tap **Start a group**.

Until part B is done, this version won't build on the free Personal Team, because Sign in with Apple needs the paid account.

## C. Send it to family with TestFlight

1. Go to [appstoreconnect.apple.com](https://appstoreconnect.apple.com), click **Apps**, then **+ > New App**. Platform **iOS**, name `1000 Miles` (if it's taken, try `1000 Miles Trail`), language English, bundle ID `app.thousandmiles.ios`, SKU `1000miles`, **Full Access**. Click **Create**.
2. In Xcode, set the device menu at the top to **Any iOS Device (arm64)**. Choose **Product > Archive**. When the Organizer window opens, click **Distribute App > TestFlight & App Store > Distribute**. Wait for "Uploaded".
3. Back in App Store Connect, open the app and click the **TestFlight** tab. The build shows "Processing" for 5 to 30 minutes.
4. Under **External Testing**, click **+**, name the group `Family`, and add the build. Fill in **What to Test** (for example "Join the family group with the code I sent you and check your miles show up"). For **Beta App Review Information**, add your contact details and turn **Sign-in required** off (reviewers use their own Apple ID). Submit for review. Apple usually approves the first build within a day.
5. Once approved, open the `Family` group and turn on **Public Link**. Text that link to family. They install Apple's free **TestFlight** app, tap your link, and tap **Install**.
6. Send them your group's 6-letter code too (in the app: your group, then the ••• menu, then **Invite**).

For each new version later: in Xcode, raise **Build** by 1 on both targets (Targets > ThousandMiles > General, then the same for ThousandMilesWidgetExtension), archive and upload again, and add the new build to the `Family` group. Family members get an update notice in TestFlight.
