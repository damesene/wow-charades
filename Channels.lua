local _, ns = ...

-- Which chat the game sends only from a key press or a click (a "hardware event"), and sending
-- the rest directly. Chat that needs a press goes through the secure button like a macro and,
-- after a pause, waits in the sequence for Continue; the rest goes out on its own after its
-- pause, in and out of combat.
--
-- The table follows warcraft.wiki.gg (API_SendChatMessage, read December 2026): say, yell and
-- numbered channels need a press, and since 12.1.7 text emotes too. Party, raid, guild, officer,
-- instance chat and whispers do not. WoW Forever is assumed to work the same until tested.
-- Should the game block a channel all the same, Charades notices (ADDON_ACTION_BLOCKED), says so,
-- the blocked text waits for Continue at once, and from then on that channel waits for a press
-- (remembered in the saved variables).

local C = {}
ns.Channels = C

local NEEDS_PRESS = { SAY = true, YELL = true, EMOTE = true, CHANNEL = true }

-- True when text of this chat type needs a key press or click; unknown types do
function C.NeedsPress(chatType)
    if not chatType or NEEDS_PRESS[chatType] then
        return true
    end
    local blocked = ns.db and ns.db.blockedChannels
    return blocked ~= nil and blocked[chatType] == true
end

local CHANNEL_NAMES = {
    PARTY = "party chat", RAID = "raid chat", RAID_WARNING = "raid warnings", GUILD = "guild chat",
    OFFICER = "officer chat", INSTANCE_CHAT = "instance chat",
    WHISPER = "whispers", SAY = "say", YELL = "yell", EMOTE = "text emotes", CHANNEL = "channels",
}

C.sends = 0 -- how many times Send sent: tells Actions.lua which step sent chat

local lastSent -- { chatType }: the last direct send, until the next frame, for a block reported with it

local function SendFunction()
    return (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
end

local MAX_BYTES = 255 -- what the game sends of one message, as the chat box allows

-- The text cut to what one message holds, not inside a letter of several bytes
local function Fit(text)
    if #text <= MAX_BYTES then
        return text
    end
    local cut = MAX_BYTES
    -- bytes 0x80-0xBF continue a letter: the cut goes before the letter they belong to
    while cut > 0 and string.byte(text, cut + 1) and string.byte(text, cut + 1) >= 0x80 and string.byte(text, cut + 1) < 0xC0 do
        cut = cut - 1
    end
    return string.sub(text, 1, cut)
end

-- Sends text without a key press. chatType as the game names it; target for whispers. False
-- when the client offers no way to send.
function C.Send(chatType, text, target)
    local send = SendFunction()
    if not send then
        return false
    end
    text = Fit(text)
    local sent = { chatType = chatType }
    lastSent = sent
    -- A block reported later belongs to something else
    C_Timer.After(0, function()
        if lastSent == sent then
            lastSent = nil
        end
    end)
    C.sends = C.sends + 1
    send(text, chatType, nil, target)
    return true
end

-- The game refused a send: that chat type waits for a press from now on
local function Blocked(functionName)
    if not (lastSent and type(functionName) == "string" and string.find(functionName, "SendChatMessage", 1, true)) then
        return
    end
    local chatType = lastSent.chatType
    lastSent = nil
    if not ns.db then
        return
    end
    ns.db.blockedChannels = ns.db.blockedChannels or {}
    local known = ns.db.blockedChannels[chatType]
    ns.db.blockedChannels[chatType] = true
    local name = CHANNEL_NAMES[chatType] or chatType
    local function Say(again)
        if again then
            ns.Print("the game did not send that " .. name .. " without a key press: press Continue to send it."
                .. (known and "" or " From now on it waits for Continue too (/charades chattest reset forgets this)."))
        elseif not known then
            ns.Print("the game sends " .. name .. " only from a key press: from now on it waits for Continue in the sequence panel. (/charades chattest reset forgets this.)")
        end
    end
    -- The step it came from waits for Continue now (Actions.lua)
    if C.OnBlocked then
        C.OnBlocked(Say)
    else
        Say(false)
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_ACTION_BLOCKED")
events:RegisterEvent("ADDON_ACTION_FORBIDDEN")
events:SetScript("OnEvent", function(_, _, addon, functionName)
    if addon == "Charades" then
        Blocked(functionName)
    end
end)

-- /charades chattest <type>: sends a test line of that type a moment later, without a key press,
-- and says whether it arrived. For finding out what a client allows.
local ECHO_EVENTS = {
    SAY = { "CHAT_MSG_SAY" }, YELL = { "CHAT_MSG_YELL" }, EMOTE = { "CHAT_MSG_EMOTE" },
    PARTY = { "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER" }, RAID = { "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER" },
    GUILD = { "CHAT_MSG_GUILD" }, OFFICER = { "CHAT_MSG_OFFICER" },
    INSTANCE_CHAT = { "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER" },
    WHISPER = { "CHAT_MSG_WHISPER_INFORM" },
}
local TEST_TYPES = { say = "SAY", yell = "YELL", emote = "EMOTE", party = "PARTY", raid = "RAID", guild = "GUILD",
    officer = "OFFICER", instance = "INSTANCE_CHAT", whisper = "WHISPER" }

local echo = CreateFrame("Frame")
local testing -- { chatType, heard }

echo:SetScript("OnEvent", function()
    if testing then
        testing.heard = true
    end
end)

function C.Test(args)
    local word, target = string.match(strtrim(args or ""), "^(%S*)%s*(.-)$")
    word = string.lower(word or "")
    if word == "reset" then
        if ns.db then
            ns.db.blockedChannels = nil
        end
        ns.Print("forgot which chat types the game blocked; the built-in rules apply again.")
        return
    end
    local chatType = TEST_TYPES[word]
    if not chatType or (chatType == "WHISPER" and target == "") then
        ns.Print("/charades chattest <say | yell | emote | party | raid | guild | officer | instance | whisper <name>>: sends \"Charades test\" there in a second, without a key press, and says whether the game sent it. /charades chattest reset forgets the chat types the game blocked before.")
        return
    end
    if testing then
        ns.Print("a test is still running.")
        return
    end
    testing = { chatType = chatType, heard = false }
    for _, event in ipairs(ECHO_EVENTS[chatType] or {}) do
        echo:RegisterEvent(event)
    end
    local function Done()
        echo:UnregisterAllEvents()
        local heard = testing.heard
        testing = nil
        local rule = C.NeedsPress(chatType) and "Charades waits for a key press for it" or "Charades sends it on its own"
        if heard then
            ns.Print(word .. ": sent without a key press (" .. rule .. ").")
        else
            ns.Print(word .. ": nothing arrived; the game may need a key press for it, or nobody was there to hear it (" .. rule .. ").")
        end
    end
    C_Timer.After(1, function()
        if not C.Send(chatType, "Charades test", target ~= "" and target or nil) then
            echo:UnregisterAllEvents()
            testing = nil
            ns.Print("this client offers no way to send chat.")
            return
        end
        C_Timer.After(2, Done)
    end)
end
