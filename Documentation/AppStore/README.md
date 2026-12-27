# App Store

* [AppStore.md](AppStore.md): everything to enter in App Store Connect, page by page, with a checklist
* [PrivacyPolicy.md](PrivacyPolicy.md): the privacy policy to publish (draft)

## Icon

<img src="Icon/icon-1024.png" width="160"/>

| File | Use |
|---|---|
| `Icon/icon-1024.png` | The store icon, 1024 × 1024, no transparency. Same image as in `AppIcon.appiconset` |
| `Icon/icon-1024-transparent.png` | With round corners, for web pages and documents. The App Store refuses transparent icons |

## Screens, version 2.1.0

Taken from the real app by a UI test, with sample data. Each one exists in English (`en-`, shown here) and Spanish (`es-`).

<p>
<img src="Screens-2.1.0/en-1-favorites.jpg" width="180"/>
<img src="Screens-2.1.0/en-2-insights.jpg" width="180"/>
<img src="Screens-2.1.0/en-3-trackers.jpg" width="180"/>
<img src="Screens-2.1.0/en-4-calendar.jpg" width="180"/>
<img src="Screens-2.1.0/en-5-map.jpg" width="180"/>
</p>

To take them again after a design change, on a large iPhone simulator (1320 × 2868):

```bash
cd Source
xcrun simctl status_bar <simulator> override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl privacy <simulator> grant location com.hit.happens.app.id
xcrun simctl location <simulator> set 40.7522,-73.9912
TEST_RUNNER_STORE_SCREENSHOTS=1 xcodebuild test -project HitHappens.xcodeproj -scheme "HitHappens Dev" \
  -only-testing:UITests/StoreScreenshots \
  -destination 'platform=iOS Simulator,id=<simulator>' -resultBundlePath store.xcresult
xcrun xcresulttool export attachments --path store.xcresult --output-path screens
```

The location permission can only be given after the app is installed on the simulator.

## Screens, version 1.0 (2024)

Kept as history. Do not reuse them: they show the old design. Copied from `Source/_Documents/images/Previews/generated`.

<p>
<img src="Screens-1.0/1-favorites.jpg" width="180"/>
<img src="Screens-1.0/2-trackers.jpg" width="180"/>
<img src="Screens-1.0/3-calendar.jpg" width="180"/>
<img src="Screens-1.0/4-map.jpg" width="180"/>
</p>
