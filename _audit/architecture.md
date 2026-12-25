# 現状監査: アーキテクチャ

- 対象: commit `bd90aca`（2026-12-16）のGit管理下ファイル。監査日 2026-12-24。
- 根拠: `rogue-like-play/` のコード・Scene・Resource・設定ファイルと、リポジトリ外に作った複製での実行結果。`docs/`、`README.md`、`CLAUDE.md`、`AGENTS.md` は根拠にしていない。
- パスは、断りがない限り `rogue-like-play/`（`project.godot` のある場所）からの相対パスとする。
- 役割の説明には、各ファイル先頭のコード内コメントも使った。コメントと実際の参照が食い違うものは `unknowns.md` に分けた。

## 1. project.godot の設定

| 項目 | 値 |
| --- | --- |
| `config_version` / `config/features` | `5` / `"4.7", "Forward Plus"` |
| 確認に使ったGodot | 4.7.2 stable（リポジトリ内に、パッチ版まで固定する設定はない） |
| `config/name` | `Dungeon Remnant`（`name_localized` の `ja` は「残響の迷宮」） |
| `run/main_scene` | `res://game/main.tscn` |
| ユーザーデータ | `use_custom_user_dir=true`、`custom_user_dir_name="DungeonRemnant"` |
| レンダラー | `rendering_method` の指定なし（featuresは Forward Plus）。Windowsのドライバーは `d3d12` |
| 背景色 | `default_clear_color` と `boot_splash/bg_color` がともに `Color(0.008, 0.012, 0.02, 1)`。`boot_splash/show_image=false` |
| 解像度 | 1600×900、`stretch/mode="canvas_items"`（`stretch/aspect` の指定なし） |
| Theme | `gui/theme/custom` = `res://ui/theme/dungeon_theme.tres` |
| 翻訳 | `res://locale/text.en.translation`、`locale/fallback="ja"` |
| 物理 | `3d/physics_engine="Jolt Physics"`。2Dの物理設定は記載なし |
| Autoload | なし（`[autoload]` の節がない） |
| Editorプラグイン | なし（`[editor_plugins]` の節がない） |

### Input Map

| アクション | キーボード・マウス | ゲームパッド | deadzone |
| --- | --- | --- | --- |
| `move_left` / `right` / `up` / `down` | A / D / W / S、矢印キー | 左スティック、十字キー | 0.2 |
| `aim_left` / `right` / `up` / `down` | なし（マウス位置で狙う） | 右スティック | 0.2 |
| `strike` | 左クリック | X、RT | 0.5 |
| `dash` | Space | A、RB | 0.2 |
| `skill_1` / `skill_2` | Q / E | Y / B | 0.2 |
| `special` | R | LB | 0.2 |
| `pause` | Esc | Start | 0.2 |

- `game/main.gd` の `_enter_tree()` が、`ui_accept`・`ui_cancel`・`ui_up/down/left/right` にゲームパッドのA・B・十字キーを実行時に追加する。
- 画面ごとの操作（Tab、Q/E、R、C、X、1〜4、LB/RB など）はInput Mapに登録せず、各画面のScriptがキーコードやゲームパッドのボタンを直接判定している。

### 物理レイヤー

`project.godot` に `[layer_names]` はなく、ビット値を `actors/hero/hero.gd` の定数で決めている。

| 定数 | 値 | 使う側 | mask |
| --- | --- | --- | --- |
| `WALLS` | 1 | `world/areas/area_ground.gd` の壁 | 0 |
| `HEROES` | 2 | `Hero`（ダッシュ中はlayerが0） | `WALLS \| FOES`（ダッシュ中は `WALLS`） |
| `FOES` | 4 | `Foe`（倒れると layer・mask とも0） | `WALLS \| FOES \| HEROES` |

攻撃の命中判定は物理レイヤーを使わず、`combat/action/hit_query.gd` が位置と半径から計算する。

### 描画の重なり（CanvasLayer.layer）

