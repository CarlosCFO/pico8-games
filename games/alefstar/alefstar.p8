pico-8 cartridge // http://www.pico-8.com
version 43
__lua__
-- >8 tab 0 - main
-- apollo 11: core loop, explicit state machine, fail-safe defaults

-- debug system (konami: ヌ●➡️ヌ●➡️ヌ●⧗ヌ●⧗ヌ●…ヌ●★ヌ●…ヌ●★zx)
debug_mode = false
konami_buffer = {}
konami_code = {2,2,3,3,0,1,0,1,4,5}  -- ヌ●➡️ヌ●➡️ヌ●⧗ヌ●⧗ヌ●…ヌ●★ヌ●…ヌ●★zx

-- states (inspirado em p63/p64/p66)
st_menu = 0
st_howto = 1
st_playing = 2
st_paused = 3
st_mini_lesson = 4
st_mini_lesson_words = 5
st_end_screen = 6
st_quit_confirm = 7

-- game parameters
calm_mode = true
game_mode = "adventure"

function _init()
    init_data()
    init_gfx()
    init_ai_ui()
    init_transition()
    init_state_machine()
    set_state(st_menu)
end

function init_state_machine()
    state_handlers = {
        update = {
            [st_menu] = update_menu,
            [st_howto] = update_howto,
            [st_playing] = function() update_gameplay() update_ai_ui() end,
            [st_paused] = update_paused_menu,
            [st_mini_lesson] = update_mini_lesson,
            [st_mini_lesson_words] = update_mini_lesson_words,
            [st_end_screen] = update_end_screen,
            [st_quit_confirm] = update_quit_confirm
        },
        draw = {
            [st_menu] = draw_menu,
            [st_howto] = draw_howto,
            [st_playing] = draw_game_and_ui,
            [st_paused] = function() draw_game_and_ui() draw_paused_menu() end,
            [st_mini_lesson] = draw_mini_lesson,
            [st_mini_lesson_words] = draw_mini_lesson_words,
            [st_end_screen] = draw_end_screen,
            [st_quit_confirm] = function() draw_game_and_ui() draw_quit_confirm() end
        }
    }
end

function set_state(s)
    game_state = s
end

-- input helpers (semantic buttons)
function pull_on() return btn(4) end  -- z/c
function hook_on() return btn(5) end  -- x/v
function confirm_pressed() return btnp(4) or btnp(5) end

-- konami code detection
function update_debug_input()
    if debug_mode then return end
    for i = 6, 1, -1 do
        if konami_buffer[i] then
            konami_buffer[i + 1] = konami_buffer[i]
        end
    end
    local pressed = -1
    for i = 0, 5 do
        if btnp(i) then pressed = i break end
    end
    if pressed >= 0 then
        konami_buffer[1] = pressed
    end
    if #konami_buffer >= #konami_code then
        local match = true
        for i = 1, #konami_code do
            if konami_buffer[i] ~= konami_code[i] then
                match = false
                break
            end
        end
        if match then
            debug_mode = true
            printh("debug mode enabled")
        end
    end
end

function _update()
    update_debug_input()
    update_gfx()
    update_transition()
    local u = state_handlers.update[game_state]
    if not transition.show and u then u() end
end

function _draw()
    cls(0)
    local sx = screen_shake or 0
    camera(sx, sx)
    local skip_gfx = (game_state == st_howto) or (calm_mode and game_mode ~= "adventure")
    if not skip_gfx then draw_gfx() end
    local d = state_handlers.draw[game_state]
    if d then d() end
    draw_transition()
    if debug_mode then draw_debug_info() end
    camera()
end

function draw_debug_info()
    rectfill(0, 0, 60, 30, 0)
    print("debug", 2, 2, 7)
    print("st:"..game_state, 2, 10, 11)
    print("fps:"..stat(7), 2, 18, 12)
end

function draw_game_and_ui()
    draw_gameplay()
    draw_ui()
end

-- start flows
function request_start_mode(mode)
    pending_mode = mode
    transition.step = "howto"
    transition.show = true
    transition.t = 0
    transition.ray = 0
    set_state(st_howto)
end

function start_adventure_mode()
    calm_mode = false
    request_start_mode("adventure")
end

function start_review_mode()
    calm_mode = true
    request_start_mode("review")
end

function start_learn_mode()
    calm_mode = true
    request_start_mode("learn")
end

function action_start_level()
    init_gameplay(pending_mode or "adventure")
    init_ai_ui()
    set_new_objective()
    set_state(st_playing)
end
-->8
-- >8 tab 1 - data
-- apollo 11: pedagogical constants, fail-safe defaults, explicit units

-- text constants (ascii-only pt-br)
text = {
    title = { main = "alef star" },
    hud = {
        score = "pontos: ",
        combo = "combo x",
        powerup = "laser!",
        phase = "fase: ",
        recovering = "recuperando..."
    },
    mini_lesson = {
        title = "nova fase: silabas!",
        prompt = "pressione z para continuar"
    },
    phase_transition = {
        title = "fase 2: silabas!"
    },
    end_screen = {
        title = "kol hakavod!",
        mastered = "itens dominados:",
        practice = "continue praticando:",
        accuracy = "precisao: ",
        gpa = "% - gpa: ",
        grade = "nota: ",
        prompt = "pressione z para voltar"
    },
    paused = {
        title = "pausado",
        continue_opt = "continuar",
        quit_opt = "sair para o menu",
        confirm_title = "sair para o menu?",
        confirm_yes = "sim",
        confirm_no = "nao"
    },
    menu = {
        play = "jogar",
        review = "revisar",
        learn = "aprender",
        by = "yosef ben abraham"
    },
    howto = {
        title = "get ready!",
        tip = "use x para acertar as letras certas >>> ganhe pontos e aprenda hebraico enquanto joga!"
    }
}

-- curriculum storage
curriculum_data = {}
curriculum_index = {}

-- gameplay constants (20% faster base)
player_speed = 1.8
player_lane_change_delay = 4
bullet_speed = 3
enemy_base_speed = 0.30
spawn_interval = 120
apollo_miss_threshold = 3
apollo_hit_recovery = 2

function init_data()
    init_curriculum()
end

function add_curriculum_item(item)
    if item.n == nil then item.n = 0 end
    if item.ef == nil then item.ef = 2.5 end
    if item.interval == nil then item.interval = 1 end
    if item.is_due == nil then item.is_due = true end
    add(curriculum_data, item)
    curriculum_index[item.id] = item
end

function init_curriculum()
    curriculum_data = {}
    curriculum_index = {}
    init_letters()
    init_niqqud()
    init_syllables()
    init_words()
end

function init_letters()
    local letters = {
        {1, "alef", "(glotal)", 1},
        {2, "bet", "(b / v*)", 2},
        {3, "gimel", "(g)", 3},
        {4, "dalet", "(d)", 4},
        {5, "he", "(h)", 5},
        {6, "vav", "(v / o / u)", 6},
        {7, "zayin", "(z)", 7},
        {8, "chet", "(ch)", 8},
        {9, "tet", "(t)", 9},
        {10, "yod", "(y / i)", 10},
        {11, "kaf", "(k / kh*)", 11},
        {12, "kaf sofit", "(kh)", 12},
        {13, "lamed", "(l)", 13},
        {14, "mem", "(m)", 14},
        {15, "mem sofit", "(m)", 15},
        {16, "nun", "(n)", 16},
        {17, "nun sofit", "(n)", 17},
        {18, "samech", "(s)", 18},
        {19, "ayin", "(')", 19},
        {20, "pe", "(p / f*)", 20},
        {21, "pe sofit", "(f)", 21},
        {22, "tsadi", "(ts)", 22},
        {23, "tsadi sofit", "(ts)", 23},
        {24, "qof", "(k)", 24},
        {25, "resh", "(r)", 25},
        {26, "shin/sin", "(sh / s)", 26}
    }
    for i = 1, #letters do
        local l = letters[i]
        add_curriculum_item({
            id = l[1],
            type = "letter",
            name = l[2],
            latin_ref = l[3],
            sprite_id = l[4]
        })
    end
end

function init_niqqud()
    local niqqud_list = {
        {28, "sheva", "(ヌ☉✽ / ゃ▥)", "schwa"},
        {29, "kamatz", "(a)", "a"},
        {30, "patach", "(a)", "a"},
        {31, "segol", "(e)", "e"},
        {32, "chataf kamatz", "(a/o curto)", "a"},
        {33, "chataf patach", "(a)", "a"},
        {34, "chataf segol", "(e)", "e"},
        {35, "tsere", "(れち)", "e"},
        {36, "hiriq", "(i)", "i"},
        {37, "qubuts", "(u)", "u"},
        {38, "holam", "(o)", "o"},
        {39, "shuruk", "(u)", "u"}
    }
    for i = 1, #niqqud_list do
        local n = niqqud_list[i]
        add_curriculum_item({
            id = n[1],
            type = "niqqud",
            name = n[2],
            latin_ref = n[3],
            sound = n[4],
            sprite_id = n[1]
        })
    end
