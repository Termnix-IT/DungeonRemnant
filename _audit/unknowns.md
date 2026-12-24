# 現状監査: 断定できないもの

- 対象: commit `bd90aca` のGit管理下ファイル。監査日 2026-12-24。
- パスは、断りがない限り `rogue-like-play/` からの相対パスとする。
- 「使う側が見つからない」は、コード・Scene・Resourceを文字列で検索した結果で、「不要」という意味ではない。

## 1. パスを実行時に組み立てて読む素材

ファイル名で検索しても参照が出てこないため、未使用と見間違えやすい。組み立て方と実在するファイルを突き合わせ、使う側を確かめた。

| 読む側 | 組み立てるパス |
| --- | --- |
| `actors/foes/enemy_sprites.gd` | `art/enemies/rig/<visual_id>_rig.tscn`、図鑑の `<visual_id>.png`、`<visual_id>_portrait.png` |
| `actors/foes/foe_frames.gd` | `<visual_id>_frames.png` と `.json`（8種） |
| `EmblemIcons` | `art/emblems/<key>.png` |
| `combat/strike_effect.gd` | `art/effects/painted/<kind>.png` |
| `ui/route_map/route_gate_view.gd` | `gate_*`、`gate_*_light`、`inside_*`、`finial_*`、`dress_*` |
| `ui/route_map/route_stage.gd` | `plate_*`、`prop_*`、`road_*` |
| `world/areas/area_ground.gd` | 画風ごとの `*_floor.jpg`、`*_wall.jpg` |
| `actors/foes/foe_catalog.gd` | `data/areas/<ファイル名>`（フォルダーを走査して得た名前） |
| `ui/theme/theme_mood.gd` | `ui/theme/moods/<画面>.tres`（フォルダーが存在しない） |

## 2. 使う側が見つからない素材

| 対象 | 分かっていること | 分からないこと |
| --- | --- | --- |
| `art/enemies/rig/` の `boss_ancient_tree_king`、`boss_root_warden`、`boss_swarm_lord` | どの `data/foes/*.tres` の `visual_id` にもなく、図鑑の絵もない | 今後使う予定の有無 |
| `art/emblems/` の `attack`、`defense`、`kill_heal`、`mana`、`seal_skill`、`spear_damage`、`spear_pierce`、`spear_range`、`vision`、`vitality` | `data/` の `emblem` に指定がない | 同じ綴りの文字列が別の用途で出てくるため、使われている可能性を検索だけでは完全には否定できない |
| `art/emblems/sword_damage.png` | `Moveset.emblem` の既定値。武器3種はどれも別の値を指定している | 既定値のまま使われる場面の有無 |
| `art/ui/hud/card_chosen.png`、`card_new.png`、`card_raise.png` | `tools/build_hud_art.py` が書き出すだけ | 役目を終えたものかどうか |
| `art/ui/slab_stone.png` | `tools/build_slab_texture.py` が書き出し、`tools/build_hud_art.py` が読む。`ui/slab_style.gd` はコメントで触れるだけで、Themeからの参照はない | ゲーム本体で使う予定の有無 |

`icon.svg` を使うのは `export_presets.cfg` の `application/icon` だけで、`project.godot` のアイコンは `art/hub/title/app_icon.png`。使い分けの理由は書かれていない。

## 3. Theme（`ui/theme/dungeon_theme.tres`）の型と画像

型バリエーション168個のうち66個は、本体のコードとSceneに型名が見つからない（ほかの型の継承元になっているものは除いた）。型名を実行時に組み立てる箇所は見つからなかったが、使われていないとは断定しない。`CardButton` など、テストだけが参照する型もある。

<details>
<summary>66個の一覧</summary>

`AbilityCardMargin`、`BannerBandWarning`、`BossBand`、`BossCutInTitle`、`CardButton`、`CardSurface`、`CardSurfaceActive`、`CompactMargin`、`ContextMenu`、`CurseLabel`、`DefeatTitle`、`DetailPanel`、`GearGrid`、`HomeMargin`、`HudAimTag`、`HudEquipment`、`HudLog`、`HudMapFrame`、`HudMapPanel`、`HudPortraitFrame`、`ItemDetails`、`ItemPanel`、`ItemRow`、`LogoLabel`、`LossValueLabel`、`MenuItem`、`ModeTab`、`ModeTabs`、`MoneyValueLabel`、`MpCaption`、`MpCurrent`、`MpTrail`、`NoteLabel`、`OpenCardList`、`PositiveLabel`、`PriceLabelLocked`、`PromptArrow`、`PromptPanel`、`PromptPictures`、`PromptStat`、`QuietSection`、`RowList`、`SectionLabel`、`SelectorArrow`、`SelectorValue`、`ShadeColumn`、`ShopColumns`、`ShopHeroBand`、`SkillNode`、`SlabBand`、`SlabColumn`、`SlabColumnEnd`、`SlabSolidEnd`、`SlabSolidOpen`、`SlabVeil`、`SlabVeilWide`、`SlotCell`、`SlotRow`、`SlotRows`、`StageNode`、`StatDown`、`StatSheet`、`StatUp`、`UpgradeList`、`VisualPanel`、`VitalCaption`

</details>

次の画像はThemeに登録されているが、取り出す側が見つからない。本体で `get_theme_icon()` を呼んでいるのは、`ui/ability_card.gd` の `pip_empty` と `pip_full` の2か所だけ。

