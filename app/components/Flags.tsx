/* eslint-disable @next/next/no-img-element -- tiny inline SVG data, nothing for next/image to optimise */
import { FLAGS, flagDataUrl } from "../flags";

/** Noar's three flags in a row. */
export default function Flags({ height = 24, className }: { height?: number; className?: string }) {
  return (
    <span className={className} style={{ display: "inline-flex", gap: height * 0.3, alignItems: "center" }}>
      {FLAGS.map((f) => (
        <img
          key={f.id}
          src={flagDataUrl(f.svg)}
          alt={`Flag of ${f.name}`}
          title={f.name}
          width={Math.round(height * f.aspect)}
          height={height}
          style={{ borderRadius: 3, boxShadow: "0 0 0 2px rgba(59, 42, 26, 0.85)" }}
        />
      ))}
    </span>
  );
}
