# 現状監査: 実行・テスト・書き出し・補助スクリプト

- 対象: commit `bd90aca` のGit管理下ファイル。監査日 2026-12-24。
- 載せたのは、Scriptの冒頭コメント・引数の定義・設定ファイルに書かれている手順だけ。`docs/`、`README.md`、`CLAUDE.md`、`AGENTS.md` は根拠にしていない。
- コマンドはすべて `rogue-like-play/`（`project.godot` のある場所）で実行する。`godot` は、PATHにあるGodotの実行ファイルを指す。
- 「監査での結果」は、リポジトリ外の複製で実行した結果（Godot 4.7.2 stable、Windows）。「未実行」は、実行していないもの。

## 1. 必要なもの

| 必要なもの | 根拠 |
| --- | --- |
| Godot 4.7 | `project.godot` の `config/features` |
| Python 3 | `tools/*.py`。バージョンの指定はない |
| numpy、Pillow | `tools/*.py` のimport。`build_music.py`、`build_sound_effects.py`、`run_tests.py` では使わない。`requirements.txt` などの一覧はない |
| ffmpeg（PATH上） | `tools/` の音のスクリプト6本（`build_battle_sounds`、`build_gate_sounds`、`build_result_sounds`、`build_start_sounds`、`build_music`、`build_sound_effects`）と、動画の撮影 |

## 2. 起動

起動するSceneは `res://game/main.tscn`（`project.godot` の `run/main_scene`）。次の2つは、Scriptの冒頭コメントで、エディターのF6による単独起動が案内されている。

| Scene | 内容 | 根拠 |
| --- | --- | --- |
| `game/expedition/run_director.tscn` | ランだけ | `game/expedition/run_director.gd` |
| `world/areas/sandbox.tscn` | 戦闘だけ | `world/areas/sandbox.gd` |

## 3. import

```powershell
godot --headless --path . --editor --import --quit
```

根拠: `tools/bake_foe_frames.gd` の冒頭。監査での結果: 終了コード0、エラーなし。

## 4. テスト

### まとめて実行（`tools/run_tests.py`）

```powershell
python tools/run_tests.py
```

```powershell
python tools/run_tests.py hub run_cycle ui_theme
```

```powershell
python tools/run_tests.py --skip run_cycle
```

| 引数 | 内容 |
| --- | --- |
| `suites` | スイート名。`test_` は付けても付けなくてもよい。省略するとすべて実行する |
| `--skip` | 除くスイート |
| `--godot` | Godotのパス。省略すると、環境変数 `GODOT`、PATHの `godot` の順に探す |
| `--jobs` | 同時に動かす数。既定は、CPU数の半分（1〜4の範囲） |
| `--timeout` | 1スイートを打ち切るまでの秒数。既定は180 |

- 各スイートは `--headless --language ja` で動き、ログは `.godot/test-logs/<名前>.log` に出る。
- 終了コードが0でも、ログにスクリプトエラーがあれば失敗になる。
- 監査での結果: 26スイートすべて成功、142秒。

### 1つだけ実行

コメントに手順があるのは `tests/test_first_lessons.gd` だけ。

```powershell
godot --headless --path . --log-file .godot/first-lessons-tests.log --script res://tests/test_first_lessons.gd
```

`tests/test_restart.gd` は、引数なしで実行すると、自分自身を `-- write|read res://.godot/restart-test-<name>.json` 付きの子プロセスとして2回起動する。

### スイートの一覧（`tests/test_<名前>.gd`）

`battle_staging`、`boons`、`boss_fight`、`character_rig`、`combat_area`、`difficulty_steps`、`enemy_director`、`fight_stage`、`first_lessons`、`foe_brain`、`game_audio`、`gamepad_input`、`hero_motor`、`hit_query`、`hub`、`meta_progress`、`restart`、`route_map`、`run_cycle`、`run_flow`、`save_folder_move`、`start_flow`、`translation`、`ui_layout`、`ui_motion`、`ui_theme`

## 5. 画面の撮影（描画できる環境が必要。すべて未実行）

### 静止画と計測

次の形で実行する。`<ログ>` と `<Script>` は表のとおり。

