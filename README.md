# Thicket

A plant-care app for iPhone and Android, built with Flutter. It started because my wife wanted one place to keep track of all her plants.

(The repository and package are still called `planty-palace` / `planty_palace`.)

## What it does

- **Today**: what needs watering, feeding, repotting or pruning, and nothing else. One reminder a day, only when something is due.
- **Plants**: your collection, in Spaces (rooms), with a journal, growth photos and cuttings that can become plants of their own.
- **Diagnose**: start from what you can see, such as yellow leaves or dark spots, or look up a pest.
- **Explore**: a library of 439 plants with care, pet safety and photos, which works offline.
- Learns from what you do: if you always water later than planned, it suggests a new schedule.
- Identifies a plant from a photo.
- Works without an account. Adding an email keeps your plants if you change phones.

## How it is built

| Part | Where |
|---|---|
| App | `lib/`: `screens/`, `widgets/`, and `services/`, with one shared `PlantStore` behind every screen |
| Plant library | `assets/data`, `assets/species`, built by `tool/species/` |
| Icons, launch screens | drawn by `tool/icons/build.py` and `tool/launch/build.py` |
| Data | Firestore and Firebase Storage. Rules allow each person only their own data |
| Outside services | Cloud Functions in `functions/` hold the API keys, share cached answers and enforce daily allowances: Pl@ntNet (photo ID), Perenual (rare plants, pests), OpenWeather |
| iOS builds | Codemagic to TestFlight, `codemagic.yaml` |

## Running it

```
flutter run                           # Android phone or emulator
flutter run -t tool/ios_look.dart     # the same, looking and scrolling like an iPhone
```

Reminders don't work in the iPhone look, because it only pretends to be one.

## Testing

```
flutter analyze
flutter test test/behaviour test/widget_test.dart
flutter test test/golden --run-skipped --update-goldens    # draws every screen to test/golden/images

npm test --prefix functions    # starts the local database itself, never touches the live one
firebase emulators:exec --only firestore --project demo-thicket "node tool/launch_test/simulate.js 3000 launch"
```

The last one plays out a day with 3,000 people joining, entirely on this computer: it refuses to run against the live project. Use `ordinary` for a normal day.

## Deploying the backend

A commit doesn't deploy anything. After changing `functions/`, the rules or the indexes:

```
firebase deploy --only functions,firestore,storage
```
