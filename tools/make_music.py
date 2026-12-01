#!/usr/bin/env python3
"""make_music.py - makes the music loops of Rescue Pets From the Ice from code: the Christmas carols, and the
original winter tracks for the rest of the year.

  python tools/make_music.py                  # every track, into store-assets/audio/music/
  python tools/make_music.py ChristmasPlot    # only this one
  python tools/make_music.py --check          # also proves each loop seam (renders two loops back to back)

The tunes. Both are in the public domain (written long before 1929); only their melodies are used:
  ChristmasPlaza  "Jingle Bells" (first published as "The One Horse Open Sleigh"), James Lord Pierpont, 1857,
                  in the familiar form everyone sings today. Busy plaza: bouncy, 126 bpm, 4/4, G major.
  ChristmasPlot   "O Christmas Tree" ("O Tannenbaum"), a traditional German folk melody, in the 1824 version
                  of Ernst Anschuetz (Leipzig). Cosy plot: calm, 75 bpm, 3/4, G major.
The winter tracks (the normal plaza and plot music, AudioConfig.Music) are ORIGINAL compositions for this game,
tune and all, not based on any existing song:
  WinterPlaza     "Snowy Plaza": cheerful and light, 120 bpm, 4/4, F major, 2:08 (bells, celesta, a plucked harp,
                  a soft synth pad and plucks, plucked bass, a soft kick, a shaker and a woodblock tick).
  WinterPlot      "Warm Igloo": calm and cosy, 84 bpm, 4/4, D major, 1:54 (music box, plucked harp, felt piano, a soft
                  synth pad, hand bells, a brushed shaker).
The carols' arrangements are ORIGINAL, made for this game: the harmony, bass lines, accompaniment patterns, fills,
countermelodies, intros, interludes and variations, and every sound, synthesised here from sine waves and
noise (additive and FM synthesis, wavetable strings, a generated reverb). No samples, no recordings, no
lyrics or vocals: the syllables written beside the notes below are only there so a person can check each
note against the song (they also end up in the _notes.txt file).

Writes, for each track, into store-assets/audio/music/:
  <Name>.ogg              Ogg Vorbis, 44.1 kHz stereo: an exact whole number of bars that loops seamlessly
  <Name>_notes.txt        the tune and chords bar by bar, for checking by eye
  <Name>_spectrogram.png  waveform, spectrogram and section map, and a close-up of the loop seam
Like tools/make_sfx.py: fixed random seeds, and a track whose samples haven't changed is NOT written again
(store-assets/audio/music/sources.json keeps a hash of each track's samples; an Ogg file gets a random
stream serial number every time it is written), so tools/upload_models.py then skips it. Upload only the
.ogg files (the .png and .txt are for checking): python tools/upload_models.py store-assets/audio/music/*.ogg

The loop: the notes are rendered a few seconds past the last bar, every filter and the reverb run over that
longer stretch, and everything past the end (ringing notes, the reverb tail) is added back onto the start.
Every step before that fold is linear, so the file is exactly one period of the music playing round and
round: the end flows into the start with no click (--check renders two loops back to back and compares).
After the fold only a constant gain and a sample-by-sample soft peak limit are applied, which keep that.

Needs numpy, scipy, soundfile and pillow (pip install numpy scipy soundfile pillow).
"""
import hashlib, json, os, sys
import numpy as np
from scipy import signal
import soundfile

RATE = 44100
TAU = 2 * np.pi
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "store-assets", "audio", "music")
LOUDNESS_LUFS = -16.5  # both tracks the same loudness (K-weighted, ungated: close to LUFS; AudioConfig's
PEAK_DB = -1.0  # volumes set the mix), and never above this peak (the plaza's bells reach it, the plot stays under)
TAIL_SECONDS = 6.0  # rendered past the loop's end (longest note ring), then folded onto the start

# ================================================================================================ notation
# A line is bars separated by "|"; each token is PITCH:BEATS (1 beat = a quarter note), optionally /syllable.
# R is a rest, "G5+D6" a chord. Every bar is checked to add up to the metre. " #" starts a comment.

STEPS = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
NAMES = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "G#", "A", "Bb", "B"]


def midi_of(name):
    """'C5', 'F#4', 'Bb3' -> MIDI number (C4 = 60)."""
    semitone, rest = STEPS[name[0]], name[1:]
    if rest.startswith("#"):
        semitone, rest = semitone + 1, rest[1:]
    elif rest.startswith("b"):
        semitone, rest = semitone - 1, rest[1:]
    return 12 * (int(rest) + 1) + semitone


def name_of(midi):
    return "%s%d" % (NAMES[midi % 12], midi // 12 - 1)


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def parse_line(text, metre):
    """-> (notes [(beat, beats, [midi...], syllable)], bar count). Raises if a bar doesn't add up."""
    body = " ".join((" " + line).split(" #")[0] for line in text.strip().splitlines())  # (F#4 is a note, " #" a comment)
    bars = [bar.strip() for bar in body.strip().strip("|").split("|")]
    notes, beat = [], 0.0
    for number, bar in enumerate(bars, 1):
        total = 0.0
        for token in bar.split():
            pitch, _, rest = token.partition(":")
            length_text, _, syllable = rest.partition("/")
            length = float(length_text)
            if pitch != "R":
                notes.append((beat + total, length, [midi_of(p) for p in pitch.split("+")], syllable))
            total += length
        if abs(total - metre) > 1e-9:
            raise ValueError("bar %d adds up to %g beats, not %d: %r" % (number, total, metre, bar))
        beat += metre
    return notes, len(bars)


QUALITIES = {"": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10), "maj7": (0, 4, 7, 11),
             "sus4": (0, 5, 7), "6": (0, 4, 7, 9)}


def chord_of(symbol):
    """'Am7' -> (root pitch class, intervals, bass pitch class); 'G/B' has the bass B."""
    symbol, _, bass = symbol.partition("/")
    root = STEPS[symbol[0]]
    quality = symbol[1:]
    if quality[:1] in ("#", "b"):
        root += 1 if quality[0] == "#" else -1
        quality = quality[1:]
    root %= 12
    bass_pc = root if not bass else (STEPS[bass[0]] + (1 if bass[1:] == "#" else -1 if bass[1:] == "b" else 0)) % 12
    return root, QUALITIES[quality], bass_pc


def parse_chords(text, metre):
    """'G:4 | C:2 D7:2' -> [(beat, beats, symbol)], checked like a melody line."""
    spans, _ = parse_line(" ".join(("C4:" + t.split(":")[1] + "/" + t.split(":")[0]) if ":" in t else t
                                   for t in text.replace("|", " | ").split()), metre)
    return [(beat, beats, symbol) for beat, beats, _, symbol in spans]


def chord_at(spans, beat):
    for start, beats, symbol in spans:
        if start - 1e-9 <= beat < start + beats - 1e-9:
            return start, beats, symbol
    return spans[-1]


def is_chord_tone(midi, symbol):
    root, intervals, bass = chord_of(symbol)
    return (midi - root) % 12 in intervals or midi % 12 == bass


def voicing(symbol, low, high, centre, previous=None):
    """A close voicing of the chord between low and high: the one nearest the previous voicing (smooth voice
    leading), or nearest `centre` for the first."""
    root, intervals, _ = chord_of(symbol)
    classes = [(root + i) % 12 for i in intervals]
    options = []
    for r in range(len(classes)):
        order = classes[r:] + classes[:r]
        note = low + (order[0] - low) % 12
        stack = [note]
        for pc in order[1:]:
            note = note + 1 + (pc - note - 1) % 12
            stack.append(note)
        while stack[-1] <= high:
            options.append(list(stack))
            stack = [n + 12 for n in stack]
    if previous:
        return min(options, key=lambda v: sum(min(abs(n - p) for p in previous) for n in v) + 0.3 * abs(np.mean(v) - centre))
    return min(options, key=lambda v: abs(np.mean(v) - centre))


def bass_note(pc, low=40):
    """The pitch class in the bass octave E2..D#3."""
    return low + (pc - low) % 12


class Song:
    """A song: tempo, metre, sections (bars, chords, lines) -> timed note events."""

    def __init__(self, name, title, bpm, metre, key_scale):
        self.name, self.title, self.bpm, self.metre = name, title, bpm, metre
        self.beat_samples = RATE * 60.0 / bpm
        self.key_scale = key_scale  # pitch classes of the key, for the bass's passing notes
        self.sections = []  # (name, first beat, bars, chord spans, {role: (instrument, transpose, notes, text)})
        self.events = []
        self.total_beats = 0

    def section(self, name, chords, lines):
        spans = parse_chords(chords, self.metre)
        bars = int(round(sum(b for _, b, _ in spans) / self.metre))
        start = self.total_beats
        parsed = {}
        for role, (instrument, transpose, text) in lines.items():
            notes, count = parse_line(text, self.metre)
            if count != bars:
                raise ValueError("%s / %s has %d bars, the chords %d" % (name, role, count, bars))
            parsed[role] = (instrument, transpose, [(start + b, n, m, s) for b, n, m, s in notes])
        self.sections.append((name, start, bars, [(start + b, n, s) for b, n, s in spans], parsed))
        self.total_beats += bars * self.metre
        return start, [(start + b, n, s) for b, n, s in spans], parsed

    @property
    def loop_samples(self):
        samples = self.total_beats * self.beat_samples
        assert abs(samples - round(samples)) < 1e-6, "the loop must be a whole number of samples"
        return int(round(samples))

    def add(self, instrument, beat, beats, midi, vel, pan=0.0, **extra):
        self.events.append(dict(instrument=instrument, beat=beat, beats=beats, midi=midi, vel=vel, pan=pan,
                                seed=len(self.events) * 7919 + 17, **extra))


def humanise(rng, song, beat, vel, spread=0.05, late=0.005):
    """A tiny random lateness (never early, so nothing starts before 0) and a little velocity wobble."""
    return beat + rng.uniform(0, late) * song.bpm / 60.0, vel * rng.uniform(1 - spread, 1 + spread * 0.4)


def add_line(song, rng, notes, start, instrument, transpose, vel, pan, accent=0.0, legato=0.95, **extra):
    for beat, beats, midis, _ in notes:
        on_beat = abs((beat - start) - round(beat - start)) < 1e-9 and round(beat - start) % song.metre == 0
        b, v = humanise(rng, song, beat, vel * (1 + accent if on_beat else 1))
        for midi in midis:
            song.add(instrument, b, beats * legato, midi + transpose, v, pan, **extra)


def add_strings(song, spans, low, high, centre, vel, cello=0.0, attack=0.45, release=0.8):
    """Sustained string chords, voiced close and led smoothly; a note shared by two chords keeps sounding
    (no re-attack). `cello` adds each chord's bass note (E2..D#3) at that fraction of the level."""
    previous, sounding = None, {}

    def finish(key):
        beat, beats = sounding.pop(key)
        midi, is_cello = key
        song.add("strings", beat, beats, midi, vel * (cello if is_cello else 1.0), pan_of(midi), attack=attack, release=release)

    for beat, beats, symbol in spans:
        notes = voicing(symbol, low, high, centre, previous)
        previous = notes
        keys = [(m, False) for m in notes] + ([(bass_note(chord_of(symbol)[2]), True)] if cello else [])
        for key in [k for k in sounding if k not in keys]:
            finish(key)
        for key in keys:
            sounding[key] = (sounding[key][0], sounding[key][1] + beats) if key in sounding else (beat, beats)
    for key in list(sounding):
        finish(key)


