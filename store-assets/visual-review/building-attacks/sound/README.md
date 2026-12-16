# The building attacks' sounds: preview

Made by `python tools/attack_sound_preview.py` from the game's own `.ogg` files and numbers (AttackConfig, AudioConfig.Swing). Every file plays at its game level, so the files compare. The WAVs stay out of Git.

| File | What | Loudest 400 ms (LUFS) | Energy at 3-6 kHz | Sounds let through / asked | The attacks under the taps |
| --- | --- | --- | --- | --- | --- |
| `1_each_building` | each building alone, tier 3: 0.3 s IcePickPost; 2.5 s HeatLamp; 4.7 s ChiselMill; 6.9 s IceDrill; 9.1 s WreckingCrane; 11.3 s FlamethrowerTurret; 13.5 s LavaPump; 15.7 s SunMirrorTower | -38.1 | 0.06% | 19 / 20 (impacts held: 1; most at once: 3) | - |
| `2_all_eight_tier3` | all eight at tier 3 (25 copies each), alone | -35.2 | 0.07% | 110 / 198 (impacts held: 32; most at once: 3) | - |
| `3_all_eight_dark_towers` | all eight at tier 5 (100 copies each), alone | -33.0 | 0.03% | 122 / 250 (impacts held: 49; most at once: 3) | - |
| `4_taps_only` | your taps alone (Axe tier 9, 10 a second, the streak) | -18.4 | 0.16% | - | - |
| `5_taps_and_tier3` | your taps (Axe tier 9, 10 a second, the streak) with 2_all_eight_tier3 under them | -18.3 | 0.16% | 110 / 198 (impacts held: 32; most at once: 3) | -22.8 dB |
| `6_taps_and_dark_towers` | your taps (Axe tier 9, 10 a second, the streak) with 3_all_eight_dark_towers under them | -18.4 | 0.15% | 122 / 250 (impacts held: 49; most at once: 3) | -20.6 dB |

"The attacks under the taps": the attacks' own loudest 400 ms in that scene against the taps' alone (negative: quieter). Each file also has a `_phone` version (nothing under about 200 Hz).