| Themeの項目 | 画像 |
| --- | --- |
| `HudLog/icons/*` | `art/ui/hud/log_{floor,harm,news,supply,victory}.png` |
| `DungeonMinimap/icons/*`、`HudMapFrame` | `art/ui/hud/map_{enemy,item,player,stairs,frame}.png` |
| `ChoicePrompt/icons/*` | `art/ui/hud/passage_{exit,guardian,stairs}.png` |
| `RunResult/icons/*` | `art/ui/hud/seal_{clear,defeat,return}.png` |
| `HudEffects/icons/token` | `art/ui/hud/medallion.png` |
| `BannerBandWarning` | `art/ui/hud/notice_band_warning.png` |
| `SlotCell` | `art/ui/slot_frame.png` |
| `MpCurrent`、`MpTrail` | `art/ui/vital_mana.png`、`vital_mana_trail.png`、`vital_frame.png` |

## 4. UIDと `.import`

- `.tscn` と `.tres` の `ext_resource` に `uid=` はなく、`.gd` にも `uid://` はない。参照はすべてパスで書かれているため、UIDだけで参照されるファイルはない。
- 対応する元ファイルがない `.uid` と `.import` は0件。`.import` がないimport対象の素材も0件。
- 次の5つのScriptは、`.uid` がGit管理下にない。意図したものかどうかは分からない。
  - `audio/game_audio.gd`、`combat/strike_effect.gd`、`tests/test_game_audio.gd`、`ui/boss_gauge.gd`、`ui/slab_style.gd`
- `.import` のUIDが重複している。書き出しの試行では `UID duplicate detected` の警告が23件出た。参照はパスで書かれているが、実害があるかどうかは確かめていない。

| UID | 共有しているファイル |
| --- | --- |
| `uid://b2f0tffggqtrs` | `art/enemies/rig/*_parts.png.import` のうち17個 |
| `uid://df5u4cc3eg1ck` | `art/effects/painted/` の `death`、`flame`、`heal`、`heavy`、`hit`、`magic`、`slash`、`thrust` の8個 |

## 5. 素材の生成ツールと現状のずれ

以下は、リポジトリの複製で実行して分かったことである。ツールの出力と管理下のファイルのどちらを正とするかは、コードからは決められない。

| ツール | 起きること |
| --- | --- |
| `tools/build_hud_art.py` | `art/tiles/source/descent_stairs.png` がなく、途中で止まる。その前に、Git管理下にない `aim_range.png` と `aim_target.png` を作る |
| `tools/build_sound_effects.py` | `audio/third_party/paul_wortmann_dark_cavern_ambient/` の元の音がなく、途中で止まる。その前に16個のoggを上書きする |
| 「差分あり」のツール（`commands.md` の9） | Git管理下のファイルと違うものができる。原因がツールの変更、ライブラリーやffmpegの版の違い、手作業での調整のどれなのかは分からない |
| 「新規あり」のツール（同上） | Git管理下にないファイルができる。使わなくなった出力が残っているのかどうかは分からない |

存在しないものに触れているコメントやコードもある。

| 場所 | 触れているもの |
| --- | --- |
| `tools/build_grimoire_art.py` | `ui/grimoire/grimoire_book.gdshader` |
| `tools/build_painted_terrain.py` | `dungeon.gd` |
| `tools/build_painted_objects.py` | `art/items/`、`ItemIcons` |
| `tools/build_sound_effects.py` | `DungeonAmbience` |

## 6. 呼び出しが見つからない関数

`architecture.md` の4.2に載せたもののほかに、次の関数は本体からもテストからも呼び出しが見つからない。関数名だけの検索なので、関数名を実行時に組み立てる呼び出しは見落としている可能性がある。

- `DirectionalRig.set_part_shown`
- `StrikeEffect.longest_duration`
- `CategoryTabs.use_pad`
- `HubSettings._show_shake`
- `HubStatus._can_clear`
- `RouteGates._fall_across`
- `Ornament.round_on`
- `AreaGround.upright_material`、`AreaGround.flat_material`

`ui/hub_settings.gd` のコメントは `HintMark` から別のページを開くと説明しているが、`HintMark` を作るコードは見つからない。

## 7. 書き出しに含まれるもの

- `export_filter="all_resources"` で除外の指定がないため、pckには `tests/`、`tools/` のGDScript、`sandbox.tscn`、2に挙げた3つのリグも入る。意図したものかどうかは分からない。
- `include_filter` が `ui/fonts/*.txt` だけなので、`ui/fonts/OFL.txt` はpckに入るが、`art/third_party/biz_udp_gothic/OFL.txt` は入らない。`tests/test_ui_theme.gd` が調べるのは、プロジェクト内で書体の横にライセンス文があることだけ。別のファイルとして同梱する運用があるかどうかは、コードと設定からは分からない。

## 8. 監査で確かめていないこと

- 見た目、音、フレーム時間。`tests/capture_*.gd` は1本も実行していない。
- 実機のゲームパッドでの操作。テストは入力イベントを作って確かめている。
- `tools/bake_foe_frames.gd` の実行。描画できる環境が必要なため、確かめていない。
- exeの書き出しと、書き出したゲームの起動。
- Git管理外の手元のファイル（`.godot/` など）。監査の対象から外した。
