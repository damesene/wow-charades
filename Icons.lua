local addonName, ns = ...

-- Icons are optional on categories and items. A value is a texture file ID (number)
-- or an icon name / path (string). Every button reserves the same icon slot whether
-- an icon is set or not, so labels never shift.

ns.ICON_SIZE = 16
ns.ICON_SLOT = 20 -- icon plus gap

-- Icons shipped with Charades (Icons folder), drawn from Lucide (ISC license, see Icons\LICENSE-Lucide.txt)
ns.CustomIcons = {
    { "wave", "wave hello hi greet bye hand" },
    { "bow", "bow greet respect person" },
    { "salute", "salute flag honor" },
    { "kneel", "kneel king queen royal crown" },
    { "thank", "thank thanks grateful" },
    { "bye", "bye leave goodbye door exit" },
    { "handshake", "handshake deal agree friend" },
    { "hug", "hug embrace friend" },
    { "talk", "talk say chat speak" },
    { "speech", "speech speak talk say" },
    { "question", "question ask what" },
    { "group", "group party friends people" },
    { "dance", "dance music party" },
    { "cheer", "cheer party celebrate hooray" },
    { "laugh", "laugh lol funny haha" },
    { "smile", "smile happy glad" },
    { "sad", "sad unhappy frown" },
    { "cry", "cry tears sad weep" },
    { "angry", "angry mad rage" },
    { "annoyed", "annoyed bored sigh" },
    { "meh", "meh shrug whatever" },
    { "shy", "shy hide blush" },
    { "kiss", "kiss love heart" },
    { "love", "love heart romance" },
    { "heartbreak", "heartbreak broken sad" },
    { "flirt", "flirt wink charm" },
    { "cool", "cool glasses smart" },
    { "applaud", "applaud clap bravo sparkle" },
    { "idea", "idea think lightbulb" },
    { "think", "think ponder brain" },
    { "flex", "flex muscle strong" },
    { "roar", "roar shout yell loud" },
    { "sit", "sit chair rest" },
    { "sleep", "sleep bed rest tired" },
    { "night", "night moon sleep" },
    { "point", "point there look" },
    { "look", "look see watch eye" },
    { "listen", "listen hear ear" },
    { "yes", "yes nod agree ok" },
    { "no", "no disagree shake" },
    { "check", "check done ok yes" },
    { "cross", "cross no cancel" },
    { "beg", "beg money please" },
    { "eat", "eat food meat hungry" },
    { "drink", "drink beer ale cheers" },
    { "wine", "wine drink toast" },
    { "coffee", "coffee tea cup" },
    { "cake", "cake birthday party" },
    { "walk", "walk steps travel" },
    { "wait", "wait time patience" },
    { "sing", "sing song mic" },
    { "guitar", "guitar music play" },
    { "drum", "drum music beat" },
    { "drama", "drama theater act roleplay masks" },
    { "gift", "gift present" },
    { "dice", "dice roll random luck" },
    { "game", "game play fun" },
    { "magic", "magic spell wand" },
    { "train", "train choo" },
    { "chicken", "chicken bird coward" },
    { "cat", "cat pet" },
    { "dog", "dog pet" },
    { "ghost", "ghost spooky boo" },
    { "rocket", "rocket launch fast" },
    { "rude", "rude fist threat" },
    { "fight", "fight duel battle swords" },
    { "sword", "sword attack weapon" },
    { "shield", "shield defend protect" },
    { "fire", "fire flame burn hot" },
    { "skull", "skull death danger" },
    { "bomb", "bomb explode boom" },
    { "target", "target aim focus" },
    { "alert", "alert warning danger" },
    { "trophy", "trophy win victory" },
    { "coins", "coins gold money" },
    { "gem", "gem jewel treasure" },
    { "key", "key unlock" },
    { "map", "map travel explore" },
    { "compass", "compass direction explore" },
    { "home", "home house hearth" },
    { "tent", "tent camp rest" },
    { "book", "book read story lore" },
    { "scroll", "scroll quest letter" },
    { "bell", "bell ring attention" },
    { "sun", "sun day warm" },
    { "snow", "snow cold winter" },
    { "flower", "flower nature gift" },
    { "tree", "tree forest nature" },
    { "mountain", "mountain climb" },
    { "star", "star favorite" },
    { "hello", "hello hi greet morning" },
    { "welcome", "welcome host serve greet" },
    { "hail", "hail salute honor" },
    { "curtsey", "curtsey bow polite" },
    { "grovel", "grovel beg kneel low" },
    { "commend", "commend praise award" },
    { "congrats", "congrats congratulate medal" },
    { "guffaw", "guffaw laugh loud" },
    { "talkex", "exclaim talk shout" },
    { "ask", "ask talk question conversation" },
    { "followme", "follow me lead way" },
    { "boggle", "boggle stare shock" },
    { "clap", "clap applause hands" },
    { "confused", "confused unsure" },
    { "curious", "curious search look" },
    { "gasp", "gasp shock breath" },
    { "gloat", "gloat brag smug" },
    { "golfclap", "golf clap polite" },
    { "mourn", "mourn grief funeral" },
    { "plead", "plead please beg" },
    { "pray", "pray prayer faith" },
    { "puzzled", "puzzled question huh" },
    { "chuckle", "chuckle laugh" },
    { "giggle", "giggle laugh cute" },
    { "violin", "violin music sad" },
    { "peon", "peon work mine" },
    { "party", "party fun celebrate" },
    { "rofl", "rofl laugh floor" },
    { "lay", "lay lie down rest" },
    { "feast", "feast food dinner" },
    { "cackle", "cackle evil laugh" },
    { "surrender", "surrender give up" },
    { "attacktarget", "attack target" },
    { "charge", "charge attack rush" },
    { "flee", "flee run away" },
    { "healme", "heal me healer" },
    { "helpme", "help me rescue" },
    { "incoming", "incoming enemy alarm" },
    { "oom", "oom out of mana" },
    { "openfire", "open fire attack" },
    { "taunt", "taunt provoke come" },
    { "insult", "insult offend" },
    { "lost", "lost where" },
    { "potion", "potion alchemy flask" },
    { "apple", "apple fruit food" },
    { "bread", "bread food bake" },
    { "meat", "meat food steak" },
    { "cookie", "cookie sweet snack" },
    { "candy", "candy sweet treat" },
    { "milk", "milk drink" },
    { "water", "water drink glass" },
    { "fish", "fish fishing" },
    { "axe", "axe weapon chop" },
    { "hammer", "hammer craft build" },
    { "archery", "bow arrow archery hunter" },
    { "feather", "feather light" },
    { "write", "write note journal" },
    { "letter", "letter mail message" },
    { "lantern", "lantern lamp light" },
    { "castle", "castle keep city" },
    { "anchor", "anchor sea port" },
    { "ship", "ship boat sail" },
    { "turtle", "turtle slow" },
    { "squirrel", "squirrel critter" },
    { "snail", "snail slow" },
    { "bug", "bug insect" },
    { "paw", "paw pet tracks" },
    { "bone", "bone dead" },
    { "sprout", "sprout grow plant" },
    { "clover", "clover luck" },
    { "leaf", "leaf nature" },
    { "umbrella", "umbrella rain" },
    { "rainbow", "rainbow color" },
    { "storm", "storm thunder weather" },
    { "shell", "shell beach sea" },
    { "pine", "pine forest tree" },
    { "peak", "peak snow mountain" },
    { "waves", "waves sea swim" },
    { "savings", "savings money bank" },
    { "rest", "rest eyes calm" },
    { "stars", "stars night sky" },
    { "alarm", "alarm bell ring" },
    { "history", "history recent time clock" },
    { "baby", "baby child" },
    { "rat", "rat mouse critter" },
    { "quote", "quote say story" },
    -- 100 more drawn from Lucide in the same style
    { "beer", "beer ale tavern drink" },
    { "soda", "soda cup drink" },
    { "pizza", "pizza food" },
    { "sandwich", "sandwich food" },
    { "soup", "soup stew bowl food" },
    { "icecream", "ice cream dessert" },
    { "croissant", "croissant pastry bread" },
    { "carrot", "carrot vegetable" },
    { "cherry", "cherry fruit" },
    { "grape", "grape fruit wine" },
    { "banana", "banana fruit" },
    { "lemon", "lemon citrus fruit" },
    { "drumstick", "drumstick chicken meat" },
    { "ham", "ham meat" },
    { "friedegg", "egg breakfast" },
    { "egg", "egg" },
    { "wheat", "wheat grain farm" },
    { "pot", "pot cooking stew" },
    { "utensils", "fork knife eat meal" },
    { "martini", "cocktail drink bar" },
    { "rain", "rain cloud weather" },
    { "thunder", "thunder lightning storm" },
    { "wind", "wind breeze" },
    { "sunrise", "sunrise morning dawn" },
    { "sunset", "sunset evening" },
    { "moon", "moon night" },
    { "droplet", "drop water tear" },
    { "tornado", "tornado whirlwind" },
    { "snowflake", "snowflake winter cold" },
    { "forest", "forest trees" },
    { "blossom", "flower blossom" },
    { "snowpeak", "mountain snow" },
    { "cloud", "cloud sky" },
    { "world", "world planet earth" },
    { "bird", "bird" },
    { "rabbit", "rabbit bunny" },
    { "puppy", "dog puppy pet" },
    { "kitty", "cat kitty pet" },
    { "wand", "wand magic spell" },
    { "sparkles", "sparkles magic shine" },
    { "crown", "crown king queen royal" },
    { "flask", "flask potion alchemy" },
    { "hourglass", "hourglass time sand" },
    { "lock", "lock locked" },
    { "unlock", "unlock open" },
    { "door", "door enter leave" },
    { "pin", "pin place location" },
    { "pickaxe", "pickaxe mining" },
    { "shovel", "shovel dig" },
    { "duel", "duel swords fight" },
    { "protect", "protect guard shield" },
    { "danger", "danger warning shield" },
    { "deathskull", "skull death" },
    { "poison", "poison disease" },
    { "campfire", "campfire fire camp" },
    { "zap", "lightning zap power" },
    { "jewel", "jewel treasure" },
    { "heal", "heal health life" },
    { "bandage", "bandage first aid" },
    { "pill", "pill medicine" },
    { "church", "church chapel holy" },
    { "tower", "tower keep" },
    { "eye", "eye watch look" },
    { "hidden", "hidden stealth invisible" },
    { "backpack", "backpack bag travel" },
    { "oldkey", "key" },
    { "handheart", "heart care kind" },
    { "rock", "rock metal horns" },
    { "friends", "friends deal handshake" },
    { "thumbsup", "thumbs up yes good" },
    { "thumbsdown", "thumbs down no bad" },
    { "helping", "help hand" },
    { "serve", "serve waiter tray" },
    { "lovenote", "love message" },
    { "chat", "chat message text" },
    { "mail", "mail letter post" },
    { "send", "send message" },
    { "megaphone", "megaphone announce shout" },
    { "ear", "ear listen hear" },
    { "footprints", "footprints walk track" },
    { "stand", "stand person" },
    { "crowd", "crowd people group" },
    { "glasses", "glasses read" },
    { "frown", "frown sad" },
    { "lol", "laugh lol" },
    { "happy", "happy smile" },
    { "robot", "robot bot gnome" },
    { "note", "music note song" },
    { "piano", "piano music" },
    { "headphones", "headphones music" },
    { "medal", "medal reward" },
    { "award", "award prize" },
    { "crosshair", "aim crosshair target" },
    { "ringbell", "bell ring call" },
    { "camera", "camera photo picture" },
    { "theater", "theater stage show" },
    { "ticket", "ticket" },
    { "storybook", "story book love" },
    { "journal", "journal write notes" },
    { "paint", "paint brush art" },
}
-- Hand-picked game icons with search words
ns.RecommendedIcons = {
    { "Ability_Warrior_BattleShout", "shout roar cheer" },
    { "Ability_Warrior_Charge", "charge attack run fight" },
    { "Ability_Rogue_Sprint", "run sprint fast leave bye" },
    { "Ability_Stealth", "sneak hide shy" },
    { "Ability_Hunter_BeastCall", "call wave greet hello" },
    { "Ability_Racial_BearForm", "bear strength flex" },
    { "Ability_Druid_CatForm", "cat" },
    { "Ability_Mount_RidingHorse", "horse ride travel" },
    { "Ability_Hunter_Pet_Wolf", "wolf dog" },
    { "Ability_Seal", "seal" },
    { "Spell_Nature_Sleep", "sleep night rest" },
    { "Spell_Nature_Polymorph", "sheep funny laugh" },
    { "Spell_Nature_Invisibilty", "invisible vanish" },
    { "Spell_Nature_Lightning", "lightning energy dance" },
    { "Spell_Nature_Rejuvenation", "nature leaf calm" },
    { "Spell_Holy_Heal", "heal light thank" },
    { "Spell_Holy_Renew", "renew kneel" },
    { "Spell_Holy_PrayerOfHealing02", "prayer beg bow greet" },
    { "Spell_Holy_MindVision", "eye look point" },
    { "Spell_Holy_HolyBolt", "light applaud" },
    { "Spell_Fire_Fire", "fire" },
    { "Spell_Frost_FrostBolt02", "frost cold tears cry" },
    { "Spell_Shadow_Charm", "charm flirt love mood" },
    { "Spell_Shadow_DeathScream", "scream fear roar" },
    { "Spell_Shadow_Possession", "possession rude evil" },
    { "INV_Misc_QuestionMark", "question mark ask" },
    { "INV_Misc_Note_01", "note text talk" },
    { "INV_Misc_Book_09", "book story" },
    { "INV_Scroll_03", "scroll" },
    { "INV_Letter_15", "letter message" },
    { "INV_Misc_Coin_01", "coin money gold" },
    { "INV_Misc_Bag_08", "bag other" },
    { "INV_Misc_Food_15", "food eat" },
    { "INV_Drink_05", "drink" },
    { "INV_Misc_Fish_02", "fish" },
    { "INV_Fishingpole_02", "fishing" },
    { "INV_Misc_Flower_02", "flower love kiss" },
    { "INV_Misc_Bone_HumanSkull_01", "skull death" },
    { "INV_Misc_Head_Dragon_01", "dragon" },
    { "INV_Misc_Rune_01", "rune home" },
    { "INV_Misc_Map_01", "map travel" },
    { "INV_Misc_Key_03", "key" },
    { "INV_Misc_Orb_01", "orb magic" },
    { "INV_Misc_Pocketwatch_01", "time watch wait" },
    { "INV_Jewelry_Ring_03", "ring" },
    { "INV_Sword_04", "sword fight salute" },
    { "INV_Shield_06", "shield defense" },
}

