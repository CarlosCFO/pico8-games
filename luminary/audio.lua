-- luminary/audio.lua
-- luminary engine // audio interface -- the composer fills the ids in pico-8.
-- author: yosef ben abraham
--
-- the game NEVER calls sfx(7) directly; it calls play_sfx(sfx_correct).
-- so the musician can rearrange slots freely without touching code.
-- ids start at -1 (silent + safe) until assigned. see docs/AUDIO-BRIEF.md

-- shared ui / feedback slots (assign in S4)
sfx_ui_move=-1
sfx_ui_select=-1
sfx_correct=-1
sfx_wrong=-1
sfx_levelup=-1
-- game-specific slots are appended per game during its audio sprint

-- music tracks per state (assign in S4)
mus_title=-1
mus_play=-1
mus_win=-1
mus_lose=-1

-- fail-safe wrappers: negative id = silence, never an error
function play_sfx(id) if id and id>=0 then sfx(id) end end
function play_music(id) if id and id>=0 then music(id) end end
