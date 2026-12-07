local FactionData = import('/lua/factions.lua')

--- Faction of the co-op dialogue lines that only one faction hears, by voice bank and cue.
-- Filled from `Sync.CoopFactionDialogue`, see `UnrestrictWithVoiceover` in ScenarioFramework.lua.
local factionDialogue = {}

local function GetLineKey(bank, cue)
    return tostring(bank) .. '/' .. tostring(cue)
end

--- Returns the faction key of the focus army, or nil for observers
local function GetLocalFactionKey()
    local focusArmy = GetFocusArmy()
    if focusArmy == -1 then
        return nil
    end
    local army = GetArmiesTable().armiesTable[focusArmy]
    local faction = army and FactionData.Factions[army.faction + 1]
    return faction and faction.Key
end

--- Returns whether the dialogue line is meant for a faction other than the local player's.
-- Observers hear all lines.
local function IsOtherFactionLine(bank, cue)
    local lineFaction = factionDialogue[GetLineKey(bank, cue)]
    if not lineFaction then
        return false
    end
    local localFaction = GetLocalFactionKey()
    return localFaction ~= nil and localFaction ~= lineFaction
end

--- Removes the voice lines of other factions from a list of `{Bank = , Cue = }` tables
local function FilterVoices(voices)
    local kept = {}
    for _, voice in voices do
        if not IsOtherFactionLine(voice.Bank, voice.Cue) then
            table.insert(kept, voice)
        end
    end
    return kept
end

--- Skips the dialogue lines that the sim queued for a faction other than the local player's.
-- Every sim queues the same lines so that they stay in sync; only the UI chooses what to show.
local function SkipOtherFactionDialogue()
    if Sync.CoopFactionDialogue then
        for _, line in Sync.CoopFactionDialogue do
            factionDialogue[GetLineKey(line.Bank, line.Cue)] = line.Faction
        end
    end

    local movie = Sync.PlayMFDMovie
    if movie and IsOtherFactionLine(movie[2], movie[3]) then
        Sync.PlayMFDMovie = nil
        Sync.VideoText = nil
        -- the sim waits until a player finishes the movie, so finish it at once
        SimCallback({Func = "OnMovieFinished", Args = movie[1]})
    end

    if Sync.Voice then
        Sync.Voice = FilterVoices(Sync.Voice)
    end
    if Sync.DialogueVoice then
        Sync.DialogueVoice = FilterVoices(Sync.DialogueVoice)
    end
end

local oldOnSync = OnSync
OnSync = function()
    SkipOtherFactionDialogue()
	oldOnSync()
	if Sync.CreateSimAnnouncement then
        import('/lua/ui/game/tabs.lua').CreateSimAnnouncement(Sync.CreateSimAnnouncement)
	end
end
