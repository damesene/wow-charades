#!/usr/bin/env python3
"""Which animation each emote plays, and its voice, for the model in the Edit action window.

The game keeps it in two tables: EmotesText (the emote's token, such as DANCE, and the entry in
Emotes it uses) and Emotes (the animation, AnimID, and how it plays: EmoteSpecProc 0 once,
2 looping, 1 a stand state such as sitting, with the state in EmoteSpecProcParam). This script
downloads both from wago.tools as CSV for the newest WoW Forever and retail builds and writes
EmoteAnims.lua: one table per client, token -> { animation, how }. EmotesTextSound gives the
emote's voice by race and sex (only some emotes have one): ns.EMOTE_SOUNDS, token -> race ->
{ male sound kit, female sound kit } (0: none).

Some emotes also make a sound that is part of the animation itself (the claps of /applaud): an
event "$CSD" in the character's model, with a sound kit and the times in the animation. The
script downloads the model of every playable race and sex (the races with emote voices), reads
those events for the emote animations and writes ns.EMOTE_ANIM_SOUNDS: per client, the models'
sounds by animation and which model each race and sex uses. Models are cached in tools/.cache.

Stand states have no animation in Emotes (the character's stand state changes instead); the
model shows them with the animations in STAND_ANIMS (from the game's AnimationData order; check
them in game with /charades anim <id>).

Run from the repository: python3 tools/emote_anims.py
"""

import csv
import io
import json
import os
import struct
import urllib.request

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "EmoteAnims.lua")
BASE = "https://wago.tools"
# wago.tools product names: WoW Forever and retail
PRODUCTS = {"forever": "wowf", "mainline": "wow"}

# Stand state (EmoteSpecProcParam) -> the looping animation that shows it
STAND_ANIMS = {
    0: 0,    # stand: Stand (gets you up from sitting, sleeping, kneeling)
    1: 97,   # sit: SitGround
    3: 100,  # sleep: Sleep
    7: 6,    # dead: Dead
    8: 115,  # kneel: KneelLoop
}


def fetch(path):
    request = urllib.request.Request(BASE + path, headers={"User-Agent": "charades-addon-tools"})
    with urllib.request.urlopen(request, timeout=60) as response:
        return response.read().decode("utf-8")


def table(name, build):
    return list(csv.DictReader(io.StringIO(fetch("/db2/%s/csv?build=%s" % (name, build)))))


CACHE = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".cache")


def game_file(file_id, build):
    """A file of the game by its FileDataID, downloaded once into tools/.cache"""
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, "%s-%s" % (file_id, build))
    if not os.path.exists(path):
        request = urllib.request.Request("%s/api/casc/%s?download&build=%s" % (BASE, file_id, build),
                                         headers={"User-Agent": "charades-addon-tools"})
        with urllib.request.urlopen(request, timeout=300) as response, open(path + ".part", "wb") as out:
            out.write(response.read())
        os.replace(path + ".part", path)
    with open(path, "rb") as handle:
        return handle.read()


SEQUENCE_SIZE, EVENT_SIZE = 64, 36
IN_MODEL = 0x20  # a sequence whose data is in the model file (not in a separate .anim file)


