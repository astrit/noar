# NOAR: Noar's Pyramid Adventures (iOS)

A 3D story-and-running game for iPhone and iPad (iOS 17+). Native Swift: SceneKit for 3D, SwiftUI for the
interface. No third-party code, downloads, ads, purchases or accounts, and it works offline.

## Play it on an iPhone

1. Open `ios/Noar.xcodeproj` in Xcode.
2. Select the **Noar** target, then **Signing & Capabilities**, and choose your **Team**.
3. Connect the iPhone, pick it at the top of the window and press **Run**.

## What's in the game

- **Story**: six chapters at real pyramids, then a seventh: down the Nile, over the sea and by plane to Gurrakoc (Istog, Kosovo), with a last stop in Switzerland. Each has a read-aloud opening, a run, an ending, a quiz and three history scrolls.
- **Gurrakoc**: a free-walking visit (title screen, map stop 7, and after chapter 7). Noar meets the family at the Malsija house, walks 300 m along the road on the left of the house to Dajt, the separate Bibaj home, and then both families go back to the Malsija lawn for the tug of war and the family photo.
- **Tug of war** (title screen "Rope", and in the visit): nine against nine, seen from the side in front of the Malsija house. All 18 players are presented first. Familja Malsija always wins, by design; tapping only decides how fast. Noar is crowned king and says: "We win because we have tattoos!"
- **Noar's Style** (title screen "Style"): hoodie, T-shirt or shirt; wide pants, cargos or shorts; runners or high-tops; caps, beanie, glasses and bag, all free and in ten colours, plus ready-made looks starting with "All black". What he wears shows everywhere in the game. Clothes are sculpted in `Tools/Sculpt/Wardrobe.swift`; colours and looks are listed in `Noar/Content/Wardrobe.swift`. The pictures on the cards are taken from the real 3D pieces (`Noar/Engine/Photos.swift`). The sneakers are our own design, without any brand.
- **Family tree** (title screen "Tree", and after the photo): edit the list in `Noar/UI/TreeView.swift` to add or move somebody.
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
| The family house, drive and pergola | `Noar/Engine/House.swift` |
| The tug of war | `Noar/Engine/TugOfWar.swift` |
| Walk around Gurrakoc | `Noar/Engine/Visit.swift`, `Noar/UI/VisitView.swift` |
| What the family says | `Noar/Content/Family.swift` |
| Buttons, panels, lettering | `Noar/UI/Style.swift`, `Tools/Font/make_font.py` |
| 3D models (sculpted in code) | `Tools/Sculpt/Models.swift` |
| The people: faces, hair, clothes, ages (list `everyone`) | `Tools/Sculpt/People.swift` |
| How the people move, talk and blink; tattoos on skin | `Noar/Engine/People.swift`, drawings in `Tools/Textures/main.swift` |
| Family tree | `Noar/UI/TreeView.swift` |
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
