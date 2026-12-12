# Angry Pigeons

This repository contains two related implementations:

- **Browser prototype** (repository root): HTML/CSS/JavaScript game prototype using Supabase for cloud progress and Vercel static hosting.
- **Godot local backend starter** (`godot-backend/`): GDScript persistence layer using SQLite through the godot-sqlite GDExtension.

## Browser prototype

### Stack
- HTML, CSS, JavaScript ES modules
- Supabase JS v2 via esm.sh
- Supabase PostgreSQL, anonymous auth, Row Level Security, and RPCs
- Vercel static hosting

### Supabase setup
1. Open Authentication → Sign In / Providers in the Supabase dashboard.
2. Enable **Anonymous Sign-Ins**. The game creates an anonymous player identity; there is no login screen.
3. The browser uses only the Supabase publishable key. Never put a service-role key or database password in client code.
4. Consider CAPTCHA and rate limits before public promotion.

### Run locally
Serve the repository root with any static server, for example `npx serve .`. ES modules require HTTP; do not open the page directly with `file://`.

### Gameplay scope
This is a playable browser prototype, not a Godot export. It demonstrates slingshot aiming, basic projectile movement/collisions, three levels, scoring, attempts, progression, and settings. Production game physics, assets, sound, and final level layouts still belong in the Godot project.

## Godot backend starter

See [godot-backend/README.md](godot-backend/README.md) for the pinned Godot 4.7.1 and SQLite extension setup, Autoload configuration, smoke test, and usage examples.

**Important:** the Godot backend starter is a local SQLite persistence layer. It does not implement cloud authentication, online saves, multiplayer, or leaderboards. It is separate from the Supabase-connected browser prototype.