| layer | 使う側 |
| --- | --- |
| 4 | 戦場の闇（`battle_area.gd`）、必殺技の閃光（`combat_area.gd`）、練習場の説明（`practice_room.gd`） |
| 5 | `ActionHud` |
| 6 | `BossIntro`、`BossOutro`、`SpecialCutIn` |
| 9 | `DungeonMenu`、`EventView`、`RouteMapView` |
| 10 | `ability_choice.tscn` |
| 11 | `ChoicePrompt`、`RunEndView` |
| 20 | 拠点と設定の終了確認、`RouteMapView` の暗転の幕 |
| 30 | `RunDirector` の暗転 |
| 50 | `EndingView` |
| 60 | `SceneTransition` |

### 音声バス（`default_bus_layout.tres`）

`Effects`・`Ambience`・`Music` は `Master` へ出力する。`Music` には `AudioEffectLowPassFilter`（20500 Hz）があり、`GameMusic` がメニューや選択の間にこのフィルターを絞る。

### 書き出し設定（`export_presets.cfg`）

プリセットは `Windows Desktop`（x86_64）の1つで、`export_filter="all_resources"`、`include_filter="ui/fonts/*.txt"`、`exclude_filter=""`、`embed_pck=false` を指定し、バージョンを `0.1.0.0`、出力先を `build/windows/DungeonRemnant.exe` としている。複製で書き出したpckには `tests/` と `tools/` のGDScriptも入っていた。

## 2. ディレクトリ構成

| 場所 | 役割 | gd / tscn / tres / shader / py |
| --- | --- | --- |
| `actors/` | 主人公（`hero/`）、敵（`foes/`）、カットアウトリグ（`rig/`） | 17 / 2 / 0 / 0 / 0 |
| `combat/` | 攻撃データ・命中・ダメージ・状態異常・弾（`action/`）、エフェクト（`vfx/`、直下） | 20 / 0 / 0 / 7 / 0 |
| `world/areas/` | 戦場の進行、地形、敵の出現、練習場、試験場 | 13 / 1 / 0 / 5 / 0 |
| `game/` | 起動点（`main`）、拠点（`hub/`）、ランの進行（`expedition/`）、保存と設定（`save/`） | 13 / 3 / 0 / 0 / 0 |
| `progression/` | ラン中の強化（`build/`）、永続育成（`meta/`）、経験値 | 9 / 0 / 0 / 0 / 0 |
| `ui/` | 拠点とラン中の画面、HUD、Theme | 64 / 1 / 3 / 23 / 0 |
| `audio/` | 効果音・BGM・環境音の再生と音源 | 3 / 0 / 0 / 0 / 0 |
| `data/` | 調整値と内容の定義 | 1 / 0 / 206 / 0 / 0 |
| `art/` | 画像とリグのScene。`source/` は `.gdignore` でimport対象外（`effects/vfx/source/` と `ui/result/source/` には `.gdignore` がなく、importされる） | 0 / 31 / 0 / 0 / 0 |
| `locale/` | `text.csv` と、そのimport結果 `text.en.translation` | 0 |
| `tests/` | `test_*.gd` 26本、`capture_*.gd` 23本 | 49 / 0 / 0 / 0 / 0 |
| `tools/` | 素材の生成、Theme・翻訳表の生成、テスト実行 | 4 / 0 / 0 / 0 / 34 |
| `build/windows/` | 書き出し先（管理下は `.gitkeep` のみ） | 0 |

直下には `project.godot`、`default_bus_layout.tres`、`export_presets.cfg`、`icon.svg` がある。shaderの数は `.gdshader` と `.gdshaderinc` の合計。

## 3. 起動からの依存関係

