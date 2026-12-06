local _, ns = ...

-- The guide in the Edit action window: what an action can be, by topic. Each entry has the
-- syntax (shown in gold), a description and examples (Insert puts one into the action). An
-- entry without syntax is a note. Keep it in step with what Actions.lua understands.

ns.ACTION_GUIDE = {
    {
        title = "Basics",
        entries = {
            { syntax = "/dance", text = "An emote with its animation, the same as typing it in chat.", examples = { "/dance", "/wave" } },
            { syntax = "/command", text = "Any slash command, also the ones of other addons.", examples = { "/follow" } },
            { syntax = "/e text", text = "A text emote of your own: others see your name and the text. /em and /me work too.", examples = { "/e waves happily", "/me bows deeply" } },
            { syntax = "/s text, /y text", text = "Say or yell.", examples = { "/s Well met!", "/y For the Alliance!" } },
            { syntax = "Text", text = "Text without a slash is said aloud, as with /s.", examples = { "Hello there!" } },
            { syntax = "/p /g /o /raid /rw /i /bg", text = "Party, guild, officer, raid, raid warning, instance and battleground chat.", examples = { "/p Ready when you are!" } },
            { syntax = "/w Name text, /r text, /1 text", text = "A whisper, a reply to the last whisper, a numbered channel (/1 to /9).", examples = { "/w Thrall Meet me in Orgrimmar." } },
        },
    },
    {
        title = "Sequences",
        entries = {
            { syntax = "step; step", text = "Steps run one after another, 2 seconds apart.", examples = { "/bow; Well met!" } },
            { syntax = "/wait N", text = "Changes the pause before the next step, in seconds (0.5 works too).", examples = { "/wait 1", "/dance; /wait 4; /sit", "/wave; /wait 0.5; Hi!" } },
            { syntax = "/queue step", text = "The step waits until you continue: Continue in the sequence panel, its key, or using the action again.", examples = { "/wave; /queue /e Nice to meet you.; /queue /bow" } },
            { syntax = "Chat after a pause", text = "Chat text and protected commands (/cast, /use, /target) go only with a click or key press. At the start of an action they go with the click that starts it; after a pause they wait for you, like /queue.", examples = { "/bow; /wait 1; Well met!" } },
            { text = "The sequence panel shows a running action step by step; set when it shows on the General page." },
        },
    },
    {
        title = "Random",
        entries = {
            { syntax = "a | b | c", text = "One of the variants, picked at random each time.", examples = { "/dance; Hi | Hello | Well met" } },
            { syntax = "(a; b) | (c; d)", text = "Whole sequences as variants: the picked one runs in the step's place.", examples = { "(/bow; Well met) | (/wave; Hi)" } },
            { syntax = "/queue (a) | (b)", text = "The picked sequence waits for you before it starts.", examples = { "/queue (/bow; Hi) | (/wave; Hello)" } },
        },
    },
    {
        title = "Conditions",
        entries = {
            { syntax = "[condition] a | b", text = "Macro conditions pick a variant: the ones whose conditions hold win, one without conditions is used otherwise.", examples = { "[exists] /e waves at %t | /wave" } },
            { syntax = "[a, b]  [a][b]  [noa]", text = "A comma means and, two brackets mean or, \"no\" in front negates.", examples = { "[combat, nomounted] /roar | /cheer", "[group][exists] /wave | /dance" } },
            { syntax = "[condition] (a; b)", text = "Conditions for a whole sequence.", examples = { "[combat] (/oom; /p Out of mana!) | /sit" } },
            { syntax = "[condition] |", text = "Nothing in that case.", examples = { "[combat] | /dance" } },
            { syntax = "exists, help, harm, dead, combat, mounted, group, stealth, swimming, flying, indoors, outdoors, resting, equipped:Type", text = "Common macro conditions: a target exists, it is friendly or hostile or dead; you are in combat, mounted, in a group, stealthed...", examples = { "[mounted] /e pats the mount | /sit" } },
            { syntax = "@unit", text = "Asks about another unit by its game name: target, focus, mouseover, party1 to party4, targettarget. Not by a character's name.", examples = { "[@mouseover, exists] /wave | /bow" } },
            { syntax = "[mod:alt]", text = "A modifier key held when you used the item: shift, ctrl or alt; mod:shift/ctrl is either.", examples = { "[mod:alt] /e hugs %t | /wave" } },
            { text = "Each step is checked when its turn comes, so an earlier step can change it. mod: counts the keys held when you used the item." },
            { heading = "Charades' own" },
            { syntax = "[drawn], [nodrawn]", text = "A weapon in your hand, or none.", examples = { "[drawn] /e salutes with a blade | /salute" } },
            { syntax = "[item:ID]", text = "That item is equipped. item:A/B means either; an item name works too.", examples = { "[item:6256] /e casts a line | /e looks at the water" } },
            { text = "In combat these two keep the value they had when combat started: the game does not let Charades check them then." },
        },
    },
    {
        title = "Text & escapes",
        entries = {
            { syntax = "%t", text = "Your target's name, filled in by the game in chat text.", examples = { "/e waves at %t" } },
            { syntax = "\\|  \\(  \\)", text = "A | or a parenthesis inside the text, not a variant or a group.", examples = { "/s Left \\| right" } },
            { syntax = "\\[", text = "A [ at the start of text that is not conditions.", examples = { "\\[OOC] back soon" } },
            { syntax = "[OOC] text", text = "Brackets that are not all conditions the game knows stay text.", examples = { "[OOC] brb" } },
        },
    },
    {
        title = "Tips & limits",
        entries = {
            { syntax = "One step per line", text = "In this window a line is a step. A line ending with | goes on with the next variant; a sequence used as a variant goes between a line ending with ( and a line starting with ).", examples = { "(/bow; Well met) | (/wave; Hi)" } },
            { syntax = "Clicks and combat", text = "Say, yell, text emotes (/e), numbered channels and protected commands go only with a click or key press: after a pause they wait for Continue. Party, raid, guild, officer chat and whispers go on their own. Emotes work everywhere. In combat favorites, the wheel and Continue work too; from the menu window chat text waits until combat ends." },
            { syntax = "750 characters", text = "The longest action, counted as it is saved (steps joined with ;)." },
            { syntax = "Language", text = "Condition words with an argument are the client's: [equipped:Fishing Poles] works on an English client only." },
            { syntax = "Shift in the wheel", text = "The key that shows Arrange and Options in the open wheel (Shift by default) also counts for [mod:shift]." },
        },
    },
}