end

function init_syllables()
    local syllables = {
        {101, "a", 1, 30}, {102, "e", 1, 31}, {103, "i", 1, 36}, {104, "o", 1, 38}, {105, "u", 1, 37},
        {106, "ba", 2, 30}, {107, "be", 2, 31}, {108, "bi", 2, 36}, {109, "bo", 2, 38}, {110, "bu", 2, 37},
        {111, "ga", 3, 30}, {112, "ge", 3, 31}, {113, "gi", 3, 36}, {114, "go", 3, 38},
        {115, "da", 4, 30}, {116, "de", 4, 31}, {117, "di", 4, 36}, {118, "do", 4, 38},
        {119, "ha", 5, 30}, {120, "he", 5, 31}, {121, "hi", 5, 36}, {122, "ho", 5, 38},
        {123, "va", 6, 30}, {124, "ve", 6, 31}, {125, "vi", 6, 36}, {126, "vo", 6, 38},
        {127, "za", 7, 30}, {128, "ze", 7, 31}, {129, "zi", 7, 36},
        {130, "cha", 8, 30}, {131, "che", 8, 31}, {132, "chi", 8, 36}, {133, "cho", 8, 38},
        {134, "ta", 9, 30}, {135, "te", 9, 31}, {136, "ti", 9, 36}, {137, "to", 9, 38},
        {138, "ya", 10, 30}, {139, "ye", 10, 31}, {140, "i", 10, 36}, {141, "yo", 10, 38},
        {142, "ka", 11, 30}, {143, "ke", 11, 31}, {144, "ki", 11, 36}, {145, "ko", 11, 38},
        {147, "la", 13, 30}, {148, "le", 13, 31}, {149, "li", 13, 36}, {150, "lo", 13, 38},
        {151, "ma", 14, 30}, {152, "me", 14, 31}, {153, "mi", 14, 36}, {154, "mo", 14, 38},
        {156, "na", 16, 30}, {157, "ne", 16, 31}, {158, "ni", 16, 36}, {159, "no", 16, 38},
        {161, "sa", 18, 30}, {162, "se", 18, 31}, {163, "si", 18, 36}, {164, "so", 18, 38},
        {165, "'a", 19, 30}, {166, "'e", 19, 31}, {167, "'i", 19, 36}, {168, "'o", 19, 38},
        {169, "pa", 20, 30}, {170, "pe", 20, 31}, {171, "pi", 20, 36}, {172, "po", 20, 38},
        {174, "tsa", 22, 30}, {175, "tse", 22, 31}, {176, "tsi", 22, 36}, {177, "tso", 22, 38},
        {179, "qa", 24, 30}, {180, "qe", 24, 31}, {181, "qi", 24, 36}, {182, "qo", 24, 38},
        {183, "ra", 25, 30}, {184, "re", 25, 31}, {185, "ri", 25, 36}, {186, "ro", 25, 38},
        {187, "sha", 26, 30}, {188, "she", 26, 31}, {189, "shi", 26, 36}, {190, "sho", 26, 38},
        {191, "ta", 27, 30}, {192, "te", 27, 31}, {193, "ti", 27, 36}, {194, "to", 27, 38}
    }
    for i = 1, #syllables do
        local s = syllables[i]
        add_curriculum_item({
            id = s[1],
            type = "syllable",
            name = s[2],
            latin_ref = s[2],
            consonant_id = s[3],
            niqqud_id = s[4]
        })
    end
end

function init_words()
    local words = {
        {301, "ima", "mae", {1, 14, 1}},
        {302, "aba", "pai", {1, 2, 1}},
        {303, "saba", "vovo", {18, 2, 1}},
        {304, "savta", "vova", {18, 2, 27, 1}},
        {305, "ach", "irmao", {1, 8}},
        {306, "achot", "irma", {1, 8, 6, 27}},
        {391, "horim", "pais", {5, 6, 25, 14}},
        {392, "tinok", "bebe", {27, 16, 6, 11}},
        {307, "yeled", "menino", {10, 13, 4}},
        {308, "yalda", "menina", {10, 13, 4, 5}},
        {309, "ish", "homem", {1, 26, 5}},
        {310, "isha", "mulher", {1, 26, 19}},
        {311, "chaver", "amigo", {8, 2, 25}},
        {393, "chaverim", "amigos", {8, 2, 25, 14}},
        {312, "mora", "professora", {14, 6, 25, 1}},
        {394, "moreh", "professor", {14, 6, 25}},
        {395, "beit sefer", "escola", {2, 10, 27, 18, 20, 25}},
        {396, "kita", "turma", {11, 10, 27, 5}},
        {397, "hafsaka", "recreio", {5, 20, 18, 11, 5}},
        {398, "tik", "mochila", {27, 10, 11}},
        {399, "shulchan", "mesa", {26, 13, 13, 16}},
        {400, "kise", "cadeira", {11, 26, 16}},
        {401, "delet", "porta", {4, 13, 13, 27}},
        {402, "chalon", "janela", {8, 13, 13, 16}},
        {403, "mita", "cama", {14, 10, 27, 5}},
        {323, "adom", "vermelho", {1, 4, 6, 14}},
        {324, "kachol", "azul", {11, 8, 6, 13}},
        {325, "yarok", "verde", {10, 25, 6, 11}},
        {326, "tsahov", "amarelo", {22, 5, 6, 2}},
        {404, "varod", "rosa", {2, 25, 6, 4}},
        {327, "lavan", "branco", {13, 2, 16}},
        {328, "shachor", "preto", {26, 8, 6, 25}},
        {313, "echad", "um", {1, 8, 4}},
        {314, "shtayim", "dois", {26, 27, 10, 14}},
        {315, "shalosh", "tres", {26, 13, 6, 26}},
        {316, "arba", "quatro", {1, 25, 2, 16}},
        {317, "chamesh", "cinco", {8, 14, 26}},
        {405, "sus", "cavalo", {18, 6, 18}},
        {406, "para", "vaca", {20, 25, 18, 1}},
        {407, "tarnegol", "galo", {27, 25, 25, 3, 6, 13}},
        {329, "le'echol", "comer", {13, 1, 11, 6, 13}},
        {330, "lishtot", "beber", {13, 26, 27, 6, 27}},
        {331, "lalechet", "ir", {13, 13, 11, 27}},
        {332, "lesachek", "brincar", {13, 18, 8, 11}},
        {408, "lashevet", "sentar", {13, 26, 5, 2, 27}},
        {335, "lir'ot", "ver", {13, 25, 1, 6, 27}},
        {337, "ledaber", "falar", {13, 4, 2, 25}},
        {409, "tzeva", "cor", {22, 5, 2, 16}},
        {353, "mayim", "agua", {14, 10, 14}},
        {410, "ochel", "comida", {1, 6, 8, 13}},
        {411, "mis'chak", "jogo", {14, 26, 26, 8, 11}},
        {412, "mamtak", "doce", {14, 14, 27, 11}},
        {339, "ani", "eu", {1, 16, 10}},
        {340, "ata", "voce-m", {1, 27, 5}},
        {341, "at", "voce-f", {1, 27}},
        {342, "hu", "ele", {5, 6}},
        {343, "hi", "ela", {5, 10, 1}},
        {363, "gadol", "grande", {3, 4, 6, 13}},
        {364, "katan", "pequeno", {11, 9, 16}},
        {365, "tov", "bom", {27, 6, 2}},
        {366, "ra", "ruim", {25, 16}},
        {386, "ohev", "amar", {1, 6, 5, 2}},
        {387, "rotse", "querer", {25, 6, 22, 5}},
        {388, "yodea", "saber", {10, 6, 4, 16}},
        {389, "yachol", "poder", {10, 11, 6, 13}},
        {390, "tsarich", "precisar", {22, 25, 10, 11}}
    }
    for i = 1, #words do
        local w = words[i]
        add_curriculum_item({
            id = w[1],
            type = "word",
            name = w[2],
            latin_ref = w[3],
            sprite_sequence = w[4]
        })
    end
end

function draw_hebrew_word(item, x, y, spacing)
    spacing = spacing or 6
    if item and item.sprite_sequence then
        local xpos = x
        for i = #item.sprite_sequence, 1, -1 do
            spr(item.sprite_sequence[i], xpos, y)
            xpos += spacing
        end
    end