def pan_of(midi):
    """Strings spread low-left to high-right, gently."""
    return float(np.clip((midi - 60) / 30.0, -0.45, 0.45))

# ============================================================================================ the plaza tune
# "Jingle Bells", James Lord Pierpont, 1857 (public domain), as it is sung today. Melody written at the sung
# pitch, G major; the glockenspiel plays it an octave up (transpose 12), the piano at pitch.

JINGLE_CHORUS = """
# "Jingle bells, jingle bells, jingle all the way": eight B's (two short, one long, twice), then
#  B-D-G-A, the dotted G, and a whole-bar B on "way"
B4:1/Jin B4:1/gle B4:2/bells | B4:1/jin B4:1/gle B4:2/bells |
B4:1/jin D5:1/gle G4:1.5/all A4:.5/the | B4:4/way |
# "Oh what fun it is to ride in a one-horse open sleigh, hey!": four C's (the dotted third one), C B B B-B,
#  B A A B, then A and the jump up to D on "hey"
C5:1/Oh C5:1/what C5:1.5/fun C5:.5/it | C5:1/is B4:1/to B4:1/ride B4:.5/in B4:.5/a |
B4:1/one A4:1/horse A4:1/o B4:1/pen | A4:2/sleigh D5:2/hey! |
# "Jingle bells, jingle bells, jingle all the way": the same as the start
B4:1/Jin B4:1/gle B4:2/bells | B4:1/jin B4:1/gle B4:2/bells |
B4:1/jin D5:1/gle G4:1.5/all A4:.5/the | B4:4/way |
# "Oh what fun it is to ride in a one-horse open sleigh!": the ending goes D D C A and home to G
C5:1/Oh C5:1/what C5:1.5/fun C5:.5/it | C5:1/is B4:1/to B4:1/ride B4:.5/in B4:.5/a |
D5:1/one D5:1/horse C5:1/o A4:1/pen | G4:4/sleigh |
"""

JINGLE_VERSE = """
# "Dashing through the snow, in a one-horse open sleigh": from the low D up a sixth to B, down the scale
#  B-A-G to the low D again (with the quick "in a" on D), then the same to E
D4:1/Dash B4:1/ing A4:1/through G4:1/the | D4:3/snow D4:.5/in D4:.5/a |
D4:1/one B4:1/horse A4:1/o G4:1/pen | E4:4/sleigh |
# "O'er the fields we go, laughing all the way": E up to C, down B-A to F#; D D C A to B
E4:1/O'er C5:1/the B4:1/fields A4:1/we | F#4:4/go |
D5:1/laugh D5:1/ing C5:1/all A4:1/the | B4:4/way |
# "Bells on bob-tail ring, making spirits bright, what": the first line's shape again, "what" an upbeat E
D4:1/Bells B4:1/on A4:1/bob G4:1/tail | D4:4/ring |
D4:1/mak B4:1/ing A4:1/spir G4:1/its | E4:3/bright E4:1/what |
# "fun it is to ride and sing a sleighing song tonight!": E C B A, four D's, the top E down to G
E4:1/fun C5:1/it B4:1/is A4:1/to | D5:1/ride D5:1/and D5:1/sing D5:1/a |
E5:1/sleigh D5:1/ing C5:1/song A4:1/to | G4:2/night R:2 |
"""

JINGLE_CHORUS_CHORDS = "G:4 | G:4 | G:4 | G:2 G7:2 | C:4 | G:4 | A7:4 | D7:4 | G:4 | G:4 | G:4 | G:2 G7:2 | C:4 | G:4 | D7:4 | G:4"
JINGLE_VERSE_CHORDS = "G:4 | G:4 | G:4 | C:4 | Am:4 | D7:4 | D7:4 | G:4 | G:4 | G:4 | G:4 | C:4 | Am:4 | D7:4 | Am7:2 D7:2 | G:2 D7:2"

# Original parts, at sounding pitch (celesta):
JINGLE_INTRO = "E6:1 E6:1 E6:2 | F#6:1 F#6:1 F#6:1 D6:1"  # the "jin-gle bells" rhythm on the C and D7 chords
JINGLE_CHORUS_FILLS = """
R:4 | R:4 | R:4 | R:2 G5:.5 B5:.5 D6:.5 F6:.5 |  # up the G7 chord into "Oh what fun"
R:4 | R:4 | R:4 | R:4 |
R:4 | R:4 | R:4 | R:2 G5:.5 B5:.5 D6:.5 F6:.5 |
R:4 | R:4 | R:4 | R:2 D6:.5 C6:.5 B5:.5 A5:.5 |  # down into the verse
"""
JINGLE_VERSE_FILLS = """
R:4 | R:4 | R:4 | R:2 G5:.5 C6:.5 E6:.5 C6:.5 |
R:4 | R:2 A5:.5 C6:.5 F#6:.5 D6:.5 | R:4 | R:2 D6:.5 B5:.5 G5:.5 B5:.5 |
R:4 | R:2 G5:.5 B5:.5 D6:.5 B5:.5 | R:4 | R:1 G5:.5 C6:.5 E6:.5 C6:.5 R:1 |
R:4 | R:4 | R:4 | R:2 D6:.5 C6:.5 B5:.5 A5:.5 |  # the lead-in to the chorus
"""
JINGLE_COUNTER = """
R:2 D6:.5 E6:.5 D6:1 | R:2 B5:.5 C6:.5 D6:1 | D6:4 | B5:1 D6:1 G6:1 F6:1 |  # echoes in the gaps, up the G7
E6:2 G6:2 | D6:4 | C#6:2 E6:2 | F#6:1 D6:1 R:2 |
R:2 D6:.5 E6:.5 D6:1 | R:2 B5:.5 C6:.5 D6:1 | D6:4 | B5:1 D6:1 G6:1 F6:1 |
E6:2 G6:2 | D6:4 | C6:2 F#6:2 | G6:1 D6:1 B5:1 G5:1 |  # down the G chord into the intro
"""


def plaza():
    song = Song("ChristmasPlaza", '"Jingle Bells" (James Lord Pierpont, 1857)', 126, 4, {7, 9, 11, 0, 2, 4, 6})
    rng = np.random.default_rng(2024)
    parts = [
        ("Intro", "C:4 | D7:4", {"lead": ("glock", 0, JINGLE_INTRO)}, "intro"),
        ("Chorus", JINGLE_CHORUS_CHORDS, {"melody": ("glock", 12, JINGLE_CHORUS), "fill": ("celesta", 0, JINGLE_CHORUS_FILLS)}, "chorus"),
        ("Verse", JINGLE_VERSE_CHORDS, {"melody": ("glock", 12, JINGLE_VERSE), "fill": ("celesta", 0, JINGLE_VERSE_FILLS)}, "verse"),
        ("Chorus (piano melody, bell countermelody)", JINGLE_CHORUS_CHORDS,
         {"melody": ("piano_lead", 0, JINGLE_CHORUS), "counter": ("celesta", 0, JINGLE_COUNTER)}, "variation"),
    ]
    for name, chords, lines, mood in parts:
        start, spans, parsed = song.section(name, chords, lines)
        for role, (instrument, transpose, notes) in parsed.items():
            vel = {"glock": 0.8, "celesta": 0.6 if role == "fill" else 0.55, "piano_lead": 0.62}[instrument]
            pan = {"glock": 0.12, "celesta": -0.32, "piano_lead": 0.0}[instrument]
            add_line(song, rng, notes, start, instrument, transpose, vel, pan, accent=0.08)
        # string pad: soft sustained chords under everything
        add_strings(song, spans, 52, 69, 60, {"intro": 0.42, "chorus": 0.42, "verse": 0.36, "variation": 0.46}[mood],
                    attack=0.3, release=0.7)
        bars = int(round(sum(b for _, b, _ in spans) / 4))
        stab_vel = {"intro": 0.4, "chorus": 0.42, "verse": 0.34, "variation": 0.3}[mood]
        stab_low, stab_centre = (52, 59) if mood == "variation" else (55, 64)
        previous = None
        for bar in range(bars):
            bar_beat = start + bar * 4
            # piano: short soft chords on the off-beats (beats 2 and 4)
            for offbeat in (1, 3):
                _, _, symbol = chord_at(spans, bar_beat + offbeat)
                notes = voicing(symbol, stab_low, stab_low + 20, stab_centre, previous)
                previous = notes
                b, v = humanise(rng, song, bar_beat + offbeat, stab_vel)
                for midi in notes:
                    song.add("piano", b, 0.42, midi, v * 0.8, -0.18)
            # pizzicato bass: root on 1, fifth on 3, a stepping note on 4 when the next bar changes chord
            first = chord_at(spans, bar_beat)
            root_pc = chord_of(first[2])[2]
            root = bass_note(root_pc)
            third = chord_at(spans, bar_beat + 2)
            if abs(third[0] - (bar_beat + 2)) < 1e-9:  # a new chord on beat 3
                second = bass_note(chord_of(third[2])[2])
            else:
                second = root + 7 if root + 7 <= 52 else root - 5
            notes = [(0, root, 0.85), (2, second, 0.7)]
            next_symbol = chord_at(spans, bar_beat + 4)[2] if bar < bars - 1 else {"intro": "G", "chorus": "G", "verse": "G", "variation": "C"}[mood]
            next_root = bass_note(chord_of(next_symbol)[2])
            if chord_of(next_symbol)[2] != chord_of(third[2])[2]:
                steps = [n for n in (next_root - 2, next_root - 1, next_root + 1, next_root + 2) if n % 12 in song.key_scale]
                notes.append((3, min(steps, key=lambda n: abs(n - second)), 0.6))
            for offset, midi, vel in notes:
                b, v = humanise(rng, song, bar_beat + offset, vel)
                song.add("pizz", b, 0.9, midi, v, 0.0)
            # sleigh bells: eighths, the shakes on 2 and 4 the strongest
            pattern = [0.5, 0.28, 0.85, 0.3, 0.5, 0.28, 0.9, 0.34]
            scale = {"intro": 0.7, "chorus": 1.0, "verse": 0.72, "variation": 1.0}[mood]
            hits = [(i * 0.5, p * scale, p > 0.8) for i, p in enumerate(pattern)]
            if mood == "intro" and bar == 1:  # a roll into the first chorus
                hits = hits[:4] + [(2 + i * 0.25, 0.3 + 0.7 * i / 7, i == 7) for i in range(8)]
            for offset, vel, accent in hits:
                b, v = humanise(rng, song, bar_beat + offset, vel, late=0.004)
                song.add("sleigh", b, 0.25, None, v, 0.38 + 0.08 * (1 if offset % 1 else -1), accent=accent)
    return song