-- "@name" refers to an icon shipped in this addon's Icons folder
function ns.IconPath(icon)
    if type(icon) == "number" then
        return icon
    end
    if type(icon) == "string" and string.sub(icon, 1, 1) == "@" then
        return "Interface\\AddOns\\" .. addonName .. "\\Icons\\" .. string.sub(icon, 2)
    end
    if type(icon) == "string" and icon ~= "" then
        if string.find(icon, "\\", 1, true) then
            return icon
        end
        return "Interface\\Icons\\" .. icon
    end
    return nil
end

-- Accepts user input: a file ID, an icon name or a full path; returns a storable value or nil
function ns.ParseIcon(input)
    input = strtrim(input or "")
    if input == "" then
        return nil
    end
    if string.match(input, "^%d+$") then
        return tonumber(input)
    end
    if string.match(input, "^@[%w_%-]+$") or string.match(input, "^[%w_\\ %-]+$") then
        return input
    end
    return nil
end

function ns.IconsEnabled()
    return ns.db and ns.db.showIcons
end

-- Generated by the icon split: each bundled icon's own tile colour (tint for Icons/tile.tga)
ns.ICON_COLORS = {
    wave = { 0.094, 0.184, 0.361 },
    bow = { 0.094, 0.184, 0.361 },
    salute = { 0.094, 0.184, 0.361 },
    kneel = { 0.094, 0.184, 0.361 },
    thank = { 0.094, 0.184, 0.361 },
    bye = { 0.094, 0.184, 0.361 },
    handshake = { 0.094, 0.184, 0.361 },
    hug = { 0.094, 0.184, 0.361 },
    talk = { 0.094, 0.184, 0.361 },
    speech = { 0.094, 0.184, 0.361 },
    question = { 0.094, 0.184, 0.361 },
    group = { 0.094, 0.184, 0.361 },
    dance = { 0.376, 0.255, 0.043 },
    cheer = { 0.376, 0.255, 0.043 },
    laugh = { 0.376, 0.255, 0.043 },
    smile = { 0.376, 0.255, 0.043 },
    sad = { 0.376, 0.255, 0.043 },
    cry = { 0.376, 0.255, 0.043 },
    angry = { 0.376, 0.255, 0.043 },
    annoyed = { 0.376, 0.255, 0.043 },
    meh = { 0.376, 0.255, 0.043 },
    shy = { 0.376, 0.255, 0.043 },
    kiss = { 0.376, 0.255, 0.043 },
    love = { 0.376, 0.255, 0.043 },
    heartbreak = { 0.376, 0.255, 0.043 },
    flirt = { 0.376, 0.255, 0.043 },
    cool = { 0.376, 0.255, 0.043 },
    applaud = { 0.376, 0.255, 0.043 },
    idea = { 0.376, 0.255, 0.043 },
    think = { 0.376, 0.255, 0.043 },
    flex = { 0.086, 0.259, 0.141 },
    roar = { 0.086, 0.259, 0.141 },
    sit = { 0.086, 0.259, 0.141 },
    sleep = { 0.086, 0.259, 0.141 },
    night = { 0.086, 0.259, 0.141 },
    point = { 0.086, 0.259, 0.141 },
    look = { 0.086, 0.259, 0.141 },
    listen = { 0.086, 0.259, 0.141 },
    yes = { 0.086, 0.259, 0.141 },
    no = { 0.086, 0.259, 0.141 },
    check = { 0.086, 0.259, 0.141 },
    cross = { 0.086, 0.259, 0.141 },
    beg = { 0.086, 0.259, 0.141 },
    eat = { 0.086, 0.259, 0.141 },
    drink = { 0.086, 0.259, 0.141 },
    wine = { 0.086, 0.259, 0.141 },
    coffee = { 0.086, 0.259, 0.141 },
    cake = { 0.086, 0.259, 0.141 },
    walk = { 0.086, 0.259, 0.141 },
    wait = { 0.086, 0.259, 0.141 },
    sing = { 0.259, 0.106, 0.322 },
    guitar = { 0.259, 0.106, 0.322 },
    drum = { 0.259, 0.106, 0.322 },
    drama = { 0.259, 0.106, 0.322 },
    gift = { 0.259, 0.106, 0.322 },
    dice = { 0.259, 0.106, 0.322 },
    game = { 0.259, 0.106, 0.322 },
    magic = { 0.259, 0.106, 0.322 },
    train = { 0.259, 0.106, 0.322 },
    chicken = { 0.259, 0.106, 0.322 },
    cat = { 0.259, 0.106, 0.322 },
    dog = { 0.259, 0.106, 0.322 },
    ghost = { 0.259, 0.106, 0.322 },
    rocket = { 0.259, 0.106, 0.322 },
    rude = { 0.325, 0.086, 0.063 },
    fight = { 0.325, 0.086, 0.063 },
    sword = { 0.325, 0.086, 0.063 },
    shield = { 0.325, 0.086, 0.063 },
    fire = { 0.325, 0.086, 0.063 },
    skull = { 0.325, 0.086, 0.063 },
    bomb = { 0.325, 0.086, 0.063 },
    target = { 0.325, 0.086, 0.063 },
    alert = { 0.325, 0.086, 0.063 },
    trophy = { 0.059, 0.227, 0.255 },
    coins = { 0.059, 0.227, 0.255 },
    gem = { 0.059, 0.227, 0.255 },
    key = { 0.059, 0.227, 0.255 },
    map = { 0.059, 0.227, 0.255 },
    compass = { 0.059, 0.227, 0.255 },
    home = { 0.059, 0.227, 0.255 },
    tent = { 0.059, 0.227, 0.255 },
    book = { 0.059, 0.227, 0.255 },
    scroll = { 0.059, 0.227, 0.255 },
    bell = { 0.059, 0.227, 0.255 },
    sun = { 0.059, 0.227, 0.255 },
    snow = { 0.059, 0.227, 0.255 },
    flower = { 0.059, 0.227, 0.255 },
    tree = { 0.059, 0.227, 0.255 },
    mountain = { 0.059, 0.227, 0.255 },
    star = { 0.059, 0.227, 0.255 },
    hello = { 0.094, 0.184, 0.361 },
    welcome = { 0.094, 0.184, 0.361 },
    hail = { 0.094, 0.184, 0.361 },
    curtsey = { 0.094, 0.184, 0.361 },
    grovel = { 0.094, 0.184, 0.361 },
    commend = { 0.094, 0.184, 0.361 },
    congrats = { 0.094, 0.184, 0.361 },
    guffaw = { 0.094, 0.184, 0.361 },
    talkex = { 0.094, 0.184, 0.361 },
    ask = { 0.094, 0.184, 0.361 },
    followme = { 0.094, 0.184, 0.361 },
    boggle = { 0.376, 0.255, 0.043 },
    clap = { 0.376, 0.255, 0.043 },
    confused = { 0.376, 0.255, 0.043 },
    curious = { 0.376, 0.255, 0.043 },
    gasp = { 0.376, 0.255, 0.043 },
    gloat = { 0.376, 0.255, 0.043 },
    golfclap = { 0.376, 0.255, 0.043 },
    mourn = { 0.376, 0.255, 0.043 },
    plead = { 0.376, 0.255, 0.043 },
    pray = { 0.376, 0.255, 0.043 },
    puzzled = { 0.376, 0.255, 0.043 },
    chuckle = { 0.259, 0.106, 0.322 },
    giggle = { 0.259, 0.106, 0.322 },
    violin = { 0.259, 0.106, 0.322 },
    peon = { 0.259, 0.106, 0.322 },
    party = { 0.259, 0.106, 0.322 },
    rofl = { 0.086, 0.259, 0.141 },
    lay = { 0.086, 0.259, 0.141 },
    feast = { 0.086, 0.259, 0.141 },
    cackle = { 0.325, 0.086, 0.063 },
    surrender = { 0.325, 0.086, 0.063 },
    attacktarget = { 0.325, 0.086, 0.063 },
    charge = { 0.325, 0.086, 0.063 },
    flee = { 0.325, 0.086, 0.063 },
    healme = { 0.325, 0.086, 0.063 },
    helpme = { 0.325, 0.086, 0.063 },
    incoming = { 0.325, 0.086, 0.063 },
    oom = { 0.325, 0.086, 0.063 },
    openfire = { 0.325, 0.086, 0.063 },
    taunt = { 0.325, 0.086, 0.063 },
    insult = { 0.325, 0.086, 0.063 },
    lost = { 0.059, 0.227, 0.255 },
    potion = { 0.259, 0.106, 0.322 },
    apple = { 0.086, 0.259, 0.141 },
    bread = { 0.086, 0.259, 0.141 },
    meat = { 0.086, 0.259, 0.141 },
    cookie = { 0.086, 0.259, 0.141 },
    candy = { 0.259, 0.106, 0.322 },
    milk = { 0.086, 0.259, 0.141 },
    water = { 0.086, 0.259, 0.141 },
    fish = { 0.059, 0.227, 0.255 },
    axe = { 0.325, 0.086, 0.063 },
    hammer = { 0.059, 0.227, 0.255 },
    archery = { 0.325, 0.086, 0.063 },
    feather = { 0.059, 0.227, 0.255 },
    write = { 0.059, 0.227, 0.255 },
    letter = { 0.059, 0.227, 0.255 },
    lantern = { 0.059, 0.227, 0.255 },
    castle = { 0.059, 0.227, 0.255 },
    anchor = { 0.059, 0.227, 0.255 },
    ship = { 0.059, 0.227, 0.255 },
    turtle = { 0.259, 0.106, 0.322 },
    squirrel = { 0.259, 0.106, 0.322 },
    snail = { 0.259, 0.106, 0.322 },
    bug = { 0.259, 0.106, 0.322 },
    paw = { 0.259, 0.106, 0.322 },
    bone = { 0.325, 0.086, 0.063 },
    sprout = { 0.059, 0.227, 0.255 },
    clover = { 0.059, 0.227, 0.255 },
    leaf = { 0.059, 0.227, 0.255 },
    umbrella = { 0.059, 0.227, 0.255 },
    rainbow = { 0.059, 0.227, 0.255 },
    storm = { 0.059, 0.227, 0.255 },
    shell = { 0.059, 0.227, 0.255 },
    pine = { 0.059, 0.227, 0.255 },
    peak = { 0.059, 0.227, 0.255 },
    waves = { 0.059, 0.227, 0.255 },
    savings = { 0.059, 0.227, 0.255 },
    rest = { 0.086, 0.259, 0.141 },
    stars = { 0.059, 0.227, 0.255 },
    alarm = { 0.059, 0.227, 0.255 },
    history = { 0.059, 0.227, 0.255 },
    baby = { 0.259, 0.106, 0.322 },
    rat = { 0.259, 0.106, 0.322 },
    quote = { 0.094, 0.184, 0.361 },
    beer = { 0.086, 0.259, 0.141 },
    soda = { 0.086, 0.259, 0.141 },
    pizza = { 0.086, 0.259, 0.141 },
    sandwich = { 0.086, 0.259, 0.141 },
    soup = { 0.086, 0.259, 0.141 },
    icecream = { 0.086, 0.259, 0.141 },
    croissant = { 0.086, 0.259, 0.141 },
    carrot = { 0.086, 0.259, 0.141 },
    cherry = { 0.086, 0.259, 0.141 },
    grape = { 0.086, 0.259, 0.141 },
    banana = { 0.086, 0.259, 0.141 },
    lemon = { 0.086, 0.259, 0.141 },
    drumstick = { 0.086, 0.259, 0.141 },
    ham = { 0.086, 0.259, 0.141 },
    friedegg = { 0.086, 0.259, 0.141 },
    egg = { 0.086, 0.259, 0.141 },
    wheat = { 0.086, 0.259, 0.141 },
    pot = { 0.086, 0.259, 0.141 },
    utensils = { 0.086, 0.259, 0.141 },
    martini = { 0.086, 0.259, 0.141 },
    rain = { 0.059, 0.227, 0.255 },
    thunder = { 0.059, 0.227, 0.255 },
    wind = { 0.059, 0.227, 0.255 },
    sunrise = { 0.059, 0.227, 0.255 },
    sunset = { 0.059, 0.227, 0.255 },
    moon = { 0.059, 0.227, 0.255 },
    droplet = { 0.059, 0.227, 0.255 },
    tornado = { 0.059, 0.227, 0.255 },
    snowflake = { 0.059, 0.227, 0.255 },
    forest = { 0.059, 0.227, 0.255 },
    blossom = { 0.059, 0.227, 0.255 },
    snowpeak = { 0.059, 0.227, 0.255 },
    cloud = { 0.059, 0.227, 0.255 },
    world = { 0.059, 0.227, 0.255 },
    bird = { 0.259, 0.106, 0.322 },
    rabbit = { 0.259, 0.106, 0.322 },
    puppy = { 0.259, 0.106, 0.322 },
    kitty = { 0.259, 0.106, 0.322 },
    wand = { 0.325, 0.086, 0.063 },
    sparkles = { 0.325, 0.086, 0.063 },
    crown = { 0.325, 0.086, 0.063 },
    flask = { 0.325, 0.086, 0.063 },
    hourglass = { 0.325, 0.086, 0.063 },
    lock = { 0.325, 0.086, 0.063 },
    unlock = { 0.325, 0.086, 0.063 },
    door = { 0.325, 0.086, 0.063 },
    pin = { 0.325, 0.086, 0.063 },
    pickaxe = { 0.325, 0.086, 0.063 },
    shovel = { 0.325, 0.086, 0.063 },
    duel = { 0.325, 0.086, 0.063 },
    protect = { 0.325, 0.086, 0.063 },
    danger = { 0.325, 0.086, 0.063 },
    deathskull = { 0.325, 0.086, 0.063 },
    poison = { 0.325, 0.086, 0.063 },
    campfire = { 0.325, 0.086, 0.063 },
    zap = { 0.325, 0.086, 0.063 },
    jewel = { 0.325, 0.086, 0.063 },
    heal = { 0.325, 0.086, 0.063 },
    bandage = { 0.325, 0.086, 0.063 },
    pill = { 0.325, 0.086, 0.063 },
    church = { 0.325, 0.086, 0.063 },
    tower = { 0.325, 0.086, 0.063 },
    eye = { 0.325, 0.086, 0.063 },
    hidden = { 0.325, 0.086, 0.063 },
    backpack = { 0.325, 0.086, 0.063 },
    oldkey = { 0.325, 0.086, 0.063 },
    handheart = { 0.094, 0.184, 0.361 },
    rock = { 0.094, 0.184, 0.361 },
    friends = { 0.094, 0.184, 0.361 },
    thumbsup = { 0.094, 0.184, 0.361 },
    thumbsdown = { 0.094, 0.184, 0.361 },
    helping = { 0.094, 0.184, 0.361 },
    serve = { 0.094, 0.184, 0.361 },
    lovenote = { 0.094, 0.184, 0.361 },
    chat = { 0.094, 0.184, 0.361 },
    mail = { 0.094, 0.184, 0.361 },
    send = { 0.094, 0.184, 0.361 },
    megaphone = { 0.094, 0.184, 0.361 },
    ear = { 0.094, 0.184, 0.361 },
    footprints = { 0.094, 0.184, 0.361 },
    stand = { 0.094, 0.184, 0.361 },
    crowd = { 0.094, 0.184, 0.361 },
    glasses = { 0.094, 0.184, 0.361 },
    frown = { 0.094, 0.184, 0.361 },
    lol = { 0.094, 0.184, 0.361 },
    happy = { 0.094, 0.184, 0.361 },
    robot = { 0.094, 0.184, 0.361 },
    note = { 0.376, 0.255, 0.043 },
    piano = { 0.376, 0.255, 0.043 },
    headphones = { 0.376, 0.255, 0.043 },
    medal = { 0.376, 0.255, 0.043 },
    award = { 0.376, 0.255, 0.043 },
    crosshair = { 0.376, 0.255, 0.043 },
    ringbell = { 0.376, 0.255, 0.043 },
    camera = { 0.376, 0.255, 0.043 },
    theater = { 0.376, 0.255, 0.043 },
    ticket = { 0.376, 0.255, 0.043 },
    storybook = { 0.376, 0.255, 0.043 },
    journal = { 0.376, 0.255, 0.043 },
    paint = { 0.376, 0.255, 0.043 },
}

