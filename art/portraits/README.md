# Portraits for the conversation box

Drop square PNGs here, named for who speaks. scripts/talk.gd shows one beside the lines when it exists, and leaves the
box as before when it does not.

- `nell.png`, `tally.png`, `veya.png`, `pike.png`, `gus.png` (Dr. Gus Ferro), `miren.png`, `roan.png`: the seven (ids from scripts/cast.gd).
- `you.png`: the player's own lines (GIVE and ASK menus).
- Optional moods: `<id>_<mood>.png` (`miren_angry.png`), shown for a line node in talk_lines.gd that carries
  `"mood": "angry"`; falls back to `<id>.png`.

512 x 512 is plenty (drawn at 176 px). Head and shoulders, dark plain background, one style for everyone.
Original faces only: nobody who looks like a real person. Reload the project in Godot after adding files so they import.