# ============================================================================================= the plot tune
# "O Tannenbaum", traditional German folk melody, 1824 version of Ernst Anschuetz (public domain). Melody written
# at the sung pitch, G major, 3/4. Verse 1: the music box plays it an octave up; verse 2: the felt piano at pitch.

TREE_VERSE = """
# A: "O Tan-nen-baum, o Tan-nen-baum, wie treu sind dei-ne Blaet-ter" (O Christmas tree, O Christmas tree,
#    how lovely are thy branches): the dotted "Tan-nen" and the long "baum" on G, the same a step higher
#    on B, then "treu sind dei-" climbs A-B-C, falls to F# on "-ne", and "Blaet-ter" settles A-G.
#    The upbeat "O" (low D) of each A is the last beat of the bar before.
G4:.75/Tan G4:.25/nen G4:1.5/baum A4:.5/o | B4:.75/Tan B4:.25/nen B4:1.5/baum B4:.5/wie |
A4:.5/treu B4:.5/sind C5:1/dei F#4:1/ne | A4:1/Blaet G4:1/ter D4:1/O |
# A again (sung twice, as in the usual English version), ending on the upbeat D5 of the middle part
G4:.75/Tan G4:.25/nen G4:1.5/baum A4:.5/o | B4:.75/Tan B4:.25/nen B4:1.5/baum B4:.5/wie |
A4:.5/treu B4:.5/sind C5:1/dei F#4:1/ne | A4:1/Blaet G4:1/ter D5:1/Du |
# B: "(Du) gruenst nicht nur zur Som-mer-zeit, nein auch im Win-ter, wenn es schneit" ("not only green
#    when summer's here..."): D B, a long E, D; D C and a long C; then the same shape one step lower
#    (C A, a long D, C; C B B) and the upbeat low D back to the A part
D5:.5/gruenst B4:.5/nicht E5:1.5/nur D5:.5/zur | D5:.5/Som C5:.5/mer C5:1.5/zeit C5:.5/nein |
C5:.5/auch A4:.5/im D5:1.5/Win C5:.5/ter | C5:.5/wenn B4:.5/es B4:1/schneit D4:1/O |
# A to finish
G4:.75/Tan G4:.25/nen G4:1.5/baum A4:.5/o | B4:.75/Tan B4:.25/nen B4:1.5/baum B4:.5/wie |
A4:.5/treu B4:.5/sind C5:1/dei F#4:1/ne | A4:1/Blaet G4:2/ter |
"""

TREE_CHORDS_1 = "G:3 | G:3 | Am7:2 D7:1 | D7:1 G:2 | G:3 | Em7:3 | Am7:2 D7:1 | D7:1 G:2 | G:1 C:2 | D7:3 | Am7:1 D7:2 | G:2 D7:1 | G:3 | G:3 | Am7:2 D7:1 | D7:1 G:2"
TREE_CHORDS_2 = "G:3 | Em7:3 | Am7:2 D7:1 | D7:1 G:2 | G:3 | Em7:3 | Am7:2 D7:1 | D7:1 G:2 | G:1 C:2 | D7:3 | Am7:1 D7:2 | G:2 D7:1 | G:3 | Em7:3 | Am7:2 D7:1 | D7:1 G:2"

# Original parts, at sounding pitch:
TREE_INTRO = "E6:1 G5:1 C6:1 | C6:1 A5:1 D5:1/O"  # music box down the C and D7 chords; its last note is the upbeat
TREE_INTERLUDE = "E6:1 C6:1 G5:1 | A5:1 F#5:1 R:1"  # music box, while the piano takes the upbeat
TREE_PICKUP = "R:3 | R:2 D4:1/O"
TREE_BELLS = """
R:3 | R:3 | R:3 | R:1 G5:2 |  # very soft hand bells where each phrase comes home
R:3 | R:3 | R:3 | R:1 D6:2 |
R:3 | R:3 | R:3 | R:1 B5:2 |
R:3 | R:3 | R:3 | R:1 G5+D6:2 |
"""
TREE_COUNTER = """
R:1.5 B5:.5 D6:1 | R:1.5 D6:.5 E6:1 | R:3 | R:1 D6:.5 B5:.5 G5:1 |  # twinkles while the tune holds "baum"
R:1.5 G5:.5 B5:1 | R:1.5 E6:.5 D6:1 | R:3 | R:1 B5:.5 G5:.5 R:1 |
R:3 | R:3 | R:3 | R:1 D6:.5 B5:.5 A5:1 |
R:1.5 B5:.5 D6:1 | R:1.5 D6:.5 E6:1 | R:3 | R:1 D6:.5 B5:.5 G5:1 |
"""


def plot():
    song = Song("ChristmasPlot", '"O Christmas Tree" / "O Tannenbaum" (traditional German, Ernst Anschuetz 1824)', 75, 3, {7, 9, 11, 0, 2, 4, 6})
    rng = np.random.default_rng(1824)
    parts = [
        ("Intro", "C:3 | D7:3", {"lead": ("musicbox", 0, TREE_INTRO)}, "intro"),
        ("Verse 1 (music box)", TREE_CHORDS_1, {"melody": ("musicbox", 12, TREE_VERSE), "bells": ("handbell", 0, TREE_BELLS)}, "verse1"),
        ("Interlude", "C:3 | D7:3", {"lead": ("musicbox", 0, TREE_INTERLUDE), "pickup": ("felt_lead", 0, TREE_PICKUP)}, "interlude"),
        ("Verse 2 (felt piano, music-box countermelody)", TREE_CHORDS_2,
         {"melody": ("felt_lead", 0, TREE_VERSE), "counter": ("musicbox", 0, TREE_COUNTER), "bells": ("handbell", 0, TREE_BELLS)}, "verse2"),
    ]
    for name, chords, lines, mood in parts:
        start, spans, parsed = song.section(name, chords, lines)
        for role, (instrument, transpose, notes) in parsed.items():
            vel = {"musicbox": 0.5 if role == "counter" else 0.78, "felt_lead": 0.66, "handbell": 0.5}[instrument]
            pan = {"musicbox": 0.28 if role == "counter" else 0.08, "felt_lead": -0.04, "handbell": -0.3}[instrument]
            add_line(song, rng, notes, start, instrument, transpose, vel, pan, accent=0.06, legato=1.0)
        if mood == "verse2":  # lower, under the piano's tune
            add_strings(song, spans, 48, 64, 56, 0.48, cello=0.5, attack=0.6, release=1.1)
        else:
            add_strings(song, spans, 52, 69, 61, {"intro": 0.4, "verse1": 0.42, "interlude": 0.42}[mood], cello=0.5, attack=0.6, release=1.1)
        # felt piano: a gentle rocking arpeggio in eighths, held like a pedal until the chord changes
        bars = int(round(sum(b for _, b, _ in spans) / 3))
        for bar in range(bars):
            for slot in range(6):
                beat = start + bar * 3 + slot * 0.5
                c_start, c_beats, symbol = chord_at(spans, beat)
                root, intervals, bass_pc = chord_of(symbol)
                low = bass_note(bass_pc)
                low_root = bass_note(root)
                step = int(round((beat - c_start) / 0.5))
                third = low_root + 12 + intervals[1]
                top = low_root + 10 if 10 in intervals else low_root + 12
                pattern = [low, low_root + 7, low_root + 12, third, top, low_root + 7]
                midi = pattern[step % 6]
                vel = [0.5, 0.3, 0.34, 0.4, 0.33, 0.29][step % 6] * (0.9 if mood == "verse2" else 1.0)
                held = (c_start + c_beats - beat) * 60 / song.bpm
                b, v = humanise(rng, song, beat, vel, late=0.008)
                song.add("felt", b, 0, midi, v, -0.16 + 0.04 * step, held=min(held, 2.6))
    return song

# ========================================================================================= the winter plaza
# "Snowy Plaza": an ORIGINAL tune for this game (not based on any existing song), for after the Christmas event.
# Cheerful and light: F major, 120 bpm, 4/4, 64 bars (2:08). Glockenspiel tune (an octave up), celesta answers,
# a harp-like plucked tune in the middle section, soft synth pad, synth-pluck arpeggios, plucked bass, and light
# percussion (a soft round kick, a shaker, a little woodblock tick).

WP_A = """
C5:.5 A4:.5 C5:.5 F5:1.5 E5:.5 D5:.5 | E5:1 D5:.5 C5:.5 G4:2 | A4:.5 D5:.5 F5:.5 E5:.5 D5:1 A4:1 | Bb4:1.5 C5:.5 D5:2 |
C5:.5 A4:.5 C5:.5 F5:1.5 G5:.5 A5:.5 | Bb5:1 A5:.5 G5:.5 E5:1 C5:1 | A4:.5 C5:.5 F5:1 D5:.5 F5:.5 Bb5:1 | G5:1.5 E5:.5 C5:1 R:1 |
"""
WP_A2 = """
C5:.5 A4:.5 C5:.5 F5:1.5 E5:.5 D5:.5 | E5:1 D5:.5 C5:.5 G4:2 | A4:.5 D5:.5 F5:.5 E5:.5 D5:1 A4:1 | Bb4:1.5 C5:.5 D5:2 |
C5:.5 A4:.5 C5:.5 F5:1.5 A5:.5 C6:.5 | D6:1 C6:.5 Bb5:.5 G5:1 Bb5:1 | A5:1.5 G5:.5 F5:.5 E5:.5 G5:1 | F5:2 R:2 |
"""
WP_B = """
F5:1.5 E5:.5 D5:1 A4:1 | C5:1.5 D5:.5 C5:1 A4:1 | D5:1.5 C5:.5 Bb4:1 F4:1 | A4:3 C5:1 |
Bb4:1.5 C5:.5 D5:1 F5:1 | E5:1.5 F5:.5 D5:1 A4:1 | D5:1 F5:1 Bb5:1 A5:.5 G5:.5 | G5:2 E5:1 C5:1 |
"""
WP_A_CHORDS = "F:4 | C/E:4 | Dm:4 | Bb:4 | F:4 | Gm7:2 C7:2 | F/A:2 Bb:2 | C7:4"
WP_A2_CHORDS = "F:4 | C/E:4 | Dm:4 | Bb:4 | F:4 | Bb:2 Gm7:2 | F/C:2 C7:2 | F:4"
WP_B_CHORDS = "Dm:4 | Am:4 | Bb:4 | F/A:4 | Gm7:4 | Dm7:4 | Bb:4 | C7:4"
WP_BREAK_CHORDS = "Bbmaj7:4 | F/A:4 | Gm7:4 | Csus4:2 C7:2 | Bbmaj7:4 | F/A:4 | Gm7:4 | C7:4"
# (the parts below are at sounding pitch)
WP_INTRO = "R:4 | R:4 | R:2 A5:.5 C6:.5 D6:.5 F6:.5 | E6:1 C6:1 G5:1 R:1"
WP_FILLS = "R:4 | R:4 | R:4 | R:2 F5:.5 Bb5:.5 D6:.5 F6:.5 | R:4 | R:4 | R:4 | R:2 C6:.5 A5:.5 F5:.5 C5:.5"
WP_B_COUNTER = "R:2 A5:1 D6:1 | R:2 E6:1 C6:1 | R:2 F6:1 D6:1 | C6:2 A5:2 | R:2 D6:1 Bb5:1 | R:2 A5:1 F5:1 | R:2 D6:1 F6:1 | E6:2 G5:2"
WP_A_COUNTER = ("R:2 A5:.5 C6:.5 F6:1 | R:2 G5:.5 C6:.5 E6:1 | R:2 F5:.5 A5:.5 D6:1 | R:2 D6:.5 F6:.5 D6:1 | "
                "R:2 A5:.5 C6:.5 F6:1 | R:2 E6:1 G6:1 | R:2 D6:1 F6:1 | E6:1 C6:1 G5:1 R:1")