```powershell
godot --path . --rendering-method gl_compatibility --log-file .godot/<ログ>.log --script res://tests/<Script>.gd
```

| Script | ログ | 備考 |
| --- | --- | --- |
| `capture_codex` | `codex-capture` | |
| `capture_combat` | `combat-capture` | |
| `capture_help` | `help-capture` | |
| `capture_hub` | `hub-capture` | |
| `capture_result` | `result-capture` | |
| `capture_route` | `route-capture` | |
| `capture_route_motion` | `route-motion` | |
| `capture_settings` | `settings-capture` | |
| `capture_sortie` | `sortie-capture` | |
| `capture_stage` | `stage-capture` | `.godot/stage_scenes.png` を書き出す |
| `capture_stage_perf` | `stage-perf` | フレーム時間を `.godot/stage-perf.txt` に書き出す |
| `capture_start` | `start-capture` | |
| `capture_status` | `status-capture` | |
| `capture_upgrade` | `upgrade-capture` | |
| `capture_vfx` | `vfx-capture` | `.godot/vfx_sheet.png` を書き出す |

次の4本は、コメントのコマンドに `--rendering-method` の指定がない。

```powershell
godot --path . --log-file .godot/<ログ>.log --script res://tests/<Script>.gd
```

| Script | ログ | 備考 |
| --- | --- | --- |
| `capture_action_sandbox` | `action-capture` | |
| `capture_boss` | `boss-capture` | |
| `capture_crowd_perf` | `crowd-perf` | 末尾に `-- --long` を付けると、敵200体の戦闘だけを9秒間測る |
| `capture_run_flow` | `run-capture` | |

### 音を含む動画

`<名前>` は `combat`、`end`、`route`、`start`。次の2つのコマンドを順に実行する。`start` だけ、コメントには `-crf 21` と書かれている。

```powershell
godot --path . --rendering-method gl_compatibility --resolution 1280x720 --fixed-fps 60 --write-movie .godot/<名前>_movie.avi --script res://tests/capture_<名前>_movie.gd
```

```powershell
ffmpeg -y -i .godot/<名前>_movie.avi -c:v libx264 -pix_fmt yuv420p -crf 20 -c:a aac .godot/<名前>_movie.mp4
```

### 撮影した画像の比較（未実行）

基準は `.godot/ui-baseline/`、基準との差分を示す画像は `.godot/ui-diff/` に置かれる。

```powershell
python tools/compare_captures.py save
```

```powershell
python tools/compare_captures.py save "boss_*"
```

```powershell
python tools/compare_captures.py
```

`save` に名前を付けないと、`hub_*` と `status_*` だけを基準にする。

## 6. Lint・整形・CI

Lintと整形の設定もScriptもない。`.editorconfig` があるだけで、CIの設定、`Makefile`、`package.json` もない。

## 7. エクスポート

エクスポートするScriptも、コマンドを書いたコメントもない。あるのは `export_presets.cfg` のプリセット `Windows Desktop`（出力先 `build/windows/DungeonRemnant.exe`）だけ。

監査では設定を確かめるために、複製で `--export-pack "Windows Desktop"` を実行し、終了コード0でpck（約152 MB）ができた。これは監査で組み立てたコマンドで、リポジトリに書かれた手順ではない。exeの書き出しと起動は未実行。

## 8. 補助スクリプト（GDScript）

| コマンド | 内容 | 監査での結果 |
| --- | --- | --- |
| `godot --headless --path . --script res://tools/build_theme.gd` | トークンから `ui/theme/dungeon_theme.tres` の色と文字サイズを書き出す | 未実行 |
| `godot --headless --path . --script res://tools/build_theme.gd -- --check` | 書き出さずに食い違いだけを調べる | 食い違い0件 |
| `godot --headless --path . --script res://tools/text_catalog.gd` | 翻訳表 `locale/text.csv` を作り直す | 899行、英訳なし0行。管理下のファイルと同じ |
| `godot --headless --path . --script res://tools/build_character_rig.gd -- res://art/characters/mio_rig/front_rig.json` | リグの定義（JSON）からSceneを作る | 成功。主人公の正面と `wisp` で試し、管理下のSceneとの差は `unique_id` だけ |
| `godot --path . --script res://tools/bake_foe_frames.gd [-- id ...]` | 群れの敵の連番画像をベイクする。描画できる環境が必要で、実行後にimportする | 未実行 |

