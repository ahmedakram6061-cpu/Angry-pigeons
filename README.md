# Angry Pigeons — Cloud-enabled web prototype

A small browser-playable prototype connected to the Angry Pigeons Supabase project.

## Stack
- HTML/CSS/JavaScript (ES modules)
- Supabase JS v2 via esm.sh
- Supabase PostgreSQL, anonymous auth, RLS, and RPCs
- Vercel static hosting

## Supabase setup
1. Open Authentication → Sign In / Providers in the Supabase dashboard.
2. Enable **Anonymous Sign-Ins**. The game creates an anonymous player identity; there is no login screen.
3. The browser uses only the Supabase publishable key. Never put a service-role key or database password in client code.
4. Consider CAPTCHA and rate limits before public promotion.

## Run locally
Serve this folder with any static server, for example `npx serve .`. ES modules require HTTP; do not open the page directly with `file://`.

## Gameplay scope
This is a playable browser prototype, not a Godot export. It demonstrates slingshot aiming, basic projectile movement/collisions, three levels, scoring, attempts, progression, and settings. Production game physics, assets, sound, and final level layouts still belong in the Godot project.