WP_BREAK = "R:2 F5:1 A5:1 | C6:4 | R:2 Bb5:1 G5:1 | F5:2 E5:2 | R:2 F5:1 A5:1 | C6:2 A5:2 | Bb5:2 D6:2 | C6:2 R:2"
WP_TURN = "A5:1 F5:1 C5:2 | D5:1 F5:1 A5:2 | Bb5:1 G5:1 D5:2 | E5:1 G5:1 C6:1 R:1"


def add_pad(song, spans, low, high, centre, vel, instrument="pad", attack=0.8, release=1.4):
    """Sustained synth chords, voiced close and led smoothly; a note shared by two chords keeps sounding."""
    previous, sounding = None, {}

    def finish(midi):
        beat, beats = sounding.pop(midi)
        song.add(instrument, beat, beats, midi, vel, pan_of(midi), attack=attack, release=release)

    for beat, beats, symbol in spans:
        notes = voicing(symbol, low, high, centre, previous)
        previous = notes
        for midi in [m for m in sounding if m not in notes]:
            finish(midi)
        for midi in notes:
            sounding[midi] = (sounding[midi][0], sounding[midi][1] + beats) if midi in sounding else (beat, beats)
    for midi in list(sounding):
        finish(midi)


def walking_bass(song, rng, spans, start, bars, bar_beats, next_symbol, vel=1.0, instrument="pizz"):
    """Root on 1, the fifth (or the new chord's root) on 3, a step into the next chord on 4."""
    for bar in range(bars):
        bar_beat = start + bar * bar_beats
        first = chord_at(spans, bar_beat)
        root = bass_note(chord_of(first[2])[2])
        third = chord_at(spans, bar_beat + 2)
        if abs(third[0] - (bar_beat + 2)) < 1e-9:
            second = bass_note(chord_of(third[2])[2])
        else:
            second = root + 7 if root + 7 <= 52 else root - 5
        notes = [(0, root, 0.85), (2, second, 0.7)]
        upcoming = chord_at(spans, bar_beat + bar_beats)[2] if bar < bars - 1 else next_symbol
        next_root = bass_note(chord_of(upcoming)[2])
        if chord_of(upcoming)[2] != chord_of(third[2])[2]:
            steps = [n for n in (next_root - 2, next_root - 1, next_root + 1, next_root + 2) if n % 12 in song.key_scale]
            notes.append((3, min(steps, key=lambda n: abs(n - second)), 0.6))
        for offset, midi, level in notes:
            b, v = humanise(rng, song, bar_beat + offset, level * vel)
            song.add(instrument, b, 0.9, midi, v, 0.0)


def winter_plaza():
    song = Song("WinterPlaza", '"Snowy Plaza" (original, made for this game)', 120, 4, {5, 7, 9, 10, 0, 2, 4})
    rng = np.random.default_rng(1201)
    parts = [
        ("Intro", "F:4 | C/E:4 | Dm:4 | C7:4", {"lead": ("celesta", 0, WP_INTRO)}, "intro"),
        ("A (bells)", WP_A_CHORDS, {"melody": ("glock", 12, WP_A)}, "a"),
        ("A' (bells, celesta fills)", WP_A2_CHORDS, {"melody": ("glock", 12, WP_A2), "fill": ("celesta", 0, WP_FILLS)}, "a2"),
        ("B (plucked tune)", WP_B_CHORDS, {"melody": ("harp", 0, WP_B), "counter": ("celesta", 0, WP_B_COUNTER)}, "b"),
        ("A (bells, celesta countermelody)", WP_A_CHORDS, {"melody": ("glock", 12, WP_A), "counter": ("celesta", 0, WP_A_COUNTER)}, "a3"),
        ("Breakdown (pad and bells)", WP_BREAK_CHORDS, {"lead": ("glock", 0, WP_BREAK)}, "break"),
        ("B (plucked tune an octave up)", WP_B_CHORDS, {"melody": ("harp", 12, WP_B), "counter": ("celesta", 0, WP_B_COUNTER)}, "b2"),
        ("A' (everyone)", WP_A2_CHORDS, {"melody": ("glock", 12, WP_A2), "double": ("harp", 0, WP_A2), "fill": ("celesta", 0, WP_FILLS)}, "a4"),
        ("Turnaround", "F:4 | Dm7:4 | Gm7:4 | C7:4", {"lead": ("celesta", 0, WP_TURN)}, "turn"),
    ]
    for name, chords, lines, mood in parts:
        start, spans, parsed = song.section(name, chords, lines)
        bars = int(round(sum(b for _, b, _ in spans) / 4))
        for role, (instrument, transpose, notes) in parsed.items():
            vel = {"glock": 0.8, "celesta": 0.62 if role in ("lead", "fill") else 0.5, "harp": 0.78 if role == "melody" else 0.4}[instrument]
            pan = {"glock": 0.12, "celesta": -0.3, "harp": -0.08 if role == "melody" else 0.25}[instrument]
            add_line(song, rng, notes, start, instrument, transpose, vel, pan, accent=0.08)
        add_pad(song, spans, 53, 70, 61, {"intro": 0.4, "break": 0.5, "turn": 0.4}.get(mood, 0.36))
        # synth-pluck arpeggios in eighths (not under the plucked B tune or the first A), up and down the chord
        if mood not in ("a", "b", "b2"):
            arp_vel = {"break": 0.42, "intro": 0.4}.get(mood, 0.34)
            for bar in range(bars):
                for slot in range(8):
                    beat = start + bar * 4 + slot * 0.5
                    _, _, symbol = chord_at(spans, beat)
                    notes = voicing(symbol, 62, 79, 70)
                    order = [0, 1, 2, len(notes) - 1, 2, 1, 2, len(notes) - 1]
                    midi = notes[min(order[slot], len(notes) - 1)]
                    b, v = humanise(rng, song, beat, arp_vel * (1.15 if slot % 2 == 0 else 0.85))
                    song.add("synthpluck", b, 0.4, midi, v, 0.22 if slot % 2 else -0.12)
        # plucked bass (in the breakdown, only its second half)
        if mood != "break":
            walking_bass(song, rng, spans, start, bars, 4, "F")
        else:
            walking_bass(song, rng, [sp for sp in spans if sp[0] >= start + 16], start + 16, 4, 4, "F", vel=0.8)
        # light percussion
        for bar in range(bars):
            bar_beat = start + bar * 4
            if mood == "intro" and bar < 2:
                continue
            kicks = {"a": (0,), "b": (0,), "break": (), "intro": (0,)}.get(mood, (0, 2))
            for offset in kicks:
                b, v = humanise(rng, song, bar_beat + offset, 0.62, late=0.003)
                song.add("kick", b, 0.3, None, v, 0.0)
            shake = 0.55 if mood == "break" else 0.85
            for i in range(8):
                level = (0.5 if i % 2 else 0.28) * shake
                b, v = humanise(rng, song, bar_beat + i * 0.5, level, late=0.004)
                song.add("shaker", b, 0.2, None, v, 0.32)
            if mood in ("a2", "a3", "b2", "a4", "turn"):
                for offset in (1, 3):
                    b, v = humanise(rng, song, bar_beat + offset, 0.4, late=0.003)
                    song.add("tick", b, 0.1, None, v, -0.35)
    return song

# ========================================================================================== the winter plot
# "Warm Igloo": an ORIGINAL tune for this game (not based on any existing song), for after the Christmas event.
# Calm and cosy: D major, 84 bpm, 4/4, 40 bars (1:54). Music box, plucked harp and felt piano take the tune in turn
# over a felt-piano rocking accompaniment and a soft synth pad; hand bells at the phrase ends; a brushed shaker and
# a very soft kick in the middle.

WT_A = """
F#4:1.5 A4:.5 D5:2 | C#5:1 B4:1 F#4:2 | G4:1.5 B4:.5 D5:1 E5:1 | C#5:3 R:1 |
F#4:1.5 A4:.5 F#5:2 | E5:1 D5:1 B4:2 | G4:1.5 B4:.5 A4:1 C#5:1 | D5:3 R:1 |
"""
WT_A2 = """
F#4:1.5 A4:.5 D5:2 | C#5:1 B4:1 F#4:2 | G4:1.5 B4:.5 D5:1 G5:1 | F#5:2 E5:2 |
D5:1.5 C#5:.5 B4:2 | B4:1 D5:1 G5:2 | F#5:1.5 E5:.5 E5:1 C#5:1 | D5:4 |
"""
WT_B = """
B4:2 D5:1 B4:1 | A4:3 F#4:1 | G4:2 B4:1 E5:1 | D5:3 R:1 |
B4:1 D5:1 G5:1.5 F#5:.5 | E5:1 D5:1 A4:2 | G4:1 B4:1 D5:1 E5:1 | D5:2 C#5:2 |
"""
WT_A_CHORDS = "D:4 | Bm:4 | G:4 | A:4 | D/F#:4 | G:4 | Em7:2 A7:2 | D:4"
WT_A2_CHORDS = "D:4 | Bm:4 | G:4 | A:4 | Bm:4 | G:4 | Em7:2 A7:2 | D:4"
WT_B_CHORDS = "G:4 | D/F#:4 | Em:4 | Bm:4 | G:4 | D/F#:4 | Em7:4 | Asus4:2 A7:2"
# (the parts below are at sounding pitch)
WT_INTRO = "D6:2 A5:2 | B5:2 G5:2 | F#5:1 A5:1 D6:1 F#6:1 | E6:2 C#6:1 A5:1"
WT_OUTRO = "B5:2 D6:2 | C#6:2 E6:2 | D6:2 F#5:2 | G5:1 E5:1 A5:2"
WT_BELLS = "R:4 | R:4 | R:4 | R:2 A5:2 | R:4 | R:4 | R:4 | R:2 D6:2"
WT_COUNTER = ("R:2 A5:.5 D6:.5 F#6:1 | R:2 F#5:.5 B5:.5 D6:1 | R:2 G5:.5 B5:.5 D6:1 | R:2 C#6:1 E6:1 | "
              "R:2 F#5:.5 B5:.5 D6:1 | R:2 G5:.5 B5:.5 D6:1 | R:2 C#6:1 E6:1 | R:1 A5:1 D6:1 F#6:1")


