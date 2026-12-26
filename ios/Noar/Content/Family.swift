import Foundation

/// One thing somebody says. `motto` is an Albanian saying shown on screen but not read by the English voice, so a grown-up can read it. `flag` raises the flag of the country where they live now. `ink` is when the men show their tattoos.
struct Line { var who: Voice, text: String, motto: String?, flag: Bool, ink: Bool; init(_ w: Voice, _ t: String, _ m: String? = nil, flag f: Bool = false, ink i: Bool = false) { who = w; text = t; motto = m; flag = f; ink = i } }

/// The visit to Gurrakoc: everybody at home, the walk to Dajt, and the family photo
enum Gurrakoc {
    /// The five to meet at the Malsija house
    static let hosts: [Voice] = [.sokol, .marta, .gona, .lulja, .astrit]
    /// The grandparents wait in front of the house
    static let welcome: [Line] = [
        Line(.marta, "Noar! My heart! Welcome home! Come here, your Grandmother Marta needs a hug.", "Mirë se erdhe në shtëpi!"),
        Line(.sokol, "Welcome to Gurrakoc, my boy! I am your Grandfather Sokol. Do you know what we have here?"),
        Line(.sokol, "We have chickens! They give us fresh eggs every day, and you can pick them yourself."),
        Line(.marta, "We have two dogs, Noizy and Tayna. They love to run and play with you!"),
        Line(.sokol, "And we have a garden full of vegetables: tomatoes, carrots, cabbages and big pumpkins."),
        Line(.noar, "Chickens, dogs and vegetables? This is the best place in the world!"),
        Line(.sokol, "Ha ha! Then come and find me in the garden, behind the house. First say hello to everybody!")]
    static func talk(_ v: Voice, flowers: Int = 0) -> [Line] {
        switch v {
        case .mum: [
            Line(.mum, "This is the home of the Malsija family, Noar. Walk around and say hello to everybody!"),
            Line(.mum, "And do not forget the chickens. They live in the garden, behind the house.")]
        case .lulja: [
            Line(.lulja, "Noar! You are here! It's me, your Aunt Lulja."),
            Line(.lulja, "I was born right here in Gurrakoc. The hay bales were our castle, and the sheep were our dragons!"),
            Line(.noar, "Dragons that say baa?"),
            Line(.lulja, "The very scariest kind! And now I live in Switzerland, just like you. Look, our flag!", flag: true)]
        case .sokol: [
            Line(.sokol, "There you are, Noar! This is my garden. Every bed has its own plants, and you even have a bed of your own."),
            Line(.noar, "Can I plant something too, Grandfather?"),
            Line(.sokol, "Of course! Take the big basket, and pick everything on my list. Stop at every bed, and I will tell you what grows there! We need three fresh eggs from the chickens, too. Noizy and Tayna will go with you."),
            Line(.sokol, "And listen, I will teach you something."),
            Line(.sokol, "Take one stick. Snap! It breaks. Now hold ten sticks together. Nobody can break them. That is a family."),
            Line(.sokol, "Remember our saying: together we are strong.", "Bashkimi bën fuqinë"),
            Line(.sokol, "A family is like a tree, too. The roots are here in Gurrakoc. The branches reach all the way to Switzerland!")]
        case .marta: [
            Line(.marta, "Have you eaten, my heart? The flija is still warm! I make it with our own fresh eggs."),
            Line(.noar, "Yes please, Grandmother!"),
            Line(.marta, "Such good manners! A kind word can open even an iron door.", "Fjala e mirë hap derën e hekurt"),
            Line(.marta, "And here is my advice. When Mum and Dad speak, listen with your ears and with your heart.")]
        case .astrit: [
            Line(.astrit, "Hey, Noar! I'm your Uncle Astrit, and this is Teta Lona. I was born right here in Gurrakoc."),
            Line(.astrit, "Now Teta Lona and I live in Sweden, far up in the north. Look, there goes the Swedish flag!", flag: true),
            Line(.lona, "In Sweden we say hej! It means hello. In winter there is so much snow, and we think of you all."),
            Line(.noar, "Hej, Teta Lona! And what do you do there, Uncle Astrit?"),
            Line(.astrit, "I'm a software engineer. I tell computers what to do, one small step at a time. And do you know what I built? This game! I built it for you."),
            Line(.astrit, "You can build things too. Start small, and never give up. Drop by drop, a river is made.", "Pika-pika bëhet lumi")]
        case .gona: [
            Line(.gona, "There's my favourite explorer! I'm your Aunt Gona, the eldest. I was born right here in Gurrakoc, and I looked after all the little ones!"),
            Line(.gona, "Today I live in Switzerland, like you and Aunt Lulja. But every summer, my heart flies back here.", flag: true),
            Line(.gona, "When a guest comes to our door, we share three things: bread, salt and our heart.", "Bukë, kripë e zemër"),
            Line(.noar, "Even if the guest is a mummy?"),
            Line(.gona, "Ha! Especially a hungry mummy! Now go on, your grandparents are waiting for you.")]
        case .lona: [
            Line(.lona, "It is so good to see you, Noar! Come and visit us in Sweden one day. We will build a snow pyramid!")]
        case .dad: [
            Line(.dad, "You said hello to everyone and you listened. Well done! Now you may walk to Dajt, where Mum's family lives. The road starts here, on the left of our house."),
            Line(.dad, "It's only 300 metres. Stay on the path, hold Kian's hand, and stop when I say stop. Deal?"),
            Line(.noar, "Deal, Dad!"),
            Line(.kian, "Flowers! Kian wants flowers!")]
        case .beni: [
            Line(.beni, "Welcome, Noar! Welcome, Kian! I'm Daja Beni. Daja means your mum's brother.", "Mirë se erdhët!"),
            Line(.beni, flowers > 0 ? "And you brought \(flowers == 1 ? "a flower" : "\(flowers) flowers")! Thank you, that is so kind." : "You walked all this way on your own legs! You are getting so big."),
            Line(.mum, "This is my family's home, Noar. The Bibaj family lives here, further along the road from the Malsija house."),
            Line(.noar, "So I have family at both ends of the road!"),
            Line(.beni, "That's right! We are familja Bibaj, and we are nine strong men. We are coming to the Malsija house with you, to play tug of war!"),
            Line(.kian, "Rope! Rope! Kian pull!")]
        case .besnik: [Line(.besnik, "Hello, Noar! I'm Besniku. One day we will win that rope game. One day!")]
        case .burim: [Line(.burim, "Hi, Noar! I'm Burimi. I ate two whole plates of flija, and you still pulled me over!")]
        case .agron: [Line(.agron, "Hello, Noar! I'm Agron. Have you seen the word on my arm? It says Malsija!")]
        case .bekim: [Line(.bekim, "Noar, my friend! I'm Bekim. When I hold a rope, I never let go.")]
        case .ndreca: [Line(.ndreca, "Hi, Noar! I'm Ndreca. See the mountains on my arm? They are our mountains.")]
        case .zef: [Line(.zef, "Welcome, Noar! I'm Zef. I am seventy years old, and I still pull the rope!")]
        case .blerim: [Line(.blerim, "Hi, Noar! I'm Blerimi. Shall we have a jumping contest?")]
        case .teodor: [Line(.teodor, "Hello, Noar! I'm Teodori. Breathe slowly, then pull. That is my secret.")]
        case .ferdinand: [Line(.ferdinand, "Noar! I'm Ferdinandi. What does a sheep drive? A Lamb-orghini!")]
        case .anton: [Line(.anton, "Hello! I'm Antoni. I am as strong as an ox, but the Malsija family is stronger!")]
        case .kastriot: [Line(.kastriot, "Hi down there, Noar! I'm Kastrioti. I can see the Malsija house from up here!")]
        case .uka: [Line(.uka, "Welcome, boys! I'm Uka. A good friend is worth more than a good win.")]
        default: []
        }
    }
    static let ownBed = "This bed is yours, Noar. Put a tomato plant in the soil, then give it water, and watch it grow!"
    /// Babi John sits next to him in the car
    static let belts = "Seat belts on, boys! In real life only grown-ups drive, but today you may help me. We stay on the right side. Follow the yellow arrows!"
    /// Babi John comes into the garden when the basket is full
    static let garden: [Line] = [
        Line(.dad, "Noar! You found everything on Grandfather's list! Did you pick all of this by yourself?"),
        Line(.noar, "Yes, Babi! I picked every one myself!"),
        Line(.dad, "See how good it is to plant! You put a tiny seed in the soil of Gurrakoc, and nature gives you back a whole basket."),
        Line(.dad, "Plants give us food and clean air, and the bees love their flowers. When we look after nature, nature looks after us.", "Kujdesu për natyrën"),
        Line(.dad, "So every time we come home to Gurrakoc, let's plant something new together. Deal?"),
        Line(.noar, "Deal, Babi!"),
        Line(.dad, "You worked hard and you did it all yourself. I have something for you!")]
    /// Before the tug of war, and after it. Familja Malsija always wins. `flag` is the moment of the crown.
    static let ready: [Line] = [
        Line(.beni, "Nine against nine! Today familja Bibaj will win. We are very strong!"),
        Line(.gona, "Noar, you stand in front. You lead us! And little Kian holds the end."),
        Line(.sokol, "Tap as fast as you can, Noar. Ready? One, two, three, pull!")]
    static let won: [Line] = [
        Line(.beni, "Oh no! You win again! Familja Malsija always wins!"),
        Line(.gona, "And now, the crown! Noar, you are the king of the game!", flag: true),
        Line(.besnik, "We pulled with all our power! Noar, how do you do it?"),
        Line(.noar, "We win because we have tattoos!", ink: true)]
    /// The players, one after the other, before the match
    enum Intro { case team(Bool), player(Voice) }
    static let intro: [Intro] = { let l = TugOfWar.line, n = TugOfWar.bibaj.count; return [.team(false)] + l.prefix(n).map { .player($0) } + [.team(true)] + l.dropFirst(n).map { .player($0) } }()
    static func nick(_ v: Voice) -> String {
        switch v {
        case .burim: "Quick feet"; case .beni: "Mum Dina's brother"; case .besnik: "Big power"; case .blerim: "Always laughing"; case .teodor: "Cool and calm"; case .ferdinand: "The joker"; case .anton: "Strong as an ox"; case .kastriot: "Tall as a tower"; case .uka: "The wise one"
        case .zef: "The eldest, and still strong"; case .sokol: "Strong as a falcon"; case .ndreca: "Arms of steel"; case .agron: "Strong as a bear"; case .bekim: "Never lets go"; case .dad: "Noar and Kian's dad"; case .astrit: "He built this game"; case .kian: "Little brother, big heart"; case .noar: "Our leader!"
        default: "" }
    }
    static let photo: [Line] = [
        Line(.sokol, "Look at us! Everybody together. This is familja Malsija!"),
        Line(.marta, "Wherever you go, Noar, to Egypt or to Switzerland, this door is always open."),
        Line(.astrit, "Everybody look here. Three, two, one. Smile!")]
}
