-- Sirr — the voice: the game's own text-to-speech (the same one accessibility addons use),
-- speaking through a voice installed in Windows. Each language names the voices that speak it
-- (def.voice: parts of their names); the settings show which voices the game sees and let you
-- pick one for each language (SirrDB.set.voices[id]). Volume, speed and mute are in the settings too.

local _, ns = ...
local Sp = {}
ns.Speech = Sp

function Sp.Voices()
    if not (C_VoiceChat and C_VoiceChat.GetTtsVoices) then return {} end
    local ok, list = pcall(C_VoiceChat.GetTtsVoices)
    return ok and type(list) == "table" and list or {}
end

-- Whether a voice speaks the current language (its name holds one of the language's hints).
local function Fits(v)
    local def = ns.Lang and ns.Lang()
    local name = string.lower(v.name or "")
    for _, hint in ipairs(def and def.voice or {}) do
        if name:find(string.lower(hint), 1, true) then return true end
    end
    return false
end

-- The first voice in the list whose name holds the language's first hint, else its second ...:
-- the hints are in order of preference ("Mexico" before "Spanish"), whatever order Windows lists
-- the voices in.
local function ByHints(list)
    local def = ns.Lang and ns.Lang()
    for _, hint in ipairs(def and def.voice or {}) do
        local h = string.lower(hint)
        for _, v in ipairs(list) do
            if string.lower(v.name or ""):find(h, 1, true) then return v end
        end
    end
    return nil
end

-- The voice you picked for the current language (its name), or nil; and setting it (nil: pick for me).
function Sp.Picked()
    local def = ns.Lang and ns.Lang()
    return def and ns.S().voices[def.id] or nil
end
function Sp.SetPicked(name)
    local def = ns.Lang and ns.Lang()
    if def then ns.S().voices[def.id] = name end
end

-- The voice that speaks: the one you picked for the language, else the best fit by its hints.
function Sp.Voice()
    local list = Sp.Voices()
    local want = Sp.Picked()
    if want then
        for _, v in ipairs(list) do if v.name == want then return v end end
    end
    return ByHints(list)
end

-- Whether listening exercises make sense (a voice to speak, and not muted).
function Sp.CanSpeak()
    local s = ns.S()
    return not s.mute and (s.volume or 0) > 0 and Sp.Voice() ~= nil
end

-- Says a text in the language (Arabic: its real spelling, with vowel marks). False when it can't.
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
    local list, picked = Sp.Voices(), Sp.Picked()
    if #list == 0 then Sp.SetPicked(nil) return end
    local at = 0
    for i, v in ipairs(list) do if v.name == picked then at = i end end
    Sp.SetPicked(at < #list and list[at + 1].name or nil)
end

-- What to tell you about the voice, for the settings and the book's header.
function Sp.Status()
    local v = Sp.Voice()
    if ns.S().mute then return "Muted", false end
    if v then return v.name, Fits(v) end
    if #Sp.Voices() == 0 then return "The game sees no voices on this PC", false end
    local def = ns.Lang and ns.Lang()
    return ("No %s voice found"):format(def and def.name or "matching"), false
end

-- How to add a voice for the language (the settings show it when there's none).
function Sp.Help()
    local def = ns.Lang and ns.Lang()
    if def and def.text.voiceHelp then return def.text.voiceHelp end
    local name = def and def.name or "the language's"
    return ("To hear %s, add a %s voice to Windows: Settings > Time & language > Speech > Manage voices > "
        .. "Add voices > %s. Then restart the game. Every word also shows how it's read, so the course works "
        .. "without a voice too."):format(name, name, name)
end

ns.On("VOICE_CHAT_TTS_VOICES_UPDATE", function() ns.Fire("VOICES") end)
