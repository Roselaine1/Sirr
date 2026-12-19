-- Sirr — the voice: the game's own text-to-speech (the same one accessibility addons use),
-- speaking through a voice installed in Windows. Any Arabic voice works; the settings show which
-- voices the game sees and let you pick one. Volume, speed and mute are in the settings too.

local _, ns = ...
local Sp = {}
ns.Speech = Sp

-- Windows' Arabic voices go by these names (the list's names say "Arabic" too).
local ARABIC_NAMES = { "arabic", "hoda", "naayf", "salma", "hamed", "zariyah", "shakir", "fatima", "hamdan" }

function Sp.Voices()
    if not (C_VoiceChat and C_VoiceChat.GetTtsVoices) then return {} end
    local ok, list = pcall(C_VoiceChat.GetTtsVoices)
    return ok and type(list) == "table" and list or {}
end

local function IsArabic(v)
    local name = string.lower(v.name or "")
    for _, key in ipairs(ARABIC_NAMES) do
        if name:find(key, 1, true) then return true end
    end
    return false
end

-- The voice that speaks: the one you picked, else the first Arabic voice the game sees.
function Sp.Voice()
    local list = Sp.Voices()
    local want = ns.S().voice
    if want then
        for _, v in ipairs(list) do if v.name == want then return v end end
    end
    for _, v in ipairs(list) do if IsArabic(v) then return v end end
    return nil
end

function Sp.HasArabic()
    for _, v in ipairs(Sp.Voices()) do if IsArabic(v) then return true end end
    return false
end

-- Whether listening exercises make sense (a voice to speak, and not muted).
function Sp.CanSpeak()
    local s = ns.S()
    return not s.mute and (s.volume or 0) > 0 and Sp.Voice() ~= nil
end

-- Says an Arabic text (its real spelling, with vowel marks). Returns false when it can't.
function Sp.Say(text)
    local s = ns.S()
    if s.mute or (s.volume or 0) <= 0 or not text or text == "" then return false end
    local v = Sp.Voice()
    if not (v and C_VoiceChat and C_VoiceChat.SpeakText) then return false end
    if C_VoiceChat.StopSpeakingText then pcall(C_VoiceChat.StopSpeakingText) end
    local ok = pcall(C_VoiceChat.SpeakText, v.voiceID, text, s.rate or 0, s.volume or 80, false)
    return ok
end

-- Says several in turn (a whole conversation).
function Sp.SayAll(texts)
    local s = ns.S()
    if s.mute or (s.volume or 0) <= 0 then return false end
    local v = Sp.Voice()
    if not (v and C_VoiceChat and C_VoiceChat.SpeakText) then return false end
    if C_VoiceChat.StopSpeakingText then pcall(C_VoiceChat.StopSpeakingText) end
    for _, text in ipairs(texts) do
        pcall(C_VoiceChat.SpeakText, v.voiceID, text, s.rate or 0, s.volume or 80, true)
    end
    return true
end

function Sp.Stop()
    if C_VoiceChat and C_VoiceChat.StopSpeakingText then pcall(C_VoiceChat.StopSpeakingText) end
end

-- The next voice in the game's list (the settings' button), or back to "pick for me".
function Sp.NextVoice()
    local list, s = Sp.Voices(), ns.S()
    if #list == 0 then s.voice = nil return end
    local at = 0
    for i, v in ipairs(list) do if v.name == s.voice then at = i end end
    if at >= #list then s.voice = nil else s.voice = list[at + 1].name end
end

-- What to tell you about the voice, for the settings and the book's header.
function Sp.Status()
    local v = Sp.Voice()
    if ns.S().mute then return "Muted", false end
    if v then return v.name, IsArabic(v) end
    if #Sp.Voices() == 0 then return "The game sees no voices on this PC", false end
    return "No Arabic voice found", false
end

Sp.HELP = "To hear Arabic, add an Arabic voice to Windows: Settings > Time & language > Speech > "
    .. "Manage voices > Add voices > Arabic. Then restart the game. Every word also shows how it's read, "
    .. "so the course works without a voice too."

ns.On("VOICE_CHAT_TTS_VOICES_UPDATE", function() ns.Fire("VOICES") end)
