"use client";

import Link from "next/link";
import { useEffect, useRef, useState } from "react";
import Flags from "../components/Flags";
import NoarAvatar from "../components/NoarAvatar";
import type { PyramidEngine } from "./engine/engine";
import { STOPS, type Era, type ViewMode } from "./engine/tour";
import styles from "./explorer.module.css";

const VIEWS: { id: ViewMode; label: string }[] = [
  { id: "whole", label: "🔺 Whole" },
  { id: "xray", label: "👻 See-through" },
  { id: "exploded", label: "💥 Exploded" },
];

export default function PyramidExplorer() {
  const mountRef = useRef<HTMLDivElement>(null);
  const engineRef = useRef<PyramidEngine | null>(null);
  const panelRef = useRef<HTMLElement>(null);
  const [stop, setStop] = useState(0);
  const [walking, setWalking] = useState(false);
  const [view, setView] = useState<ViewMode>("whole");
  const [era, setEra] = useState<Era>("now");
  const [follow, setFollow] = useState(true);
  const [ready, setReady] = useState(false);

  useEffect(() => {
    let disposed = false;
    let engine: PyramidEngine | null = null;
    // Load Three.js only in the browser, after the page has appeared
    import("./engine/engine").then(({ PyramidEngine }) => {
      if (disposed || !mountRef.current) return;
      engine = new PyramidEngine(mountRef.current, {
        onWalkStart: (i) => {
          setStop(i);
          setWalking(true);
        },
        onArrive: () => setWalking(false),
        onViewChange: setView,
        onEraChange: setEra,
        onFollowChange: setFollow,
      });
      engineRef.current = engine;
      setReady(true);
      measurePanel();
    });

    // Tell the 3D scene how much of the screen the speech panel covers
    const measurePanel = () => {
      const panel = panelRef.current;
      if (!panel || !engine) return;
      const r = panel.getBoundingClientRect();
      const docked = r.width < window.innerWidth * 0.6;
      engine.setInsets(docked ? r.right : 0, docked ? 0 : window.innerHeight - r.top);
    };
    const observer = new ResizeObserver(measurePanel);
    if (panelRef.current) observer.observe(panelRef.current);
    window.addEventListener("resize", measurePanel);
    return () => {
      disposed = true;
      observer.disconnect();
      window.removeEventListener("resize", measurePanel);
      engine?.dispose();
      engineRef.current = null;
    };
  }, []);

  const current = STOPS[stop];
  const isLast = stop === STOPS.length - 1;
  const go = (i: number) => engineRef.current?.goToStop(i);

  return (
    <div className={styles.explorer}>
      <div ref={mountRef} className={styles.canvas} />
      {!ready && <div className={styles.loading}>Building the pyramid… 🔺</div>}

      <header className={styles.topBar}>
        <Link href="/" className={styles.home}>
          ← Home
        </Link>
        <h1 className={styles.title}>Noar&apos;s Pyramid Adventure</h1>
      </header>

      <div className={styles.controls}>
        <div className={styles.group} role="group" aria-label="Pyramid view">
          {VIEWS.map((v) => (
            <button
              key={v.id}
              className={view === v.id ? styles.active : ""}
              onClick={() => engineRef.current?.setView(v.id)}
              aria-pressed={view === v.id}
            >
              {v.label}
            </button>
          ))}
        </div>
        <div className={styles.group} role="group" aria-label="Time">
          <button
            className={era === "then" ? styles.active : ""}
            onClick={() => engineRef.current?.setEra("then")}
            aria-pressed={era === "then"}
          >
            ⏳ Long ago
          </button>
          <button
            className={era === "now" ? styles.active : ""}
            onClick={() => engineRef.current?.setEra("now")}
            aria-pressed={era === "now"}
          >
            📷 Today
          </button>
        </div>
        <div className={styles.group} role="group" aria-label="Camera">
          <button
            className={!follow ? styles.active : ""}
            onClick={() => engineRef.current?.showWholePyramid()}
          >
            🔭 See it all
          </button>
          <button className={follow ? styles.active : ""} onClick={() => engineRef.current?.setFollow(true)}>
            🎯 Follow Noar
          </button>
        </div>
      </div>

      <section ref={panelRef} className={styles.panel} aria-live="polite">
        <div className={styles.panelHead}>
          <div className={styles.avatar} aria-hidden="true">
            <NoarAvatar size={52} />
          </div>
          <div>
            <p className={styles.speaker}>
              Noar <Flags height={12} />
            </p>
            <h2 className={styles.stopTitle}>
              {current.emoji} {current.title}
            </h2>
          </div>
          <span className={styles.counter}>
            {stop + 1} / {STOPS.length}
          </span>
        </div>

        <div className={styles.speech}>
          {walking ? (
            <p className={styles.walking}>🚶 {current.walking}</p>
          ) : (
            current.lines.map((line) => <p key={line}>{line}</p>)
          )}
        </div>

        <div className={styles.nav}>
          <button className={styles.navButton} onClick={() => go(stop - 1)} disabled={stop === 0 || !ready}>
            ◀ Back
          </button>
          <div className={styles.dots}>
            {STOPS.map((s, i) => (
              <button
                key={s.title}
                className={`${styles.dot} ${i === stop ? styles.dotActive : ""}`}
                onClick={() => go(i)}
                title={s.title}
                aria-label={`Go to ${s.title}`}
                disabled={!ready}
              >
                {i + 1}
              </button>
            ))}
          </div>
          <button className={`${styles.navButton} ${styles.next}`} onClick={() => go(isLast ? 0 : stop + 1)} disabled={!ready}>
            {isLast ? "Start again ↺" : "Next ▶"}
          </button>
        </div>
        <p className={styles.hint}>Drag to look around · Scroll or pinch to zoom · Tap the yellow numbers to send Noar there</p>
      </section>
    </div>
  );
}
