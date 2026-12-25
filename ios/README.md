# NOAR: Noar's Pyramid Adventures (iOS)

A 3D story-and-running game for iPhone and iPad (iOS 17+). Native Swift: SceneKit for 3D, SwiftUI for the
interface. No third-party code, downloads, ads, purchases or accounts, and it works offline.

## Play it on an iPhone

1. Open `ios/Noar.xcodeproj` in Xcode.
2. Select the **Noar** target, then **Signing & Capabilities**, and choose your **Team**.
3. Connect the iPhone, pick it at the top of the window and press **Run**.

## What's in the game

- **Story**: six chapters at real pyramids, then a seventh: down the Nile, over the sea and by plane to Gurrakoc (Istog, Kosovo), with a last stop in Switzerland. Each has a read-aloud opening, a run, an ending, a quiz and three history scrolls.
- **Family**: brother Kian cheers from the side halfway through each run; mum Dina and dad John are on the radio and in the story.
- **Listen!**: Mum Dina or Dad John calls a move on the radio. Doing it in time earns a bonus.
- **Run**: endless run with a best distance.
- **Build**: make a pyramid block by block, paint and decorate it, then run inside.
- **My Scrolls** and **Hats**: collected facts, and hats bought with golden scarabs found in the game.
- **Grown-ups**: narration, music, effects, running speed (try Gentle first) and reset.

Swipe left/right to change lane, up (or tap) to jump, down to slide. Three bumps end in a mummy hug, and in
the story Noar carries on from the same place.

## Where things are

| Change this | Here |
| --- | --- |
| Story, facts, quizzes | `Noar/Content/Story.swift` |
| Voices | `Noar/Content/Narrator.swift` |
| Place looks and light | `Noar/Engine/Theme.swift` |
| Obstacles and difficulty | `Noar/Engine/Level.swift` |
| The run | `Noar/Engine/RunGame.swift` |
| Rooms and landscape | `Noar/Engine/World.swift` |
| Village, mountains, family group | `Noar/Engine/Village.swift` |
| Buttons, panels, lettering | `Noar/UI/Style.swift`, `Tools/Font/make_font.py` |
| 3D models (sculpted in code) | `Tools/Sculpt/Models.swift` |
| Textures, music and effects, icon | `Tools/Textures`, `Tools/Audio`, `Tools/Portraits` |

After editing anything in `Tools/`, run `Tools/bake.sh` to rebuild the assets.

## Checks

Debug builds accept launch arguments: `-screen sim` plays every chapter without drawing and prints the results,
`-screen flow -auto YES` walks through a chapter in the app, and `-screen run -chapter 3 -auto YES` shows one level.

## Before the App Store

- An Apple Developer Program membership, and the app created in App Store Connect with bundle ID `co.astrit.noar`
  and the name "Noar's Pyramid Adventures".
- A privacy policy page and a support page (both are required). The app collects nothing; `PrivacyInfo.xcprivacy` says so.
- Screenshots, an age rating, and the Kids category (ages 6-8) if you want it.
- Playtest on a real iPhone, including an older one.