end

function draw_hebrew_syllable(item, x, y)
    if item and item.consonant_id then
        spr(item.consonant_id, x, y)
        if item.niqqud_id then
            spr(item.niqqud_id, x, y + 6)
        end
    end
end
-->8
-- >8 tab 2 - gameplay
-- apollo 11: ritmo dinamico, feedback sensorial, fail-safe pedagogico
-- ajustes: +50% velocidade, mais inimigos, juice visual, garantia de spawn

-- gameplay constants (50% mais rapido)
score = 0
game_mode = "adventure"
beam_radius = 36
beam_pull = 0.20
hook_radius = 10
hook_pull = 0.62
collect_px = 3
calm_max_enemies = 4  -- era 2
enemy_base_speed = 0.45  -- era 0.30 (50% mais rapido)
spawn_interval = 80       -- era 120 (33% mais rapido)
apollo_miss_threshold = 3
apollo_hit_recovery = 2

-- sistema de ondas (modo adventure)
wave_timer = 0
wave_active = false

-- audio musical
hit_notes = {50, 51, 53, 55, 57}
hit_counter = 0

effective_enemy_speed = 0.45
speed_target = 0.45
turbo_active = false
turbo_timer = 0
max_turbo_time = 180
combo = 0  -- combo global

-- helper functions
local function cx(x) return x + 4 end
local function cy(y) return y + 4 end

function init_gameplay(mode)
    game_mode = mode or "adventure"
    init_player()
    init_game_objects()
    init_game_state()
    init_lanes()
end

function init_player()
    local base_sprite = (game_mode == "learn") and 43 or 40
    player = {
        x = 110,
        y = 60,
        current_lane = 4,
        lane_change_timer = 0,
        beam_target = nil,
        sprite = base_sprite,
        hook = nil
    }
end

function init_game_objects()
    enemies = {}
end

function init_game_state()
    spawn_timer = 0
    score = 0
    incorrect_hits_counter = 0
    game_phase = 1
    combo = 0
    powerup_timer = 0
    session_hits = 0
    session_misses = 0
    apollo_mode_active = false
    consecutive_misses = 0
    consecutive_hits = 0
    hint_timer = 0
    turbo_active = false
    turbo_timer = 0
    wave_timer = 0
    wave_active = false
    hit_counter = 0
end

function init_lanes()
    lanes = {}
    for i = 1, 8 do
        add(lanes, { y = 12 + (i * 12), is_busy = false })
    end
end

local function free_lane(idx)
    if lanes[idx] then lanes[idx].is_busy = false end
end

function update_gameplay()
    if btnp(6) then sfx(56) set_state(st_paused) return end
    update_player()
    
    -- feedback turbo visual
    if turbo_active then
        if blink_timer % 4 == 0 then
            shake_screen(1, 2)
            spawn_particles(player.x + 8, player.y + 4, 12, "thruster")
        end
    end
    
    local base_speed = enemy_base_speed
    local is_turbo = btn(4) and btn(0)
    
    if is_turbo and not calm_mode then
        if not turbo_active then
            turbo_active = true
            turbo_timer = max_turbo_time
            sfx(55)
        end
        speed_target = base_speed * 4.0
    elseif btn(0) and not calm_mode then
        speed_target = base_speed * 1.5
    elseif btn(1) and not calm_mode then
        speed_target = max(0.15, base_speed * 0.6)
    else
        speed_target = base_speed
    end

    if turbo_active then
        turbo_timer -= 1
        if turbo_timer <= 0 then
            turbo_active = false
        end
    end

    effective_enemy_speed = lerp(effective_enemy_speed, speed_target, 0.1)
    
    update_objects()
    update_difficulty_and_phase()
    update_spawn_timer()
    if hint_timer > 0 then hint_timer -= 1 end
end

function lerp(a, b, t)
    return a + (b - a) * t
end

function update_spawn_timer()
    spawn_timer -= 1
    
    -- sistema de ondas (modo adventure)
    if not calm_mode then
        wave_timer += 1
        if wave_timer > 300 then
            wave_active = true
            wave_timer = 0
        end
        
        if wave_active then
            if #enemies > 8 then
                wave_active = false
            end
        end
    end
    
    if spawn_timer <= 0 then
        spawn_item()
        spawn_timer = wave_active and 30 or spawn_interval
    end
end

function draw_gameplay()
    draw_objects()
    draw_player()
    draw_hook()
end

function update_player()
    if player.lane_change_timer == 0 then
        if btnp(2) then player.current_lane = max(1, player.current_lane - 1) player.lane_change_timer = player_lane_change_delay end
        if btnp(3) then player.current_lane = min(8, player.current_lane + 1) player.lane_change_timer = player_lane_change_delay end
    else
        player.lane_change_timer -= 1
    end
    player.y = lanes[player.current_lane].y
    handle_attractor()
end

function handle_attractor()
    local pulling = pull_on()
    local hooking = hook_on()

    if apollo_mode_active then
        player.sprite = 41
    else
        if game_mode == "learn" then player.sprite = 43 else player.sprite = 40 end
    end

    if not pulling and not hooking then
        player.beam_target = nil
        player.hook = nil
        return
    end

    local r = pulling and beam_radius or hook_radius
    local shipx, shipy = cx(player.x), cy(player.y)
    local target = nil
    local best_key = 32767

    for e in all(enemies) do
        local ex, ey = cx(e.x), cy(e.y)
        local dx, dy = ex - shipx, ey - shipy
        local d2 = dx * dx + dy * dy
        if d2 <= r * r then
            local is_obj = e.item_data and e.item_data.id == current_objective.id
            local pri = is_obj and 0 or 1
            local key = pri * 16384 + min(d2, 16383)
            if key < best_key then best_key = key target = e end
        end
    end

    player.beam_target = target

    if not target then
        player.hook = nil
        return
    end

    local hook_sprite = pulling and 44 or 45
    local pull_strength = pulling and beam_pull or hook_pull
    local t_is_obj = target.item_data and target.item_data.id == current_objective.id

    if not player.hook then
        player.hook = { x = shipx, y = shipy, sprite = hook_sprite }
    end

    player.hook.sprite = hook_sprite
    player.hook.x += (target.x - player.hook.x) * 0.3
    player.hook.y += (target.y - player.hook.y) * 0.3

    if t_is_obj then
        target.x += (player.x - target.x) * pull_strength
        target.y += (player.y - target.y) * pull_strength
        local ex, ey = cx(target.x), cy(target.y)
        local d2 = (ex - shipx) ^ 2 + (ey - shipy) ^ 2
        if d2 <= (collect_px * collect_px) then
            collect_correct_target(target)
            player.hook = nil
        end
    else
        target.x += (player.x - target.x) * 0.05
        target.y += (player.y - target.y) * 0.05
    end
end

function draw_hook()
    if not player.hook then return end
    local px, py = cx(player.x), cy(player.y)
    local hx, hy = player.hook.x, player.hook.y
    line(px, py, hx + 4, hy + 4, 11)
    spr(player.hook.sprite, hx, hy)
end

function draw_player()
    spr(player.sprite, player.x, player.y)
end

function update_objects()
    update_enemies()
end

function update_enemies()
    for e in all(enemies) do
        e.x += effective_enemy_speed
        if e.x > 128 then
            if e.lane_idx then free_lane(e.lane_idx) end
            if not calm_mode and e.item_data and e.item_data.id == current_objective.id then
                handle_missed_objective(e)
            end
            del(enemies, e)
            if calm_mode and e.item_data and e.item_data.id == current_objective.id then
                spawn_timer = min(spawn_timer, 15)
                if hesitation_timer > 180 then hint_timer = 60 end
            end
        end
    end
end

function draw_objects()
    for e in all(enemies) do
        if e.item_data then
            local locked = (e.item_data.n == 0 and e.item_data.id ~= current_objective.id)
            local highlight = (e.item_data.id == current_objective.id and hint_timer > 0)
            draw_item_with_shadow(e.item_data, e.x, e.y, locked, false, highlight)
        end
    end
end

function spawn_item()
    -- garantia de spawn do objetivo no calm mode
    if calm_mode then
        local obj_count = 0
        for e in all(enemies) do
            if e.item_data and e.item_data.id == current_objective.id then
                obj_count += 1
            end
        end
        if obj_count == 0 then
            local lane_idx = get_available_lane()
            if lane_idx then
                create_enemy(current_objective, lane_idx)
                return
            end
        end
    end
    
    if calm_mode and #enemies >= calm_max_enemies then return end
    local item_to_spawn = get_next_item_to_spawn()
    if not item_to_spawn then return end
    local lane_idx = get_available_lane()
    if not lane_idx then return end
    create_enemy(item_to_spawn, lane_idx)
