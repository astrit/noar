import Foundation

enum Voice: String { case narrator, noar, mum, dad, king, mummy, kian, marta, sokol, astrit, gona, lulja, lona, beni, besnik, burim, agron, bekim, ndreca, zef, blerim, teodor, ferdinand, anton, kastriot, uka
    var name: String { switch self { case .narrator: "Story"; case .noar: "Noar"; case .mum: "Mum Dina"; case .dad: "Dad John"; case .kian: "Kian"; case .king: "Pharaoh"; case .mummy: "Mummy"; case .marta: "Grandmother Marta"; case .sokol: "Grandfather Sokol"; case .astrit: "Uncle Astrit"; case .gona: "Aunt Gona"; case .lulja: "Aunt Lulja"; case .lona: "Teta Lona"; case .beni: "Daja Beni"; case .besnik: "Besniku"; case .burim: "Burimi"; case .agron: "Agron"; case .bekim: "Bekim"; case .ndreca: "Ndreca"; case .zef: "Zef"; case .blerim: "Blerimi"; case .teodor: "Teodori"; case .ferdinand: "Ferdinandi"; case .anton: "Antoni"; case .kastriot: "Kastrioti"; case .uka: "Uka" } }
    var icon: String { switch self { case .narrator: "📖"; case .noar: "👦"; case .mum: "👩"; case .dad: "👨"; case .king: "🤴"; case .mummy: "🧟"; case .kian: "🧒"; case .marta: "👵"; case .sokol: "👴"; case .gona, .lulja, .lona: "👩"; default: "👨" } }
}
/// Camera angles for story pages
enum Shot { case wide, noar, cat, pyramid, king, duo, treasure, mummies, room, family, sail, fly, home, alps, dress }

struct Page { var who: Voice, text: String, shot: Shot; var onRadio: Bool { (who == .mum || who == .dad) && [.noar, .duo].contains(shot) }; init(_ w: Voice, _ s: Shot, _ t: String) { who = w; shot = s; text = t } }
struct Fact { var title: String, short: String, long: String }
struct Quiz { var ask: String, options: [(String, String)], right: Int, why: String }

struct Chapter: Identifiable {
    var id: Int, title: String, place: String, date: String, icon: String
    var lesson: String                      // what Noar learns about listening
    var piece: String                       // colour name of the amulet piece
    var intro: [Page], outro: [Page], facts: [Fact], quiz: Quiz
}

