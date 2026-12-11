import Link from "next/link";
import type { ReactNode } from "react";
import Flags from "./components/Flags";
import NoarAvatar from "./components/NoarAvatar";
import TreasureGame from "./components/TreasureGame";

const games: { emoji: ReactNode; name: string; text: string; color: string; href?: string }[] = [
  {
    emoji: <NoarAvatar size={56} />,
    name: "Pyramid Adventure 3D",
    text: "Walk inside the Great Pyramid with Noar and discover its secrets!",
    color: "#e76f51",
    href: "/pyramid",
  },
  { emoji: "🔺", name: "Pyramid Stack", text: "Build the tallest pyramid without it toppling!", color: "#ff6b6b" },
  { emoji: "🧩", name: "Mummy Maze", text: "Find your way out before the mummy wakes up.", color: "#4ecdc4" },
  { emoji: "🐪", name: "Camel Race", text: "Zoom across the dunes on the fastest camel.", color: "#ffb703" },
  { emoji: "🔎", name: "Hieroglyph Hunt", text: "Crack the secret picture code.", color: "#9b5de5" },
];

export default function Home() {
  return (
    <main>
      <section className="hero">
        <div className="sun" aria-hidden="true" />
        <div className="cloud cloud-1" aria-hidden="true" />
        <div className="cloud cloud-2" aria-hidden="true" />

        <h1 className="title">
          {"NOAR".split("").map((letter, i) => (
            <span key={i} style={{ animationDelay: `${i * 0.15}s` }}>
              {letter}
            </span>
          ))}
          <small>&apos;s Pyramid Games</small>
        </h1>
        <p className="tagline">Adventures, puzzles and treasure in the desert! 🏜️</p>
        <div className="hero-flags">
          <Flags height={30} />
        </div>
        <Link href="/pyramid" className="cta">
          ▶ Explore the Great Pyramid in 3D
        </Link>

        <div className="pyramids" aria-hidden="true">
          <div className="pyramid pyramid-small" />
          <div className="pyramid pyramid-big" />
          <div className="pyramid pyramid-mid" />
        </div>
        <div className="sand" aria-hidden="true" />
      </section>

      <section className="section">
        <h2>Play now: Find the Treasure! 💎</h2>
        <TreasureGame />
      </section>

      <section className="section">
        <h2>Games 🎮</h2>
        <div className="cards">
          {games.map((game) => {
            const content = (
              <>
                <span className="card-emoji">{game.emoji}</span>
                <h3>{game.name}</h3>
                <p>{game.text}</p>
                <span className="badge">{game.href ? "Play now ▶" : "Coming soon"}</span>
              </>
            );
            return game.href ? (
              <Link key={game.name} href={game.href} className="card" style={{ background: game.color }}>
                {content}
              </Link>
            ) : (
              <article key={game.name} className="card" style={{ background: game.color }}>
                {content}
              </article>
            );
          })}
        </div>
      </section>

      <footer className="footer">
        <p>Made with ❤️ for Noar</p>
        <Flags height={22} />
      </footer>
    </main>
  );
}