end

function get_next_item_to_spawn()
    if current_objective then return current_objective end
    for item in all(curriculum_data) do
        if item.type == "letter" then return item end
    end
    return nil
end

function get_available_lane()
    local available = {}
    for i = 1, #lanes do
        if not lanes[i].is_busy then add(available, i) end
    end
    if #available > 0 then
        return available[flr(rnd(#available)) + 1]
    end
    return nil
end

function create_enemy(item_data, lane_idx)
    lanes[lane_idx].is_busy = true
    local spd = effective_enemy_speed + rnd(calm_mode and 0.12 or 0.2)
    local e = { item_data = item_data, lane_idx = lane_idx, x = -8, y = lanes[lane_idx].y, speed = spd }
    add(enemies, e)
end

function collect_correct_target(e)
    if e.lane_idx then free_lane(e.lane_idx) end
    -- audio musical
    sfx(hit_notes[(hit_counter % 5) + 1])
    hit_counter += 1
    combo += 1
    spawn_particles(e.x + 4, e.y + 4, 11, (hesitation_timer < 45) and "perfect" or "hit")
    consecutive_hits += 1
    consecutive_misses = 0
    if apollo_mode_active and consecutive_hits >= apollo_hit_recovery then
        apollo_mode_active = false
        sfx(57)
    end
    update_score_correct(e)
    update_learning_progress()
    del(enemies, e)
    hint_timer = 0
end

function handle_missed_objective(e)
    sfx(52)
    combo = 0
    session_misses += 1
    if e.item_data then
        update_learning_item(e.item_data, 0)
    end
    set_new_objective()
    trigger_miss_penalty()
end

function update_score_correct(e)
    session_hits += 1
    score += 10
end

function update_learning_progress()
    local grade = calculate_grade()
    if current_objective then
        update_learning_item(current_objective, grade)
    end
    set_new_objective()
    check_lesson_end()
end

function calculate_grade()
    if incorrect_hits_counter == 0 then return 5 end
    if incorrect_hits_counter == 1 then return 3 end
    return 2
end

function trigger_miss_penalty()
    combo = 0
    consecutive_misses += 1
    consecutive_hits = 0
    if not apollo_mode_active and consecutive_misses >= apollo_miss_threshold then
        apollo_mode_active = true
        sfx(52)
    end
end

function update_difficulty_and_phase()
    if calm_mode or apollo_mode_active then
        spawn_interval = 80
        enemy_base_speed = 0.45
        return
    end
    if game_phase == 1 then
        spawn_interval = max(40, 80 - score / 180)
        enemy_base_speed = 0.45 + score / 2500
    elseif game_phase == 2 then
        spawn_interval = max(30, 70 - score / 120)
        enemy_base_speed = 0.50 + score / 2000
    else
        spawn_interval = max(25, 60 - score / 100)
        enemy_base_speed = 0.55 + score / 1800
    end
    check_phase_transition()
end

-- demais funcoes (check_phase_transition, etc.) permanecem identicas
function check_phase_transition()
    if game_mode == "adventure" then
        if score > 200 and game_phase == 1 then
            if check_alphabet_exposure() > 0.75 then
                set_state(st_mini_lesson)
                init_mini_lesson()
            end
        elseif score > 400 and game_phase == 2 then
            if check_syllable_exposure() > 0.60 then
                set_state(st_mini_lesson_words)
                init_mini_lesson_words()
            end
        end
    end
end

function check_alphabet_exposure()
    local total, seen = 0, 0
    for item in all(curriculum_data) do
        if item.type == "letter" then
            total += 1
            if item.n > 0 then seen += 1 end
        end
    end
    return total > 0 and seen / total or 0
end

function check_syllable_exposure()
    local total, seen = 0, 0
    for item in all(curriculum_data) do
        if item.type == "syllable" then
            total += 1
            if item.n > 0 then seen += 1 end
        end
    end
    return total > 0 and seen / total or 0
end
-->8
-- >8 tab 3 - ai_ui
-- apollo 11: explicit state machine, fail-safe defaults, validation

function init_ai_ui()
    current_objective = nil
    session_summary = {}
    hesitation_timer = 0
    mini_lesson_timer = 0
    mini_lesson_phase = 1
    blink_timer = 0
    phase_msg_timer = 0
    menu_selection = 1
    paused_selection = 1
    quit_confirm_selection = 2
end

function update_ai_ui()
    hesitation_timer += 1
    blink_timer += 1
    if phase_msg_timer > 0 then phase_msg_timer -= 1 end
end

function update_menu()
    local maxopt = 3
    if btnp(2) then menu_selection = max(1, menu_selection - 1) sfx(55) end
    if btnp(3) then menu_selection = min(maxopt, menu_selection + 1) sfx(55) end
    if confirm_pressed() then
        if menu_selection == 1 then start_adventure_mode()
        elseif menu_selection == 2 then start_review_mode()
        else start_learn_mode() end
        sfx(50)
    end
end

function draw_menu()
    local x = 32
    for i = 0, 8 do spr(224 + i, x + (i * 8), 16) end
    for i = 0, 8 do spr(240 + i, x + (i * 8), 24) end
    local opts = { text.menu.play, text.menu.review, text.menu.learn }
    local y = 60
    for i = 1, #opts do
        local w = #opts[i] * 4
        local ox = (128 - w) / 2
        if i == menu_selection then
            print("> " .. opts[i] .. " <", ox - 12, y, 7)
        else
            print(opts[i], ox, y, 6)
        end
        y += 10
    end
    print(text.menu.by, 26, 110, 13)
end

function update_howto() end
function draw_howto() end

function update_paused_menu()
    if btnp(2) or btnp(3) then paused_selection = 3 - paused_selection sfx(55) end
    if confirm_pressed() then
        if paused_selection == 1 then set_state(st_playing) sfx(57)
        else set_state(st_quit_confirm) quit_confirm_selection = 2 sfx(55) end
    end
    if btnp(6) then set_state(st_playing) sfx(57) end
end

function draw_paused_menu()
    fillp(0b0101010101010101) rectfill(0, 0, 127, 127, 0) fillp()
    print(text.paused.title, 50, 40, 7)
    local opts = { text.paused.continue_opt, text.paused.quit_opt }
    local y = 75
    for i = 1, #opts do
        local w = #opts[i] * 4
        local x = (128 - w) / 2
        if i == paused_selection then
            print("> " .. opts[i] .. " <", x - 12, y, 7)
        else
            print(opts[i], x, y, 6)
        end
        y += 10
    end
end

function update_quit_confirm()
    if btnp(2) or btnp(3) then quit_confirm_selection = 3 - quit_confirm_selection sfx(55) end
    if confirm_pressed() then
        if quit_confirm_selection == 1 then set_state(st_menu) sfx(51)
        else set_state(st_paused) sfx(55) end
    end
    if btnp(6) then set_state(st_paused) sfx(55) end
end

function draw_quit_confirm()
    fillp(0b0101010101010101) rectfill(0, 0, 127, 127, 0) fillp()
    rectfill(20, 45, 107, 85, 0) rect(20, 45, 107, 85, 8)
    print(text.paused.confirm_title, 28, 52, 7)
    local opts = { text.paused.confirm_yes, text.paused.confirm_no }
    local y = 65
    for i = 1, 2 do
        local w = #opts[i] * 4
        local x = (128 - w) / 2
        if i == quit_confirm_selection then
            print("> " .. opts[i] .. " <", x - 12, y, (i == 1) and 8 or 7)
        else
            print(opts[i], x, y, 6)
        end
        y += 10
    end
end

function init_mini_lesson()
    mini_lesson_timer = 0
    mini_lesson_phase = 1
end

function update_mini_lesson()
    mini_lesson_timer += 1
    if mini_lesson_timer > 60 and mini_lesson_phase < 4 then
        mini_lesson_phase += 1
        mini_lesson_timer = 0
        sfx(55)
    elseif mini_lesson_phase == 4 and confirm_pressed() then
        game_phase = 2
        set_state(st_playing)
        phase_msg_timer = 90
        set_new_objective()
    end
end

function draw_mini_lesson()
    print(text.mini_lesson.title, 24, 20, 7)
    local y = 60
    if mini_lesson_phase >= 1 then spr(2, 30, y) end
    if mini_lesson_phase >= 2 then print("+", 48, y, 7) spr(30, 60, y) end
    if mini_lesson_phase >= 3 then
        print("=", 78, y, 7)
        spr(2, 90, y) spr(30, 90, y + 6)
        print("ba", 100, y + 4, 7)
    end
    if mini_lesson_phase == 4 then print(text.mini_lesson.prompt, 10, 100, 13) end
end

function init_mini_lesson_words()
    mini_lesson_timer = 0
    mini_lesson_phase = 1
end

function update_mini_lesson_words()
    mini_lesson_timer += 1
    if mini_lesson_timer > 60 and mini_lesson_phase < 4 then
        mini_lesson_phase += 1
        mini_lesson_timer = 0
        sfx(55)
    elseif mini_lesson_phase == 4 and confirm_pressed() then
        game_phase = 3
        set_state(st_playing)
        phase_msg_timer = 90
        set_new_objective()
    end
end

function draw_mini_lesson_words()
    print("nova fase: palavras!", 24, 20, 7)
    local y = 60
    if mini_lesson_phase >= 1 then spr(1, 30, y) end
    if mini_lesson_phase >= 2 then spr(14, 38, y) end
    if mini_lesson_phase >= 3 then spr(1, 46, y) print(" = mae", 56, y + 4, 7) end
    if mini_lesson_phase == 4 then print("pressione z para continuar", 10, 100, 13) end
end

function update_end_screen()
    if confirm_pressed() then set_state(st_menu) end
end

function draw_end_screen()
    rectfill(4, 14, 123, 113, 0) rect(4, 14, 123, 113, 7)
    print(text.end_screen.title, 44, 20, 8)
    draw_mastered_items()
    draw_practice_item()
    draw_performance_stats()
    print(text.end_screen.prompt, 26, 115, 13)
end

function draw_mastered_items()
    print(text.end_screen.mastered, 34, 35, 7)
    local x = 30
    if session_summary.mastered then
        for item in all(session_summary.mastered) do
            draw_item_sprite(item, x, 45)
            x += 12
        end
    end
end

function draw_practice_item()
    print(text.end_screen.practice, 22, 60, 7)
    if session_summary.practice then
        draw_item_sprite(session_summary.practice, 60, 70)
    end
end

function draw_performance_stats()
    local tot = session_hits + session_misses
    if tot == 0 then return end
    local acc = (session_hits / tot) * 100
    local gpa = get_gpa(acc)
    print(text.end_screen.accuracy .. flr(acc) .. text.end_screen.gpa .. gpa.gpa, 10, 95, 7)
    print(text.end_screen.grade .. gpa.grade, 10, 102, gpa.color)
end

function set_new_objective()
    local pool_type
    if game_phase == 1 then
        pool_type = "letter"
    elseif game_phase == 2 then
        pool_type = "syllable"
    else
        pool_type = "word"
    end
    local due_pool = get_due_items(pool_type)
    if #due_pool == 0 then
        if game_mode == "review" then
            due_pool = get_review_fallback_pool()
        else
            for item in all(curriculum_data) do
                if item.type == pool_type then
                    item.is_due = true
                    item.interval = 1
                    add(due_pool, item)
                end
            end
        end
    end
    current_objective = (#due_pool > 0) and due_pool[flr(rnd(#due_pool)) + 1] or curriculum_data[1]
    incorrect_hits_counter = 0
    hesitation_timer = 0
end

function get_review_fallback_pool()
    local l = {}
    for item in all(curriculum_data) do
        if item.type == "letter" and (item.n or 0) > 0 then add(l, item) end
    end
    if #l > 0 then return l end
    local a = {}
    for item in all(curriculum_data) do
        if item.type == "letter" then add(a, item) end
    end
    return a
end

function get_due_items(pool_type)
    local d = {}
    for item in all(curriculum_data) do
        if item.type == pool_type then
            local is_due = (item.is_due == nil) and true or item.is_due
            if is_due and (game_mode ~= "review" or (item.n or 0) > 0) then
                add(d, item)
            end
        end
    end
    return d
end

function update_learning_item(item, grade)
    if not item then return end
    if item.n == nil then item.n = 0 end
    if item.ef == nil then item.ef = 2.5 end
    if item.interval == nil then item.interval = 1 end
    if item.is_due == nil then item.is_due = true end
    if grade >= 3 then
        if item.n == 0 then
            item.interval = 1
        elseif item.n == 1 then
            item.interval = 6
        else
            item.interval = flr(item.interval * item.ef + 0.5)
        end
        item.n += 1
    else
        item.n = 0
        item.interval = 1
    end
    local q = 5 - grade
    item.ef += (0.1 - q * (0.08 + q * 0.02))
    if item.ef < 1.3 then item.ef = 1.3 end
    item.is_due = false
    if grade >= 3 then
        for o in all(curriculum_data) do
            if o.id ~= item.id then
                if o.is_due == nil then o.is_due = true end
                if o.is_due == false then
                    if o.interval == nil then o.interval = 1 end
                    o.interval -= 1
                    if o.interval <= 0 then
                        o.is_due = true
                    end
                end
            end
        end
    end
end

function check_lesson_end()
    local m = {}
    for item in all(curriculum_data) do
        if (item.type == "letter" or item.type == "syllable" or item.type == "word") and (item.n or 0) >= 3 then
            add(m, item)
        end
    end
    if game_mode == "adventure" and #m >= 5 then
        session_summary = { mastered = m, practice = find_weakest_item() }
        set_state(st_end_screen)
    end
end

function find_weakest_item()
    local w, ef = nil, 5
    for item in all(curriculum_data) do
        if (item.type == "letter" or item.type == "syllable" or item.type == "word") then
            local e = item.ef or 2.5
            if e < ef then
                ef = e
                w = item
            end
        end
    end
    return w
end

function get_gpa(pct)
    if pct == nil or pct < 65 then return { gpa = "0.0", grade = "f", color = 8 } end
    local g = {
        { 93, "4.0", "a+", 7 },
        { 90, "3.7", "a", 3 },
        { 87, "3.3", "b+", 3 },
        { 83, "3.0", "b", 11 },
        { 80, "2.7", "b-", 11 },
        { 77, "2.3", "c+", 10 },
        { 73, "2.0", "c", 10 },
        { 70, "1.7", "c-", 9 },
        { 67, "1.3", "d+", 9 },
        { 65, "1.0", "d", 8 }
    }
    for k in all(g) do
        if pct >= k[1] then return { gpa = k[2], grade = k[3], color = k[4] } end
    end
    return { gpa = "0.0", grade = "f", color = 8 }
end

function draw_item_sprite(item, x, y)
    if not item then return end
    if item.type == "syllable" then
        draw_hebrew_syllable(item, x, y)
    elseif item.type == "word" then
        draw_hebrew_word(item, x, y)
    else
        spr(item.sprite_id or item.id, x, y)
    end
end
-->8
-- >8 tab 4 - gfx
-- apollo 11: sistema grafico completo, feedback visual, fail-safe rendering
-- inclui: estrelas, planetas, particulas, hud, sombras, combo visual

-- constantes de cor (paleta pico-8)
star_colors = {1, 5, 6, 12}
thruster_colors = {9, 10}
star_count = 60
max_particles = 160
max_planets = 2

-- definicoes de planetas (sprites verificados)
small_planets = {
  {192,193,208,209},
  {194,195,210,211},
  {196,197,212,213},
  {198,199,214,215},
  {200,201,216,217},
  {202,203,218,219}
}

big_planets = {
  {64,65,66,67,80,81,82,83,96,97,98,99,112,113,114,115},
  {68,69,70,71,84,85,86,87,100,101,102,103,116,117,118,119},
  {72,73,74,75,88,89,90,91,104,105,106,107,120,121,122,123},
  {76,77,78,79,92,93,94,95,108,109,110,111,124,125,126,127},
  {128,129,130,131,144,145,146,147,160,161,162,163,176,177,178,179},
  {132,133,134,135,148,149,150,151,164,165,166,167,180,181,182,183},
  {136,137,138,139,152,153,154,155,168,169,170,171,184,185,186,187},
  {140,141,142,143,156,157,158,159,172,173,174,175,188,189,190,191}
}

function init_gfx()
    init_particle_system()
    init_starfield()
    init_planets()
    screen_shake = 0
    _shake_t = 0
    _shake_amp = 0
end

function init_particle_system()
    particles = {}
end

function init_starfield()
    stars = {}
    for i = 1, star_count do
        add(stars, {
            x = rnd(128),
            y = rnd(128),
            spd = 0.25 + rnd(1),
            c = star_colors[flr(rnd(#star_colors)) + 1]
        })
    end
end

function init_planets()
    planets = {}
    planet_spawn_timer = 0
end

function update_gfx()
    if _shake_t > 0 then
        _shake_t -= 1
        screen_shake = rnd(_shake_amp * 2) - _shake_amp
    else
        screen_shake = 0
    end
    update_particles()
    update_starfield()
    update_planets()
end

function update_particles()
    for p in all(particles) do
        p.x += p.dx
        p.y += p.dy
        p.life -= 1
        if p.life <= 0 then del(particles, p) end
    end
end

function update_starfield()
    for s in all(stars) do
        s.x += s.spd
        if s.x > 128 then s.x = -1 s.y = rnd(128) end
    end
end

function update_planets()
    for p in all(planets) do
        p.x += p.spd
        if p.x > 140 then del(planets, p) end
    end
    planet_spawn_timer -= 1
    if planet_spawn_timer <= 0 then
        try_spawn_planet()
        planet_spawn_timer = flr(180 + rnd(120))
    end
end

function try_spawn_planet()
    if #planets >= max_planets then return end
    local is_big = rnd() < 0.3
    local p = {
        type = is_big and "big" or "small",
        x = is_big and -40 or -24,
        y = 10 + rnd(is_big and 70 or 84),
        spd = 0.1 + rnd(0.1)
    }
    if is_big then
        p.sprites = big_planets[flr(rnd(#big_planets)) + 1]
    else
        p.sprites = small_planets[flr(rnd(#small_planets)) + 1]
    end
    for e in all(planets) do
        if abs(e.y - p.y) < (is_big and 40 or 32) then return end
    end
    add(planets, p)
end

function draw_gfx()
    draw_starfield()
    draw_planets()
    draw_particles()
end

function draw_starfield()
    for s in all(stars) do pset(s.x, s.y, s.c) end
end

function draw_planets()
    for p in all(planets) do
        if p.type == "small" then
            local pl = p.sprites
            spr(pl[1], p.x,     p.y)
            spr(pl[2], p.x + 8, p.y)
            spr(pl[3], p.x,     p.y + 8)
            spr(pl[4], p.x + 8, p.y + 8)
        elseif p.type == "big" then
            local pl = p.sprites
            local x0, y0 = p.x, p.y
            for dy = 0, 3 do
                for dx = 0, 3 do
                    spr(pl[1 + dx + dy * 4], x0 + dx * 8, y0 + dy * 8)
                end
            end
        end
    end
end

function draw_particles()
    for p in all(particles) do pset(p.x, p.y, p.color) end
end

function spawn_particles(x, y, color, kind)
    local num = (kind == "perfect" and 30) or (kind == "thruster" and 1) or 14
    local room = max_particles - #particles
    if room <= 0 then return end
    if num > room then num = room end
    for i = 1, num do
        local p = {x = x, y = y, life = 3 + rnd(5)}
        if kind == "thruster" then
            p.dx = 1 + rnd(1)
            p.dy = rnd(1) - 0.5
            p.color = thruster_colors[flr(rnd(#thruster_colors)) + 1]
        else
            p.dx = rnd(4) - 2
            p.dy = rnd(4) - 2
            p.color = color or 7
        end
        add(particles, p)
    end
end

function shake_screen(a, f)
    _shake_amp = a or 2
    _shake_t = f or 10
end

function draw_item_with_shadow(item, x, y, locked, highlight)
    if not item then return end
    local function draw_sprite_at(dx, dy)
        if item.type == "syllable" then
            spr(item.consonant_id, x + dx, y + dy)
            if item.niqqud_id then
                spr(item.niqqud_id, x + dx, y + dy + 6)
            end
        elseif item.type == "word" then
            draw_hebrew_word(item, x + dx, y + dy)
        else
            spr(item.sprite_id or item.id, x + dx, y + dy)
        end
    end
    if locked then
        pal(7, 12)
        pal(1, 12)
    else
        pal(1, 0)
    end
    draw_sprite_at(1, 1)
    pal()
    if highlight and flr(blink_timer / 10) % 2 == 0 then
        pal(7, 11)
    end
    draw_sprite_at(0, 0)
    if highlight then pal() end
end

function draw_ui()
    draw_top_bar()
    draw_bottom_bar()
    
    -- combo visual no centro (apollo: feedback imediato)
    if combo > 3 then
        local combo_str = "x"..combo
        local w = #combo_str * 4
        local c = (combo > 10) and 8 or 7
        print(combo_str, 64 - w/2, 50, c)
        if combo > 5 then
            -- estrelas girando ao redor
            for i = 1, flr(combo/2) do
                local a = (blink_timer + i * 20) / 50
                local r = 20 + sin(a) * 5
                pset(64 + cos(a) * r, 50 + sin(a) * r, 7)
            end
        end
    end
end

function draw_top_bar()
    rectfill(0, 0, 127, 9, 1)
    if current_objective then
        draw_item_with_shadow(current_objective, 4, 1, false, false)
        print(current_objective.name or "", 16, 2, 7)
        local hint_x = 16 + #(current_objective.name or "") * 4
        if (current_objective.n or 0) < 2 then
            print(current_objective.latin_ref or "", hint_x, 2, 13)
        elseif hesitation_timer > 90 then
            print(current_objective.latin_ref or "", hint_x, 2, 6)
        end
    end
    if not calm_mode then
        print(text.hud.score .. score, 84, 2, 7)
    end
end

function draw_bottom_bar()
    rectfill(0, 120, 127, 127, 1)
    if calm_mode and current_objective then
        local n = current_objective.n or 0
        for i = 1, 3 do
            local c = (i <= min(n, 3)) and 11 or 5
            rectfill(4 + (i - 1) * 7, 121, 4 + (i - 1) * 7 + 5, 127, c)
        end
    end
    if apollo_mode_active and flr(blink_timer / 15) % 2 == 0 then
        print(text.hud.recovering, 32, 121, 8)
    end
    local ph = text.hud.phase .. game_phase
    local pw = #ph * 4
    print(ph, 126 - pw, 121, 7)
end
-->8
-- >8 tab 5 - transition
-- apollo 11: explicit state machine, fail-safe transitions

-- transition states
ts_idle = "idle"
ts_howto = "howto"
ts_to_game = "to_game"
ts_fade_out = "fade_out"

function init_transition()
    transition = {
        t = 0,
        show = false,
        ray = 0,
        message = "",
        step = ts_idle,
        howto_lines = _build_howto_lines()
    }
end

function _build_howto_lines()
    local function pad30(s)
        while #s < 30 do s = s .. " " end
        return s
    end
    local lines = {}
    add(lines, pad30("use z/c para puxar alvos"))
    add(lines, pad30("use x/v para coletar"))
    add(lines, pad30("ignore os distratores!"))
    add(lines, pad30(""))
    return lines
end

function update_transition()
    if transition.step == ts_howto then
        transition.show = true
        if confirm_pressed() then
            transition.step = ts_to_game
            transition.t = 0
            transition.ray = 1
            transition.message = text.howto.title or "get ready!"
            sfx(3)
        end
        return
    end

    if transition.step == ts_to_game then
        transition.t += 1
        if transition.ray < 400 then transition.ray += 10 end
        if transition.ray > 100 then
            action_start_level()
            transition.step = ts_fade_out
            transition.t = 0
        end
        return
    end

    if transition.step == ts_fade_out then
        transition.t += 1
        if transition.ray >= 0 then transition.ray -= 20 end
        if transition.ray < 0 then
            transition.ray = 0
            transition.show = false
            transition.step = ts_idle
        end
    end
end

function draw_transition()
    if transition.step == ts_howto then
        rectfill(0, 0, 127, 127, 0)
        local title = text.howto.title or "get ready!"
        local tw = #title * 4
        print(title, (128 - tw) / 2, 28, 7)
        local y = 48
        for i = 1, 4 do
            local s = transition.howto_lines[i] or ""
            local w = #s * 4
            print(s, (128 - w) / 2, y, 6)
            y += 8
        end
        local p = "pressione z/c para continuar"
        local pw = #p * 4
        print(p, (128 - pw) / 2, 110, 11)
        return
    end

    if transition.step == ts_to_game or transition.step == ts_fade_out then
        circfill(64, 64, transition.ray, 0)
        if transition.message and transition.message ~= "" then
            local m = transition.message
            local mw = #m * 4
            print(m, (128 - mw) / 2, 54, 7)
        end
    end
end
-->8
-- >8 tab 6 - reserved
-- apollo 11: debug telemetry, system monitoring

-- esta aba contem apenas o sistema de debug (ativado pelo konami code)
-- nenhum codigo funcional adicional ヌ█⬆️ mantido vazio para expansao futura

-- debug functions are in tab 0 (update_debug_input, draw_debug_info)
-- this tab reserved for future expansion (e.g., advanced telemetry)

-- apollo principle: "empty files are valid state"
__gfx__
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000007777700077000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000077000000000007777770077000000000000000000000
00700700007700770007770000077700007777770777770000000770000077700777770000007700000077700777770000000770077777000777770007777700
00077000007770770007777000077770007777770777777000000770000077770777777007707770000007700777777000000770077777700777777007777770
00077000000777770000077000000770000007700000077000000770000007770770077007700770000000000000077000000770000007700770077007700770
00700700007777700000077000007770000007700770077000000770000007700770077007700770000000000000077000000770000007700770077007700770
00000000007707770077777700777777000007700770077000000770000007700770077007777770000000000077777000000770007777700770777007777770
00000000007700770077777700777077000000000770000000000770000007700770000000777700000000000077770000000770007777000770770007777700
00000000000077000000000000000000000000000777770000000000007700770777770000000000000000000000000000000000000000000000000000000000
00000000000077700000000007700000000000000777777000000000007770770777777000000000000000000000000000000000000000000000000000000000
00007700000007700077770007700770077777000770077000770077000777770000077007777700000000770777770000000000000000000000000000000000
00007770000007700777777007770770077777700000077000777077000077700770077007777770000770770777777000066000006666000066660006600660
00000770000007700770077000770770077007700000077000077777000077700770777000000770770770770770077000066000006666000066660006600660
00000770000007700770077000777770000007700000077000007770000077700770770000000770770000770770077000000000000660000000000000000000
00077770000007700777777007777700007777700000077000077777000077700770000000000770777777777770077000066000000660000000000000066000
00077700000007700077770007700000007777000000077000077777000077700770000000000770077777707770000000066000000000000000000000066000
00000000000000000000000000000000000000000000000000660000000000000000bb00000088000000aa000000cc0000000000000090000000000000000000
00000000000000000000000000000000000000000000000000660000000000000033bbb0002288800088aaa000ddccc000000000000444000000000000000000
00000000000000000000000000000000000000006600000000000770000007700bbbbbbb088888880aaaaaaa0ccccccc00666000000060000000000000000000
0666606606666066660660660660066000066000660000000000077000000770bbbb3ccb88882338aaaa899accccdbbc06006040000066600000000000000000
0666606606666066660660660660066000066000000660000000077000660770bbbb3ccb88882338aaaa899accccdbbc00606649000000600000000000000000
00660000000000000000000000000000000000000006600000000770006607700bbbbbbb088888880aaaaaaa0ccccccc00000040000060600000000000000000
00660066000000660066006600000000000000000000006600000770000007700033bbb0002288800088aaa000ddccc000000000000006000000000000000000
00000066000000660066006600000000000000000000006600000770000007700000bb00000088000000aa000000cc0000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000099999999000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000055555599999999000000000000000000000000000000000000000000000000000006666666c00000000000000000000000044444442000000000000
0000000099555559999999990000000000000000000000000000000000000000000000000666ccccccccccc00000000000000000044422222222229000000000
0000005555555555999999999900000000000000000000000000000000000000000000066cccccccccccccccc000000000000000422222222222229200000000
000005555554555555599999999000000000000000007777777700000000000000000066cccccccccccccccccc00000000000004222222229992229220000000
000055555544455555555499999900000000000000777777ffffff000000000000000bbcccccccccccccccccccc0000000000042222222299499999222000000
0000955555544445555554555599000000000000077ffffffffffff0000000000000bb33cccccccccccccccccc33000000000422222222994444299222200000
000999555555555555554455559990000000000077ffffffffffff6600000000000b33333333cccccccccccccb33300000004222222229944222292222220000
0099999995555554454444455555950000000006666fffff6666666550000000000b3333333333cccccccccccbb3300000042222222299242222292222222000
009999999995555554445444445555000000005555566666556555555500000000bb333333333bbccccccccccbb3330000042222299992222222299922222000
00999999999955555555555544455500000000ffff5555555555ffffff00000000b3333333333bbccccccccccbb3330000042229922222222222294992222000
0994999944999555555555555445555000000444ffffffffffffffff445000000b3333333333bbcccccccccccbb3331000422294222222222222294299422100
0994949994995555555554444499955000000ff44444444444444444ff5000000b3333333333bccccccccccccccb331000422294222222222222994229922100
0999499999995555555544555599555000000fffffffffffffffffffff5000000bb3333333333ccccccccccccccc331000422944222222222222244222992100
0999499999995555554444555595555000000fffffffffffffffffffff5000000bb333333333333ccccccccccccc331000422992222222222222222222222100
09999499999955555444445559955550000004ffffffffffffffffffff5000000b3333333333333cccccccccccccc31000999999922222222222222222222100
0999999999999555544444559999555000000444ffffffffffffffff445000000333c333333333cccccccccccccccc1000222229999922222222222222221100
09999999499999955444555559999550000005444444fffffffff444455000000ccccc3b333333cccccccccccccccc1000222222299992222222222222991100
09999999444999999955555555599550000005555554444444444455550000000cccccccbbb3333ccccccccccccccc1000222222222999222222222299921100
00444999994449999999955555559500000000555555555555555555550000000cccccccccc3333cccccccccccccc10000022222222299992222222222221000
004444449999999999999955555595000000000ffff55555555555ff5000000000cccccccccbbbbcccccc3333cccc10000022222222999999922222222221000
0044444444444499999994455555550000000000fffffffffffffff50000000000ccccccccccccccccccc3333cccc10000022222222299999922222222211000
00044444444444444944449555555000000000000ffffffffffff55000000000000ccccccccccccccccc33333cccc00000002222222222222292222222110000
00004444444499444499449954450000000000000055555555555550000000000000cccccccccccccccc33333ccc100000000222222222994499222221100000
00004444444449999499994444450000000000000000555555550000000000000000cccccccccccccccc3bc3ccc1000000000022299999442229222211000000
000004444444444444499944445000000000000000000000000000000000000000000ccccccccccccccccccccc10000000000002294444222229922110000000
0000004444444444444444444400000000000000000000000000000000000000000000cccccccccccccccccc1100000000000000222222222222911110000000
000000004444444444444444000000000000000000000000000000000000000000000000cccccccccccccc111000000000000000022222222211111000000000
00000000044444444444444000000000000000000000000000000000000000000000000001ccccccccc111100000000000000000000011111111000000000000
00000000000044444444000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
0000000000007766666600000000000000000000000000000000000000000000000000000000ddddddd30000000000000000000000006666666c000000000000
0000000007777666666666600000000000000000000077777777000000000000000000000ddd33333333333000000000000000000666ccccccccccc000000000
000000007666666666666666000000000000000007774444444444400000000000000000d33333333333331100000000000000006cccccccccccccdd00000000
0000007776666666666666666600000000000000744444444444444400000000000000ddd33333333333311113000000000000666ccccccccccccddddc000000
00000766666666666666666666600000000000074444444444444444f000000000000dd33333333333311113333000000000066ccccccccccccddddcccc00000
000077666666666666666666666600000000007447447444444444ff440000000000dd33333333333331113333330000000066cccccccccccccdddcccccc0000
000076666666666666666666666600000000074447444444444fff44444000000000d33333333333331111333333000000006cccccccccccccddddcccccc0000
0007666666666666666666666666600000007444744444444fff4444444f0000000d33333333333331111133333330000006cccccccccccccdddddccccccc000
0076666666666666666d6666666666000007444444444fffff444444444ff00000dd33333111111111133333333335000066cccccddddddddddcccccccccc500
007666666666666666dd66666666650000074444444444444444444444fff00000d33311111111111133333333333500006cccddddddddddddccccccccccc500
0076666666666666ddd66666666665000007444444444444444444444ffff00000d33111333331113333333333333500006ccdddcccccdddccccccccccccc500
07666666666666666666666666666550007744444444444444444444fffff5000d33111133333333333333333333335006ccddddcccccccccccccccccccccc50
076666666666666666666666d666655000fffffff44444444444ffffffff55000d31111333333333333333333333335006cddddccccccccccccccccccccccc50
0766666666666666666666666666655000ffffffffffffffffffffffff4445000d11113331133333333111111133335006ddddccc11ccccccccdddddddcccc50
0766666666666666666666666666655000ffffffffffffffffffffff444445000d11333333311111111111333333115006ddcccccccdddddddddddccccccdd50
0766666666666666666666666666d550004444ffffffffffffffff44444445000d13333333333333311333333311115006dccccccccccccccddcccccccdddd50
076666dd666666666666666666d66550004444444444444444444444444445000d13333333333333331111333311115006dcccccccccccccccddddccccdddd50
076666dd66666666d66666666666d550004444444444444444444444444445000d33333333333333333331333111135006cccccccccccccccccccdcccdddd350
0766666d6666666666666d666d66655000444444444444444444444444444500033333333333333333333333311135500ccccccccccccccccccccccccdddc550
00666666666666666666666666d65500000444444444444444444444444f50000033333333333333333333331113350000ccccccccccccccccccccccdddcc500
00666666666d666666666666d66655000004444444444444444444444fff50000033333333333333333333111133350000ccccccccccccccccccccddddccc500
0066666666666666666666666d65550000044444444444444444444fff4450000033333333333333331111111133550000ccccccccccccccccddddddddcc5500
0006666666666666dd6666d666655000000044444444444444ffffff4445000000033333311111111111111113355000000ccccccddddddddddddddddcc55000
000066666666666666666666d655000000000fffff44fffffff4444445500000000033331111111111111113335500000000ccccdddddddddddddddccc550000
000066666666666666d6d6d66555000000000044fffff4444444444455000000000033331113333333333333355500000000ccccdddcccccccccccccc5550000
0000066dd66d66d66d666dd555500000000000044444444444444444500000000000033111333333333333335550000000000ccdddcccccccccccccc55500000
000000666d66d66d66d66655550000000000000044444444444444550000000000000031133333333333335555000000000000cddccccccccccccc5555000000
0000000066d66666666555550000000000000000044444444445555000000000000000011333333333335555000000000000000ddccccccccccc555500000000
000000000655555555555550000000000000000000005555555500000000000000000000033333333335555000000000000000000cccccccccc5555000000000
00000000000055555555000000000000000000000000000000000000000000000000000000005555555500000000000000000000000055555555000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000000000000000000000000f0000000000000000000000000000000b00000000000000000000000000000002000000000000000600000000000000000000000
000001821555000000000ccdddcd00000000034443390000000002222222000000000fdfcffe0000000001bbbb1100000000066b6b6600000000000000000000
000a441111155600000cccccdccccd000005397444387500000222b222222b00000dcccdcceeef000002111111121500000ccbbcb6666e000000000000000000
00a44448aa82546000ccccccccccccf00053987b43337b6000b222222222226000dffcfffdcefee0001222244241515000cccbcccb6dd6600000000000000000
00a11844444aa98000ccc33cc333ccd00034447343339850002222222226b22000cffffffccceee0004222222224151000ccccccccb666600000000000000000
0a89aaaaaa4498760ccc333cccccccdc0239334484338455022222222226bb620ccccffffdcfefee01142222221155550cccccccbccdde660000000000000000
0a84aaaaaa9488870cccc333ccccccdc0333333944442bb602b22222222222260dcccfffdcfdefee01111422222255650cccccccccbdd6660000000000000000
08aaa4a8888448880ccc333ccccccccd0339333344444b5502bbb222222222bb0ccdcffdcfffeefe041bb111411111210ccccccccc66de660000000000000000
0488488118288487fccc333cccccdddd02b9998444442bb5b22bb2bb2226222b0ecfdcdcfcfeefee1211bbb111141212ccccccccccddee660000000000000000
06788824488848680c3ccc3ccccddddd0788844444333b54022222bbb2222b220eecfccffddeeeef011bbbb1112121260ccccccccdde6ee60000000000000000
04288888888888870cccccccccccdded077744444333b3450222222b222222260eecfccccffefff601111bb11212122b0dd6ccc6ddde6e6e0000000000000000
0412188aaa8258670dcdddccccc3ceee075744445333385502222222222222b20eeefefeeeeffef6011111bb112125b60dddddddd6ee66ee0000000000000000
0044488aa425968000cddddcccc3dee0004775453333975000222222222b222000efffefeeffee600051114b52122b60006dd666eeeeee600000000000000000
008446221555566000dddddccdccdef0005377545339776000222b22622222b000efffffffeee6f00025555b2125b66000e6ee66eee6e6e00000000000000000
0007445555568600000ddcddedeeff00000355454377770000022222222b6b00000fffffeeee660000025555552666000006e666e6eee6000000000000000000
000004666678000000000deeefff00000000055757770000000002222262000000000efeeeee000000000155b6660000000006ee666600000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00007777777700777000000000000007777700077777707007770000000000000000000000000000000000000000000000000000000000000000000000000000
00000770077000077700000000000077700700777777777000777000000000000000000000000000000000000000000000000000000000000000000000000000
00007770077700077700000000000077700000777700777077777770000000000000000000000000000000000000000000000000000000000000000000000000
00007770077700077700077777700777770000077000000000777000777777000777077000000000000000000000000000000000000000000000000000000000
00007777777700077700777000770077700000000777000000777000000007700077777700000000000000000000000000000000000000000000000000000000
00007777777700077700777777770077700000000000770000777000077777700077007700000000000000000000000000000000000000000000000000000000
00007770077700077700777000000077700000777007777000777000777007700077000000000000000000000000000000000000000000000000000000000000
00007770077700077700777777770077700000777777777000777000777777770077700000000000000000000000000000000000000000000000000000000000
00077770077770777770077777700777770000707777770007777700077777070777700000000000000000000000000000000000000000000000000000000000
__label__
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000010000000010000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000010000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000c00000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000c00000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000600000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000060000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000003444339000000000000000000000000000000000000000000000000000000005000000000000000000000000000000000000000000000000000000
00000000539744438750000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000000053987b43337b6000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000003444734333985000000000000000077777777007770000000000000077777000777777070077700000000000000000000000000000000000000000000
00000023933448433845500000000000000007700770000777000000000000777007007777777770007770000000000000000000000000000000000000000000
000000333333944442bb60000000005000007770077700077700000000000077700000777700777077777770000000000c000000000000000050000000000000
000000339333344444b5500000000000000077700777000777000777777007777700000770000000007770007777770007770770000000000000000000000000
0000002b9998444442bb500000000000000077777777000777007770007700777000000007770000007770000000077000777777000000000000000000000000
000000788844444333b5400000000000000077777777000777007777777700777000000000007700007770000777777000770077000000000000000000000000
00001077744444333b3450000000000000007770077700077700777000c000777000007770077770007770007770077000770000000000000000000000000000
00000075744445333385500000000000000077700777000777007777777700777000007777777770007770007777777700777000000000000000000000000000
00000004775453333975000000000000000777700777707777700777777007777700007077777700077777000777770707777000000000000000000000000000
00000005377545339776000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000355454377770000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
0000000000557577700000000000000000000c000000000000000006000000000000000000000000000000000000000000000000000000000000000000000000
000000000000000000000000000000000000000000000000c0000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000600000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000006000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000100
0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000c000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000006000006000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000000000000c000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000500000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000000000000000000000000000000c0000c00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000c000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000005000000000000000000000000000000000000000000000000000000000000000000c00000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000070000000777007700770777077700000007000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000007000000070070707000707070700000070000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000700000070170707000777077000000700000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000007000000070070707070707070700000070000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000070000000770077007770707070700000007000000000000000000000000500000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000666066606060666006606660666000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000606060006060060060006060606000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000660066006060060066606660660000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000606060006660060000606060606000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000606066600600666066006060606000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000500000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000060000000000000000000000000000000000000000000000000000000000000500000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000066606660666066606600660066606660000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000060606060606060006060606060006060000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000066606660660066006060606066006600000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000060606000606060006060606060006060000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000060606000606066606060666066606060000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000060000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000000000000000000000000000000000000000000000000000000c0000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000006000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000000000000000000000000000000000000000000000000c0000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000005000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000001000000000000000000000010000000000000000000000000000000000000000000000000000
000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000100000c0000050000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000500006000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000000c000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000d0d00dd00dd0ddd0ddd00000ddd0ddd0dd000000ddd0ddd6ddd0ddd0d0d0ddd0ddd00000000000000000000000000000000000
00000000000000000000000000d0d0d0d0d000d000d0000000d0d0d000d0d00000d0d0d0d0d0d0d0d1d0d0d0d0ddd00000000000000000000000000000000000
00000000000000000000000000ddd0d0d0ddd0dd00dd000000dd00dd00d0d00000ddd0dd00dd00ddd0ddd0ddd0d0d00000000000000000000000000000000000
0000000000000000000000000000d0d0d000d0d000d0000060d0d0d000d0d00000d0d0d0d0d0d0d0d0d0d0d0d0d0d00000000000000000006000000000000000
00000000000000000000000000ddd0dd00dd00ddd0d0000000ddd0ddd0d0d00000d0d0ddd0d0d0d0d0d0d0d0d0d0d00000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000500000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
0000000000c000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000c00000000000000000000000000000000000
00000000000000000000000000000000000000000000000005000000000000000000000000000000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000000000000000c0000000000000c0000000000000000000000000000000000000000000000000