## 9. 補助スクリプト（Python、素材の生成）

どれも `python tools/<名前>.py [引数]` で実行し、管理下の素材を上書きする。`--measure` を付けたときは、測った値を表示するだけで書き込まない。

「監査での結果」の意味は次のとおり。

- 一致: 成功し、作られたファイルが管理下のものと同じ。
- 差分あり: 成功したが、管理下のものと違うファイルができた。
- 新規あり: 成功したが、管理下にないファイルもできた。
- 失敗: エラーで止まった。

### 絵

| 名前 | 引数 | 作るもの | 監査での結果 |
| --- | --- | --- | --- |
| `build_battle_art` | `[--measure]` | 戦場の物、床の落とし物、強化のカードなど | 一致 |
| `build_codex_portraits` | `[visual id ...]` | 図鑑の立ち絵 | 一致 |
| `build_gauges` | `[名前 ...] [--measure]` | HPゲージの枠 | 一致 |
| `build_grimoire_art` | `[紙の版] [革の版]` | 紙と革の質感 | 新規あり（`leather.png`） |
| `build_hud_art` | なし | HUDの部品 | **失敗**（`unknowns.md` の5） |
| `build_lobby_hero` | なし | ロビーの主人公 | 一致 |
| `build_painted_effects` | なし | 静止画のエフェクト | 差分あり（2枚） |
| `build_painted_objects` | なし | アイテムのアイコン、ボスの床の通路、たいまつ | 新規あり（`art/tiles/painted/` に8枚） |
| `build_painted_terrain` | `<テーマ ...\|trees>`（必須） | 地形のアトラス | 一致（8種類） |
| `build_result_art` | なし | 結果画面の背景 | 一致 |
| `build_rig_parts` | `[キャラクター] [向き ...]` | リグの部品 | 差分あり（主人公の4方向。217秒） |
| `build_route_gates` | `[名前 ...] [--measure]` | 進路の門と広間 | 一致 |
| `build_route_roads` | `[章 ...]` | 結果画面の道 | 一致 |
| `build_route_stages` | `[名前 ...] [--measure]` | 章の台座と物 | 一致 |
| `build_slab_texture` | `[a\|b] [コントラスト]` | 石板の質感 | 一致 |
| `build_speech_bubble` | なし | ロビーの吹き出し | 一致 |
| `build_start_art` | `[--measure]` | ロゴ、石柱、紋章、章の窓枠など | 一致 |
| `build_stat_icons` | `[行]` | 図鑑の数値のアイコン | 新規あり（`stat_*.png` 3枚） |
| `build_ui_frames` | なし | Themeの枠とボタン | 差分あり（`button_gold` 系3枚） |
| `build_vfx_art` | `[--measure]` | 攻撃のエフェクトの素材 | 一致 |
| `build_weapon_art` | なし | 武器の絵 | 一致 |
| `cut_card_art` | `[--scenes]` | 拠点のカードの絵 | `--scenes` は一致。引数なしは新規あり（4枚） |
| `generate_vital_bars` | なし | HPとEXPのバー | 差分あり（`vital_mana_trail.png`） |
| `process_emblems` | なし | 強化と能力の紋章 | 一致 |
| `write_enemy_rigs` | `[id ...]` | 敵のリグの定義（JSON） | 一致 |

`tools/image_boards.py` は共通モジュールで、単独では実行しない。

### 音

| 名前 | 作るもの | 監査での結果 |
| --- | --- | --- |
| `build_battle_sounds` | 戦闘の見せ場の音 | 差分あり（5個） |
| `build_gate_sounds` | 進路の門の音 | 差分あり（6個） |
| `build_result_sounds` | ランの終わりの音 | 差分あり（5個） |
| `build_start_sounds` | 起動から出撃までの音 | 差分あり（5個） |
| `build_music` | BGM | 差分あり（3個） |
| `build_sound_effects` | 録音をもとにした効果音 | **失敗**（`unknowns.md` の5） |

音の差分が聞いて分かるものかどうかは確かめていない。
