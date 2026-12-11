export type ViewMode = "whole" | "xray" | "exploded";
export type Era = "now" | "then";

export interface Stop {
  title: string;
  emoji: string;
  /** What Noar says when he arrives. */
  lines: string[];
  /** Short line shown while he walks there. */
  walking: string;
  /** View used for this stop (inside stops open the pyramid up). */
  view: ViewMode;
  era?: Era;
  /** Camera aim, relative to Noar's feet. */
  look: [number, number, number];
  /** Camera position, relative to the aim point. */
  cam: [number, number, number];
}

const INSIDE_CAM = { view: "exploded" as const, look: [0, 1.2, 0] as [number, number, number] };

export const STOPS: Stop[] = [
  {
    title: "Hi, I'm Noar!",
    emoji: "👋",
    walking: "Going back to the start!",
    lines: [
      "Welcome to Giza, in Egypt! Behind me is the Great Pyramid. It was built about 4,500 years ago, around 2560 BC, as the tomb of a pharaoh (a king of Egypt) named Khufu.",
      "It's the oldest of the Seven Wonders of the Ancient World, and the only one still standing.",
      "See the flags behind me? Switzerland, Kosovo and Albania: those are my countries! Come on, let's explore the pyramid together!",
    ],
    view: "whole",
    era: "now",
    look: [0, 2.6, 0],
    cam: [-3, -1.2, -8],
  },
  {
    title: "Super-sized",
    emoji: "📏",
    walking: "Let's go to the corner!",
    lines: [
      "Each side is about 230 metres long, more than two football fields! It's made of about 2.3 million stone blocks, and lots of them are heavier than a car.",
      "The sides point almost perfectly north, south, east and west. At 146 metres tall, nothing built by people was taller for about 3,800 years!",
    ],
    view: "whole",
    look: [0, 6, 0],
    cam: [12, -4.5, -16],
  },
  {
    title: "The secret door",
    emoji: "🚪",
    walking: "Climbing up to the door…",
    lines: [
      "The real entrance is up here on the north side, about 17 metres above the ground.",
      "See the giant stones leaning together above the door like a tent? They push the weight to the sides so the doorway doesn't get crushed.",
    ],
    view: "whole",
    look: [0, 2, 0],
    cam: [7, 4, -14],
  },
  {
    title: "Down, down, down",
    emoji: "⬇️",
    walking: "Let's open the pyramid and go inside!",
    lines: [
      "This is the Descending Passage. It's only about 1 metre wide and 1.2 metres tall, so grown-ups have to crouch. It slopes down for more than 100 metres, right into the rock under the pyramid.",
      "(We made the tunnels a bit bigger here so you can see me.)",
    ],
    ...INSIDE_CAM,
    cam: [20, 6, -8],
  },
  {
    title: "The unfinished room",
    emoji: "🕳️",
    walking: "Deeper underground…",
    lines: [
      "This is the Subterranean Chamber, carved out of solid rock about 30 metres below the pyramid.",
      "The floor is bumpy because the workers never finished it. Maybe the king changed his plans!",
    ],
    ...INSIDE_CAM,
    cam: [24, 7, -10],
  },
  {
    title: "The stone plugs",
    emoji: "🧱",
    walking: "Back up we go!",
    lines: [
      "This passage going up is the Ascending Passage. After the burial, three huge granite blocks were slid down to plug it and keep robbers out.",
      "Old stories say that around 820 AD, workers sent by Caliph al-Ma'mun dug a tunnel around the plugs. Visitors still go in through that robbers' tunnel today!",
    ],
    ...INSIDE_CAM,
    cam: [16, 5, -10],
  },
  {
    title: "The Queen's Chamber",
    emoji: "👑",
    walking: "Through the robbers' tunnel…",
    lines: [
      "Funny thing: no queen was ever buried here! Explorers named it much later because of its pointy roof.",
      "Two tiny shafts lead away from this room. In 1993 a little robot crawled up one and found a small stone door with copper pins. What's behind it? Nobody knows for sure!",
    ],
    ...INSIDE_CAM,
    cam: [18, 6, -10],
  },
  {
    title: "The Grand Gallery",
    emoji: "🏛️",
    walking: "To the biggest hallway!",
    lines: [
      "Whoa, look how tall! The Grand Gallery is about 47 metres long and 8.6 metres high.",
      "Each layer of wall stones sticks out a little more than the one below, so the walls lean in toward the roof. This trick is called corbelling.",
    ],
    view: "exploded",
    look: [0, 3, 2],
    cam: [24, 4, -8],
  },
  {
    title: "A hidden mystery",
    emoji: "🔮",
    walking: "Something strange is up here…",
    lines: [
      "In 2017, scientists used muons, tiny particles that rain down from space, like an X-ray from the sky! They found a big empty space above this gallery, at least 30 metres long. It's the purple shape.",
      "In 2023 they also found a hidden corridor behind the entrance. Nobody has been inside the big void yet. Maybe you'll solve it one day!",
    ],
    view: "exploded",
    look: [0, 12, 8],
    cam: [50, 2, -8],
  },
  {
    title: "The King's Chamber",
    emoji: "⚱️",
    walking: "To the heart of the pyramid!",
    lines: [
      "The walls here are red granite, carried from Aswan, more than 800 km up the Nile river. Next to me is Khufu's stone sarcophagus. It's a bit wider than the passage, so it was probably put here while the pyramid was being built. It was already empty when explorers got here.",
      "The two glowing lines are air shafts that go all the way outside. Some experts think they pointed at stars, to help the king's spirit travel to the sky.",
    ],
    ...INSIDE_CAM,
    cam: [16, 6, -10],
  },
  {
    title: "The weight lifters",
    emoji: "🏋️",
    walking: "Climbing up high…",
    lines: [
      "Above the King's Chamber are five low rooms stacked like a sandwich. They spread out the crushing weight of all the stone on top, so the ceiling doesn't break.",
      "In 1837 explorers found red paint marks left by the builders: names of their work gangs, like \"Friends of Khufu\", and the king's own name!",
    ],
    view: "exploded",
    look: [0, 1, 0],
    cam: [16, 1, -8],
  },
  {
    title: "Shining in the sun",
    emoji: "✨",
    walking: "Let's go back outside!",
    lines: [
      "Long ago the pyramid was covered in smooth, white limestone that sparkled in the sun, with a pointed top stone. Over hundreds of years, most of those white stones were taken away to build other things.",
      "It wasn't built by slaves. Thousands of skilled, paid workers built it, and archaeologists found their town, bakeries and tombs nearby. There's even a papyrus diary of a boat captain called Merer, who carried the white stones here!",
    ],
    view: "whole",
    era: "then",
    look: [0, 7, 0],
    cam: [-6, -5.5, -16],
  },
];