-- Bundled icons are drawn in two layers: a grey tile tinted with a colour (the icon's own, or one
-- the player picked), and the white glyph on top. The tile's grey is darkened by TILE_GAIN so
-- the tint can brighten it back. Themes with flat icons (Modern) use a plain square instead.
local TILE_GAIN = 1.6
local TILE = "Interface\\AddOns\\" .. addonName .. "\\Icons\\tile"
local GLYPHS = "Interface\\AddOns\\" .. addonName .. "\\Icons\\glyph\\"

-- An icon colour is "rrggbb", or "none" for the glyph alone without a tile
function ns.IsIconColor(color)
    return color == "none" or ns.ParseColor(color) ~= nil
end

-- "rrggbb" to 0..1 values, or nil
function ns.ParseColor(color)
    if type(color) ~= "string" or not string.match(color, "^%x%x%x%x%x%x$") then
        return nil
    end
    return tonumber(string.sub(color, 1, 2), 16) / 255, tonumber(string.sub(color, 3, 4), 16) / 255, tonumber(string.sub(color, 5, 6), 16) / 255
end

-- The bundled icon's name ("@wave" -> "wave") when it has a tile and a glyph
local function TileIconName(icon)
    local name = type(icon) == "string" and string.match(icon, "^@(.+)$")
    return name and ns.ICON_COLORS[name] and name or nil