```text
game/main.tscn (main.gd)
├─ game/hub/hub.tscn (hub.gd)
│   ├─ HubHall / HubOpening / HubLobby
│   └─ HubSortie / MetaUpgradePage / HubStatus / HubCodex / HubSettings
│       └─ HelpView、FightStage → StageArea（SubViewport内の戦場）
├─ SceneTransition、GameMusic、EndingView（プロローグと結末で共用）
├─ PracticeRoom（BattleAreaを継承）
└─ game/expedition/run_director.tscn (run_director.gd)
    ├─ RunState → BuildState、RunProgression、RouteMap
    ├─ RouteMapView → RouteGates → RouteGateView、RouteTablet、RouteStage
    ├─ EventView、ability_choice.tscn、DungeonMenu、RunEndView
    └─ BattleArea（CombatAreaを継承）
        ├─ AreaGround、GemField、SparkField、DamagePopups、HitStop
        ├─ EnemyDirector（フィールド）または WaveRunner（アリーナ・ボス）
        ├─ Hero（HeroMotor、HeroView）、Foe（FoeBrain、FoeView）
        └─ ActionHud、BossIntro、BossOutro、FirstLessons
```

- 画面遷移にSceneの切り替えは使わず、`Main` が子ノードを追加・削除する。`reload_current_scene()` は、`run_director.tscn` や `sandbox.tscn` を単独で起動したときのやり直しだけで使う。
- `MetaProgress` と `MetaStore` は `Main` が持つ。`Hub` はsignalで変更を依頼し、`Main` が保存してから `Hub.refresh()` を呼ぶ。保存に失敗すると元の値へ戻す。
- ランの結果は `RunDirector.finished` で `Main` へ渡り、`Main` が `MetaProgress.record_run()` を呼んだ後に保存する。

### Scene（38個）

| Scene | 役割 | 使う側 |
| --- | --- | --- |
| `game/main.tscn` | 起動点 | `project.godot` |
| `game/hub/hub.tscn` | 拠点 | `main.tscn`、`main.gd`（言語変更時に作り直す） |
| `game/expedition/run_director.tscn` | 1回のラン | `main.gd` |
| `ui/ability_choice.tscn` | 強化カードの選択 | `run_director.gd`、`battle_area.gd` |
| `actors/hero/hero.tscn`、`actors/foes/foe.tscn` | 主人公と敵の本体 | `combat_area.gd` |
| `world/areas/sandbox.tscn` | 戦闘の試験場 | テストと撮影だけ（4.2） |
| `art/characters/mio_rig/mio_rig.tscn` | 主人公のリグ。向き別の5 Sceneをまとめる | `hero_view.gd` など |
| `art/enemies/rig/*_rig.tscn`（25個） | 敵のリグ | `EnemySprites.rig_path()` で動的に読む |

### Resource（`data/` の206個とそれ以外）

| 場所 | 数 | Script | 読む側 |
| --- | --- | --- | --- |
| `data/chapters/` | 4 | `ChapterData` | `Chapters.ALL` |
| `data/steps/` | 8 | `DifficultyStep` | `DifficultySteps.ALL` |
| `data/areas/` | 25 | `AreaData` | 各章のResourceが参照する。`FoeCatalog` も、このフォルダーを走査して読む |
| `data/spawns/` | 9 | `SpawnTable` | 各フィールド。`trial_field.tres` は練習場と試験場 |
| `data/foes/` | 33 | `FoeData` | `FoeCatalog.FOES`、エリア、出現表、章の `kin` |
| `data/attacks/` | 49 | `AttackData` | 敵、武器、スキル、必殺技 |
| `data/boons/` | 32 | `BoonData` | `RunState.BOONS` |
| `data/meta/` | 32 | `MetaUpgrade` | `MetaProgress.UPGRADES` |
| `data/skills/`、`specials/`、`movesets/` | 6、3、3 | `SkillData`、`SpecialData`、`Moveset` | `MetaProgress` の定数 |
| `data/hero/mio.tres`、`data/progression/action_levels.tres` | 1、1 | `HeroTuning`、`LevelSettings` | `RunState` など |
| `ui/theme/dungeon_theme.tres` | 1 | `Theme` | `project.godot` |
| `ui/theme/theme_tokens.tres`、`theme_bindings.tres` | 2 | `ThemeTokens`、`ThemeBindings` | `ThemeBuild`、`ThemeMood`、`tools/build_theme.gd` |