def winter_plot():
    song = Song("WinterPlot", '"Warm Igloo" (original, made for this game)', 84, 4, {2, 4, 6, 7, 9, 11, 1})
    rng = np.random.default_rng(1202)
    parts = [
        ("Intro (music box)", "D:4 | G/D:4 | D:4 | A7:4", {"lead": ("musicbox", 0, WT_INTRO)}, "intro"),
        ("A (music box)", WT_A_CHORDS, {"melody": ("musicbox", 12, WT_A), "bells": ("handbell", 0, WT_BELLS)}, "a"),
        ("A' (plucked harp)", WT_A2_CHORDS, {"melody": ("harp", 12, WT_A2)}, "a2"),
        ("B (felt piano)", WT_B_CHORDS, {"melody": ("felt_lead", 0, WT_B)}, "b"),
        ("A' (felt piano, music-box countermelody)", WT_A2_CHORDS,
         {"melody": ("felt_lead", 0, WT_A2), "counter": ("musicbox", 0, WT_COUNTER), "bells": ("handbell", 0, WT_BELLS)}, "a3"),
        ("Outro (music box)", "G:4 | A:4 | D/F#:4 | Em7:2 A7:2", {"lead": ("musicbox", 0, WT_OUTRO)}, "outro"),
    ]
    for name, chords, lines, mood in parts:
        start, spans, parsed = song.section(name, chords, lines)
        bars = int(round(sum(b for _, b, _ in spans) / 4))
        for role, (instrument, transpose, notes) in parsed.items():
            vel = {"musicbox": 0.48 if role == "counter" else 0.76, "harp": 0.8, "felt_lead": 0.66, "handbell": 0.5}[instrument]
            pan = {"musicbox": 0.28 if role == "counter" else 0.08, "harp": -0.06, "felt_lead": -0.04, "handbell": -0.3}[instrument]
            add_line(song, rng, notes, start, instrument, transpose, vel, pan, accent=0.06, legato=1.0)
        low_pad = mood in ("b", "a3")
        add_pad(song, spans, 50 if low_pad else 54, 68 if low_pad else 71, 59, 0.36, attack=1.2, release=2.0)
        # felt piano: a gentle rocking broken chord in eighths, held like a pedal until the chord changes
        for bar in range(bars):
            for slot in range(8):
                beat = start + bar * 4 + slot * 0.5
                c_start, c_beats, symbol = chord_at(spans, beat)
                root, intervals, bass_pc = chord_of(symbol)
                low, low_root = bass_note(bass_pc), bass_note(root)
                third = low_root + 12 + intervals[1]
                pattern = [low, low_root + 7, low_root + 12, third, low_root + 19, third, low_root + 12, low_root + 7]
                level = [0.48, 0.28, 0.32, 0.38, 0.3, 0.3, 0.3, 0.27][slot] * (0.85 if low_pad else 1.0)
                held = (c_start + c_beats - beat) * 60 / song.bpm
                b, v = humanise(rng, song, beat, level, late=0.008)
                song.add("felt", b, 0, pattern[slot], v, -0.16 + 0.04 * slot, held=min(held, 2.8))
        # plucked harp: a soft rolled chord on the first beat of each bar in the middle of the song
        if low_pad:
            for bar in range(bars):
                beat = start + bar * 4
                _, _, symbol = chord_at(spans, beat)
                for i, midi in enumerate(voicing(symbol, 57, 72, 64)):
                    b, v = humanise(rng, song, beat + 0.06 * i, 0.32, late=0.004)
                    song.add("harp", b, 1.0, midi, v, 0.3)
        # light percussion: a brushed shaker on 2 and 4 (and a quiet tick, and the softest kick, in the middle)
        if mood in ("a2", "b", "a3"):
            for bar in range(bars):
                bar_beat = start + bar * 4
                for offset in (1, 3):
                    b, v = humanise(rng, song, bar_beat + offset, 0.42, late=0.006)
                    song.add("shaker", b, 0.3, None, v, 0.3, long=True)
                if mood != "a2":
                    b, v = humanise(rng, song, bar_beat, 0.45, late=0.003)
                    song.add("kick", b, 0.3, None, v, 0.0)
                    b, v = humanise(rng, song, bar_beat + 3.5, 0.25, late=0.003)
                    song.add("tick", b, 0.1, None, v, -0.3)
    return song

# ============================================================================================ instruments
# Each takes (frequency, seconds held, velocity 0..1, rng, event) and returns mono samples (or 2 x n stereo).

