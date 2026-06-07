# Audio Brief — for the composer

The code references sounds **by name only** (e.g. `play_sfx(sfx_correct)`).
You fill the numeric ids in PICO-8's SFX/Music editor and map them in
`luminary/audio.lua`. Until assigned, ids are `-1` (safe silence).

## Shared SFX slots

| name           | id  | trigger        | ~frames | feel                |
|----------------|-----|----------------|---------|---------------------|
| sfx_ui_move    | TBD | cursor move    | 4–6     | soft tick           |
| sfx_ui_select  | TBD | confirm        | 6–10    | bright blip         |
| sfx_correct    | TBD | right answer   | 10–16   | rewarding chime     |
| sfx_wrong      | TBD | wrong answer   | 8–12    | gentle, not harsh   |
| sfx_levelup    | TBD | phase up       | 20–30   | triumphant          |

## Music tracks (per state)

| name      | id  | state     | mood                |
|-----------|-----|-----------|---------------------|
| mus_title | TBD | title     | inviting loop       |
| mus_play  | TBD | gameplay  | driving, low-key    |
| mus_win   | TBD | victory   | short sting         |
| mus_lose  | TBD | game over | short sting         |

Game-specific slots (e.g. `sfx_stomp` for Tom's) are appended per game
during that game's audio sprint.