### 主なScript

| 場所 | 役割 |
| --- | --- |
| `actors/hero/hero_motor.gd` | 移動・連撃・溜め・ダッシュ・スキル・必殺技のルール（ノードに依存しない） |
| `actors/hero/hero.gd`、`hero_view.gd`、`hero_input.gd` | 入力と物理移動、見た目、1フレーム分の入力 |
| `actors/foes/foe.gd`、`foe_brain.gd`、`foe_view.gd` | 敵の本体、行動の選択、見た目 |
| `actors/foes/foe_catalog.gd`、`enemy_sprites.gd`、`foe_frames.gd` | 敵の一覧、絵とリグの検索、連番画像の読み込み |
| `actors/rig/` | `CharacterRig`、向きの切り替え、武器の持ち替え |
| `combat/action/` | `AttackData`、`HitQuery`、`Combatant`、`Projectile`、`Status`、`Telegraph`、`HitStop` など |
| `combat/vfx/vfx.gd`、`combat/strike_effect.gd` | シェーダーで動かすエフェクト、静止画のエフェクト |
| `world/areas/combat_area.gd` → `battle_area.gd` | 戦闘の土台 → ランの戦場（目標、レベルアップ、ボス、メニュー） |
| `game/expedition/run_state.gd`、`route_map.gd` | ランの状態、分岐マップの生成 |
| `game/save/` | `MetaStore`（`user://progress.json`）、`MetaCodec`（形式5。1〜4から移行）、`GameSettings`（`user://settings.cfg`）、`SaveFolderMove`（旧フォルダーからの引き継ぎ） |
| `progression/build/build_state.gd` | 強化の候補、段階、効果（`StatBoon`・`AttackBoon`・`TriggerBoon`） |
| `ui/ui_motion.gd`、`hub_ui.gd`、`key_guide.gd` | 画面共通の動き、部品、操作ガイド |

### シェーダー（34個と `.gdshaderinc` 1個）

| ファイル | 使う側 |
| --- | --- |
| `combat/action/telegraph.gdshader` | `telegraph.gd` |
| `combat/vfx/vfx_{slash,lance,burst,ring,bolt,flame}.gdshader` | `vfx.gd` |
| `world/areas/area_{floor,lit,air}.gdshader` | `area_ground.gd`（floorとlitは `area_light.gdshaderinc` を読む） |
| `world/areas/area_veil.gdshader` | `battle_area.gd` |
| `ui/hall/hub_hall.gdshader`、`logo.gdshader` | `hub_hall.gd`、`hub_opening.gd` |
| `ui/vista/vista.gdshader`、`vista_view.gdshader`、`departure.gdshader` | 前の2つは `hub_sortie.gd`、最後は `scene_transition.gd` |
| `ui/star_chart/star_sky.gdshader` | `meta_upgrade_page.gd`、`hub_status.gd`、`help_view.gd` |
| `ui/grimoire/grimoire_plate.gdshader`、`flat_shape.gdshader` | `hub_codex.gd` |
| `ui/stage/stage_window.gdshader` | `fight_stage.gd` |
| `ui/route_map/route_hall.gdshader`、`route_tablet.gdshader` | `route_gates.gd`、`route_tablet.gd` |
| `ui/route_map/route_gate_{bars,figure,inside,mist,stone}.gdshader` | `route_gate_view.gd`（stoneは `route_gates.gd` も） |
| `ui/route_map/route_fire.gdshader` | `route_gate_view.gd`、`area_ground.gd` |
| `ui/route_map/route_curtain.gdshader` | `route_map_view.gd`、`scene_transition.gd` |
| `ui/route_map/result_{scene,foe}.gdshader` | `run_end_view.gd` |
| `ui/ornaments/{glow,ring,rail}.gdshader` | `ornament.gd` だけ（本体からは未接続。4.2） |