end

-- The colour an icon shows: the picked one, or the icon's own (nil for game icons and "none")
function ns.IconTint(icon, color)
    if color == "none" then
        return nil
    end
    local r, g, b = ns.ParseColor(color)
    if r then
        return r, g, b
    end
    local name = TileIconName(icon)
    if name then
        local own = ns.ICON_COLORS[name]
        return own[1], own[2], own[3]
    end
    return nil
end

-- The tile drawn under each icon texture, made on first use
local tiles = setmetatable({}, { __mode = "k" })

local function TileOf(texture)
    local tile = tiles[texture]
    if not tile then
        tile = texture:GetParent():CreateTexture(nil, "ARTWORK")
        local layer, sublevel = texture:GetDrawLayer()
        tile:SetDrawLayer(layer or "ARTWORK", math.max(-8, (sublevel or 0) - 1))
        tiles[texture] = tile
    end
    return tile
end

-- Turns an icon (and its tile) by radians anticlockwise, where the client can turn textures;
-- 0 puts it upright again. Clients without it keep their icons upright.
function ns.SetIconRotation(texture, radians)
    if not texture.SetRotation then
        return
    end
    texture:SetRotation(radians)
    local tile = tiles[texture]
    if tile and tile.SetRotation then
        tile:SetRotation(radians)
    end