def model_sounds(data, wanted, build):
    """The "$CSD" sound events of a model (M2, MD21 chunk), for the animations in wanted:
    {animation: [(sound kit, [ms, ...]), ...]}. Only an animation's first variation counts (the
    one the client plays). Its times are in the model, or in the animation's own .anim file (named
    in the model's AFID chunk); an animation whose times cannot be read is left out."""
    pos, chunks = 0, {}
    while pos + 8 <= len(data):
        chunks[data[pos:pos + 4]] = (pos + 8, struct.unpack_from("<I", data, pos + 4)[0])
        pos += 8 + chunks[data[pos:pos + 4]][1]
    if b"MD21" not in chunks:
        return {}
    md, size = chunks[b"MD21"]
    # The .anim file of each animation and variation kept outside the model
    anim_files = {}
    if b"AFID" in chunks:
        start, length = chunks[b"AFID"]
        for index in range(length // 8):
            anim, variation, file_id = struct.unpack_from("<HHI", data, start + index * 8)
            if file_id:
                anim_files[(anim, variation)] = file_id

    def u32(offset):
        return struct.unpack_from("<I", data, md + offset)[0]

    # M2 header: sequences at 0x1C, events at 0x100 (count, offset from the MD20 start)
    sequence_count, sequence_offset = u32(0x1C), u32(0x20)
    event_count, event_offset = u32(0x100), u32(0x104)
    sequences = []
    for index in range(sequence_count):
        base = sequence_offset + index * SEQUENCE_SIZE
        anim, variation = struct.unpack_from("<HH", data, md + base)
        flags = u32(base + 12)
        sequences.append((anim, variation, flags))
    result = {}
    for index in range(event_count):
        base = md + event_offset + index * EVENT_SIZE
        if data[base:base + 4] != b"$CSD":
            continue
        kit = struct.unpack_from("<I", data, base + 4)[0]
        times_count, times_offset = struct.unpack_from("<II", data, base + 28)
        for seq in range(min(times_count, len(sequences))):
            count, offset = struct.unpack_from("<II", data, md + times_offset + seq * 8)
            anim, variation, flags = sequences[seq]
            if count == 0 or anim not in wanted or variation != 0:
                continue
            times = None
            if flags & IN_MODEL:
                if offset + count * 4 <= size:
                    times = list(struct.unpack_from("<%dI" % count, data, md + offset))
            elif (anim, variation) in anim_files:
                anim_data = game_file(anim_files[(anim, variation)], build)
                # A chunked .anim keeps its data in an AFM2 chunk; an old one is the data itself
                start = 8 if anim_data[:4] == b"AFM2" else 0
                if start + offset + count * 4 <= len(anim_data):
                    times = list(struct.unpack_from("<%dI" % count, anim_data, start + offset))
            if times is None:
                continue
            sounds = result.setdefault(anim, [])
            if (kit, times) not in sounds:
                sounds.append((kit, times))
    return result


def anim_sounds_for(build, anims):
    """Which model each playable race and sex uses, and those models' animation sounds"""
    races = {}
    for row in table("EmotesTextSound", build):
        if row.get("ClassID", "0") in ("0", ""):
            races[int(row["RaceID"])] = True
    models = {row["ID"]: row for row in table("ChrModel", build)}
    displays = {row["ID"]: row["ModelID"] for row in table("CreatureDisplayInfo", build)}
    files = {row["ID"]: row["FileDataID"] for row in table("CreatureModelData", build)}
    kits = {row["SoundKitID"] for row in table("SoundKitEntry", build)}
    wanted = {anim for anim, _ in anims.values()}
    # A race with several bodies (Worgen and their human form, Dracthyr visages) takes its first
    # model, the lowest ChrModel ID: the client cannot tell which form shows
    race_models, chosen = {}, {}
    for row in table("ChrRaceXChrModel", build):
        race, sex, model_id = int(row["ChrRacesID"]), int(row["Sex"]), int(row["ChrModelID"])
        model = models.get(row["ChrModelID"])
        file_id = model and files.get(displays.get(model["DisplayID"], ""), "")
        if race in races and sex in (0, 1) and file_id and file_id != "0":
            if (race, sex) in chosen and chosen[(race, sex)] <= model_id:
                continue
            chosen[(race, sex)] = model_id
            race_models.setdefault(race, [0, 0])[sex] = int(file_id)
    sounds = {}
    for file_id in sorted({f for pair in race_models.values() for f in pair if f}):
        found = model_sounds(game_file(file_id, build), wanted, build)
        found = {anim: [s for s in list_ if str(s[0]) in kits] for anim, list_ in found.items()}
        found = {anim: list_ for anim, list_ in found.items() if list_}
        if found:
            sounds[file_id] = found
    return race_models, sounds


def lua_anim_sounds(race_models, sounds):
    lines = ["        models = {"]
    for file_id in sorted(sounds):
        entries = []
        for anim in sorted(sounds[file_id]):
            events = ", ".join("{ %d, %s }" % (kit, ", ".join(str(t) for t in times)) for kit, times in sounds[file_id][anim])
            entries.append("[%d] = { %s }" % (anim, events))
        lines.append("            [%d] = { %s }," % (file_id, ", ".join(entries)))
    lines.append("        },")
    lines.append("        races = {")
    for race in sorted(race_models):
        male, female = race_models[race]
        lines.append("            [%d] = { %d, %d }," % (race, male, female))
    lines.append("        },")
    return "\n".join(lines)


def anims_for(build):
    emotes = {row["ID"]: row for row in table("Emotes", build)}
    result = {}
    for row in table("EmotesText", build):
        emote = emotes.get(row["EmoteID"])
        if not emote:
            continue
        proc = int(emote["EmoteSpecProc"] or 0)
        anim = int(emote["AnimID"] or 0)
        if proc == 1:
            anim = STAND_ANIMS.get(int(emote["EmoteSpecProcParam"] or 0), -1)
            how = "state"
        elif proc == 2:
            how = "loop"
        else:
            how = "once"
        # A stand state may be animation 0 (standing up); otherwise 0 is no animation
        if anim > 0 or (how == "state" and anim == 0):
            result[row["Name"]] = (anim, how)
    return result


def sounds_for(build):
    names = {row["ID"]: row["Name"] for row in table("EmotesText", build)}
    result = {}
    for row in table("EmotesTextSound", build):
        # Class 0: any class (a few class-only voices are left out)
        if row.get("ClassID", "0") not in ("0", ""):
            continue
        token = names.get(row["EmotesTextID"])
        if not token:
            continue
        sex = int(row["SexID"])
        if sex not in (0, 1):
            continue
        voices = result.setdefault(token, {}).setdefault(int(row["RaceID"]), [0, 0])
        voices[sex] = int(row["SoundID"])
    return result


def lua_sounds(sounds):
    lines = []
    for token in sorted(sounds):
        races = ", ".join("[%d] = { %d, %d }" % (race, voices[0], voices[1]) for race, voices in sorted(sounds[token].items()))
        lines.append('        ["%s"] = { %s },' % (token, races))
    return "\n".join(lines)


def lua_table(anims):
    lines = []
    for token in sorted(anims):
        anim, how = anims[token]
        lines.append('        ["%s"] = { %d, "%s" },' % (token, anim, how))
    return "\n".join(lines)


def main():
    builds = json.loads(fetch("/api/builds"))
    parts = []
    sound_parts = []
    anim_sound_parts = []
    used = []
    for flavor, product in PRODUCTS.items():
        build = builds[product][0]["version"]
        used.append("%s %s" % (flavor, build))
        anims = anims_for(build)
        parts.append("    %s = {\n%s\n    }," % (flavor, lua_table(anims)))
        sound_parts.append("    %s = {\n%s\n    }," % (flavor, lua_sounds(sounds_for(build))))
        race_models, model_anim_sounds = anim_sounds_for(build, anims)
        anim_sound_parts.append("    %s = {\n%s\n    }," % (flavor, lua_anim_sounds(race_models, model_anim_sounds)))
        print(flavor, len(race_models), "races,", len(model_anim_sounds), "models with animation sounds")
    text = (
        "local _, ns = ...\n\n"
        "-- Generated by tools/emote_anims.py from the game's Emotes and EmotesText tables (%s).\n"
        "-- Do not edit: run the script again after a patch. Emote token -> { animation, how }:\n"
        "-- \"once\" plays once, \"loop\" until the next step, \"state\" a stand state (sit, sleep...).\n\n"
        "ns.EMOTE_ANIMS = {\n%s\n}\n\n"
        "-- The emote's voice by race: token -> { [race ID] = { male, female } } (sound kits, 0: none)\n"
        "ns.EMOTE_SOUNDS = {\n%s\n}\n\n"
        "-- Sounds in the animations themselves (claps): models[model file][animation] = { { sound kit,\n"
        "-- ms, ms... }, ... }; races[race ID] = { male model file, female model file }\n"
        "ns.EMOTE_ANIM_SOUNDS = {\n%s\n}\n"
    ) % (", ".join(used), "\n".join(parts), "\n".join(sound_parts), "\n".join(anim_sound_parts))
    with open(OUT, "w", newline="\n") as handle:
        handle.write(text)
    print("wrote", OUT, "for", ", ".join(used))


if __name__ == "__main__":
    main()
