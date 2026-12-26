# Dungeon Remnant

Godot製の見下ろし型アクションローグライトです。拠点から章へ出撃し、分岐する層を選びながら敵の群れと戦い、持ち帰った残響で主人公を育てます。全4章とエンディング、エンディングの後に開く難易度の段階まで作り終え、Steamでの公開に向けて品質を上げています。仕様と守るべき方針は [docs/SPEC.md](docs/SPEC.md) にあります。

## 起動とチェック

Godot 4.7.2で `rogue-like-play/project.godot` を開き、F5で実行します。下のコマンドは `rogue-like-play/` で実行します。実行に使うGodotは、環境変数 `GODOT`、PATH上の `godot` の順に探します。

```powershell
powershell -File tools/check.ps1          # 書式と短いテスト
powershell -File tools/check.ps1 -Full    # importと全テスト（素材やclass_nameを足したとき）
python tools/run_tests.py hub run_cycle   # 名前を渡したテストだけ
```

画面を撮影するときは、描画できる環境で `godot --path . --rendering-method gl_compatibility --script res://tests/capture_hub.gd` のように `tests/capture_*.gd` を実行します。画像は `.godot/` に出ます。

斬撃などのエフェクトに使うシートは、ComfyUIを起動してから `python tools/vfx_pipeline/build_vfx.py slash_basic` を実行して作ります。`--skip-generate` を付けると、生成済みの動画からシートだけを作り直します。動画の保存先は、環境変数 `VFX_WORK_DIR`（未設定ならホームディレクトリの `vfx_work`）です。

## Windows向けの書き出し

Export Templatesを入れたうえで、`rogue-like-play/` で次を実行します。OFLの書体は、ライセンスの全文を一緒に配る義務があるため、通知の4ファイルを必ず添えます。

```powershell
godot --headless --path . --editor --import --quit
godot --headless --path . --export-release "Windows Desktop" "build/windows/DungeonRemnant.exe"
Copy-Item ..\THIRD_PARTY_NOTICES.md build\windows\THIRD_PARTY_NOTICES.md
Copy-Item ui\fonts\OFL.txt build\windows\SHIPPORI_MINCHO_OFL.txt
Copy-Item art\third_party\biz_udp_gothic\OFL.txt build\windows\BIZ_UDPGOTHIC_OFL.txt
Invoke-WebRequest -Uri "https://raw.githubusercontent.com/godotengine/godot/4.7.2-stable/COPYRIGHT.txt" -OutFile "build\windows\GODOT_COPYRIGHT.txt"
```

`build/windows/` にできた `DungeonRemnant.exe`・`DungeonRemnant.pck` と通知の4ファイルを、同じフォルダーのままZIPにして配ります。Godotを更新したら、`COPYRIGHT.txt` のURLのタグも合わせます。セーブは `%APPDATA%\DungeonRemnant` に作られるため、配布物には含まれません。

## 主なフォルダー

| フォルダー | 中身 |
| --- | --- |
| `rogue-like-play/actors/` | 主人公・敵・カットアウトリグ |
| `rogue-like-play/combat/` | 攻撃データ・当たり判定・ダメージと、戦闘のエフェクト |
| `rogue-like-play/world/areas/` | 戦場とエリアのルール、敵の出現、練習場 |
| `rogue-like-play/game/` | ランの進行（`expedition/`）、拠点（`hub/`）、セーブと設定（`save/`） |
| `rogue-like-play/progression/` | 経験値、周回限定強化、永続強化 |
| `rogue-like-play/ui/` | 共通Theme、UI部品、各画面 |
| `rogue-like-play/data/` | 調整できる値（`.tres`） |
| `rogue-like-play/art/`・`audio/` | 絵と音（第三者の素材は `third_party/`） |
| `rogue-like-play/tests/`・`tools/` | テストと撮影のScript、素材を作るスクリプトと検査ツール |

## ライセンス

- ソースコードと文書: [MIT License](LICENSE)
- Termnix-IT制作のゲーム素材: [無断再利用不可](ASSET_LICENSE.md)
- Godot Engineと第三者の素材: [Third-Party Notices](THIRD_PARTY_NOTICES.md)