## 4. 機能の一覧

### 4.1 動いている機能

`game/main.tscn` から参照と呼び出しをたどれる機能を載せた。複製で実行した `tests/test_*.gd`（26スイート）はすべて成功したが、機能ごとに対応するテストがあるかどうかは確かめていない。

テストはHeadlessで実行したため、見た目・音・フレーム時間は確認していない。

| 分類 | 機能 |
| --- | --- |
| 起動と拠点 | 起動演出（キーで飛ばせる）、ロビー、出撃、強化、ステータス、図鑑、設定、終了の確認 |
| 出撃 | 4章（`unlocked_by` により順番に解放）、8段階の難易度（最終章の踏破で開く）、初回のプロローグ |
| 進路 | シード付きの分岐マップ、門による選択、石板でのエリア情報の閲覧、進む前の確認 |
| エリア | フィールド8（生存4、撃破数4）、アリーナ8、ボス4、イベント5（行商人・血の祭壇・呪いの石碑・記憶の書架・浄めの泉） |
| 戦闘 | 移動、連撃、溜め攻撃、ダッシュ（無敵・直前回避と反撃）、スキル2枠、必殺技のゲージ、状態異常（感電・燃焼）、予兆、弾、ヒットストップ |
| 装備 | 武器3（剣・槍・大槌）、スキル6、必殺技3 |
| 敵 | 33種（見た目は22種）。うちボス4、精鋭5。ボスの登場・第2段階・手下の呼び出し・討伐の演出 |
| ラン中の成長 | 経験値、強化32種、引き直し、精鋭を倒したときの加護、呪い3種（脆さ・鈍足・渇き） |
| 永続育成 | 残響を通貨にした強化32種のツリー |
| ランの終わり | 踏破・敗北・中断の結果画面、敗北と中断からの再挑戦、最終章の初踏破後の結末とスタッフロール |
| 学習 | 初回ランの操作案内、ヘルプ（7つの話題）、動きの実演、練習場 |
| 設定 | 音量4種、画面の揺れ、ウィンドウ・全画面、操作案内の表示、日本語・英語 |
| 保存 | 検証付きの書き込み、`.bak`、読めない保存データの退避と保存停止、旧形式からの移行、旧フォルダーからの引き継ぎ |
| 音 | 効果音45種（うち8種は録音がなく、実行時に合成）、BGM 3曲、合成した環境音 |

### 4.2 未接続・試験用（4.1に含めない）

コメントアウトされたコードと、`TODO`・`FIXME`・`WIP` の印は、検索では見つからなかった。

| 対象 | 状態 |
| --- | --- |
| `world/areas/sandbox.tscn`、`sandbox.gd` | 本体からの参照がない。`tests/` の4ファイルが使う。コメントはF6での単独起動を案内している |
| `ui/category_tabs.gd`、`ui/tab_underline.gd` | `CategoryTabs` を作るコードがない。`TabUnderline` を使うのは `CategoryTabs` だけ |
| `ui/hint_mark.gd` | `HintMark.make()` を呼ぶコードがない |
| `ui/ornaments/`（Scriptとシェーダー3つ） | `Ornament` を作るコードがない |
| `ui/theme/theme_mood.gd` | `hub.gd` が画面ごとに問い合わせるが、読み込み先の `ui/theme/moods/` が存在しないため、常に元のThemeが使われる |
| `WaveRunner.spawned` | 発火するが、受け取る側がない |
| `SceneTransition.play_descent()` | 呼び出しがない |
| `HubUI` の `section`・`accept_to_action`・`open_column`・`plaque`・`plaque_note`・`ornate_frame` | 呼び出しがない |
| `UIMotion` の `reveal_selection`・`select_card`・`intro_rows`・`blend_in`・`slide_in`・`glow_in`・`fade_to` | 呼び出しがない |
| `BuildState.restore()` | 本体からの呼び出しがなく、テストだけが使う |
