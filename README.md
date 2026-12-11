# Noar's Pyramid Games

A playful games-and-pyramids site for Noar, built with Next.js.

- `/` — home page with the Find the Treasure mini-game
- `/pyramid` — a 3D Great Pyramid (Three.js). Noar walks a 12-stop tour through its
  chambers and explains their history. You can view it whole, see-through or exploded,
  and as it looks today or long ago.

The 3D code lives in `app/pyramid/engine/`: `world.ts` (pyramid and interior layout),
`noar.ts` (the character; colours at the top), `tour.ts` (what Noar says at each stop),
`engine.ts` (camera, walking, view modes).

## Run it locally

```bash
npm install
npm run dev
```

Then open http://localhost:3000.

## Deploy to Vercel

1. Push this repo to GitHub.
2. In Vercel, choose **Add New → Project** and import the repo.
3. Keep the defaults (Framework: Next.js, Build: `npm run build`) and click **Deploy**.

No environment variables or extra config are needed.
