"use client";

import { useState } from "react";

const PYRAMIDS = 3;

// Called only when the player clicks, so the server and browser render the same page.
function hideTreasure() {
  return Math.floor(Math.random() * PYRAMIDS);
}

export default function TreasureGame() {
  const [treasure, setTreasure] = useState<number | null>(null);
  const [picked, setPicked] = useState<number | null>(null);
  const [score, setScore] = useState(0);
  const [tries, setTries] = useState(0);

  function pick(index: number) {
    if (picked !== null) return;
    const spot = hideTreasure();
    setTreasure(spot);
    setPicked(index);
    setTries((t) => t + 1);
    if (spot === index) setScore((s) => s + 1);
  }

  function playAgain() {
    setTreasure(null);
    setPicked(null);
  }

  const won = picked !== null && picked === treasure;

  return (
    <div className="game">
      <p className="game-help">
        The treasure is hidden inside one of the pyramids. Which one will you open?
      </p>

      <div className="game-board">
        {Array.from({ length: PYRAMIDS }, (_, i) => {
          const revealed = picked !== null;
          const hasTreasure = revealed && treasure === i;
          return (
            <button
              key={i}
              className={`game-pyramid ${revealed ? "open" : ""} ${picked === i ? "chosen" : ""}`}
              onClick={() => pick(i)}
              disabled={revealed}
              aria-label={`Open pyramid ${i + 1}`}
            >
              <span className="game-pyramid-shape" />
              <span className="game-prize">{revealed ? (hasTreasure ? "💎" : "🦂") : "❓"}</span>
            </button>
          );
        })}
      </div>

      <p className="game-message" aria-live="polite">
        {picked === null
          ? "Tap a pyramid!"
          : won
            ? "You found the treasure! 🎉"
            : "Oops, a scorpion! Try again 🦂"}
      </p>

      <div className="game-footer">
        <span className="score">
          💎 {score} / {tries}
        </span>
        {picked !== null && (
          <button className="play-again" onClick={playAgain}>
            Play again
          </button>
        )}
      </div>
    </div>
  );
}
