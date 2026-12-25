# Third-Party Notices

Dungeon Remnant uses the following third-party software and assets. These notices do not change the license of Dungeon Remnant's own source code or original game assets.

## Godot Engine

This game uses Godot Engine, available under the following license:

Copyright (c) 2014-present Godot Engine contributors.
Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

Godot Engine license and attribution guidance: <https://godotengine.org/license/>

Godot Engine also contains third-party components under compatible licenses. Include the `COPYRIGHT.txt` file from the matching Godot Engine release with desktop distributions. The complete notice for Godot 4.7.2 is available at <https://github.com/godotengine/godot/blob/4.7.2-stable/COPYRIGHT.txt>.

## Godot Engine Icon

`rogue-like-play/icon.svg` is the default Godot Engine icon.

Godot Engine Logo

Copyright (c) 2017 Andrea Calabró

Licensed under the Creative Commons Attribution 4.0 International license (CC BY 4.0 International): <https://creativecommons.org/licenses/by/4.0/>

Godot logo and icon usage guidance: <https://godotengine.org/press/>

## Shippori Mincho

`rogue-like-play/ui/fonts/ShipporiMincho-Bold.ttf` and `ShipporiMincho-Medium.ttf` are the Shippori Mincho typeface, used for titles, headings, the logo and the lobby's figures.

Copyright 2021 The Shippori Mincho Project Authors (https://github.com/fontdasu/ShipporiMincho)

This Font Software is licensed under the SIL Open Font License, Version 1.1. The full license text is `rogue-like-play/ui/fonts/OFL.txt`, which is distributed with the game as `SHIPPORI_MINCHO_OFL.txt`.

## BIZ UDPGothic

`rogue-like-play/art/third_party/biz_udp_gothic/BIZUDPGothic-Regular.ttf` and `BIZUDPGothic-Bold.ttf` are the BIZ UDPGothic typeface (unmodified), used for body text, buttons and figures. Obtained from <https://github.com/google/fonts/tree/main/ofl/bizudpgothic>.

Copyright 2022 The BIZ UDGothic Project Authors (https://github.com/googlefonts/morisawa-biz-ud-gothic)

This Font Software is licensed under the SIL Open Font License, Version 1.1. The full license text is `rogue-like-play/art/third_party/biz_udp_gothic/OFL.txt`, which is distributed with the game as `BIZ_UDPGOTHIC_OFL.txt`.

## Sound effects

The sound effects below are third-party recordings. Each original is kept unmodified in `rogue-like-play/audio/third_party/<pack>/source/`; the game plays copies that `rogue-like-play/tools/build_sound_effects.py` level-matches, peak-limits and encodes as Ogg Vorbis (one-shot effects also have their leading silence trimmed). Each folder's `SOURCE.txt` records the download and the files used. The remaining effects are the game's own: recordings in `rogue-like-play/audio/made/` and synthesized sounds.

### RPG sound pack

RPG sound pack by artisticdude: <https://opengameart.org/content/rpg-sound-pack>

Used: `battle/swing.wav` (sword swing) and `interface/interface6.wav` (confirm), in `rogue-like-play/audio/third_party/artisticdude_rpg_sound_pack/`.

License: Creative Commons Zero 1.0 Universal (CC0 1.0): <https://creativecommons.org/publicdomain/zero/1.0/>

### 80 CC0 RPG SFX

80 CC0 RPG SFX by rubberduck: <https://opengameart.org/content/80-cc0-rpg-sfx>

Used: `blade_03.ogg` (spear thrust), `spell_01.ogg` (spell), `creature_misc_01.ogg` (enemy defeated), `item_gem_01.ogg` (pickup) and `creature_roar_03.ogg` (boss appears), in `rogue-like-play/audio/third_party/rubberduck_80_cc0_rpg_sfx/`.

License: Creative Commons Zero 1.0 Universal (CC0 1.0): <https://creativecommons.org/publicdomain/zero/1.0/>

### Impact Sounds

Impact Sounds by Kenney (www.kenney.nl): <https://kenney.nl/assets/impact-sounds>

Used: `impactPlate_heavy_000.ogg` (hammer) and `footstep_carpet_000.ogg` (footstep), in `rogue-like-play/audio/third_party/kenney_impact_sounds/`.

License: Creative Commons Zero 1.0 Universal (CC0 1.0): <https://creativecommons.org/publicdomain/zero/1.0/>

### Music Jingles

Music Jingles by Kenney (www.kenney.nl): <https://kenney.nl/assets/music-jingles>

Used: `jingles_PIZZI06.ogg` (area arrival), `jingles_HIT15.ogg` (boss warning) and `jingles_NES05.ogg` (defeat), in `rogue-like-play/audio/third_party/kenney_music_jingles/`.

License: Creative Commons Zero 1.0 Universal (CC0 1.0): <https://creativecommons.org/publicdomain/zero/1.0/>

### Interface Sounds

Interface Sounds by Kenney (www.kenney.nl): <https://opengameart.org/content/interface-sounds>

Used: `select_003.ogg` (focus moving), `back_002.ogg` (going back), `error_004.ogg` (refusal) and `open_002.ogg` (a page opening), in `rogue-like-play/audio/third_party/kenney_interface_sounds/`.

License: Creative Commons Zero 1.0 Universal (CC0 1.0): <https://creativecommons.org/publicdomain/zero/1.0/>

## Music

### Medieval: Exploration

Medieval: Exploration by RandomMind: <https://opengameart.org/content/medieval-exploration>

Used as the base's music, in `rogue-like-play/audio/third_party/randommind_medieval_exploration/`.

License: Creative Commons Zero 1.0 Universal (CC0 1.0): <https://creativecommons.org/publicdomain/zero/1.0/>

### Battle Theme A

Battle Theme A by cynicmusic: <https://opengameart.org/content/battle-theme-a>

Used as the field and arena music, in `rogue-like-play/audio/third_party/cynicmusic_battle_theme_a/`.

License: Creative Commons Zero 1.0 Universal (CC0 1.0): <https://creativecommons.org/publicdomain/zero/1.0/>

### Epic Boss Battle

Epic Boss Battle [Seamlessly Looping] by Juhani Junkala (SubspaceAudio): <https://opengameart.org/content/boss-battle-music>

Used as the boss music, in `rogue-like-play/audio/third_party/juhani_junkala_epic_boss_battle/`.

License: Creative Commons Zero 1.0 Universal (CC0 1.0): <https://creativecommons.org/publicdomain/zero/1.0/>