def t_axis(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def ring(t, t60):
    """Exponential decay reaching -60 dB at t60 seconds."""
    return np.exp(-6.9 * t / t60)


def ramp(t, seconds):
    return np.clip(t / max(seconds, 1e-4), 0, 1)


def lowpass(x, cutoff, order=2):
    b, a = signal.butter(order, min(cutoff / (RATE / 2), 0.95), btype="low")
    return signal.lfilter(b, a, x, axis=-1)


def highpass(x, cutoff, order=2):
    b, a = signal.butter(order, cutoff / (RATE / 2), btype="high")
    return signal.lfilter(b, a, x, axis=-1)


def band(x, low, high, order=2):
    b, a = signal.butter(order, [low / (RATE / 2), min(high, RATE * 0.47) / (RATE / 2)], btype="band")
    return signal.lfilter(b, a, x, axis=-1)


def glockenspiel(freq, held, vel, rng, ev):
    """Steel bars: the bar's own inharmonic partials (1, 2.76, 5.40, 8.93), the higher ones dying quickly."""
    t = t_axis(2.2)
    scale = (880 / freq) ** 0.35
    out = np.zeros(len(t))
    for ratio, level, t60 in ((1.0, 1.0, 1.6), (2.756, 0.26 * (0.6 + 0.4 * vel), 0.45), (5.404, 0.07 * vel, 0.16), (8.933, 0.02 * vel, 0.07)):
        if freq * ratio < 15000:
            out += level * np.sin(TAU * freq * ratio * t) * ring(t, t60 * scale)
    n = int(0.004 * RATE)
    out[:n] += lowpass(rng.uniform(-1, 1, n), 4500) * np.linspace(1, 0, n) * 0.12 * vel  # the mallet's tick
    return out * ramp(t, 0.0012) * vel


def celesta(freq, held, vel, rng, ev):
    """A soft celesta: FM with a harmonic modulator whose brightness fades fast, and a faint metallic top."""
    t = t_axis(1.9)
    index = (0.7 + 0.9 * vel) * ring(t, 0.28)
    tone = np.sin(TAU * freq * t + index * np.sin(TAU * freq * t))
    tone += 0.12 * np.sin(TAU * freq * 3.98 * t) * ring(t, 0.09)
    return tone * ring(t, 1.5 * (1000 / freq) ** 0.3) * ramp(t, 0.0015) * vel


def music_box(freq, held, vel, rng, ev):
    """A music-box tine: a pure tone and a twin tine a hair sharp (a slow shimmer), a quick 'ting' on top."""
    t = t_axis(2.6)
    scale = (1000 / freq) ** 0.3
    out = np.sin(TAU * freq * t) * ring(t, 2.1 * scale)
    out += 0.4 * np.sin(TAU * freq * 1.0012 * t + 1.3) * ring(t, 1.7 * scale)
    out += 0.12 * vel * np.sin(TAU * freq * 2.0 * t) * ring(t, 0.45 * scale)
    out += 0.06 * vel * np.sin(TAU * freq * 5.93 * t) * ring(t, 0.06)
    return out * ramp(t, 0.002) * vel / 1.25


def handbell(freq, held, vel, rng, ev):
    """A hand bell struck softly: the fundamental and its twelfth, long and gentle."""
    t = t_axis(3.6)
    out = np.sin(TAU * freq * t) * ring(t, 3.4)
    out += 0.3 * np.sin(TAU * freq * 3.0 * t) * ring(t, 1.3)
    out += 0.07 * np.sin(TAU * freq * 4.2 * t) * ring(t, 0.35)
    out += 0.2 * np.sin(TAU * freq * 0.5 * t) * ring(t, 2.5)  # a soft hum below
    return out * ramp(t, 0.004) * vel


def piano_tone(freq, held, vel, rng, felt=0.0):
    """Struck strings: additive partials, slightly stretched (inharmonic), the upper ones darker for a felt
    piano and for soft playing; a quick 'prompt' decay then a long one; a damper at the release."""
    release = 0.09 + 0.12 * felt
    seconds = held + 7 * release
    t = t_axis(seconds)
    t60 = float(np.clip(7.0 * (220 / freq) ** 0.6, 1.2, 11.0))
    tilt = 0.18 + 0.5 * felt - 0.12 * vel
    stretch = 0.00012 * (freq / 261.6) ** 0.8
    out = np.zeros(len(t))
    n_max = int(min(14, 7000 / freq))
    for n in range(1, n_max + 1):
        f = n * freq * np.sqrt(1 + stretch * n * n)
        level = np.exp(-tilt * (n - 1)) / n ** 0.6
        t60_n = t60 / (1 + 0.55 * (n - 1))
        env = 0.55 * ring(t, t60_n * 0.22) + 0.45 * ring(t, t60_n)
        partial = np.sin(TAU * f * t + rng.uniform(0, TAU))
        if n <= 3:  # two strings a hair apart: the slow 'breathing' of a piano note
            partial = 0.5 * (partial + np.sin(TAU * f * 1.0007 * t + rng.uniform(0, TAU)))
        out += level * partial * env
    damper = np.where(t < held, 1.0, np.exp(-(t - held) / release))
    hammer_n = int(0.012 * RATE)
    hammer = lowpass(rng.uniform(-1, 1, hammer_n), 2600 - 1700 * felt) * ring(t_axis(0.012), 0.012) * (0.05 - 0.03 * felt)
    out[:hammer_n] += hammer
    return out * damper * ramp(t, 0.0015 + 0.006 * felt) * vel ** 1.3


def piano(freq, held, vel, rng, ev):
    return piano_tone(freq, max(held, 0.05), vel, rng)


def piano_lead(freq, held, vel, rng, ev):
    """The melody in octaves, the top a little softer."""
    low = piano_tone(freq, held, vel, rng)
    high = piano_tone(freq * 2, held, vel * 0.8, rng)
    n = max(len(low), len(high))
    return np.pad(low, (0, n - len(low))) + 0.6 * np.pad(high, (0, n - len(high)))


def felt(freq, held, vel, rng, ev):
    return piano_tone(freq, ev.get("held", held), vel, rng, felt=1.0)


def felt_lead(freq, held, vel, rng, ev):
    return piano_tone(freq, held, vel, rng, felt=0.65)


def pizz(freq, held, vel, rng, ev):
    """A plucked string: harmonics weighted by where it is plucked, each its own decay, and the finger's thud."""
    t = t_axis(1.0)
    out = np.zeros(len(t))
    for n in range(1, 13):
        if n * freq > 4000:
            break
        level = abs(np.sin(n * np.pi * 0.22)) / n ** 1.1
        out += level * np.sin(TAU * n * freq * t + rng.uniform(0, TAU)) * ring(t, 0.95 / (1 + 0.5 * (n - 1)))
    thud_n = int(0.02 * RATE)
    out[:thud_n] += lowpass(rng.uniform(-1, 1, thud_n), 500) * ring(t_axis(0.02), 0.02) * 0.4
    return out * ramp(t, 0.0025) * vel


_TABLES = {}


def saw_table(harmonics):
    """One cycle of a band-limited, slightly softened sawtooth (no aliasing), cached."""
    if harmonics not in _TABLES:
        x = np.arange(4096) / 4096
        table = sum(np.sin(TAU * n * x) / n ** 1.15 for n in range(1, harmonics + 1))
        _TABLES[harmonics] = np.append(table, table[0]) / 1.6
    return _TABLES[harmonics]


def strings(freq, held, vel, rng, ev):
    """An ensemble: three slightly detuned bowed voices with their own slow vibrato, a slow swell and release."""
    attack_s, release_s = ev.get("attack", 0.45), ev.get("release", 0.8)
    seconds = held + release_s
    t = t_axis(seconds)
    table = saw_table(max(1, int(4200 / freq)))
    voices = []
    for cents in (-7, 0, 6):
        vibrato = 1 + 0.0025 * np.sin(TAU * rng.uniform(4.6, 5.6) * t + rng.uniform(0, TAU)) * ramp(t, 0.8)
        phase = rng.uniform() + np.cumsum(freq * 2 ** (cents / 1200) * vibrato) / RATE
        index = (phase % 1.0) * 4096
        i = index.astype(int)
        frac = index - i
        voices.append(table[i] * (1 - frac) + table[i + 1] * frac)
    swell = 0.5 - 0.5 * np.cos(np.pi * np.clip(t / attack_s, 0, 1))
    fade = 0.5 + 0.5 * np.cos(np.pi * np.clip((t - held) / release_s, 0, 1))
    env = swell * fade
    left = (voices[0] * 0.8 + voices[1] * 0.5 + voices[2] * 0.2) * env
    right = (voices[0] * 0.2 + voices[1] * 0.5 + voices[2] * 0.8) * env
    return np.stack([left, right]) * vel / 1.5


def sleigh(freq, held, vel, rng, ev):
    """One shake of a strap of little sleigh bells: many bright inharmonic pings bunched together, a rattle."""
    accent = ev.get("accent", False)
    strikes, spread = (14, 0.05) if accent else (8, 0.03)
    out = np.zeros(int(0.4 * RATE))
    tt = t_axis(0.2)
    for _ in range(strikes):
        f0 = rng.uniform(2700, 4800)
        ping = np.zeros(len(tt))
        for ratio, level in ((1.0, 1.0), (1.47, 0.6), (2.09, 0.42), (2.68, 0.25)):
            ping += level * rng.uniform(0.6, 1.0) * np.sin(TAU * f0 * ratio * tt + rng.uniform(0, TAU)) * ring(tt, rng.uniform(0.05, 0.16) / ratio ** 0.6)
        at = int(spread * rng.beta(1.2, 2.6) * RATE)
        out[at:at + len(tt)] += ping * ramp(tt, 0.0006) * rng.uniform(0.3, 1.0)
    n = int((spread + 0.05) * RATE)
    out[:n] += band(rng.uniform(-1, 1, n), 4500, 11000) * ring(t_axis(spread + 0.05), spread + 0.05) * 0.3
    return out * vel / strikes ** 0.5


def pad(freq, held, vel, rng, ev):
    """A warm soft synth: two detuned, darkened saws (few harmonics) and a sine an octave down, a slow swell,
    a gentle breathing in level, and a long release. Stereo: the two saws a little apart."""
    attack_s, release_s = ev.get("attack", 0.8), ev.get("release", 1.4)
    seconds = held + release_s
    t = t_axis(seconds)
    table = saw_table(max(1, int(1500 / freq)))
    voices = []
    for cents in (-9, 8):
        phase = rng.uniform() + np.cumsum(np.full(len(t), freq * 2 ** (cents / 1200))) / RATE
        index = (phase % 1.0) * 4096
        i = index.astype(int)
        frac = index - i
        voices.append(table[i] * (1 - frac) + table[i + 1] * frac)
    sub = 0.35 * np.sin(TAU * freq * 0.5 * t + rng.uniform(0, TAU))
    swell = 0.5 - 0.5 * np.cos(np.pi * np.clip(t / attack_s, 0, 1))
    fade = 0.5 + 0.5 * np.cos(np.pi * np.clip((t - held) / release_s, 0, 1))
    breath = 1 + 0.08 * np.sin(TAU * rng.uniform(0.15, 0.25) * t + rng.uniform(0, TAU))
    env = swell * fade * breath
    left = (voices[0] * 0.75 + voices[1] * 0.35 + sub) * env
    right = (voices[0] * 0.35 + voices[1] * 0.75 + sub) * env
    return np.stack([left, right]) * vel / 1.8


def harp(freq, held, vel, rng, ev):
    """A plucked harp string: harmonics weighted by a pluck near the end (bright), the upper ones fading
    sooner, a long ring, and a soft finger noise."""
    t = t_axis(3.0)
    t60 = float(np.clip(3.2 * (330 / freq) ** 0.4, 1.0, 4.5))
    out = np.zeros(len(t))
    for n in range(1, 16):
        if n * freq > 6500:
            break
        level = abs(np.sin(n * np.pi * 0.13)) / n ** 0.9
        out += level * np.sin(TAU * n * freq * t + rng.uniform(0, TAU)) * ring(t, t60 / (1 + 0.35 * (n - 1)))
    n_noise = int(0.01 * RATE)
    out[:n_noise] += lowpass(rng.uniform(-1, 1, n_noise), 2500) * ring(t_axis(0.01), 0.01) * 0.15
    return out * ramp(t, 0.002) * vel / 1.6


def synth_pluck(freq, held, vel, rng, ev):
    """A soft synth pluck: odd harmonics (a hollow, square-ish tone) whose brightness falls away in a blink,
    then a short warm tail."""
    t = t_axis(1.2)
    bright = ring(t, 0.12)
    out = np.zeros(len(t))
    for n in (1, 3, 5, 7, 9):
        if n * freq > 7000:
            break
        level = (1.0 / n) * (1.0 if n == 1 else bright)
        out += level * np.sin(TAU * n * freq * t + rng.uniform(0, TAU))
    out += 0.3 * np.sin(TAU * freq * 2.0 * t) * ring(t, 0.3)
    return out * ring(t, 0.55 * (440 / freq) ** 0.25) * ramp(t, 0.003) * vel


def shaker(freq, held, vel, rng, ev):
    """A shaker or brushed snare: high band-passed noise, a soft swell and a quick fall."""
    seconds = 0.09 if not ev.get("long") else 0.18
    t = t_axis(seconds)
    noise = band(rng.uniform(-1, 1, len(t)), 5000, 12000)
    env = np.minimum(ramp(t, 0.012), ring(t, seconds * 0.7))
    return noise * env * vel * 0.9


def soft_kick(freq, held, vel, rng, ev):
    """A soft, round kick: a sine falling from 105 to 48 Hz, no click."""
    t = t_axis(0.35)
    pitch = 48 + 57 * np.exp(-t / 0.045)
    phase = np.cumsum(pitch) / RATE
    return np.sin(TAU * phase) * ring(t, 0.3) * ramp(t, 0.004) * vel


def tick(freq, held, vel, rng, ev):
    """A small woodblock: two hollow wooden modes, gone in a breath."""
    t = t_axis(0.09)
    out = np.sin(TAU * 1180 * t) * ring(t, 0.05) + 0.5 * np.sin(TAU * 1870 * t) * ring(t, 0.03)
    return out * ramp(t, 0.0008) * vel


INSTRUMENTS = {"glock": glockenspiel, "celesta": celesta, "musicbox": music_box, "handbell": handbell, "piano": piano,
               "piano_lead": piano_lead, "felt": felt, "felt_lead": felt_lead, "pizz": pizz, "strings": strings, "sleigh": sleigh,
               "pad": pad, "harp": harp, "synthpluck": synth_pluck, "shaker": shaker, "kick": soft_kick, "tick": tick}

# Mixing desk: per instrument a high-pass, low-pass (soft highs), level and reverb send.
MIX = {
    "ChristmasPlaza": dict(reverb=dict(seconds=2.4, t60_low=1.7, t60_high=0.8, seed=11, predelay=0.014), channels={
        "glock": dict(hp=200, lp=6500, gain=0.9, send=0.24),
        "celesta": dict(hp=250, lp=5200, gain=0.6, send=0.32),
        "piano": dict(hp=120, lp=4800, gain=0.75, send=0.18),
        "piano_lead": dict(hp=120, lp=5200, gain=1.05, send=0.2),
        "pizz": dict(hp=40, lp=2200, gain=0.7, send=0.05),
        "strings": dict(hp=110, lp=2400, gain=0.21, send=0.36),
        "sleigh": dict(hp=2500, lp=8500, gain=0.8, send=0.16),
    }),
    "ChristmasPlot": dict(reverb=dict(seconds=3.6, t60_low=2.7, t60_high=1.2, seed=12, predelay=0.02), channels={
        "musicbox": dict(hp=250, lp=5200, gain=0.75, send=0.42),
        "felt": dict(hp=45, lp=2600, gain=0.55, send=0.32),
        "felt_lead": dict(hp=90, lp=3800, gain=1.0, send=0.32),
        "strings": dict(hp=70, lp=2000, gain=0.17, send=0.46),
        "handbell": dict(hp=150, lp=4200, gain=0.26, send=0.55),
    }),
    "WinterPlaza": dict(reverb=dict(seconds=2.6, t60_low=1.8, t60_high=0.9, seed=21, predelay=0.016), channels={
        "glock": dict(hp=200, lp=6500, gain=0.85, send=0.26),
        "celesta": dict(hp=250, lp=5200, gain=0.6, send=0.32),
        "harp": dict(hp=90, lp=5000, gain=0.95, send=0.3),
        "pad": dict(hp=90, lp=2200, gain=0.2, send=0.4),
        "synthpluck": dict(hp=180, lp=4200, gain=0.38, send=0.3),
        "pizz": dict(hp=40, lp=2200, gain=0.7, send=0.05),
        "kick": dict(hp=30, lp=600, gain=0.55, send=0.02),
        "shaker": dict(hp=4000, lp=11000, gain=1.0, send=0.12),
        "tick": dict(hp=600, lp=5000, gain=0.5, send=0.2),
    }),
    "WinterPlot": dict(reverb=dict(seconds=3.6, t60_low=2.7, t60_high=1.2, seed=22, predelay=0.02), channels={
        "musicbox": dict(hp=250, lp=5200, gain=0.72, send=0.42),
        "harp": dict(hp=90, lp=4600, gain=0.85, send=0.4),
        "felt": dict(hp=45, lp=2600, gain=0.5, send=0.32),
        "felt_lead": dict(hp=90, lp=3800, gain=1.0, send=0.32),
        "pad": dict(hp=70, lp=1800, gain=0.18, send=0.5),
        "handbell": dict(hp=150, lp=4200, gain=0.26, send=0.55),
        "shaker": dict(hp=3500, lp=10000, gain=0.7, send=0.25),
        "kick": dict(hp=30, lp=450, gain=0.4, send=0.03),
        "tick": dict(hp=600, lp=4500, gain=0.36, send=0.3),
    }),
}

# ============================================================================================== rendering

def impulse_response(seconds, t60_low, t60_high, seed, predelay):
    """A generated room: decaying noise (highs dying sooner than lows) after a few early echoes, different
    in each ear so the reverb is wide. Scaled to unit energy."""
    rng = np.random.default_rng(seed)
    t = t_axis(seconds)
    channels = []
    for _ in range(2):
        noise = rng.standard_normal(len(t))
        tail = lowpass(noise, 2800) * ring(t, t60_low) + highpass(noise, 2800) * ring(t, t60_high)
        tail *= ramp(t, 0.03)
        early = np.zeros(len(t))
        for delay, gain in ((0.007, 0.5), (0.013, 0.4), (0.019, 0.33), (0.029, 0.27), (0.037, 0.2), (0.047, 0.15)):
            early[int((delay + rng.uniform(-0.002, 0.002)) * RATE)] += gain * rng.choice((-1, 1))
        ir = np.concatenate([np.zeros(int(predelay * RATE)), 0.55 * lowpass(early, 6000) + tail * 0.025])
        channels.append(ir / np.sqrt(np.sum(ir ** 2)))
    return channels


def pan_gains(pan):
    angle = (pan + 1) * np.pi / 4
    return np.cos(angle), np.sin(angle)


def render(song, events, length):
    """Mixes the events into a stereo buffer `length` samples long (plus nothing past it: the caller makes
    sure TAIL_SECONDS covers every note), through the mixing desk and the reverb."""
    mix = MIX[song.name]
    buses = {name: np.zeros((2, length)) for name in mix["channels"]}
    cut = 0
    for ev in events:
        start = int(round(ev["beat"] * song.beat_samples))
        rng = np.random.default_rng(ev["seed"])
        held = ev["beats"] * 60 / song.bpm
        sound = INSTRUMENTS[ev["instrument"]](hz(ev["midi"]) if ev["midi"] is not None else 0.0, held, ev["vel"], rng, ev)
        if sound.ndim == 1:
            left, right = pan_gains(ev["pan"])
            sound = np.stack([sound * left, sound * right])
        end = start + sound.shape[1]
        if end > length:
            cut = max(cut, end - length)
            sound = sound[:, : length - start]
            end = length
        buses[ev["instrument"]][:, start:end] += sound
    if cut:
        raise RuntimeError("a note rang %d samples past the rendered tail: raise TAIL_SECONDS" % cut)
    ir = impulse_response(**mix["reverb"])
    dry = np.zeros((2, length + len(ir[0]) - 1))
    send = np.zeros(length)
    levels = {}
    for name, bus in buses.items():
        settings = mix["channels"][name]
        bus = lowpass(highpass(bus, settings["hp"]), settings["lp"]) * settings["gain"]
        levels[name] = bus
        dry[:, :length] += bus
        send += settings["send"] * (bus[0] + bus[1]) / 2
    for channel in range(2):
        dry[channel] += signal.oaconvolve(send, ir[channel])
    dry = lowpass(highpass(dry, 30), 12000)  # the master: no rumble, no fizz
    return dry, levels


def fold(audio, loop):
    """Adds everything past `loop` samples back onto the start: one period of the music going round."""
    out = audio[:, :loop].copy()
    for start in range(loop, audio.shape[1], loop):
        piece = audio[:, start:start + loop]
        out[:, : piece.shape[1]] += piece
    return out


def k_weight(x):
    """Close to the loudness meters' K-weighting: a high shelf (+4 dB from ~1.7 kHz) and a low cut."""
    f0, gain_db, q = 1681.97, 3.9998, 0.7072
    a = 10 ** (gain_db / 40)
    w0 = TAU * f0 / RATE
    alpha = np.sin(w0) / (2 * q)
    cosw = np.cos(w0)
    b = [a * ((a + 1) + (a - 1) * cosw + 2 * np.sqrt(a) * alpha), -2 * a * ((a - 1) + (a + 1) * cosw),
         a * ((a + 1) + (a - 1) * cosw - 2 * np.sqrt(a) * alpha)]
    den = [(a + 1) - (a - 1) * cosw + 2 * np.sqrt(a) * alpha, 2 * ((a - 1) - (a + 1) * cosw),
           (a + 1) - (a - 1) * cosw - 2 * np.sqrt(a) * alpha]
    return highpass(signal.lfilter(b, den, x, axis=-1), 38)


def loudness(loop):
    """K-weighted, ungated loudness of a loop, measured on its second time round (filters settled)."""
    weighted = k_weight(np.concatenate([loop, loop], axis=1))[:, loop.shape[1]:]
    return -0.691 + 10 * np.log10(np.sum(np.mean(weighted ** 2, axis=1)) + 1e-20)


def soft_limit(x, ceiling):
    """Sample by sample: untouched below the knee (1.5 dB under the ceiling), rounded off above it."""
    knee = ceiling * 10 ** (-1.5 / 20)
    over = np.abs(x) > knee
    y = x.copy()
    y[over] = np.sign(x[over]) * (knee + (ceiling - knee) * np.tanh((np.abs(x[over]) - knee) / (ceiling - knee)))
    return y, int(np.count_nonzero(over))


def master(loop, dc=None, gain=None):
    """DC removed, the same loudness for every track, peaks softly held under PEAK_DB. Pass dc and gain to
    treat other audio exactly like a given loop (the --check comparison)."""
    dc = loop.mean(axis=1, keepdims=True) if dc is None else dc
    loop = loop - dc
    gain = 10 ** ((LOUDNESS_LUFS - loudness(loop)) / 20) if gain is None else gain
    limited, touched = soft_limit(loop * gain, 10 ** (PEAK_DB / 20))
    return limited, gain, touched, dc


def make(song, check=False):
    loop = song.loop_samples
    tail = int(TAIL_SECONDS * RATE)
    audio, levels = render(song, song.events, loop + tail)
    raw = fold(audio, loop)
    final, gain, touched, dc = master(raw)
    report = dict(gain=gain, limited=touched, levels={k: 20 * np.log10(np.sqrt(np.mean(v ** 2)) * gain + 1e-12) for k, v in levels.items()})
    if check:
        # Play the music twice for real (every note of the second time round shifted one loop later), master it
        # exactly like the file, and compare: the whole second time round, and the 50 ms either side of the
        # join, where the file's end-then-start must match what the music really plays across the seam.
        shifted = [dict(ev, beat=ev["beat"] + song.total_beats) for ev in song.events]
        twice, _ = render(song, song.events + shifted, 2 * loop + tail)
        real, _, _, _ = master(twice[:, : 2 * loop], dc, gain)
        report["twice_diff"] = float(np.max(np.abs(real[:, loop:] - final)))
        k = int(0.05 * RATE)
        join = np.concatenate([final[:, -k:], final[:, :k]], axis=1)
        report["join_diff"] = float(np.max(np.abs(real[:, loop - k:loop + k] - join)))
        # the crossfade test: a 10 ms equal-power crossfade from the real continuation into the file's start
        # (what a looping player with a crossfade would do) changes the join by this much
        w = np.sin(np.linspace(0, np.pi / 2, int(0.01 * RATE))) ** 2
        cross = real[:, loop:loop + len(w)] * (1 - w) + final[:, : len(w)] * w
        report["crossfade_diff"] = float(np.max(np.abs(cross - final[:, : len(w)])))
    return final.T.astype(np.float32), report

# ================================================================================================= checks

def prediction_error(x, at, order=24, fit=4096, span=64):
    """A click detector: predict each sample from the 24 before it (linear prediction fitted on the 4096
    samples before `at`), and return the largest prediction error within `span` samples of `at`. Smooth
    music is very predictable; a click or a jump is not."""
    from scipy.linalg import solve_toeplitz
    history = x[at - fit:at] * np.hanning(fit)
    r = np.correlate(history, history, "full")[fit - 1:fit + order]
    r[0] *= 1 + 1e-9
    coefficients = solve_toeplitz(r[:order], r[1:order + 1])
    piece = x[at - span - order:at + span]
    predicted = np.convolve(piece, np.concatenate([[0], coefficients]))[: len(piece)]
    return float(np.max(np.abs(piece - predicted)[order:]))


def seam_report(song, stereo):
    """Numbers about the join (last sample -> first sample) compared with the rest of the track. The seam is
    a bar line where new notes start, so the click detector compares it with every other bar line."""
    x = stereo.T.astype(np.float64)
    joined = np.concatenate([x, x], axis=1)
    n = x.shape[1]
    step = np.abs(np.diff(joined, axis=1))
    bar = song.metre * song.beat_samples
    bar_lines = [int(round(k * bar)) for k in range(1, song.total_beats // song.metre)]
    elsewhere = [max(prediction_error(joined[c], a) for c in range(2)) for a in bar_lines]
    seam_error = max(prediction_error(joined[c], n) for c in range(2))
    return dict(first=x[:, :3].round(5).tolist(), last=x[:, -3:].round(5).tolist(),
                seam_step=float(np.max(step[:, n - 1])), step_99_9=float(np.percentile(step, 99.9)),
                step_max=float(np.max(step)), seam_error=seam_error, error_median=float(np.median(elsewhere)),
                error_max=float(np.max(elsewhere)))


def stats(stereo):
    x = stereo.astype(np.float64)
    peak = float(np.max(np.abs(x)))
    rms = float(np.sqrt(np.mean(x ** 2)))
    return dict(seconds=len(x) / RATE, peak_db=20 * np.log10(peak), rms_db=20 * np.log10(rms),
                lufs=loudness(x.T), dc=float(np.max(np.abs(x.mean(axis=0)))), finite=bool(np.all(np.isfinite(x))))

# =========================================================================================== notes summary

DURATIONS = {4: "whole", 3: "dotted half", 2: "half", 1.5: "dotted quarter", 1: "quarter", 0.75: "dotted eighth",
             0.5: "eighth", 0.25: "sixteenth"}
SHORT = {4: "w", 3: "h.", 2: "h", 1.5: "q.", 1: "q", 0.75: "e.", 0.5: "e", 0.25: "s"}


def notes_text(song):
    lines = [
        "%s - %s" % (song.name, song.title),
        "Public-domain melody; original arrangement made for Rescue Pets From the Ice (tools/make_music.py).",
        "%d/4 time, %d bpm, G major, %d bars = %.2f s, loops seamlessly back to bar 1." % (
            song.metre, song.bpm, song.total_beats // song.metre, song.total_beats * 60 / song.bpm),
        "",
        "Lengths: " + ", ".join("%s = %s (%g beat%s)" % (v, DURATIONS[k], k, "" if k == 1 else "s") for k, v in SHORT.items()) + ".",
        "Melody lines are written at the sung pitch (the sung syllables beside them are only for checking);",
        "a '+1 octave' instrument sounds an octave higher. Other lines are at sounding pitch.",
    ]
    for name, start, bars, spans, parsed in song.sections:
        first_bar = start // song.metre + 1
        lines += ["", "=" * 100, "%s  (bars %d-%d)" % (name, first_bar, first_bar + bars - 1)]
        for role, (instrument, transpose, notes) in parsed.items():
            lines.append("  %-8s %s%s" % (role, instrument, "  (+1 octave)" if transpose == 12 else ""))
        lines.append("=" * 100)
        for bar in range(bars):
            bar_start = start + bar * song.metre
            chords = " ".join("%s(%g)" % (s, n) for b, n, s in spans if bar_start <= b < bar_start + song.metre)
            lines.append("bar %2d  chords: %s" % (first_bar + bar, chords))
            for role, (instrument, transpose, notes) in parsed.items():
                in_bar = [n for n in notes if bar_start - 1e-9 <= n[0] < bar_start + song.metre - 1e-9]
                if not in_bar:
                    continue
                words, at = [], bar_start
                for beat, beats, midis, syllable in in_bar:
                    if beat - at > 1e-9:
                        words.append("rest %s" % SHORT.get(beat - at, "%gb" % (beat - at)))
                    pitch = "+".join(name_of(m) for m in midis)
                    words.append("%s %s%s" % (pitch, SHORT.get(beats, "%gb" % beats), (' "%s"' % syllable) if syllable else ""))
                    at = beat + beats
                if bar_start + song.metre - at > 1e-9:
                    words.append("rest %s" % SHORT.get(bar_start + song.metre - at, "%gb" % (bar_start + song.metre - at)))
                lines.append("        %-8s %s" % (role + ":", " | ".join(words)))
    warnings = []
    for name, start, bars, spans, parsed in song.sections:
        for role, (instrument, transpose, notes) in parsed.items():
            for beat, beats, midis, syllable in notes:
                if abs(beat - round(beat)) < 1e-9:
                    symbol = chord_at(spans, beat)[2]
                    for m in midis:
                        if not is_chord_tone(m, symbol):
                            warnings.append("  bar %d beat %g, %s %s over %s" % (beat // song.metre + 1, beat % song.metre + 1, role, name_of(m), symbol))
    lines += ["", "Notes on a beat that are not in the chord (passing notes and leaning notes, by design):"] + (warnings or ["  none"])
    return "\n".join(lines) + "\n"

# ============================================================================================== picture

def spectrogram_png(song, stereo, path, seam):
    from PIL import Image, ImageDraw, ImageFont
    width, wave_h, spec_h, map_h, seam_h, pad = 1600, 150, 380, 44, 150, 26
    height = pad + wave_h + spec_h + map_h + seam_h + 30
    image = Image.new("RGB", (width, height), (16, 18, 26))
    draw = ImageDraw.Draw(image)
    font = ImageFont.load_default()
    mono = stereo.astype(np.float64).mean(axis=1)
    n = len(mono)
    draw.text((8, 6), "%s - %s   %.1f s, %d bars, %d bpm" % (song.name, song.title, n / RATE, song.total_beats // song.metre, song.bpm), fill=(230, 230, 240), font=font)
    # waveform (min/max per column), both channels overlaid
    top = pad
    edges = np.linspace(0, n, width + 1).astype(int)
    for channel, colour in ((0, (90, 170, 255)), (1, (255, 150, 200))):
        x = stereo[:, channel]
        for c in range(width):
            piece = x[edges[c]:edges[c + 1]]
            lo, hi = float(piece.min()), float(piece.max())
            mid = top + wave_h / 2
            draw.line([(c, mid - hi * wave_h / 2), (c, mid - lo * wave_h / 2)], fill=colour)
    draw.line([(0, top + wave_h / 2), (width, top + wave_h / 2)], fill=(70, 70, 90))
    # spectrogram, log frequency 40 Hz - 16 kHz
    top += wave_h
    size = 4096
    hop = max(1, (n - size) // width)
    window = np.hanning(size)
    frames = np.lib.stride_tricks.sliding_window_view(np.pad(mono, (0, size)), size)[::hop][:width]
    mag = np.abs(np.fft.rfft(frames * window, axis=1))
    db = 20 * np.log10(mag + 1e-9)
    db -= db.max()
    freqs = np.fft.rfftfreq(size, 1 / RATE)
    rows = 40 * (16000 / 40) ** (np.arange(spec_h)[::-1] / (spec_h - 1))
    bins = np.clip(np.searchsorted(freqs, rows), 1, len(freqs) - 1)
    picture = db[:, bins].T  # spec_h x width
    level = np.clip((picture + 90) / 90, 0, 1)
    stops = np.array([[0, 0, 0], [30, 20, 90], [120, 40, 150], [225, 90, 70], [255, 210, 110], [255, 255, 255]], float)
    pos = level * (len(stops) - 1)
    i = np.clip(pos.astype(int), 0, len(stops) - 2)
    frac = (pos - i)[..., None]
    rgb = (stops[i] * (1 - frac) + stops[i + 1] * frac).astype(np.uint8)
    image.paste(Image.fromarray(rgb, "RGB"), (0, top))
    for f in (100, 250, 500, 1000, 2000, 4000, 8000):
        y = top + int((1 - np.log(f / 40) / np.log(16000 / 40)) * (spec_h - 1))
        draw.line([(0, y), (12, y)], fill=(200, 200, 200))
        draw.text((14, y - 6), "%g k" % (f / 1000) if f >= 1000 else "%d" % f, fill=(200, 200, 200), font=font)
    # section map with bar ticks
    top += spec_h
    total = song.total_beats
    palette = [(60, 110, 200), (70, 160, 120), (190, 120, 60), (150, 80, 170)]
    for k, (name, start, bars, spans, parsed) in enumerate(song.sections):
        x0 = int(start / total * width)
        x1 = int((start + bars * song.metre) / total * width)
        draw.rectangle([x0, top + 4, x1 - 1, top + map_h - 4], fill=palette[k % len(palette)])
        draw.text((x0 + 4, top + 8), name, fill=(255, 255, 255), font=font)
        for bar in range(bars):
            x = int((start + bar * song.metre) / total * width)
            draw.line([(x, top + map_h - 12), (x, top + map_h - 4)], fill=(240, 240, 240))
    # the seam: the last 25 ms then the first 25 ms, both channels
    top += map_h + 10
    span = int(0.025 * RATE)
    joined = np.concatenate([stereo[-span:], stereo[:span]])
    scale = 0.45 * seam_h / max(1e-6, float(np.max(np.abs(joined))))
    for channel, colour in ((0, (90, 170, 255)), (1, (255, 150, 200))):
        pts = [(int(j / (2 * span) * (width - 1)), top + seam_h / 2 - float(joined[j, channel]) * scale) for j in range(2 * span)]
        draw.line(pts, fill=colour, width=1)
    draw.line([(width // 2, top), (width // 2, top + seam_h)], fill=(255, 80, 80))
    draw.text((8, top + 2), "loop seam: last 25 ms | first 25 ms (red line). Step at the seam %.4f, 99.9%% of steps under %.4f" % (
        seam["seam_step"], seam["step_99_9"]), fill=(230, 230, 240), font=font)
    image.save(path, optimize=False)

# ================================================================================================== main

SONGS = {"ChristmasPlaza": plaza, "ChristmasPlot": plot, "WinterPlaza": winter_plaza, "WinterPlot": winter_plot}


def write_if_changed(path, data, binary=False):
    old = open(path, "rb").read() if os.path.exists(path) else None
    new = data if binary else data.encode("utf-8")
    if old != new:
        with open(path, "wb") as handle:
            handle.write(new)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    check = "--check" in sys.argv
    names = args or list(SONGS)
    unknown = [n for n in names if n not in SONGS]
    if unknown:
        sys.exit("Unknown track(s): %s. Known: %s" % (", ".join(unknown), ", ".join(SONGS)))
    os.makedirs(OUT, exist_ok=True)
    hashes_path = os.path.join(OUT, "sources.json")
    hashes = json.load(open(hashes_path, encoding="utf-8")) if os.path.exists(hashes_path) else {}
    for name in names:
        song = SONGS[name]()
        stereo, report = make(song, check)
        path = os.path.join(OUT, name + ".ogg")
        digest = hashlib.sha256(stereo.tobytes()).hexdigest()
        s, seam = stats(stereo), seam_report(song, stereo)
        sys.stdout.reconfigure(line_buffering=True)
        print("%s: %.2f s, %d bars, %d notes, peak %.2f dBFS, RMS %.2f dBFS, loudness %.1f (K-weighted), DC %.1e, %s" % (
            name, s["seconds"], song.total_beats // song.metre, len(song.events), s["peak_db"], s["rms_db"], s["lufs"],
            s["dc"], "finite" if s["finite"] else "NOT FINITE"))
        print("  levels: " + ", ".join("%s %.1f" % (k, v) for k, v in sorted(report["levels"].items(), key=lambda kv: -kv[1]))
              + " dB;  limiter touched %d samples (%.3f%%)" % (report["limited"], 100 * report["limited"] / stereo.size))
        print("  seam: step last->first %.5f (99.9%% of all steps < %.5f, largest %.5f); click detector at the seam %.5f"
              " (the other bar lines: median %.5f, largest %.5f)" % (seam["seam_step"], seam["step_99_9"], seam["step_max"],
                                                                     seam["seam_error"], seam["error_median"], seam["error_max"]))
        print("  first samples L/R %s, last %s" % (seam["first"], seam["last"]))
        if "twice_diff" in report:
            print("  two loops played back to back: the 2nd time round differs from the file by at most %.1e, the join"
                  " (+-50 ms) by %.1e; a 10 ms crossfade from the real continuation changes it by %.1e" % (
                      report["twice_diff"], report["join_diff"], report["crossfade_diff"]))
        write_if_changed(os.path.join(OUT, name + "_notes.txt"), notes_text(song))
        spectrogram_png(song, stereo, os.path.join(OUT, name + "_spectrogram.png"), seam)
        if hashes.get(name) == digest and os.path.exists(path):
            print("  unchanged")
            continue
        # in blocks: libsndfile's Vorbis encoder overflows the stack when handed a whole track in one write
        with soundfile.SoundFile(path, "w", RATE, 2, format="OGG", subtype="VORBIS") as handle:
            for start in range(0, len(stereo), 8192):
                handle.write(stereo[start:start + 8192])
        hashes[name] = digest
        back, rate = soundfile.read(path)
        print("  wrote %s (%.0f KB); read back: %d samples at %d Hz, peak %.2f dBFS" % (
            os.path.relpath(path), os.path.getsize(path) / 1024, len(back), rate, 20 * np.log10(np.max(np.abs(back)))))
        with open(hashes_path, "w", encoding="utf-8") as handle:
            json.dump(hashes, handle, indent=1, sort_keys=True)


if __name__ == "__main__":
    main()