end

-- Shows the icon in the fixed slot or leaves the slot empty. color: "rrggbb" picked for it, or nil
-- force: draw it even with icons turned off (the editor's previews)
function ns.SetIcon(texture, icon, color, force)
    local path = (force or ns.IconsEnabled()) and ns.IconPath(icon)
    local tile = tiles[texture]
    if not path then
        texture:Hide()
        if tile then
            tile:Hide()
        end
        return
    end
    texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    texture:Show()
    local name = TileIconName(icon)
    local r, g, b = ns.IconTint(icon, color)
    if name and color == "none" then
        -- The glyph alone, no tile behind it
        if tile then
            tile:Hide()
        end
        texture:SetTexture(GLYPHS .. name)
    elseif name then
        tile = TileOf(texture)
        tile:ClearAllPoints()
        tile:SetAllPoints(texture)
        if ns.Theme().flatIcons then
            tile:SetColorTexture(r, g, b, 1)
            tile:SetVertexColor(1, 1, 1, 1)
        else
            tile:SetTexture(TILE)
            tile:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            tile:SetVertexColor(math.min(1, r * TILE_GAIN), math.min(1, g * TILE_GAIN), math.min(1, b * TILE_GAIN), 1)
        end
        tile:Show()
        texture:SetTexture(GLYPHS .. name)
    else
        texture:SetTexture(path)
        if r then
            -- A game icon keeps its picture; the colour is a thin frame around it
            tile = TileOf(texture)
            tile:ClearAllPoints()
            tile:SetPoint("TOPLEFT", texture, "TOPLEFT", -1, 1)
            tile:SetPoint("BOTTOMRIGHT", texture, "BOTTOMRIGHT", 1, -1)
            tile:SetColorTexture(r, g, b, 1)
            tile:SetVertexColor(1, 1, 1, 1)
            tile:Show()
        elseif tile then
            tile:Hide()
        end
    end
end

-- Label position depends only on the global setting, never on whether this item has an icon
function ns.TextOffset(base)
    return base + (ns.IconsEnabled() and ns.ICON_SLOT or 0)
end

-- All icons the client offers for macros (the same set as the macro icon picker)
local allIcons
local function BuildAllIcons()
    allIcons = {}
    local seen = {}
    local function Collect(fill)
        if type(fill) ~= "function" then
            return
        end
        local list = {}
        if not pcall(fill, list) then
            return
        end
        for _, icon in ipairs(list) do
            if not seen[icon] then
                seen[icon] = true
                table.insert(allIcons, icon)
            end
        end
    end
    Collect(GetLooseMacroIcons)
    Collect(GetLooseMacroItemIcons)
    Collect(GetMacroIcons)
    Collect(GetMacroItemIcons)
end

-- Picker ---------------------------------------------------------------------

local COLUMNS, ROWS, CELL = 8, 6, 36
local SCROLLBAR_WIDTH = 10
local picker
local pickerState = { tab = "charades", offset = 0, matches = {}, onPick = nil }

-- Every word of the query must appear (so "food 1" or "sword 2h" narrow the list)
local function MatchesAllWords(text, query)
    for word in string.gmatch(query, "%S+") do
        if not string.find(text, word, 1, true) then
            return false
        end
    end
    return true
end

local function CustomMatches(query)
    local matches = {}
    for _, entry in ipairs(ns.CustomIcons) do
        if query == "" or MatchesAllWords(entry[1] .. " " .. entry[2], query) then
            table.insert(matches, "@" .. entry[1])
        end
    end
    return matches
end

-- Game tab: the hand-picked icons first (with search words), then every classic game icon.
local gameIcons
local function BuildGameIcons()
    gameIcons = {}
    local seen = {}
    -- Skip icons the running client does not have, when the client can tell us
    local exists = GetFileIDFromPath and function(name)
        return GetFileIDFromPath("Interface\\Icons\\" .. name) ~= nil
    end or function() return true end
    for _, entry in ipairs(ns.RecommendedIcons) do
        local key = string.lower(entry[1])
        if not seen[key] and exists(entry[1]) then
            seen[key] = true
            table.insert(gameIcons, { icon = entry[1], search = key .. " " .. entry[2] })
        end
    end
    for _, name in ipairs(ns.GameIconNames or {}) do
        if not seen[name] and exists(name) then
            seen[name] = true
            table.insert(gameIcons, { icon = name, search = string.gsub(name, "_", " ") })
        end
    end
end

local function RecommendedMatches(query)
    if not gameIcons then
        BuildGameIcons()
    end
    local matches = {}
    for _, entry in ipairs(gameIcons) do
        if query == "" or MatchesAllWords(entry.search, query) then
            table.insert(matches, entry.icon)
        end
    end
    return matches
end

-- The full list usually holds only file IDs (the client exposes no names for them),
-- so it can be searched by number; a text query falls back to the named recommended icons.
local function AllMatches(query)
    if not allIcons then
        BuildAllIcons()
    end
    if query == "" then
        return allIcons, nil
    end
    local numeric = string.match(query, "^%d+$") ~= nil
    local matches = {}
    for _, icon in ipairs(allIcons) do
        local text = type(icon) == "number" and tostring(icon) or string.lower(icon)
        if (numeric or type(icon) == "string") and string.find(text, query, 1, true) then
            table.insert(matches, icon)
        end
    end
    if #matches == 0 and not numeric then
        return RecommendedMatches(query), "Names are only known for Game icons; showing those. In All, search by file number."
    end
    return matches, nil
end

local function RefreshPicker()
    local rawQuery = strtrim(picker.search:GetText() or "")
    local query = ns.Fold(rawQuery)
    local matches, note
    if pickerState.tab == "charades" then
        matches = CustomMatches(query)
    elseif pickerState.tab == "recommended" then
        matches = RecommendedMatches(query)
    else
        matches, note = AllMatches(query)
    end
    pickerState.matches = matches
    picker.searchPlaceholder:SetShown(rawQuery == "" and not picker.search:HasFocus())
    local placeholders = {
        charades = "Search by word, e.g. wave, laugh, sleep",
        recommended = "Search by word, e.g. food, sword, potion, fish",
        all = "Search by file number",
    }
    picker.searchPlaceholder:SetText(placeholders[pickerState.tab])

    local rowsTotal = math.ceil(#matches / COLUMNS)
    pickerState.offset = math.max(0, math.min(pickerState.offset, rowsTotal - ROWS))
    pickerState.rowsTotal = rowsTotal
    for index, cell in ipairs(picker.cells) do
        local icon = matches[pickerState.offset * COLUMNS + index]
        if icon then
            cell.icon = icon
            cell.texture:SetTexture(ns.IconPath(icon))
            cell:Show()
        else
            cell:Hide()
        end
    end

    -- Scroll bar: the thumb's size shows how much of the list is visible, its place where
    local bar = picker.scrollBar
    local hidden = rowsTotal - ROWS
    if hidden <= 0 then
        bar:Hide()
    else
        bar:Show()
        local trackHeight = ROWS * CELL - 4
        local thumbHeight = math.max(20, trackHeight * ROWS / rowsTotal)
        bar.thumb:SetHeight(thumbHeight)
        bar.thumb:ClearAllPoints()
        bar.thumb:SetPoint("TOP", bar, "TOP", 0, -(trackHeight - thumbHeight) * pickerState.offset / hidden)
    end

    picker.charadesTab:SetEnabled(pickerState.tab ~= "charades")
    picker.recommendedTab:SetEnabled(pickerState.tab ~= "recommended")
    picker.allTab:SetEnabled(pickerState.tab ~= "all")
    if pickerState.tab == "all" and #allIcons == 0 then
        picker.info:SetText("The client provides no icon list, use Charades or Game, or enter a name.")
    elseif note then
        picker.info:SetText(note)
    elseif #matches == 0 then
        picker.info:SetText("No icons found.")
    else
        picker.info:SetText(#matches .. " icons")
    end
end

local function Pick(icon)
    picker:Hide()
    if pickerState.onPick then
        pickerState.onPick(icon)
    end
end

local function CreateTabButton(text, tab)
    local button = CreateFrame("Button", nil, picker, "UIPanelButtonTemplate")
    button:SetSize(94, 22)
    button:SetNormalFontObject(ns.fonts.button)
    button:SetHighlightFontObject(ns.fonts.buttonHighlight)
    button:SetDisabledFontObject(ns.fonts.buttonHighlight)
    button:SetText(text)
    button:SetScript("OnClick", function()
        pickerState.tab = tab
        pickerState.offset = 0
        RefreshPicker()
    end)
    return button
end

local function CreatePicker()
    picker = CreateFrame("Frame", "CharadesIconPicker", UIParent, "BackdropTemplate")
    picker:SetSize(COLUMNS * CELL + 44 + SCROLLBAR_WIDTH + 8, ROWS * CELL + 206)
    picker:SetFrameStrata("FULLSCREEN_DIALOG")
    ns.ApplyDialogBackdrop(picker)
    ns.MakeMovable(picker)
    picker:Hide()
    table.insert(UISpecialFrames, "CharadesIconPicker")

    local title = picker:CreateFontString(nil, "OVERLAY")
    title:SetFontObject(ns.fonts.title)
    title:SetPoint("TOP", 0, -16)
    title:SetText("Choose icon")
    local close = CreateFrame("Button", nil, picker, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -6)

    picker.charadesTab = CreateTabButton("Charades", "charades")
    picker.charadesTab:SetPoint("TOPLEFT", 22, -40)
    picker.recommendedTab = CreateTabButton("Game", "recommended")
    picker.recommendedTab:SetPoint("LEFT", picker.charadesTab, "RIGHT", 4, 0)
    picker.allTab = CreateTabButton("All", "all")
    picker.allTab:SetPoint("LEFT", picker.recommendedTab, "RIGHT", 4, 0)

    local search = CreateFrame("EditBox", nil, picker, "InputBoxTemplate")
    search:SetSize(COLUMNS * CELL - 6, 20)
    search:SetPoint("TOPLEFT", 28, -68)
    search:SetAutoFocus(false)
    search:SetFontObject(ns.fonts.buttonHighlight)
    search:SetScript("OnEscapePressed", search.ClearFocus)
    search:SetScript("OnEnterPressed", search.ClearFocus)
    search:SetScript("OnTextChanged", function()
        pickerState.offset = 0
        RefreshPicker()
    end)
    search:SetScript("OnEditFocusGained", function() picker.searchPlaceholder:Hide() end)
    search:SetScript("OnEditFocusLost", function() RefreshPicker() end)
    picker.search = search

    local placeholder = search:CreateFontString(nil, "OVERLAY")
    placeholder:SetFontObject(ns.fonts.small)
    placeholder:SetPoint("LEFT", 2, 0)
    picker.searchPlaceholder = placeholder

    picker.cells = {}
    for index = 1, COLUMNS * ROWS do
        local column = (index - 1) % COLUMNS
        local row = math.floor((index - 1) / COLUMNS)
        local cell = CreateFrame("Button", nil, picker)
        cell:SetSize(CELL - 4, CELL - 4)
        cell:SetPoint("TOPLEFT", 22 + column * CELL, -96 - row * CELL)
        cell.texture = cell:CreateTexture(nil, "ARTWORK")
        cell.texture:SetAllPoints()
        cell.texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        local highlight = cell:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetAllPoints()
        highlight:SetColorTexture(1, 1, 1, 0.25)
        cell:SetScript("OnClick", function(self) Pick(self.icon) end)
        ns.AddTooltip(cell, function(self)
            if type(self.icon) == "number" then
                return "File " .. self.icon
            end
            return (string.gsub(tostring(self.icon), "^@", ""))
        end)
        picker.cells[index] = cell
    end

    -- Scroll bar right of the grid
    local bar = CreateFrame("Frame", nil, picker)
    bar:SetSize(SCROLLBAR_WIDTH, ROWS * CELL - 4)
    bar:SetPoint("TOPLEFT", 22 + COLUMNS * CELL + 6, -96)
    bar:EnableMouse(true)
    local track = bar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(0, 0, 0, 0.45)
    local thumb = CreateFrame("Button", nil, bar)
    thumb:SetWidth(SCROLLBAR_WIDTH)
    local thumbTexture = thumb:CreateTexture(nil, "ARTWORK")
    thumbTexture:SetAllPoints()
    thumbTexture:SetColorTexture(1, 0.82, 0, 0.6)
    local thumbHighlight = thumb:CreateTexture(nil, "HIGHLIGHT")
    thumbHighlight:SetAllPoints()
    thumbHighlight:SetColorTexture(1, 1, 1, 0.25)
    bar.thumb = thumb
    picker.scrollBar = bar

    local function ScrollToRow(row)
        pickerState.offset = math.floor(row + 0.5)
        RefreshPicker()
    end
    -- Drag the thumb
    thumb:SetScript("OnMouseDown", function(self)
        local _, cursorY = GetCursorPosition()
        self.dragStartY = cursorY / self:GetEffectiveScale()
        self.dragStartOffset = pickerState.offset
        self:SetScript("OnUpdate", function()
            local _, y = GetCursorPosition()
            y = y / self:GetEffectiveScale()
            local travel = bar:GetHeight() - self:GetHeight()
            local hidden = (pickerState.rowsTotal or 0) - ROWS
            if travel > 0 and hidden > 0 then
                ScrollToRow(self.dragStartOffset + (self.dragStartY - y) / travel * hidden)
            end
        end)
    end)
    thumb:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
    thumb:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
    -- Click the track to jump a page
    bar:SetScript("OnMouseDown", function(self)
        local _, cursorY = GetCursorPosition()
        cursorY = cursorY / self:GetEffectiveScale()
        if cursorY > (thumb:GetTop() or 0) then
            ScrollToRow(pickerState.offset - ROWS)
        elseif cursorY < (thumb:GetBottom() or 0) then
            ScrollToRow(pickerState.offset + ROWS)
        end
    end)

    local gridBottom = -96 - ROWS * CELL
    picker.info = picker:CreateFontString(nil, "OVERLAY")
    picker.info:SetFontObject(ns.fonts.small)
    picker.info:SetPoint("TOPLEFT", 22, gridBottom - 4)
    picker.info:SetWidth(COLUMNS * CELL)
    picker.info:SetJustifyH("LEFT")
    picker.info:SetWordWrap(true)

    local customLabel = picker:CreateFontString(nil, "OVERLAY")
    customLabel:SetFontObject(ns.fonts.small)
    customLabel:SetPoint("TOPLEFT", 22, gridBottom - 34)
    customLabel:SetText("Custom: icon name or file ID")
    picker.customHelp = ns.CreateHelpIcon(picker, "Custom icon", {
        "|cffffd200Name|r  a game icon file name, e.g. Spell_Nature_Sleep or INV_Misc_Bag_08 (without Interface\\Icons\\).",
        "|cffffd200File ID|r  the icon's number, e.g. 136090; icon databases show it for every icon.",
        "Press Enter or OK to use it. A colour picked in the editor shows as a frame around game icons.",
    })
    picker.customHelp:SetPoint("LEFT", customLabel, "RIGHT", 6, 0)

    local custom = CreateFrame("EditBox", nil, picker, "InputBoxTemplate")
    custom:SetSize(COLUMNS * CELL - 70, 20)
    custom:SetPoint("TOPLEFT", 28, gridBottom - 50)
    custom:SetAutoFocus(false)
    custom:SetFontObject(ns.fonts.buttonHighlight)
    custom:SetScript("OnEscapePressed", custom.ClearFocus)
    local function UseCustom()
        local icon = ns.ParseIcon(custom:GetText())
        if icon then
            Pick(icon)
        else
            picker.info:SetText("|cffff5555Enter a name (e.g. Spell_Nature_Sleep) or a number.|r")
        end
    end
    custom:SetScript("OnEnterPressed", UseCustom)
    picker.custom = custom

    local useButton = CreateFrame("Button", nil, picker, "UIPanelButtonTemplate")
    useButton:SetSize(56, 22)
    useButton:SetPoint("LEFT", custom, "RIGHT", 8, 0)
    useButton:SetText("OK")
    useButton:SetScript("OnClick", UseCustom)

    local none = CreateFrame("Button", nil, picker, "UIPanelButtonTemplate")
    none:SetSize(120, 22)
    none:SetPoint("BOTTOMLEFT", 20, 18)
    none:SetNormalFontObject(ns.fonts.button)
    none:SetHighlightFontObject(ns.fonts.buttonHighlight)
    none:SetText("No icon")
    none:SetScript("OnClick", function() Pick(false) end)

    picker:EnableMouseWheel(true)
    picker:SetScript("OnMouseWheel", function(_, delta)
        pickerState.offset = pickerState.offset - delta
        RefreshPicker()
    end)
end

-- onPick receives the icon value, or false for "no icon"
function ns.OpenIconPicker(anchor, onPick)
    if not picker then
        CreatePicker()
    end
    pickerState.onPick = onPick
    pickerState.anchor = anchor
    pickerState.offset = 0
    picker.search:SetText("")
    picker.custom:SetText("")
    picker:ClearAllPoints()
    picker:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 8, 0)
    picker:Show()
    RefreshPicker()
end

-- With an anchor: only a picker opened for it
function ns.CloseIconPicker(anchor)
    if anchor and pickerState.anchor ~= anchor then
        return
    end
    if picker then
        picker:Hide()
    end
end