/// All words in the game live here. Dates are "about" dates, as historians give them.
let chapters: [Chapter] = [
    Chapter(id: 0, title: "The Very First Pyramid", place: "Saqqara, Egypt", date: "About 2650 BC", icon: "🪜",
        lesson: "When Mum or Dad says stop, stop!", piece: "blue",
        intro: [
            Page(.narrator, .family, "This is Noar, with his brother Kian, his mum Dina, and his dad John. They have come all the way to Egypt!"),
            Page(.narrator, .wide, "Long ago in Egypt, a golden Sun Amulet shone in the dark. Its light helped every mummy sleep."),
            Page(.narrator, .pyramid, "But one night a sandstorm blew it into six pieces! Each piece landed inside a different pyramid."),
            Page(.mummy, .cat, "Yaaawn. Without the light, we can't sleep. We are so very grumpy!"),
            Page(.noar, .noar, "Hi! I'm Noar, and this is my cat, Miu. We can find the pieces!"),
            Page(.kian, .family, "Go, Noar, go! Kian will clap, clap, clap!"),
            Page(.mum, .family, "Take this radio, Noar. When Dad and I call, listen carefully. We will help you stay safe."),
            Page(.king, .king, "I am King Djoser. My pyramid has six giant steps. It is the very first one! Run inside, young explorer!"),
        ],
        outro: [
            Page(.noar, .treasure, "Wow! The blue piece of the Sun Amulet!"),
            Page(.narrator, .mummies, "Noar wanted to run straight to it. Then the radio crackled. \"Stop!\" said Dad."),
            Page(.narrator, .noar, "Noar stopped right away. One loose stone went crash, just in front of his shoes."),
            Page(.dad, .noar, "Well done for stopping, Noar. Stop is a word that keeps you safe."),
            Page(.mummy, .mummies, "Thank you, little explorer. I can feel the light. Good niiight."),
        ],
        facts: [
            Fact(title: "Six giant steps", short: "This pyramid is like six boxes stacked up!", long: "King Djoser's pyramid is made of six huge steps, each smaller than the one below. It is about 60 metres high and is the oldest big pyramid in Egypt."),
            Fact(title: "Clever Imhotep", short: "A clever man named Imhotep planned it!", long: "Imhotep was the king's helper and builder. He used stone blocks instead of mud bricks. People remembered him for thousands of years."),
            Fact(title: "Blue rooms", short: "The rooms below had shiny blue tiles!", long: "Under the pyramid there are long tunnels and rooms. Some walls were covered with thousands of small blue-green tiles that looked like reeds."),
        ],
        quiz: Quiz(ask: "How many big steps does Djoser's pyramid have?", options: [("2️⃣", "Two"), ("6️⃣", "Six"), ("9️⃣", "Nine")], right: 1, why: "Yes! Six giant steps, like a stairway to the sky.")),
    Chapter(id: 1, title: "The Bent Pyramid", place: "Dahshur, Egypt", date: "About 2600 BC", icon: "📐",
        lesson: "If something goes wrong, tell a grown-up.", piece: "red",
        intro: [
            Page(.narrator, .wide, "The boat sailed to Dahshur. The sky was pink, and a very funny pyramid was waiting."),
            Page(.noar, .pyramid, "Look, Miu! It's bent! Did somebody make a mistake?"),
            Page(.king, .king, "Ha ha! I am King Sneferu. My builders started very steep. Then they saw cracks!"),
            Page(.king, .pyramid, "They told me right away. So we changed the plan and made the top less steep."),
            Page(.mum, .noar, "Everybody makes mistakes, Noar. The brave thing is to tell someone, so we can fix it together."),
            Page(.noar, .duo, "Okay, Mum! Let's find the red piece!"),
        ],
        outro: [
            Page(.noar, .treasure, "The red piece! But, oh no. I bumped a pot, and it broke."),
            Page(.narrator, .noar, "Noar could hide it, or he could tell. He pressed the button on his radio."),
            Page(.noar, .noar, "Dad? I broke something by accident. I'm sorry."),
            Page(.dad, .noar, "Thank you for telling me. I'm not angry. Let's tidy it up together."),
            Page(.mummy, .mummies, "What an honest boy. That makes me feel warm and sleepy."),
        ],
        facts: [
            Fact(title: "Why is it bent?", short: "Halfway up, the builders changed the angle!", long: "The bottom is very steep. The builders worried that it would crack, so they finished the top with a gentler slope. That is why it looks bent."),
            Fact(title: "He tried again", short: "Then the king built a smooth red one nearby!", long: "King Sneferu did not give up. Close by, his workers built the Red Pyramid. It was the first big pyramid with smooth, straight sides."),
            Fact(title: "Wood from far away", short: "Its wooden beams came by ship!", long: "Inside the Bent Pyramid there are beams of cedar wood. Cedar trees did not grow in Egypt, so ships brought the wood across the sea from Lebanon."),
        ],
        quiz: Quiz(ask: "What did the builders do when they saw cracks?", options: [("🙈", "Hid them"), ("📐", "Changed the plan"), ("😭", "Went home")], right: 1, why: "Yes! They told the king and changed the plan.")),
    Chapter(id: 2, title: "The Great Pyramid", place: "Giza, Egypt", date: "About 2560 BC", icon: "🔺",
        lesson: "Stay close to your grown-ups in busy places.", piece: "gold",
        intro: [
            Page(.narrator, .wide, "Next stop, Giza! Here stands the biggest pyramid of all."),
            Page(.noar, .pyramid, "It goes up and up and up! I can hardly see the top!"),
            Page(.king, .king, "Welcome! I am King Khufu. Thousands of workers built this for me, stone by stone."),
            Page(.noar, .noar, "Were they paid?"),
            Page(.king, .king, "Yes! They had bread, a place to live, and doctors too. Inside, you will find my Grand Gallery."),
            Page(.dad, .duo, "It's easy to get lost in a big place, Noar. Stay close, and listen for our voices."),
        ],
        outro: [
            Page(.narrator, .room, "The King's Chamber was dark and very big. For a moment, Noar didn't know which way to go."),
            Page(.narrator, .noar, "He remembered what Dad said. He stood still, and he called on the radio."),
            Page(.mum, .noar, "Good job, Noar. If you are lost, stay where you are and call for us. We will always find you."),
            Page(.noar, .treasure, "And look! I was standing right next to the golden piece!"),
            Page(.mummy, .mummies, "So shiny! Three pieces. My eyes are getting heavy."),
        ],
        facts: [
            Fact(title: "So many stones", short: "It has more than two million stone blocks!", long: "The Great Pyramid is made of about 2.3 million blocks. Many of them are heavier than a car! It was about 146 metres tall when it was new."),
            Fact(title: "The Grand Gallery", short: "This hall is as tall as a house!", long: "The Grand Gallery is a sloping hall about 47 metres long and more than 8 metres high. The walls lean in, one layer at a time, to hold up the heavy roof."),
            Fact(title: "A secret space", short: "Scientists found a hidden space inside!", long: "In 2017, scientists used tiny particles from space, called muons, to look through the stone. They found a big empty space. Nobody knows what it is for!"),
        ],
        quiz: Quiz(ask: "If you get lost, what should you do?", options: [("🏃", "Run away"), ("🧍", "Stay still and call"), ("🙊", "Say nothing")], right: 1, why: "Yes! Stay where you are and call for your grown-ups.")),
    Chapter(id: 3, title: "The Sphinx's Riddle", place: "Giza, Egypt", date: "About 2530 BC", icon: "🦁",
        lesson: "Listen to the whole message before you go.", piece: "purple",
        intro: [
            Page(.narrator, .wide, "The evening sun turned the sand to gold. A giant stone lion with a king's face looked at Noar."),
            Page(.noar, .cat, "Miu, that is the biggest cat in the world!"),
            Page(.king, .king, "I am King Khafre. The Sphinx guards my pyramid. It is one giant sculpture, cut out of the rock."),
            Page(.king, .pyramid, "The Sphinx says: go left, then..."),
            Page(.noar, .noar, "Left! Got it! Bye!"),
            Page(.mum, .noar, "Wait, Noar! Listen to the whole message first. The end is important too."),
        ],
        outro: [
            Page(.narrator, .room, "This time, Noar waited. He listened to every word of the riddle."),
            Page(.king, .mummies, "I have four legs in the morning, two at noon, and three in the evening. What am I?"),
            Page(.noar, .noar, "A person! Babies crawl. Grown-ups walk. And grandpas use a walking stick!"),
            Page(.dad, .noar, "Brilliant! You got it because you listened right to the end."),
            Page(.noar, .treasure, "The purple piece! Only two more to go!"),
        ],
        facts: [
            Fact(title: "One giant rock", short: "The Sphinx was cut from one giant rock!", long: "The Great Sphinx is about 73 metres long and 20 metres high. Workers carved its body out of the ground, using simple tools."),
            Fact(title: "It looks taller", short: "Khafre's pyramid stands on a hill!", long: "Khafre's pyramid looks taller than the Great Pyramid, but it is a little smaller. It stands on higher ground. It still has some smooth white stone at the top."),
            Fact(title: "The prince's dream", short: "A prince once fell asleep beside the Sphinx!", long: "An old stone tells a story. Prince Thutmose slept beside the Sphinx and dreamed that it asked him to clear away the sand. He did, and he became king!"),
        ],
        quiz: Quiz(ask: "The Sphinx has a king's head. What is its body?", options: [("🦁", "A lion"), ("🐟", "A fish"), ("🐪", "A camel")], right: 0, why: "Yes! A lion's body and a king's head.")),
    Chapter(id: 4, title: "The Magic Words", place: "Saqqara, Egypt", date: "About 2350 BC", icon: "🌙",
        lesson: "Bedtime helps you grow strong.", piece: "dark blue",
        intro: [
            Page(.narrator, .wide, "Night came. A thousand stars twinkled over the pyramid of King Unas."),
            Page(.king, .king, "Shhh. I am King Unas. My pyramid is small outside, but inside, the walls can talk!"),
            Page(.noar, .noar, "Talking walls? How?"),
            Page(.king, .king, "With picture writing! We call the pictures hieroglyphs. They are magic words, to keep me safe."),
            Page(.mum, .noar, "It's getting late, Noar. One more adventure, and then it's bedtime."),
            Page(.kian, .family, "Teeth all clean! Night night, Noar!"),
            Page(.noar, .duo, "But I'm not tired! Yaaawn. Okay, maybe a little bit."),
        ],
        outro: [
            Page(.noar, .treasure, "The dark blue piece! It glows like the night sky."),
            Page(.mummy, .mummies, "We have not slept for so long. Now we forget things, and we bump into walls."),
            Page(.noar, .noar, "So that's why Mum and Dad want me to go to bed!"),
            Page(.dad, .noar, "That's right. When you sleep, your body grows and your brain remembers. Good night, explorer."),
            Page(.narrator, .cat, "Miu curled up beside Noar, and the stars on the ceiling watched over them."),
        ],
        facts: [
            Fact(title: "Writing on the walls", short: "These are some of the oldest magic words!", long: "The pyramid of Unas was the first to have writing inside. We call it the Pyramid Texts. They are spells to help the king travel to the stars."),
            Fact(title: "A ceiling of stars", short: "Look up! The ceiling is full of stars!", long: "The ceiling of the king's room is painted like the night sky, with rows of golden stars. The Egyptians believed that the king would live among them."),
            Fact(title: "How to wrap a mummy", short: "Making a mummy took about seventy days!", long: "First, the body was dried with a special salt. Then it was wrapped in many layers of linen cloth. The Egyptians believed the person would need their body in the next life."),
        ],
        quiz: Quiz(ask: "What are Egyptian picture letters called?", options: [("🍝", "Spaghetti"), ("𓂀", "Hieroglyphs"), ("🎵", "Songs")], right: 1, why: "Yes! Hieroglyphs. Hi-ro-gliffs!")),
    Chapter(id: 5, title: "The Queens of Kush", place: "Meroë, Sudan", date: "About 2,000 years ago", icon: "👑",
        lesson: "When it's time to go, come when you're called.", piece: "green",
        intro: [
            Page(.narrator, .wide, "The boat sailed far, far up the Nile, to the red sands of Sudan. Pointy pyramids stood everywhere!"),
            Page(.noar, .pyramid, "They are so steep! Like giant pencils!"),
            Page(.king, .king, "Welcome to Meroë! I look after the pyramids of the kingdom of Kush."),
            Page(.king, .pyramid, "Strong queens ruled here. Each one was called Kandake. They led armies and built temples!"),
            Page(.dad, .noar, "This is the last piece, Noar. When we call you, please come straight back."),
            Page(.noar, .duo, "I promise! Come on, Miu, one last run!"),
        ],
        outro: [
            Page(.noar, .treasure, "The green piece! Now all six are together!"),
            Page(.narrator, .room, "Click, click, click! The Sun Amulet was whole again. Golden light filled every pyramid."),
            Page(.mummy, .mummies, "Aaah. At last. Thank you, Noar. Sweet dreams, everybody."),
            Page(.mum, .family, "Noar! Kian! Time to go home!"),
            Page(.noar, .noar, "Coming, Mum! Coming, Dad!"),
            Page(.narrator, .family, "Noar ran straight back for a great big family hug. And now, the long trip home could begin."),
        ],
        facts: [
            Fact(title: "More than Egypt!", short: "Sudan has more pyramids than Egypt!", long: "The people of Kush built more than 200 pyramids in Sudan. They are smaller than Egypt's pyramids, but much steeper."),
            Fact(title: "Warrior queens", short: "Queen Amanirenas stood up to the Romans!", long: "A queen of Kush was called a Kandake. Queen Amanirenas led her army against the Romans about 2,000 years ago, and then she made peace with them."),
            Fact(title: "The lion god", short: "A lion god protected the kingdom!", long: "The people of Kush had a lion god called Apedemak. He was strong and brave. You can still see him carved on temple walls in Sudan."),
        ],
        quiz: Quiz(ask: "What was a queen of Kush called?", options: [("👑", "Kandake"), ("🥞", "Pancake"), ("🐈", "Miu")], right: 0, why: "Yes! A Kandake. A strong queen!")),
    Chapter(id: 6, title: "Home to Gurrakoc", place: "Gurrakoc, Istog, Kosovo", date: "Today", icon: "🏡",
        lesson: "Home is where your family is.", piece: "",
        intro: [
            Page(.narrator, .sail, "The family sailed back down the Nile, past every pyramid. The river grew wider and wider."),
            Page(.noar, .sail, "Look, Kian! Water everywhere! Is that the sea?"),
            Page(.dad, .sail, "It is! The Nile ends here, in the Mediterranean Sea. Wave goodbye to Egypt, boys!"),
            Page(.narrator, .fly, "Across the water, an airplane was waiting. Seat belts on! Up, up, up, into the clouds!"),
            Page(.kian, .fly, "Look! Mountains! Big, big mountains!"),
            Page(.mum, .home, "Here we are, boys. Gurrakoc, near Istog. Our home!"),
            Page(.noar, .duo, "Oh no, Miu! Three little mummies hid in my suitcase! They want one more hug. Run!"),
        ],
        outro: [
            Page(.noar, .home, "We made it! We're home!"),
            Page(.narrator, .family, "Mum Dina, Dad John and Kian gave Noar the biggest hug in the whole world."),
            Page(.dad, .family, "You were brave, you were kind, and you listened. We are so proud of you, Noar."),
            Page(.narrator, .duo, "And the three little mummies? They curled up in the hay, and slept."),
        ],
        facts: [
            Fact(title: "A young country", short: "Kosovo is one of the youngest countries in the world!", long: "Kosovo became an independent country on the 17th of February, 2008. The pyramids are more than four thousand years older!"),
            Fact(title: "Mountains and rivers", short: "The White Drin river starts in these mountains!", long: "The White Drin river begins near the city of Peja, not far from Istog, with a big waterfall. Its water travels all the way to the Adriatic Sea."),
            Fact(title: "Say hello!", short: "Hello in Albanian is përshëndetje!", long: "Most people in Kosovo speak Albanian. You can say përshëndetje, which means hello, and faleminderit, which means thank you."),
        ],
        quiz: Quiz(ask: "Where does the Nile end?", options: [("🌊", "In the sea"), ("🏔️", "On a mountain"), ("🛁", "In a bathtub")], right: 0, why: "Yes! It flows into the Mediterranean Sea.")),
]

/// The last stop on the map: a short story, no run
let swiss = Chapter(id: 7, title: "Home in Switzerland", place: "Switzerland", date: "Where Noar lives now", icon: "🏔️", lesson: "", piece: "",
    intro: [
        Page(.narrator, .fly, "When the holiday was over, the airplane flew over snowy mountains to Switzerland, where Noar lives now."),
        Page(.noar, .alps, "I have two homes, Miu! One in Gurrakoc, and one right here."),
        Page(.kian, .alps, "Up, up, up! Kian wants to go up!"),
        Page(.mum, .alps, "Home is wherever we are together."),
        Page(.narrator, .alps, "That night Noar dreamed of pyramids, sleepy mummies, and the next adventure. The end."),
    ], outro: [], facts: [], quiz: Quiz(ask: "", options: [], right: 0, why: ""))
func stop(_ i: Int) -> Chapter { i < chapters.count ? chapters[i] : swiss }
