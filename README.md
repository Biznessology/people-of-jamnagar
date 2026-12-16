# People of Jamnagar

Walk a 3D, low-poly Jamnagar and meet the city's founders, creators and new friends.

**Live demo:** https://biznessology.github.io/people-of-jamnagar/ (once GitHub Pages is on)

## What's in it

- A walkable city: Lakhota Lake and Lakhota Palace, Bhujiyo Kotho, Bala Hanuman Temple, Darbargadh, Khambhaliya Gate, Digjam Circle, Bedi Port with dhows and flamingos, plus Patel Colony, Gulab Nagar, Indira Colony, Ranjit Sagar Road and Pandit Nehru Marg.
- Avatars for every person with a name tag, a Founder / Creator / Friend-seeker badge and a "Looking for…" bubble.
- **Become visible** — add a profile and your avatar stands where you are.
- **Find (F)** — everyone, sorted by distance; tap to jump to them.
- **Map (M)** — minimap plus a full city map; tap anywhere to jump.
- **Plans (P)** — meetups appear as glowing markers; RSVP and share on WhatsApp.
- Controls: WASD / arrow keys, Shift to run, drag to look, E to interact. On phones: joystick + drag.

## Running it

It's a single `index.html` with no build step. Open it in a browser, or serve the folder:

```bash
python3 -m http.server 8000
```

Three.js r128 loads from cdnjs.

## Data and sign-in

Backend: **Supabase** (project `muclhjvaphhvdsreksct`, Mumbai). Sign-in is **Google only**.

- `supabase/schema.sql` — tables, row-level security, limits and triggers. Run once in the SQL Editor.
- `supabase/grants.sql` — table privileges for the `anon` / `authenticated` roles. Run after the schema.
- The publishable key in `index.html` is public by design. Never commit the secret / service-role key.

Guests can walk the city and see events; profiles, waves, chat and registration need sign-in.
Private chat opens only when two people have waved at each other. Three reports hide a message or event.
To make someone a moderator: `insert into public.moderators (user_id) select id from auth.users where email = 'them@example.com';`

## Roadmap

- Real street map of all of Jamnagar from OpenStreetMap (roads, buildings, lakes, coastline) with 3D extrusion
- Google-Maps-style pan / zoom / search, with a toggle into walk mode
- Shared backend with sign-in
