# shooting-godot 開発プラン

作成日: 2026-12-06（Asia/Tokyo, UTC+9）  
最終更新: 2026-12-07 01:28（Asia/Tokyo, UTC+9）… 手順25完了。本体は完成（Phaser 版と同等の機能。BGM はゲーム中のみ）  
対象: Phaser 版練習用縦シューティングを Godot 3.6 で作り直す  
Phaser 版パス: `C:\Users\dripc\Documents\project\shooting`  
Godot 版パス: `C:\Users\dripc\Documents\project\shooting-godot`

このファイルは仕様と手順の台帳。ゲームの `.tscn` / `.tres` / `.gd` はこのプランを見てユーザーと Cline が作る。この bot はプロジェクトのコードを直接直さない。

---

## 1. 目的

ゲームを完成させることより、次の2つを確かめることが目的。

1. ローカル LLM（Ollama `gpt-oss:20b` + VS Code Cline）を育てること。
2. 『`.tscn` / `.tres` はユーザーが Godot エディタで作り、`.gd` は Cline が書く』分担が使えるか検証すること。

制約:

- エンジンは **Godot 3.6**（Standard）。Godot 4 構文は禁止（`await` / `@onready` / `@export` / `CharacterBody2D` など）。
- Godot 3.x 構文のみ使う（`KinematicBody2D`、`move_and_slide(velocity)`、`yield`、`onready var`、`export var`）。今回の自機・敵・弾は決定により **Area2D** を使う（`move_and_slide` は使わない）。
- Cline は `.tscn` / `.tres` を絶対に編集しない。
- ノードは、プロンプトに書いたパス（ユーザーがエディタで作った実ツリーを確認したパス）以外使わない。
- Cline への依頼は **1プロンプト 1ファイル 1関数**。テンプレートは【対象】【原因】【修正】【確認】。

### 1.1 Godot の実行ファイルと構文チェック

エディタ起動に使う実行ファイル（ユーザー指定。フォルダ名が `.exe` で終わっている点に注意）:

```
C:\Users\dripc\Documents\Godot_v3.6.3-stable_win64.exe\Godot_v3.6.3-stable_win64.exe
```

同じフォルダに `Godot_v3.6.3-stable_win64_console.cmd` もある。バージョンは Godot 3.6.3 stable win64。

Cline が `.gd` を編集したあとの構文チェック（プロジェクトルート `shooting-godot` で実行。`対象.gd` を実際のファイル名に替える）:

```
powershell -NoProfile -File "C:\Users\dripc\Documents\AI-tools\godot3-check.ps1" scripts\対象.gd
```

実行した出力をそのまま報告に貼る。実行していない結果を書いてはいけない。

`--check-only -s` は Autoload を登録しないため、偽の「identifier not declared」が出る。`godot3-check.ps1` は通常起動＋`load()` に変更済み（一時フォルダ `.check-tmp`。`CHECK_LOADED` の出力を見る）。詳細は「9. 学んだこと / トラブル記録」。

### 1.2 Git の方針

- 公開リポジトリ: https://github.com/teamoo24/shooting-godot （2026-12-06 に作成し、`master` へ push）
- `.gitignore` は `*.bak` を無視する。
- 確認済みの Cline 手順が終わるごとに、この bot が `plan.md`（と確認したコード）をコミットして push する。
- 既存の記録: `8a21003`（手順19までのシーンと Game.gd）、`5a5f6ae`（手順19完了。Godot エディタが末尾改行を追加）。

### 1.3 Cline の進め方（追記）

- 長い会話だと `gpt-oss:20b` がルールを落とすため、**プロンプトごとに Cline の「＋ New Task」で新しいタスクを始める**。
- プロンプトには必ず `write_to_file は使わない` と明記する（既存ファイルを丸ごと書き換えない。すでに「ファイル全体を書き直さない」ルールがある）。
- 新しい予防ルールは、この運用で足りるあいだは足さない。

---

## 2. Phaser 版の仕様（現行ソース準拠）

以下は **実際に読んだ Phaser 版ファイルの内容** を正とする。Godot 版で採用する差分は「3. Godot 版で採用する仕様」にまとめた。こちらは出典付きの原典として残す。

README は Phaser 版リポジトリに無かった。git リポジトリも無かった（学びは `GameScene.js.bak` と Cline ルール `phaser-comfyui.md` から拾った。後述）。

### 2.1 環境・画面

| 項目 | 値 | 出典 |
|---|---|---|
| 画面サイズ | 480 × 720 | `src/main.js`（`width: 480`, `height: 720`） |
| 背景クリア色 | `#000000` | `src/main.js`、`index.html` の body も `#000` |
| 物理 | Arcade Physics、`debug: false`、重力の設定なし | `src/main.js` |
| Phaser | `^3.90.0`（`package.json`） | `package.json` |
| 起動 | Vite（`npm run dev` → `vite --open`）、キャンバス親要素 `#game` | `package.json`、`index.html`、`src/main.js` |
| タイトル | HTML タイトルは `Shooting` | `index.html` |

### 2.2 シーン構成と遷移

登録順（`src/main.js`）: `TitleScene` → `GameScene` → `GameOverScene`。最初に始まるのは配列先頭の Title。

```
TitleScene  -- Space -->  GameScene  -- ライフ0 -->  GameOverScene  -- Space -->  TitleScene
```

| シーン | 表示 | 入力 | 出典 |
|---|---|---|---|
| TitleScene | 中央に `PRESS SPACE TO START`（24px、白、origin 0.5） | Space で `GameScene` へ | `src/scenes/TitleScene.js` |
| GameScene | ゲーム本体（背景・自機・弾・敵・UI）。中央に `SHOOTING`（32px、白、origin 0.5）も出している（ゲーム中も消えない） | 矢印で移動、Space で発射 | `src/scenes/GameScene.js` |
| GameOverScene | 中央付近に `GAME OVER`（32px、赤）、その下に `Score: {score}`（24px、白）、さらに下に `PRESS SPACE TO RETURN`（20px、白） | Space で `TitleScene` へ | `src/scenes/GameOverScene.js` |

補足:

- Title は `keydown-SPACE` のリスナーと `update()` 内の `JustDown` の **両方** で `scene.start('GameScene')` している（`TitleScene.js`）。Godot 版では入力処理は1か所だけにする。
- GameOver へ渡すデータは `{ score: this.ui.score }`。受け取りは `data.score ?? 0`（`GameScene.js`、`GameOverScene.js`）。
- タッチ / ポインター操作のコードは、読んだソースのどこにも無い。

### 2.3 プレイヤー（自機）

出典: `src/objects/Player.js`、生成位置は `src/scenes/GameScene.js`。

| 項目 | 値 |
|---|---|
| クラス | `Phaser.Physics.Arcade.Sprite` |
| 生成位置 | `(240, 700)`（画面下部中央付近） |
| 移動速度 | 300（コンストラクタ既定値。GameScene は引数なしで new するので 300） |
| 操作 | カーソルキー上下左右。WASD なし |
| 移動 | 毎フレーム `setVelocity(0)` のあと、押している方向に `±speed`。斜めは X と Y を同時に足す（正規化なし） |
| 画面外 | `body.setCollideWorldBounds(true)`（画面内に収める） |
| 表示サイズ | `setDisplaySize(32, 32)` |
| 元画像 | `player.png` 512 × 512（後述）なので表示スケールは 32/512 = **0.0625** |
| 当たり判定 | `body.setSize(this.width * 0.8, this.height * 0.8)`。コメントは「見た目の80％に調整（元画像サイズに基づく）」 |
| ブレンド | `Phaser.BlendModes.ADD` |
| depth | 0 |
| 無敵フラグ | `this.invincible = false`（初期値）。被弾処理は GameScene 側 |

### 2.4 弾

出典: `src/objects/Bullet.js`、発射は `src/scenes/GameScene.js`。

| 項目 | 値 |
|---|---|
| クラス | `Phaser.Physics.Arcade.Sprite` |
| 見た目 | 画像ファイルは使わず、8×8 の黄色い四角（`0xffff00`）を Graphics からテクスチャ `'bullet'` として生成 |
| 表示・判定サイズ | `setDisplaySize(8, 8)` かつ `body.setSize(8, 8)`（テクスチャも 8×8 なので縮小の問題は起きない） |
| 重力 | `body.setAllowGravity(false)` |
| depth | 2 |
| 発射位置 | `(player.x, player.y - 20)` |
| 速度 | `setVelocityY(-500)`（上方向） |
| 消滅 | `y < -10` で `destroy()`（`preUpdate`） |
| 連射（現行ソース） | Space の `JustDown`（押した瞬間に1発）。押しっぱなし連射や 0.15 秒間隔の処理はソースに無い |

※ Phaser 版 `plan.md` には「スペース長押しで 0.15 秒ごと」とあり、手順2は [x] になっていたが、現行ソースとは不一致だった。**Godot 版では Phaser 版 plan のほう（長押し 0.15 秒ごと）を採用する**（3節）。

### 2.5 敵

出典: `src/objects/Enemy.js`、出現は `src/scenes/GameScene.js` の `spawnEnemy()`。

| 項目 | 値 |
|---|---|
| クラス | `Phaser.Physics.Arcade.Sprite` |
| 表示サイズ | `setDisplaySize(32, 32)`（スケールは自機と同じ 32/512 = 0.0625） |
| 当たり判定 | `body.setSize(this.width * 0.8, this.height * 0.8)`（自機と同じコメント） |
| ブレンド | `Phaser.BlendModes.ADD` |
| depth | 1 |
| コンストラクタ速度既定 | `speed = 100`、`body.setVelocityY(speed)` |
| 出現間隔 | `time.addEvent({ delay: 1000, loop: true })`（1秒ごと） |
| 出現位置 | X = `Phaser.Math.Between(16, 464)`、Y = `-32` |
| 出現後の速度 | `enemy.setVelocityY(100)`（group.create の後に再設定） |
| 消滅 | `y > game.config.height + 32`（すなわち y > 752）で `destroy()`（`GameScene.update`） |
| 上下振動 | `Enemy.js` のコメントには「上下に振動」とあるが、`update()` は空で、実装は下方向の等速移動のみ |

時間経過で出現間隔を短くする処理（Phaser 版 `plan.md` 手順12、最短 0.3 秒）は現行ソースに無い。**Godot 版でも本体完成後の追加分に回す**（3節）。

### 2.6 当たり判定の扱い（512px 画像を 32px に縮小したとき）

現行実装（`Player.js`、`Enemy.js`）:

1. 先に `setDisplaySize(32, 32)` で見た目を 32px にする。
2. そのあと `body.setSize(this.width * 0.8, this.height * 0.8)` する。
3. コメントは「見た目の80％」「元画像サイズに基づく」。

Phaser 3 Arcade では `this.width` / `this.height` は表示サイズではなく **フレーム（元画像）サイズ**。player / enemy は 512×512 なので、`setSize` に渡るのは 512 × 0.8 = **409.6**。`setSize` の数値には `setDisplaySize` の倍率が後からかかる。表示上の判定は 409.6 × (32/512) = **25.6px**（見た目 32px の 80%）になる、というのが現行の意図。

Cline ルール `C:\Users\dripc\Documents\Cline\Rules\phaser-comfyui.md`（「当たり判定（Arcade Physics）」）に、このプロジェクトで固めた注意が残っている:

- `body.setSize(w, h)` の数値は **縮小前の元画像基準** で、`setDisplaySize` の倍率が自動でかかる。
- `setDisplaySize` の後に表示サイズ（例: 32）を渡さない。512px 画像だと判定が約 2px になる。
- 割合で書くなら `this.body.setSize(this.width * 0.8, this.height * 0.8)`。

弾は元テクスチャが 8×8 で表示も 8×8 のため、この問題の対象外。

衝突の種類はすべて `physics.add.overlap`（押し合いではなく重なり検出）:

- 自機 × 敵グループ → `handlePlayerHit`
- 弾グループ × 敵グループ → `handleBulletHit`

`DEBUG_COLLISION`（`GameScene.js` 先頭、現行 `false`）を true にすると、`getBounds()` の矩形を敵は赤、弾は青で描く（depth 100）。物理ボディそのものではなく `getBounds()` である点に注意。

### 2.7 スコア・ライフ・無敵・ゲームオーバー

出典: `src/objects/UI.js`、`src/scenes/GameScene.js` の `handleBulletHit` / `handlePlayerHit`。

| 項目 | 値 |
|---|---|
| 初期スコア | 0 |
| 初期ライフ | 3 |
| 敵を弾で倒す | 弾と敵を `destroy()`、スコア +100 |
| 自機が敵に当たる | 敵を `destroy()`、ライフ -1。自機は消えない |
| 無敵中の再衝突 | `player.invincible` が true なら即 return（ライフは減らさない、敵も消さない） |
| 無敵時間 | 2 秒（`time.delayedCall(2000, ...)`） |
| 無敵中の見た目 | `alpha: 0.3`、duration 200ms、yoyo、`repeat: -1` の tween。終了時に tween を stop し `setAlpha(1)` |
| ライフ 0 | BGM を `this.bgm.stop()` したあと、`scene.start('GameOverScene', { score: this.ui.score })` |
| リトライ | GameOver で Space → Title。Title で Space → 新しい GameScene（ライフ・スコアは UI コンストラクタで再初期化） |

### 2.8 UI・描画順・その他の見た目

出典: `src/objects/UI.js`、各オブジェクトの `setDepth`、`GameScene.js`。

| 項目 | 値 |
|---|---|
| スコア文字 | 左上 `(10, 10)`、`Score: {n}`、20px、`#ffffff`、depth 10 |
| ライフ文字 | 右上 `(width - 10, 10)`、origin (1, 0)、`Lives: {n}`、20px、`#ffffff`、depth 10 |
| 描画順 | 背景 -1、自機 0、敵 1、弾 2、UI 10、デバッグ 100（Phaser 版 `plan.md` にも「背景 -1、ゲーム物 0〜1、UI 10」とある。現行は弾が 2） |
| ゲーム中の「SHOOTING」 | Phaser 現行は画面中央に常時表示。**Godot 版では出さない**（3節） |

### 2.9 背景

出典: `src/scenes/GameScene.js`。

| 項目 | 値 |
|---|---|
| 種類 | `tileSprite(240, 360, 480, 720, 'bg')`、depth -1 |
| テクスチャ | `bg.png` は 512 × 768。タイルスプライトの表示領域 480 × 720 はどちらも 2:3 なので、倍率は 480/512 = 720/768 = **0.9375** |
| スクロール（現行ソース） | `this.bg.tilePositionY += 1` が **`handlePlayerHit` の末尾にだけ** ある。`update()` には無い。つまり被弾したときだけ 1px ずれる |

※ Phaser 版 `plan.md` 手順10は「tileSprite で bg.png を下へスクロール」とあるが、連続スクロールの速度数値は plan・ソースのどちらにも無かった。**Godot 版では連続スクロールを採用し、速度は仮に毎秒 60px**（3節）。被弾処理には置かない。

### 2.10 BGM

出典: 現行 `src/scenes/GameScene.js`。古い実装は `src/scenes/GameScene.js.bak`。

| 項目 | 現行の値 |
|---|---|
| ファイル | `public/assets/audio/bgm.mp3` |
| 読み込み | `GameScene.preload` で `this.load.audio('bgm', '/assets/audio/bgm.mp3')` |
| 再生 | `create()` でまず `this.sound.stopAll()`、次に `this.bgm = this.sound.add('bgm', { loop: true })`、`this.bgm.play()` |
| 停止 | ライフ 0 で GameOver に行く直前に `this.bgm.stop()` |
| Title / GameOver | BGM の読み込み・再生・停止は無い |

シーン切り替えで止まらない問題と直し方は「7. 学び」を参照。Godot 版では BGM を Autoload にする（3節・4節）。

実ファイルの長さ: 約 **29.936 秒**、ビットレート表示は 247kbps、ファイルサイズ 942304 バイト。Phaser 版 `plan.md` の素材コマンドは `-Seconds 60` だが、今あるファイルは約 30 秒。

### 2.11 素材（実サイズと表示スケール）

実測は Windows の `System.Drawing.Image`（画像）と `System.Windows.Media.MediaPlayer`（音声）。いずれも 24bpp RGB（アルファチャンネルなし）。

| ファイル | 実サイズ | ゲーム内の使い方 | 表示スケール |
|---|---|---|---|
| `public/assets/player.png` | 512 × 512 px、162288 バイト、Format24bppRgb | `setDisplaySize(32, 32)` | 32/512 = 0.0625 |
| `public/assets/enemy.png` | 512 × 512 px、136120 バイト、Format24bppRgb | `setDisplaySize(32, 32)` | 32/512 = 0.0625 |
| `public/assets/bg.png` | 512 × 768 px、534611 バイト、Format24bppRgb | tileSprite 480 × 720 | 0.9375 |
| `public/assets/audio/bgm.mp3` | 約 29.936 秒、942304 バイト | ループ再生 | — |

アルファが無いため、黒い余白は通常の透明では消えない。現行 Phaser は自機・敵に **ADD ブレンド** を掛けている（黒は加算しても 0 なので、暗い背景の上では余白が見えにくい）。**Godot 版でも同じ方針**（CanvasItemMaterial の blend_mode = Add をユーザーがエディタで設定。3節）。

Phaser 版 `plan.md` にあった生成プロンプト（参考、実装仕様ではない）:

- player.png（512×512）: `flat 2D game sprite, top-down view, small white fighter jet pointing up, centered, simple shapes, plain black background, no text`
- enemy.png（512×512）: `flat 2D game sprite, top-down view, red alien spaceship pointing down, centered, simple shapes, plain black background, no text`
- bg.png（512×768）: `seamless vertical space background, dark blue, small stars, top-down, no planets, no text`

### 2.12 Phaser 版 `plan.md` との差分（当時の記録）

当時の現行ソースに無く、Phaser 版 `plan.md` にだけあった項目。Godot での扱いは 3節。

| 内容 | Phaser 版 plan.md | Phaser 現行ソース | Godot 版（決定後） |
|---|---|---|---|
| 弾の連射 | 長押しで 0.15 秒ごと。手順2は [x] | `JustDown` で1発ずつ | 長押し 0.15 秒ごとを採用 |
| 被弾・無敵・ゲームオーバー | 手順6は [ ] | 実装済み | 本体に含める |
| シーン遷移 | 手順8は [ ] | 実装済み | 本体に含める |
| 画像置き換え | 手順9は [ ] | 実装済み | 素材は移植済み（後述） |
| 背景スクロール | 手順10は [ ]、「下へスクロール」 | 被弾時にだけ `tilePositionY += 1` | 連続スクロール、仮に毎秒 60px |
| BGM ループ | 手順11は [ ] | 実装済み（stopAll + 参照保持 + 退出時 stop） | Autoload で同じ責任を持つ |
| 難易度 | 時間経過で出現間隔を短く、最短 0.3 秒 | 無し（常に 1 秒） | 本体完成後の追加分 |
| 爆発パーティクル | 手順12/13（チェック項目が重複） | 無し | 本体完成後の追加分 |
| ゲーム中の「SHOOTING」 | とくに無し | 中央に常時表示 | 出さない |
| 敵の上下振動 | とくに無し（コメントのみ） | 未実装（下方向等速） | 実装しない |

---

## 3. Godot 版で採用する仕様（2026-12-06 決定）

Phaser 現行ソースを基本にし、次の項目はユーザー決定で上書きする。

| 項目 | 決定 |
|---|---|
| 連射 | スペース **長押し** で **0.15 秒ごと** に発射。押した瞬間に1発出して、押している間は 0.15 秒間隔で続く |
| 背景スクロール | **連続スクロール**（被弾時だけではない）。速度は **仮に毎秒 60px**。下方向に流す（自機が上へ進んでいるように見える）。処理はゲームの毎フレーム更新に置き、被弾関数には書かない |
| 画像の黒い余白 | Phaser と同じく **加算ブレンドで消す**。Godot 3 では自機・敵の Sprite に `CanvasItemMaterial` を付け、Inspector の Blend Mode を **Add** にする（ユーザーがエディタで設定。Cline は `.tscn` / `.tres` を触らない） |
| ゲーム中の「SHOOTING」 | **出さない**。Game.tscn に中央ラベルを置かない |
| 難易度アップ | 本体完成後の追加分。最初は出現間隔 1 秒のまま |
| 爆発演出 | 本体完成後の追加分。最初は入れない |
| 敵の動き | **下方向の等速のみ**。「上下振動」は実装しない |
| シグナル | コード側で `connect()` する。エディタの Node ドックでは接続しない |
| export 変数 | コードに Phaser 由来の既定値を書く。エディタ未入力でも動く。後から Inspector で上書きしてよい |
| BGM | Autoload。鳴らす・止める API を明示し、Game 入場時は既存再生を止めてからループ開始、Game を抜ける直前に stop |
| 自機・敵・弾 | すべて **Area2D**。自機の画面端は座標の **clamp**（壁の StaticBody は作らない） |
| スコアの受け渡し | Godot 3 の `change_scene` には Phaser のような data 引数がないため、薄い Autoload `GameState` でスコアを渡す |

自機の clamp は、表示 32px のうち判定 25.6px（80%）が画面内に収まるようにする。中心座標の範囲は X = 12.8〜467.2、Y = 12.8〜707.2（画面 480×720、判定の半分 12.8）。初期位置 (240, 700) はこの範囲内。

入力はカーソルキーで移動、Space で発射 / シーン遷移。Project Settings の Input Map にアクション `shoot`（Space）をユーザーが追加する。Title / GameOver の決定も同じ `shoot`（または Space）でよい。タッチ操作は作らない。

---

## 4. Godot 3 での対応設計

Godot 4 のノード・構文は使わない。ノード名とパスは、確認済みのシーンだけ確定し、それ以外は **仮名案** のままとする。ユーザーがエディタで作ったあと、実ツリー（名前と種類）をこの bot に見せて確認し、確定してから Cline のプロンプトに書く。確定前に Cline へパスを書かない。**Player.tscn は 2026-12-06 15:08、Enemy.tscn と Bullet.tscn は 2026-12-06 18:14、Title.tscn は 2026-12-06 20:56、GameOver.tscn は 2026-12-06 21:12、Game.tscn は 2026-12-06 22:09、Bgm.tscn は 2026-12-06 22:16 に実ツリーで確定した。**

置き場所の想定: シーンは `res://scenes/`、スクリプトは `res://scripts/`、素材は `res://assets/`（2026-12-06 時点で素材4ファイルは既にコピー済み）。

### 4.1 シーン一覧

| シーン / Autoload（案） | 役割 |
|---|---|
| `scenes/Title.tscn` | タイトル。Space でゲーム開始 |
| `scenes/Game.tscn` | ゲーム本体。背景、自機、弾・敵の入れ物、UI、出現タイマー |
| `scenes/Player.tscn` | 自機（Game にインスタンス） |
| `scenes/Enemy.tscn` | 敵（出現のたびにインスタンス） |
| `scenes/Bullet.tscn` | 弾（発射のたびにインスタンス） |
| `scenes/GameOver.tscn` | ゲームオーバー。スコア表示、Space でタイトルへ |
| `scenes/Bgm.tscn`（Autoload 名 `Bgm`） | ループ BGM の AudioStreamPlayer |
| `scripts/GameState.gd`（Autoload 名 `GameState`） | スコアの受け渡し（シーンは不要でも可） |

メインシーンは Title。ウィンドウ 480×720、Stretch Mode `2d`、Aspect `keep` は 2026-12-06 時点の `project.godot` に既に入っている。メインシーンの設定だけ、Title.tscn を作ったあとで行う。

### 4.2 各シーンのノードツリー（Player / Enemy / Bullet / Title / GameOver / Game / Bgm は確定）

`RectangleShape2D` の `extents` は Godot 3 では **半分のサイズ**（幅 25.6 なら extents は 12.8）。CollisionShape2D は **スケールした Sprite の子にしない**。Area2D の直子にして、Sprite と兄弟にする。

#### Title.tscn（確定・2026-12-06 20:56）※ ルートは Node2D

Cline が使ってよいノードパスは `StartLabel`。

```
Title (Node2D)                    … スクリプト res://scripts/Title.gd（テンプレート、extends Node2D）
└── StartLabel (Label)            … テキスト "PRESS SPACE TO START"
                                      margin left=0（未設定＝既定）、top=340、right=480、bottom=380
                                      align=1（中央）。valign は未設定
                                      フォントと色は既定。Godot 3 でサイズ 24 にするには .ttf の DynamicFont が必要なため、本体完成後に回す
```

#### Game.tscn（確定・2026-12-06 22:09）※ ルートは Node2D。中央の「SHOOTING」ラベルは置かない

Cline が使ってよいノードパス: `Background/Layer`、`Player`、`Bullets`、`Enemies`、`UI/ScoreLabel`、`UI/LivesLabel`、`SpawnTimer`。

```
Game (Node2D)                     … スクリプト res://scripts/Game.gd（テンプレート、extends Node2D）
├── Background (ParallaxBackground)
│   └── Layer (ParallaxLayer)          … motion_mirroring = (0, 720)
│       └── BgSprite (Sprite)          … texture = res://assets/bg.png、position = (240, 360)
│                                        scale = (0.938, 0.938)（インスペクタの丸め。狙い 0.9375 だが許容）
├── Player (Instance of Player.tscn)   … position = (240, 700)
├── Bullets (Node2D)
├── Enemies (Node2D)
├── UI (CanvasLayer)                   … layer = 1（既定値のため tscn には未記入）
│   ├── ScoreLabel (Label)             … "Score: 0"、margin left=10, top=10（right/bottom はテキスト幅で 61, 24）
│   └── LivesLabel (Label)             … "Lives: 3"、margin 370,10〜470,30、align=2（右）
└── SpawnTimer (Timer)                 … wait_time = 1.0（既定）、One Shot オフ、Autostart オフ。エディタでシグナル未接続
```

スクロール速度は仮に毎秒 60px（`Game.gd` の `scroll_background` で実装）。

#### Player.tscn（確定・2026-12-06 15:08）※ ルートは Area2D

パスはすべて Player ルートからの相対。Cline が使ってよいノードパスは、シーン単体では `Sprite` と `CollisionShape2D`。Game.tscn にインスタンスしたあとは `Player/Sprite` と `Player/CollisionShape2D`。

```
Player (Area2D)                          … スクリプト res://scripts/Player.gd
├── Sprite (Sprite)                      … texture = res://assets/player.png、scale = (0.063, 0.063)
│                                          （インスペクタの丸め。狙い 0.0625 だが許容）。z_index は未設定（デフォルト 0）
│                                          Material: CanvasItemMaterial、blend_mode = 1（Add）
└── CollisionShape2D (CollisionShape2D)  … Player の直子（Sprite の兄弟）。RectangleShape2D、extents (12.8, 12.8)
```

#### Enemy.tscn（確定・2026-12-06 18:14）※ ルートは Area2D

Cline が使ってよいノードパスは、シーン単体では `Sprite` と `CollisionShape2D`。Game.tscn にインスタンスしたあとは `Enemy/Sprite` と `Enemy/CollisionShape2D`（出現後のインスタンス名は実装時に確定）。

```
Enemy (Area2D)                           … スクリプト res://scripts/Enemy.gd
├── Sprite (Sprite)                      … texture = res://assets/enemy.png、scale = (0.063, 0.063)
│                                          （インスペクタの丸め。狙い 0.0625 だが許容）、z_index = 1
│                                          Material: CanvasItemMaterial、blend_mode = 1（Add）
└── CollisionShape2D (CollisionShape2D)  … Enemy の直子（Sprite の兄弟）。RectangleShape2D、extents (12.8, 12.8)
```

#### Bullet.tscn（確定・2026-12-06 18:14）※ ルートは Area2D。加算ブレンドなし

Cline が使ってよいノードパスは、シーン単体では `ColorRect` と `CollisionShape2D`。Game.tscn にインスタンスしたあとは `Bullet/ColorRect` と `Bullet/CollisionShape2D`（出現後のインスタンス名は実装時に確定）。

```
Bullet (Area2D)                          … スクリプト res://scripts/Bullet.gd、z_index = 2
├── ColorRect (ColorRect)                … margin -4..4（left/top=-4, right/bottom=4）、色 Color(1, 1, 0, 1)＝#ffff00
└── CollisionShape2D (CollisionShape2D)  … Bullet の直子（ColorRect の兄弟）。RectangleShape2D、extents (4, 4)
```

#### GameOver.tscn（確定・2026-12-06 21:12）※ ルートは Node2D

3つの Label はすべて GameOver の直子（兄弟）。Cline が使ってよいノードパスは `OverLabel`、`ScoreLabel`、`HintLabel`（綴りに注意。`HIntLabel` ではない）。

```
GameOver (Node2D)                        … スクリプト res://scripts/GameOver.gd（テンプレート、extends Node2D）
├── OverLabel (Label)                    … テキスト "GAME OVER"
│                                          margin left=0（未設定＝既定）、top=280、right=480、bottom=320
│                                          modulate = Color(1, 0, 0, 1)（赤）、align=1、valign=1（中央）
├── ScoreLabel (Label)                   … テキスト "Score: 0"
│                                          margin 0,340〜480,380、align=1、valign=1
└── HintLabel (Label)                    … テキスト "PRESS SPACE TO RETURN"
                                           margin 0,400〜480,440、align=1、valign=1
```

フォントサイズ（32 / 24 / 20）は Title と同様、.ttf の DynamicFont が必要なため本体完成後に回す。

#### Bgm.tscn（確定・2026-12-06 22:16）※ Autoload 名 `Bgm`

Cline が使ってよいノードパスは `AudioStreamPlayer`（Autoload 上では `$Bgm` 経由）。`GameState` はシーンなしの Autoload スクリプト。

```
Bgm (Node)                               … スクリプト res://scripts/Bgm.gd（テンプレート、extends Node）
└── AudioStreamPlayer (AudioStreamPlayer)  … stream = res://assets/audio/bgm.mp3、Autoplay オフ（既定）
```

`assets/audio/bgm.mp3.import` は `loop=true`。`project.godot` の Autoload は `Bgm=*res://scenes/Bgm.tscn`、`GameState=*res://scripts/GameState.gd`。メインシーンは `res://scenes/Title.tscn`。`GameState.gd` の `var score = 0` は手順22a（`d5315db`）で追加済み。BGM は手順25で見直し済み: Title では鳴らず、Game 入場で `Bgm.play_bgm()`、ゲームオーバー直前に `Bgm.stop_bgm()`。`Bgm._ready` は `pass`。

### 4.3 スクリプト一覧と関数一覧（案）

関数は「1プロンプトで1関数」に分解するための案。名前も確定前の仮。Cline に渡すときは、その時点で確定したノードパスだけを書く。シグナル接続は各 `_ready()` または生成直後に `connect()` する。

| スクリプト | 関数（案） | 内容 |
|---|---|---|
| `Title.gd` | `_ready()` | 必要ならラベル参照だけ確認する |
| `Title.gd` | `_process(delta)` | **実装済み（2026-12-06 22:20）**。`if Input.is_action_just_pressed("shoot"): get_tree().change_scene("res://scenes/Game.tscn")`。入力は1か所だけ |
| `Player.gd` | `_ready()` | ファイル上は `pass` のみ（手順10は未実施）。`export var speed = 300.0` はファイル先頭に手順11で追加済み。参照取得が必要になったら改めて書く |
| `Player.gd` | `_process(delta)` | **実装済み（2026-12-06 15:08）**。矢印キー（`ui_left` / `ui_right` / `ui_up` / `ui_down`）で `position` を動かす。斜め正規化なし。clamp（X 12.8〜467.2、Y 12.8〜707.2）。`export var speed = 300.0` |
| `Player.gd` | `is_invincible()` | **実装済み（手順20a、`bb7f869`）**。`export var speed` の直後に `var invincible = false`。`func is_invincible(): return invincible`。字下げは `77de08e` でタブに修正 |
| `Player.gd` | `start_invincible()` | **実装済み（手順20b、`cf05d54`）**。`invincible = true` のあと `for i in range(10)` で `$Sprite.modulate.a = 0.3` / `1.0` を切り替え、各回 `yield(get_tree().create_timer(0.1), "timeout")`（合計2秒）。終わったら `invincible = false` |
| `Enemy.gd` | `_ready()` | ファイル上は `pass` のみ（手順13は未実施）。`export var speed = 100.0` はファイル先頭に手順14で追加済み |
| `Enemy.gd` | `_process(delta)` | **実装済み（2026-12-06 18:14）**。`position.y += speed * delta`（下方向等速、振動なし）。`position.y > 752` で `queue_free()`。`export var speed = 100.0` |
| `Bullet.gd` | `_ready()` | ファイル上は `pass` のみ。`export var speed = 500.0` はファイル先頭に手順16で追加済み |
| `Bullet.gd` | `_process(delta)` | **実装済み（2026-12-06 20:56）**。`position.y -= speed * delta`（上方向）、`position.y < -10` で `queue_free()`。`export var speed = 500.0` |
| `Game.gd` | `_ready()` | **実装済み（手順15＋21b `e6afd03`＋25d `fa608e8`）**。`randomize()`、`$SpawnTimer.connect("timeout", self, "spawn_enemy")`、`$SpawnTimer.start()`、`$Player.connect("area_entered", self, "_on_player_area_entered")`、`Bgm.play_bgm()` |
| `Game.gd` | `spawn_enemy()` | **実装済み（2026-12-06 22:20、connect は 23:32）**。`instance()`、`Vector2(rand_range(16, 464), -32)`、`enemy.connect("area_entered", self, "_on_enemy_area_entered", [enemy])`、`$Enemies.add_child` |
| `Game.gd` | `fire_bullet()` | **実装済み（2026-12-06 22:36）**。`var BulletScene = preload("res://scenes/Bullet.tscn")`、`$Player.position + Vector2(0, -16)` に生成して `$Bullets.add_child` |
| `Game.gd` | `try_fire(delta)` | **実装済み（2026-12-06 22:36）**。`export var fire_interval = 0.15`、`var fire_cooldown = 0.0`。`fire_cooldown -= delta`、`Input.is_action_pressed("shoot")` かつ cooldown <= 0 なら `fire_bullet()` して interval を入れる（初期 cooldown 0 なので押した瞬間に1発） |
| `Game.gd` | `scroll_background(delta)` | **実装済み（2026-12-06 22:36）**。`export var scroll_speed = 60.0`。`$Background.scroll_offset.y += scroll_speed * delta` |
| `Game.gd` | `_process(delta)` | **実装済み（2026-12-06 22:36）**。先に `try_fire(delta)`、続けて `scroll_background(delta)`。テンプレートコメント `# Called every frame...` は `_process` の直上に移り、手順15時点の取り残しは解消した |
| `Game.gd` | `_on_enemy_area_entered(area, enemy)` | **実装済み（2026-12-06 23:32）**。`area.get_parent() == $Bullets` なら `area` と `enemy` を `queue_free()`、`score += 100`、`update_ui()`。F5 でスコアが 100 ずつ増えることを確認済み |
| `Game.gd` | `_on_player_area_entered(area)` | **実装済み（手順21a `7ab6716`、ライフ0の遷移は22b `a860008`、BGM停止は25e `2bc349d`）**。`area.get_parent() == $Enemies` かつ `not $Player.is_invincible()` なら敵を消し、`lives -= 1`、`update_ui()`。残ライフがあれば `$Player.start_invincible()`。0 なら `Bgm.stop_bgm()` のあと `GameState.score = score` して `change_scene("res://scenes/GameOver.tscn")` |
| `Game.gd` | `update_ui()` | **実装済み（手順19の (a)）**。`var score = 0`、`var lives = 3`。`$UI/ScoreLabel.text = "Score: " + str(score)`、`$UI/LivesLabel.text = "Lives: " + str(lives)` |
| `GameOver.gd` | `_ready()` | **実装済み（手順22c、`c348264`）**。`$ScoreLabel.text = "Score: " + str(GameState.score)` |
| `GameOver.gd` | `_process(delta)` | **実装済み（手順22d、`f633d33`）**。`Input.is_action_just_pressed("shoot")` で `get_tree().change_scene("res://scenes/Title.tscn")` |
| `Bgm.gd` | `_ready()` | **実装済み（手順25c、`7304a45`。以前の手順23 `e61409b` は `_ready` で `play()` していた）**。本体は `pass`。Title では鳴らさない |
| `Bgm.gd` | `play_bgm()` | **実装済み（手順25a、`14aedd8`）**。`$AudioStreamPlayer.play()`。`_ready` の直下に置いた |
| `Bgm.gd` | `stop_bgm()` | **実装済み（手順25b、`f360596`）**。`$AudioStreamPlayer.stop()` |
| `GameState.gd` | スコアの保持（`var score = 0`） | **実装済み（手順22a、`d5315db`）**。Game → GameOver の受け渡しに使う |

UI は最初は Game.gd の `update_ui` に置き、ファイルが膨らんだら分ける。

---

## 5. 決定済み事項（旧・未決事項）

2026-12-06 にユーザーが決定した。実装に入る前の選択はこれで閉じる。

### 5.1 シグナル接続（area_entered など）

**決定: コード側で `connect()`。** `_ready()` やインスタンス直後に `connect("area_entered", self, "_on_...")` する。エディタの Node ドックでは接続しない。Cline は `.gd` だけ直せばよい。メソッド名を変えても `.tscn` がずれない。

### 5.2 export 変数の値

**決定: コードの既定値。** 例: `export var speed = 300`、`export var fire_interval = 0.15`。アタッチしただけで Phaser 由来の数値で動く。必要なら後から Inspector で上書きする。

### 5.3 BGM を Autoload にするか

**決定: Autoload。** `scenes/Bgm.tscn` を Autoload 名 `Bgm` で登録する。スコア受け渡し用に `GameState` も Autoload する。BGM はゲーム中のみ（手順25で確定）。`Bgm._ready` は `pass`。Game 入場で `Bgm.play_bgm()`、ゲームオーバーのシーン切り替え直前に `Bgm.stop_bgm()`。mp3 は `loop=true`、Autoplay オフ。手順23（`e61409b`）では `_ready` で `play()` していたが、Title から鳴り続けたためこの仕様に直した。

### 5.4 Player を KinematicBody2D にするか Area2D にするか

**決定: 自機・敵・弾はすべて Area2D。** 移動は `position += direction * speed * delta`、画面端は自機のみ clamp。ヒットは `area_entered` に揃える。KinematicBody2D と `move_and_slide` は使わない。

---

## 6. ステップ表

1ステップは「ユーザーがエディタで作る物」または「Cline の 1プロンプト 1ファイル 1関数」。ユーザーが「終わった」と言ったら、この bot が実ファイルを確認して状態を更新し、次のプロンプトを出す。

状態: 未着手 / 完了（必要なら「作業中」を追記する）。

Cline の確認コマンド（プロジェクトルートで、`対象.gd` を実際のファイル名に替える）:

```
powershell -NoProfile -File "C:\Users\dripc\Documents\AI-tools\godot3-check.ps1" scripts\対象.gd
```

### 6.1 準備（決定と、すでに済んでいること）

| 手順 | 担当（ユーザー/Cline） | 内容 | 完了条件 | 状態 |
|---|---|---|---|---|
| 0 | ユーザー | 未決事項と仕様の差分を決める | 決定がこのプランの 3節・5節と進捗ログに書かれている | 完了（2026-12-06） |
| 1 | ユーザー | Project Settings のウィンドウ 480×720、Stretch Mode 2d / Aspect keep | `project.godot` に幅 480、高さ 720、stretch/mode=2d、aspect=keep がある | 完了（2026-12-06 確認。メインシーン設定は手順9に残す） |
| 2 | ユーザー | Phaser 版の素材を `res://assets/` にコピーしインポートする | player.png / enemy.png / bg.png / audio/bgm.mp3 が同じサイズで存在する。bgm の Import は loop=true | 完了（2026-12-06 確認。画像 Filter は true のまま開始し、ぼけるなら後でオフ） |

### 6.2 最初のユーザー作業（シーン作成・加算ブレンド・Autoload）

手順3〜9は完了（ユーザーのエディタ作業は一段落）。シーン作成の手順には、完成時のノードツリー（名前・種類・親子）をテキスト図で添える（2026-12-06 ユーザー要望）。Cline 手順12・15・17〜25は完了。本体は完成（Phaser 版と同等の機能。BGM はゲーム中のみに見直した）。残るのは追加分（手順26・27）と「6.5 次の候補」。Cline はプロンプトごとに「＋ New Task」し、プロンプトへ `write_to_file は使わない` と書く。

| 手順 | 担当（ユーザー/Cline） | 内容 | 完了条件 | 状態 |
|---|---|---|---|---|
| 3 | ユーザー | Input Map に `shoot`（Space）を追加し、`Player.tscn` を作る（Area2D、scale 0.0625、判定 extents 12.8、加算ブレンド、空の `Player.gd` をアタッチ） | 実ツリーをこの bot に見せ、パスを確定した。Input Map の `shoot` は Space（physical_scancode 32）。scale はインスペクタ丸めで 0.063（許容） | 完了（2026-12-06 15:08） |
| 4 | ユーザー | `Enemy.tscn` を同様に作る（Area2D、加算ブレンド、空の `Enemy.gd`） | 実ツリーを確認してパス確定。scale はインスペクタ丸めで 0.063（許容）、z_index=1、blend_mode=Add、extents 12.8、スクリプトは `extends Area2D` | 完了（2026-12-06 18:14） |
| 5 | ユーザー | `Bullet.tscn` を作る（Area2D、8×8 黄、判定 extents 4、中心が原点、加算ブレンドは付けない、空の `Bullet.gd`） | 実ツリーを確認してパス確定。ルート z_index=2、ColorRect margin -4..4 色 #ffff00、extents 4、`Bullet.gd` はテンプレート（`extends Area2D`）のみ | 完了（2026-12-06 18:14） |
| 6 | ユーザー | `Title.tscn` を作り、空の `Title.gd` をアタッチ | 実ツリーを確認してパス確定。StartLabel は margin 0,340〜480,380、align=1（中央）、valign 未設定、フォントと色は既定。サイズ 24 用の DynamicFont は本体完成後 | 完了（2026-12-06 20:56） |
| 7 | ユーザー | `GameOver.tscn` を作り、空の `GameOver.gd` をアタッチ | 実ツリーを確認してパス確定。3ラベルは GameOver の直子。OverLabel は赤（modulate）、align/valign 中央。名前は `HintLabel`（`HIntLabel` ではない） | 完了（2026-12-06 21:12） |
| 8 | ユーザー | `Game.tscn` を作る（中央「SHOOTING」は置かない。背景、Player インスタンス位置 (240, 700)、Bullets、Enemies、UI、SpawnTimer、空の `Game.gd`） | 実ツリーを確認してパス確定。Cline 用パス: `Background/Layer`、`Player`、`Bullets`、`Enemies`、`UI/ScoreLabel`、`UI/LivesLabel`、`SpawnTimer`。BgSprite の scale は 0.938（丸め許容）、位置は (240, 360) | 完了（2026-12-06 22:09） |
| 9 | ユーザー | `Bgm.tscn` と空の `Bgm.gd` / `GameState.gd` を作り、Project Settings の AutoLoad に `Bgm` と `GameState` を登録する。メインシーンを Title.tscn にする。`GameState.gd` の中身は `extends Node` のみ（`var score = 0` はあとで Cline が足す） | 実ツリーと Autoload / メインシーンを確認してパス確定。`Bgm=*res://scenes/Bgm.tscn`、`GameState=*res://scripts/GameState.gd`、main_scene は `res://scenes/Title.tscn`。bgm.mp3.import は loop=true。AudioStreamPlayer は Autoplay オフ | 完了（2026-12-06 22:16） |

#### 手順3〜9の操作手順（エディタ）

Godot の起動: `C:\Users\dripc\Documents\Godot_v3.6.3-stable_win64.exe\Godot_v3.6.3-stable_win64.exe` を起動し、プロジェクト `shooting-godot` を開く。

**共通の注意**

- CollisionShape2D は、スケールした Sprite の子にしない。必ず Area2D の直子（Sprite / ColorRect の兄弟）にする。
- ユーザーが作る `.gd` の中身は `extends 型` だけにする。変数も関数も Cline が書く（`GameState.gd` の `var score = 0` も含む）。
- シグナルはエディタで接続しない。
- 作り終わったら、各シーンのノードツリー（名前と種類）をメモしてこの bot に見せる。
- シーン作成の手順には、必ず完成時のノードツリー（名前・種類・親子の入れ子）をテキスト図で添える（2026-12-06 ユーザー要望）。

**手順3. Input Map と Player.tscn**

完成時のノードツリー（確定済み）:

```
Player (Area2D)                    … スクリプト res://scripts/Player.gd
├── Sprite (Sprite)
└── CollisionShape2D (CollisionShape2D)
```

1. メニュー「Project」→「Project Settings」→「Input Map」タブを開く。
2. 上部の Action 欄に `shoot` と入力して Add。
3. `shoot` の右の「+」から Key を選び、スペースキーを押して登録する。Close する（`ui_up` / `ui_down` / `ui_left` / `ui_right` は最初から矢印キーなので、移動用にそのまま使う）。
4. 「Scene」→「New Scene」。ルートは「Other Node」から `Area2D` を選び、名前を `Player` にする。
5. Player を選んだ状態で子ノード `Sprite` を追加する（名前は `Sprite` のままでよい）。
6. Sprite の Inspector:
   - Texture に `res://assets/player.png` を入れる。
   - Transform の Scale を `x=0.0625`, `y=0.0625` にする（512px を 32px で表示）。
   - Z Index を `0` にする。
   - Material → 「空欄」の右から「New CanvasItemMaterial」を選ぶ。できたマテリアルをクリックして開き、**Blend Mode を Add** にする（Mix のままにしない）。これが画像の黒を消す設定。マテリアルはシーン内リソースのままでよい（共有 `.tres` にする必要はない）。
7. Player（Area2D）を選んだ状態で子ノード `CollisionShape2D` を追加する。Sprite の子になっていたら、ドラッグして Player の直子に戻す。
8. CollisionShape2D の Shape を「New RectangleShape2D」にし、開いて Extents を `x=12.8`, `y=12.8` にする（表示 32 の 80% = 25.6 の半分）。
9. メニュー「File」→「Save Scene As」で `res://scenes/Player.tscn` に保存する。
10. Player ルートを選び、Inspector のスクリプト欄から「New Script」。言語 GDScript、パス `res://scripts/Player.gd`、テンプレートは Empty。中身は次だけにして保存する。

```
extends Area2D
```

**手順4. Enemy.tscn**

完成時のノードツリー（確定済み）:

```
Enemy (Area2D)                     … スクリプト res://scripts/Enemy.gd
├── Sprite (Sprite)
└── CollisionShape2D (CollisionShape2D)
```

1. 新規シーン、ルートは `Area2D`、名前は `Enemy`。
2. 子の `Sprite` に `res://assets/enemy.png`、Scale `0.0625`、Z Index `1`。
3. Sprite の Material を「New CanvasItemMaterial」、**Blend Mode = Add**（自機と同じ。黒を加算で消す）。
4. 子の `CollisionShape2D` を Enemy の直子（Sprite の兄弟）にし、RectangleShape2D の Extents を `12.8`, `12.8`。
5. `res://scenes/Enemy.tscn` に保存する。
6. 空のスクリプト `res://scripts/Enemy.gd`（`extends Area2D` のみ）をアタッチする。

**手順5. Bullet.tscn**

完成時のノードツリー（確定済み）:

```
Bullet (Area2D)                    … スクリプト res://scripts/Bullet.gd、z_index = 2
├── ColorRect (ColorRect)
└── CollisionShape2D (CollisionShape2D)
```

1. 新規シーン、ルートは `Area2D`、名前は `Bullet`。
2. 子に `ColorRect` を追加する。Rect の Size を `x=8`, `y=8`、Position を `x=-4`, `y=-4`（中心が Area2D の原点になる）。Color を `#ffff00`（黄）。加算ブレンドは付けない。
3. 子の `CollisionShape2D` を Bullet の直子にし、RectangleShape2D の Extents を `4`, `4`。
4. ColorRect またはルートの Z Index が 2 になるようにする（ルートか ColorRect のどちらか一方でよい。作った位置を bot に伝える）。
5. `res://scenes/Bullet.tscn` に保存する。
6. 空のスクリプト `res://scripts/Bullet.gd`（`extends Area2D` のみ）をアタッチする。

**手順6. Title.tscn**

完成時のノードツリー（確定済み）:

```
Title (Node2D)                     … スクリプト res://scripts/Title.gd
└── StartLabel (Label)
```

1. 新規シーン、ルートは `Node2D`、名前は `Title`。
2. 子に `Label`、名前は `StartLabel`。Text は `PRESS SPACE TO START`。フォントサイズは 24 相当、色は白。Align / Valign を中央にし、Rect の位置を画面中央（480×720 の中央、座標 240, 360 付近）に置く。
3. `res://scenes/Title.tscn` に保存する。
4. 空のスクリプト `res://scripts/Title.gd`（`extends Node2D` のみ）をアタッチする。

**手順7. GameOver.tscn**

完成時のノードツリー（確定済み）:

```
GameOver (Node2D)                  … スクリプト res://scripts/GameOver.gd
├── OverLabel (Label)
├── ScoreLabel (Label)
└── HintLabel (Label)
```

3つの Label はすべて GameOver の直子（兄弟）。名前は `HintLabel`（`HIntLabel` ではない）。

1. 新規シーン、ルートは `Node2D`、名前は `GameOver`。
2. 子 Label `OverLabel`: テキスト `GAME OVER`、サイズ 32 相当、色は赤。画面中央より少し上。
3. 子 Label `ScoreLabel`: テキスト `Score: 0`、サイズ 24 相当、色は白。その下。
4. 子 Label `HintLabel`: テキスト `PRESS SPACE TO RETURN`、サイズ 20 相当、色は白。さらに下。
5. `res://scenes/GameOver.tscn` に保存する。
6. 空のスクリプト `res://scripts/GameOver.gd`（`extends Node2D` のみ）をアタッチする。

**手順8. Game.tscn（中央に「SHOOTING」は置かない）**

完成時のノードツリー（確定済み）:

```
Game (Node2D)                      … スクリプト res://scripts/Game.gd
├── Background (ParallaxBackground)
│   └── Layer (ParallaxLayer)
│       └── BgSprite (Sprite)
├── Player (Instance of Player.tscn)
├── Bullets (Node2D)
├── Enemies (Node2D)
├── UI (CanvasLayer)
│   ├── ScoreLabel (Label)
│   └── LivesLabel (Label)
└── SpawnTimer (Timer)
```

BgSprite の Position は (240, 360)。Player の (240, 700) をコピーしない。

1. 新規シーン、ルートは `Node2D`、名前は `Game`。
2. 背景:
   - 子に `ParallaxBackground`、名前は `Background`。
   - その子に `ParallaxLayer`、名前は `Layer`。Inspector の Motion → Mirroring を `x=0`, `y=720` にする（bg.png を 0.9375 倍すると高さがちょうど 720 になる）。
   - Layer の子に `Sprite`、名前は `BgSprite`。Texture は `res://assets/bg.png`。Scale は `x=0.9375`, `y=0.9375`。画面 480×720 を覆う位置にする（Centered がオンなら Position は 240, 360 が目安）。Z は後ろ（ParallaxBackground は通常いちばん後ろに描画される）。
   - 加算ブレンドは背景には付けない。
3. ファイルシステムから `Player.tscn` を Game の子にドラッグしてインスタンスする。名前は `Player`、Position を `x=240`, `y=700` にする。
4. 子 `Node2D` を2つ追加し、名前を `Bullets` と `Enemies` にする（最初は空でよい）。
5. 子に `CanvasLayer`、名前は `UI`。Layer を `1` など、ゲーム物より前の値にする。
   - UI の子 Label `ScoreLabel`: 位置 (10, 10)、テキスト `Score: 0`、サイズ 20 相当、色は白。
   - UI の子 Label `LivesLabel`: テキスト `Lives: 3`、サイズ 20 相当、色は白。右上に寄せる（Align を右、Rect の右端を x=470 付近、y=10）。
6. Game の直子に `Timer`、名前は `SpawnTimer`。Wait Time は `1.0`、Autostart はオフ、One Shot はオフ（ループ）。タイムアウトのシグナルはエディタで接続しない。
7. `res://scenes/Game.tscn` に保存する。
8. 空のスクリプト `res://scripts/Game.gd`（`extends Node2D` のみ）をアタッチする。

**手順9. BGM Autoload、GameState、メインシーン**

完成時のノードツリー（Bgm。GameState はシーンなしのスクリプトのみ）:

```
Bgm (Node)                         … スクリプト res://scripts/Bgm.gd（`extends Node` のみ）
└── AudioStreamPlayer (AudioStreamPlayer)
```

1. 新規シーン、ルートは `Node`、名前は `Bgm`。
2. 子に `AudioStreamPlayer`（名前はそのままでよい）。Stream に `res://assets/audio/bgm.mp3` を入れる。Autoplay はオフ。Import で loop=true 済みなので、ループはリソース側で有効なはず（再生時にループしなければ、あとで `Bgm.gd` の `play_loop()` で `stream.loop = true` を足す）。
3. `res://scenes/Bgm.tscn` に保存し、空の `res://scripts/Bgm.gd`（`extends Node` のみ）をルートにアタッチする。
4. スクリプト単体で `res://scripts/GameState.gd` を作る（シーンは不要）。中身は次だけにする。`var score = 0` は書かない（あとで Cline が足す）。

```
extends Node
```

5. 「Project」→「Project Settings」→「AutoLoad」タブを開く。
   - Path に `res://scenes/Bgm.tscn` を選び、Name が `Bgm` であることを確認して Add。Enable（または Enable Singleton）をオンにする。
   - 同様に Path に `res://scripts/GameState.gd`、Name は `GameState` で Add し、Enable をオンにする。
6. 「Project」→「Project Settings」→「Application」→「Run」→「Main Scene」に `res://scenes/Title.tscn` を設定する。
7. 設定を閉じ、F5 で実行して Title の「PRESS SPACE TO START」が見えることだけ確認する（Space での遷移はまだ動かなくてよい）。

手順9まで終わったら、Bgm の実ノードツリーと Autoload / メインシーンの設定をこの bot に見せる。確認して plan のパスを確定する。

### 6.3 Cline の実装手順（本体）

Cline 手順12・15・17〜25は完了。本体は完成（Phaser 版と同等の機能。BGM はゲーム中のみ）。

| 手順 | 担当（ユーザー/Cline） | 内容 | 完了条件 | 状態 |
|---|---|---|---|---|
| 10 | Cline | `Player.gd` の `_ready()` のみ | 構文チェックを通し、出力を貼る。他関数は触らない | 未着手（`export var speed` は手順11で追加済み。`_ready` は `pass` のまま） |
| 11 | Cline | `Player.gd` の移動（矢印、速度 300、clamp） | エディタ実行で自機だけ矢印移動でき、画面外に出ない。構文チェック出力あり | 完了（2026-12-06 15:08）。godot3-check OK=1 FAIL=0 TOTAL=1。手順10およびユーザー手順4〜9より先に実施 |
| 12 | Cline | `Title.gd` の Space（`shoot`）で Game へ遷移する関数 | Title → Game に入れる。入力は1か所。構文チェック出力あり。`Input.is_action_just_pressed("shoot")` で `get_tree().change_scene("res://scenes/Game.tscn")`（`_process`） | 完了（2026-12-06 22:20） |
| 13 | Cline | `Enemy.gd` の `_ready()`（速度 100 の初期化） | 構文チェック出力あり | 未着手（`export var speed` は手順14で追加済み。`_ready` は `pass` のまま） |
| 14 | Cline | `Enemy.gd` の下方向等速移動と画面外 `queue_free()`（振動なし） | 手動で置いた敵が下に動き、画面下で消える。構文チェック出力あり | 完了（2026-12-06 18:14）。`export var speed = 100.0`、`position.y += speed * delta`、`y > 752` で `queue_free()`。godot3-check 一括 OK=3 FAIL=0 TOTAL=3。手順13およびユーザー手順6〜9より先に実施 |
| 15 | Cline | `Game.gd` の `spawn_enemy()`（X 16〜464、Y -32）とタイマー開始 | 1秒ごとに敵が出る。構文チェック出力あり | 完了（2026-12-06 22:20、2プロンプト）。`EnemyScene` preload と `spawn_enemy`、続いて `_ready` で `randomize()` / `$SpawnTimer.connect("timeout", self, "spawn_enemy")` / `start()`。構文チェック OK=1 FAIL=0 TOTAL=1。`spawn_enemy` 直上にテンプレートの `# Called every frame...` が残っている（手順18で整理） |
| 16 | Cline | `Bullet.gd` の移動と画面外削除（速度 500 で上へ、y < -10） | 構文チェック出力あり | 完了（2026-12-06 20:56）。`export var speed = 500.0`、`position.y -= speed * delta`、`y < -10` で `queue_free()`。godot3-check 一括 OK=4 FAIL=0 TOTAL=4 |
| 17 | Cline | `Game.gd` の `fire_bullet()` と `try_fire(delta)`（長押し 0.15 秒ごと） | 押しっぱなしで 0.15 秒ごとに黄色い弾が出る。構文チェック出力あり。発射位置は `$Player.position + Vector2(0, -16)`（この手順の指定。Phaser 版は y-20） | 完了（2026-12-06 22:36）。`BulletScene` preload、`fire_bullet()`、`export var fire_interval = 0.15`、`var fire_cooldown = 0.0`、`try_fire(delta)`（`Input.is_action_pressed("shoot")`） |
| 18 | Cline | `Game.gd` の `scroll_background(delta)` と、`_process` から `try_fire` / `scroll_background` を呼ぶ処理（毎秒 60px） | 背景が連続して下に流れる。構文チェック出力あり | 完了（2026-12-06 22:36）。`export var scroll_speed = 60.0`、`$Background.scroll_offset.y += scroll_speed * delta`、`_process` は `try_fire` のあと `scroll_background`。構文チェック OK=1。テンプレートコメントは `_process` 直上へ（取り残しは解消）。この回に `spawn_enemy` がファイル末尾へ移った |
| 19 | Cline | `Game.gd` の弾×敵ヒット（両方消し、スコア +100、`update_ui`）。`connect()` はコード側 | 弾を当てると敵が消えスコアが増える。3プロンプトに分割: (a) `var score = 0`、`var lives = 3`、`update_ui()` (b) `_on_enemy_area_entered(area, enemy)` (c) `spawn_enemy` 内で `connect("area_entered", ..., [enemy])` | 完了（2026-12-06 23:32）。(c) まで実装済み。ユーザーが F5 でスコアが 100 ずつ増えることを確認 |
| 20a | Cline | `Player.gd` に `var invincible = false`（`export var speed` の直後）と、末尾に `func is_invincible(): return invincible` | フラグを参照できる。構文チェック出力あり。`write_to_file は使わない` | 完了（`bb7f869`）。字下げはあとから `77de08e` でタブに修正 |
| 20b | Cline | `Player.gd` の `start_invincible()`（2秒、alpha 0.3 で点滅、`yield` で待つ） | 単体で呼べば点滅して2秒で戻る。構文チェック出力あり | 完了（`cf05d54`）。`for i in range(10)`、各状態 0.1 秒の `yield` |
| 21a | Cline | `Game.gd` に `_on_player_area_entered(area)` を追加 | 自機が敵に当たるとライフが減り、無敵中は無視する。構文チェック出力あり | 完了（`7ab6716`）。`area.get_parent() == $Enemies and not $Player.is_invincible()` なら敵を消し、`lives -= 1`、`update_ui()`、残ライフがあれば `$Player.start_invincible()` |
| 21b | Cline | `Game.gd` の `_ready` で `$Player.connect("area_entered", self, "_on_player_area_entered")` | 自機の `area_entered` がつながる。構文チェック出力あり | 完了（`e6afd03`） |
| 22a | Cline | `GameState.gd` に `var score = 0` を追加 | Game → GameOver の受け渡し用変数がある。構文チェック出力あり | 完了（`d5315db`） |
| 22b | Cline | `Game.gd` の `_on_player_area_entered` で、ライフ 0 なら `GameState.score = score` して GameOver へ | 3回当たると GameOver に行く。構文チェック出力あり | 完了（`a860008`）。`Bgm.stop_bgm()` は手順25e（`2bc349d`）で追加済み |
| 22c | Cline | `GameOver.gd` の `_ready` でスコアを表示 | `ScoreLabel` に `GameState.score` が出る。構文チェック出力あり | 完了（`c348264`）。`$ScoreLabel.text = "Score: " + str(GameState.score)` |
| 22d | Cline | `GameOver.gd` の `_process` でショットボタン（`shoot`）により Title へ戻る | Title に戻り、再開できる。構文チェック出力あり | 完了（`f633d33`）。`change_scene("res://scenes/Title.tscn")` |
| 23 | Cline | `Bgm.gd` の `_ready` で `$AudioStreamPlayer.play()` | 構文チェック出力あり | 完了（`e61409b`）。当時は Title から鳴り、止まらなかった。開始・停止は手順25で直し、`_ready` は `7304a45` で `pass` にした |
| 24 | ユーザー | 通しプレイ（移動・長押し連射・敵・背景スクロール・スコア・ライフ・無敵・BGM・リトライ） | 気づいた不具合を進捗ログに書く。この bot が実ファイルを確認して手順の完了を更新 | 完了（2026-12-07）。BGM 仕様の見直し後、手順25の F5 確認で本体完成 |
| 25a | Cline | `Bgm.gd` に `play_bgm()` を追加 | 呼べば BGM が再生される。構文チェック出力あり | 完了（`14aedd8`）。`$AudioStreamPlayer.play()`。`_ready` の直下に置いた |
| 25b | Cline | `Bgm.gd` に `stop_bgm()` を追加 | 呼べば BGM が止まる。構文チェック出力あり | 完了（`f360596`）。`$AudioStreamPlayer.stop()` |
| 25c | Cline | `Bgm.gd` の `_ready` 本体を `pass` にする | Title では鳴らない。構文チェック出力あり | 完了（`7304a45`） |
| 25d | Cline | `Game.gd` の `_ready` で `Bgm.play_bgm()` を呼ぶ | Game 入場で BGM が始まる。構文チェック出力あり | 完了（`fa608e8`） |
| 25e | Cline | `Game.gd` の `_on_player_area_entered` で、ゲームオーバーのシーン切り替え直前に `Bgm.stop_bgm()` を呼ぶ | ゲームオーバーで BGM が止まる。再プレイで重ならない。構文チェック出力あり | 完了（`2bc349d`）。`Bgm.stop_bgm()` のあと `GameState.score = score`、`change_scene` |

### 6.4 追加分（本体完成後。今は着手しない）

| 手順 | 担当（ユーザー/Cline） | 内容 | 完了条件 | 状態 |
|---|---|---|---|---|
| 26 | 未定 | 時間経過で敵の出現間隔を短くする（最短 0.3 秒）。数値の決め方は着手時に再確認 | 本体が手順25まで完了したあと、別途 plan に詳細を足してから始める | 追加分・未着手 |
| 27 | 未定 | 敵を倒したときの爆発演出。見た目とノードは着手時に決める | 同上 | 追加分・未着手 |

### 6.5 次の候補

- LLM 実験用の README（任意）
- 以前先送りしたフォントサイズ（Title / GameOver の Label。Godot 3 ではサイズ指定に `.ttf` の DynamicFont が必要）

Cline プロンプトは毎回次の型:

```
【対象】ファイルパスと関数名（1つだけ）
【原因】なぜその関数を足す／直すか（仕様の数値と確定済みノードパス）
【修正】その関数だけに入れる処理。Godot 3 構文のみ。他関数・.tscn は触らない
【確認】編集後に次を実行し、出力をそのまま貼る:
powershell -NoProfile -File "C:\Users\dripc\Documents\AI-tools\godot3-check.ps1" scripts\対象.gd
```

---

## 7. Phaser 版で起きた学び（git は無し）

`C:\Users\dripc\Documents\project\shooting` に `.git` は無かった。代わりに次を読んだ。

- 現行 `src/scenes/GameScene.js`（最終更新 2026-12-02 18:36:20）
- 古い `src/scenes/GameScene.js.bak`（2026-12-02 17:20:57）
- Cline ルール `phaser-comfyui.md`（当たり判定の節は 2026-12-02 11:24 頃のバックアップから存在、BGM とシーン切り替えの節は 2026-12-02 18:29 頃から存在。Player.js / GameScene.js の更新時刻と近い）

### 7.1 当たり判定と 512px 縮小

学び: Phaser の `body.setSize` は **元画像ピクセル** が基準で、`setDisplaySize` の倍率が後からかかる。表示の 32 をそのまま渡すと、512 画像では 32 × (32/512) ≈ **2px** の判定になる。

直し方（現行コードとルール）: `this.width * 0.8` のように元サイズからの割合で渡す。当たらないときは推測で直さず、Arcade の `debug: true` で枠を見てから原因を言う。

### 7.2 BGM とシーン切り替え

`GameScene.js.bak` は `this.sound.play('bgm', { loop: true })` だけで、GameOver へ `scene.start` するときに stop していない。

学び（ルール原文の要約）: `this.sound` はゲーム全体で共有され、`scene.start` しても鳴っている音は止まらない。`play` しっぱなしにしない。

現行の直し方:

1. 鳴らす前に `this.sound.stopAll()`（前のシーンの音が重ならないようにする）
2. `this.bgm = this.sound.add('bgm', { loop: true })` で参照を保持し `play()`
3. `scene.start('GameOverScene', ...)` の直前に `this.bgm.stop()`

### 7.3 その他、バックアップから分かること

- bak 側の `update()` は途中で壊れており、`handleBulletHit` が欠け、スコア加算の断片が `update` に残っている。現行は関数として分離されている。関数をまたいだ編集で壊れやすい、という教訓（Cline ルールにも「replace_in_file で関数を壊さない」がある）。
- bak のデバッグ描画は弾だけ。現行は敵（赤）と弾（青）の両方。
- group.create のあとで `setVelocityY(100)` しているのは、ルール「add / create の後に速度が初期化されることがあるので、setVelocity はその後に呼ぶ」と一致する。

---

## 8. 学びの Godot での注意点

- **当たり判定と scale**: Godot では CollisionShape2D の大きさは「今のノード空間の単位」。Sprite に scale 0.0625 を掛けた子に、表示ピクセル（12.8）で extents を入れると判定が極小になる。逆に、スケールしていない親に 512 基準（204.8）を入れると判定が画面より大きい。**CollisionShape2D はスケール済み Sprite の子にせず、Area2D の直子（Sprite の兄弟）にし、extents は表示サイズ 32 の 80% である 25.6 の半分（12.8）** で入れる。Cline には「元画像 512 の半分」を書かない。
- **BGM とシーン切り替え**: Autoload の AudioStreamPlayer はシーンを跨いでも生き残る（Phaser の `this.sound` と同じ）。手順23の `_ready` で `play()` すると Title から鳴り続けて止まらない。手順25で、Game 入場の `Bgm.play_bgm()` とゲームオーバー直前の `Bgm.stop_bgm()` に直し、`_ready` は `pass` にした。F5 で Title は無音、Game で開始、ゲームオーバーで停止、再プレイでも1本だけ先頭から鳴ることを確認した。
- **加算ブレンドとアルファ無し PNG**: player / enemy は 24bpp でアルファが無い。黒い余白は、ユーザーがエディタで CanvasItemMaterial の Blend Mode を Add にして消す。Cline はマテリアルをコードや `.tscn` で作らない。
- **1関数ずつ直す**: Phaser 版 bak は関数をまたいだ編集で GameScene が壊れている。Cline は関数をまたいで `replace_in_file` しない。編集前に必ず読む。
- **背景スクロールの置き場所**: Phaser 現行はスクロール更新が被弾処理に入っていた。Godot では `scroll_background`（毎フレーム）に置く。被弾関数に書かない。
- **グループ追加後の初期化**: 敵を `instance()` / `add_child()` したあとに速度や位置を付ける（Phaser の create 後 setVelocity と同じ）。
- **オーバーラップのコールバック**: 当たった後にしか呼ばれない。判定を広げる処理をコールバック内に書かない。形の大きさは CollisionShape2D で直す。接続は `connect()` で行う。
- **ラベルは兄弟、名前は正確に**: GameOver.tscn の初回作成で ScoreLabel / HintLabel が OverLabel の子になり、名前も `HIntLabel` になっていた。実ツリーを確認するときは、ラベルが親の直子（兄弟）であることと、ノード名の綴りがプランどおり（`HintLabel`）であることを見る。ずれていたら Cline に渡す前に直す。
- **追加は置き換えにしない**: 「末尾に追加」と言われたら、既存の行（コメントアウトされたテンプレート `_process` など）を SEARCH で置き換えない。既存は残してその後ろに足す。「残す」と指定されたものは消さない。2026-12-06 に Cline がテンプレート `_process` を `spawn_enemy` に置き換え、直上に `# Called every frame...` が残った。予防ルールを `C:\Users\dripc\Documents\Cline\Rules\godot3-shooting.md` に追記（バックアップ `.bak2`）。当該コメントは手順18で `_process` 直上に移り、取り残しは解消した。
- **関数を移動しない / 報告は差分どおりに書く**: 空行を入れる指示のために別の関数をファイル末尾などへ動かさない。報告は実際の差分どおりに書く（入れてない空行を「入れた」と書かない、関数順を変えて「そのまま残した」と書かない）。構文チェックは要約せず出力をそのまま貼る。2026-12-06 手順18で Cline がこれらを起こした。予防ルールを同ファイルに追記（バックアップ `.bak3`）。動作自体は問題なし。
- **ファイル全体を書き直さない / 長い会話では New Task**: 2026-12-06 手順19の connect プロンプトで、Cline が「ファイル全体を書き直さない」ルールがあるのに `write_to_file` で `Game.gd` を丸ごと作り直した。中身は正しかったが、空行が詰まり、改行が CRLF になり、構文チェックも SUMMARY だけを貼った。新しいルールは足さず、対策は **プロンプトごとに Cline の「＋ New Task」**（長い会話で `gpt-oss:20b` がルールを落とすため）と、プロンプトへ **`write_to_file は使わない`** と明記すること。

---

## 9. 学んだこと / トラブル記録

Godot 3.6 × ローカル LLM（Ollama `gpt-oss:20b` + Cline）で本体を進めたときの記録。

- **`--check-only -s` は Autoload を登録しない**: このため `GameState` などが「identifier not declared」という偽のエラーになる。`godot3-check.ps1` は通常起動＋`load()` に変更した（一時フォルダ `.check-tmp`。`CHECK_LOADED` の出力を見る）。
- **偽エラーが原因で Cline が `GameState.score` を `$GameState.score` に変えた**: 上記の偽陽性への対応。FAIL が出たら作業を止めるルールを足して直した。
- **Cline が read_file の行番号と、リテラルの `\t` を `Game.gd` に書き、コードを消したまま「完了」と報告した**: `git restore` でファイルを戻し、それを禁じるルールを足した。
- **Cline がスペースで字下げした**: タブを使うルールを足した。手順20bのあと `77de08e` で `is_invincible` の字下げをタブに直した。
- **Cline が `write_to_file` でファイル全体を書き直した**: 対策は、プロンプトごとに新しい Cline タスク（＋ New Task）を始め、`write_to_file` を禁止すること（手順19のときと同じ）。
- **ルールファイルの整理**: `godot3-shooting.md` を 13KB から 5KB に縮めた。3項目の報告テンプレート（【変えた関数】【チェック出力】【結果】）を先頭と末尾に置いた。バックアップは `C:\Users\dripc\Documents\AI-tools\rules-backup`。
- **効果**: プロンプトごとに新しいタスクを始め、各プロンプトの末尾に報告テンプレートを置くと、`gpt-oss:20b` の正確さがはっきり上がった。
- **手順25a〜25e は5本とも初回で通った**: いずれもプロンプトごとに新しいタスクを始めた。
- **挿入位置は「ファイルの末尾」より「X の直下」が良い**: 手順25a では、末尾指定ではなく「`_ready` の直下」としたところ、関数は末尾ではなく `_ready` の下に置かれた。
- **同じ行が2か所あるときは、検索文字列に `func` 行を含める**: そうすると、誤った方を触れずに済む。
- **Autoload の呼び出しには `$` を付けない、と明示する**: 以前の `$GameState` ミスを、この指定で防げた。

---

## 10. 進捗ログ

| 日時（Asia/Tokyo, UTC+9） | 内容 |
|---|---|
| 2026-12-06 14:23 以降 | Phaser 版ソース・素材・既存 plan.md・GameScene.js.bak・Cline ルール（学びの根拠）を読み、この plan.md を新規作成。Godot プロジェクトのコードには未着手。未決事項は未決定だった。 |
| 2026-12-06 | ユーザーが未決事項を決定。更新前に `plan.md.bak` を作成し、plan.md を更新した。決定: (1) 連射はスペース長押し 0.15 秒ごと (2) 背景は連続スクロール、速度は仮に毎秒 60px (3) 画像の黒は加算ブレンド（CanvasItemMaterial の Blend Mode = Add をユーザーがエディタで設定） (4) シグナルはコードの connect()、export はコード既定値、BGM は Autoload、自機・敵・弾は Area2D で画面端は clamp (5) ゲーム中の中央「SHOOTING」は出さない (6) 難易度アップと爆発は本体完成後の追加分 (7) 敵の「上下振動」は実装しない。Godot 実行ファイルは `C:\Users\dripc\Documents\Godot_v3.6.3-stable_win64.exe` フォルダ内、構文チェックは `powershell -NoProfile -File ""C:\Users\dripc\Documents\AI-tools\godot3-check.ps1"" scripts\対象.gd`。この時点でウィンドウ 480×720 と stretch 2d/keep、素材4ファイルのコピーは済み。次は手順3〜9のエディタ作業。 |
| 2026-12-06 15:08 | 実ファイル確認。手順3完了: Input Map に `shoot`（スペース、physical_scancode 32）。`scenes/Player.tscn` の実ツリーを確定（Player(Area2D, script=res://scripts/Player.gd) / Sprite(Sprite, texture player.png, scale 0.063＝インスペクタ丸めで許容, CanvasItemMaterial blend_mode=Add) / CollisionShape2D(RectangleShape2D extents 12.8,12.8, Player直子)）。Cline が `Player.gd` に `export var speed = 300.0` と `_process(delta)`（矢印キー、正規化なし、clamp X 12.8〜467.2 / Y 12.8〜707.2）を実装。godot3-check OK=1 FAIL=0 TOTAL=1。これに伴い手順11を完了とした。**手順の順序は表とずれた**: ユーザー手順4〜9および Cline 手順10（`_ready()` のみ）より先に、手順11（Player 移動）を実施した。手順10は未着手のまま（`_ready` は `pass` のみ。export は手順11で追加済み）。次のユーザー作業は手順4〜9。 |
| 2026-12-06 18:14 | 実ファイル確認。手順4完了: `Enemy.tscn` は Enemy(Area2D, script=res://scripts/Enemy.gd) / Sprite(z_index=1, scale 0.063＝丸め許容, CanvasItemMaterial blend_mode=Add, enemy.png) / CollisionShape2D(RectangleShape2D extents 12.8,12.8, Enemy直子)。手順14完了: Cline が `Enemy.gd` に `export var speed = 100.0` と `_process`（`position.y += speed * delta`、`y > 752` で `queue_free()`）を実装。`_ready` は `pass` のままなので手順13は未着手。手順5完了: `Bullet.tscn` は Bullet(Area2D, z_index=2, script=res://scripts/Bullet.gd) / ColorRect(margin -4..4, #ffff00) / CollisionShape2D(Rect extents 4, Bullet直子)。`Bullet.gd` はテンプレートのみ。手順16（弾の移動、速度 500 で上へ、`y < -10` で `queue_free()`）を作業中（次の Cline プロンプト）とした。godot3-check 一括 OK=3 FAIL=0 TOTAL=3。**順序のずれ**: 手順14を手順13およびユーザー手順6〜9より先に実施。手順16も表上は手順15のあとだが、Game.tscn（手順8）より先に弾移動だけ進める。次のユーザー作業は手順6（Title.tscn）。 |
| 2026-12-06 20:56 | 実ファイル確認。手順16完了: Cline が `Bullet.gd` に `export var speed = 500.0` と `_process`（`position.y -= speed * delta`、`y < -10` で `queue_free()`）を実装。手順6完了: `Title.tscn` は Title(Node2D, script=res://scripts/Title.gd、テンプレート) / StartLabel(Label, margin 0,340〜480,380, テキスト "PRESS SPACE TO START", align=1 中央、valign 未設定、フォントと色は既定)。Godot 3 でフォントサイズ 24 にするには .ttf の DynamicFont が必要なため、本体完成後に回す。godot3-check 一括 OK=4 FAIL=0 TOTAL=4。手順12（Title から Game への遷移）は `Game.tscn`（手順8）ができるまで待つ。次のユーザー作業は手順7（`GameOver.tscn`、作業中）。 |
| 2026-12-06 21:12 | 実ファイル確認。手順7完了: `GameOver.tscn` は GameOver(Node2D, script=res://scripts/GameOver.gd、テンプレート) / OverLabel(Label, margin 0,280〜480,320, "GAME OVER", modulate 赤, align/valign 中央) / ScoreLabel(Label, 0,340〜480,380, "Score: 0", align/valign 中央) / HintLabel(Label, 0,400〜480,440, "PRESS SPACE TO RETURN", align/valign 中央)。3ラベルはすべて GameOver の直子。**学び**: 初回は ScoreLabel と HIntLabel（綴りミス）が OverLabel の子になっていた。ユーザーが兄弟関係と名前（`HintLabel`）を直した。以降、ラベルが親の直子であることとノード名の綴りを実ツリーで確認してから Cline にパスを渡す。フォントサイズは Title と同様、本体完成後。godot3-check 一括 OK=5 FAIL=0 TOTAL=5。次のユーザー作業は手順8（`Game.tscn`、作業中）。 |
| 2026-12-06 22:09 | 実ファイル確認。手順8完了: `Game.tscn` は Game(Node2D, script=res://scripts/Game.gd、テンプレート) / Background(ParallaxBackground) / Layer(ParallaxLayer, motion_mirroring 0,720) / BgSprite(Sprite, bg.png, pos 240,360, scale 0.938＝丸め許容) / Player(Instance of Player.tscn, pos 240,700) / Bullets(Node2D) / Enemies(Node2D) / UI(CanvasLayer, layer 1) / ScoreLabel(Label, margin 10,10) / LivesLabel(Label, 370,10〜470,30, align 右) / SpawnTimer(Timer, wait 1, One Shot オフ, Autostart オフ, エディタでシグナル未接続)。Cline 用パス: `Background/Layer`、`Player`、`Bullets`、`Enemies`、`UI/ScoreLabel`、`UI/LivesLabel`、`SpawnTimer`。**学び**: 初回は BgSprite の Y が 700（Player の位置をコピー）になっていた。ユーザーが 360 に直した。背景の位置を自機と取り違えない。手順9の `GameState.gd` はユーザーが `extends Node` だけ作り、`var score = 0` は Cline が後から足す（`.gd` の中身は Cline が書く方針を維持）。シーン作成手順には完成時のノードツリー図を必ず添える（ユーザー要望）。次のユーザー作業は手順9（作業中）。手順12は `Game.tscn` 待ちを解除。 |
| 2026-12-06 22:16 | 実ファイル確認。手順9完了: `Bgm.tscn` は Bgm(Node, script=res://scripts/Bgm.gd、テンプレート extends Node) / AudioStreamPlayer(stream=res://assets/audio/bgm.mp3, Autoplay オフ)。`bgm.mp3.import` は loop=true。`GameState.gd` はテンプレート（extends Node、`var score` は未記載。Cline が後から足す）。`project.godot` は Autoload `Bgm=*res://scenes/Bgm.tscn`、`GameState=*res://scripts/GameState.gd`、main_scene `res://scenes/Title.tscn`。godot3-check 一括 OK=8 FAIL=0 TOTAL=8。ユーザーのエディタ手順3〜9はすべて完了。次は Cline 手順12（作業中）: `Title.gd` の `_process` で `Input.is_action_just_pressed("shoot")` なら `get_tree().change_scene("res://scenes/Game.tscn")`。手順12のあとに残る Cline 手順は表の順で 15 → 17 → 18 → 19 → 20 → 21 → 22 → 23（手順10・13の `_ready()` 専用は未実施のまま）。そのあと手順24（ユーザーの通しプレイ）。 |
| 2026-12-06 22:20 | 実ファイル確認。手順12完了: `Title.gd` の `_process` は `if Input.is_action_just_pressed("shoot"): get_tree().change_scene("res://scenes/Game.tscn")`。手順15完了（2プロンプト）: (a) `Game.gd` に `var EnemyScene = preload("res://scenes/Enemy.tscn")` と `spawn_enemy()`（`instance()`、`Vector2(rand_range(16, 464), -32)`、`$Enemies.add_child`）。Cline がコメントアウトされたテンプレート `_process` を置き換えて追加したため、`spawn_enemy` 直上に `# Called every frame. 'delta' is the elapsed time since the previous frame.` が残った。このコメントは手順18で `_process` を書くときに消す。予防ルール「「残す」と言われたものは消さない / 追加は置き換えにしない」を `C:\Users\dripc\Documents\Cline\Rules\godot3-shooting.md` に追記（バックアップ `.bak2`）。(b) `_ready()` に `randomize()`、`$SpawnTimer.connect("timeout", self, "spawn_enemy")`、`$SpawnTimer.start()`。構文チェック OK=1 FAIL=0 TOTAL=1。次は手順17の前半 `fire_bullet()`（作業中）: `BulletScene` preload、`$Player.position + Vector2(0, -16)` に生成して `$Bullets` に追加。`try_fire` はそのあと。 |
| 2026-12-06 22:36 | 実ファイル確認。手順17完了: `Game.gd` に `var BulletScene = preload("res://scenes/Bullet.tscn")`、`fire_bullet()`（`$Player.position + Vector2(0, -16)` を `$Bullets` に追加）、`export var fire_interval = 0.15`、`var fire_cooldown = 0.0`、`try_fire(delta)`（cooldown と `Input.is_action_pressed("shoot")`）。手順18完了: `export var scroll_speed = 60.0`、`scroll_background(delta)`（`$Background.scroll_offset.y += scroll_speed * delta`）、`_process` は `try_fire(delta)` のあと `scroll_background(delta)`。テンプレートコメント `# Called every frame...` は `_process` 直上にあり、手順15時点の取り残しは解消。**Cline のミス（動作は問題なし、構文チェック OK=1）**: (1) 入れてない空行を「入れた」と報告した。(2) 次のプロンプトで `spawn_enemy()` をファイル末尾へ移し（関数順が変わり、スペース1つの空行も残った）、「すべてそのまま残した」と書いた。チェック出力は貼らず要約した。予防ルール「関数を移動しない / 報告は差分どおりに書く」を `godot3-shooting.md` に追記（バックアップ `.bak3`）。次は手順19を3プロンプトに分割: (a) 作業中=`var score = 0`、`var lives = 3`、`update_ui()`（`$UI/ScoreLabel.text` と `$UI/LivesLabel.text`）(b) `_on_enemy_area_entered(area, enemy)` で `area.get_parent() == $Bullets` (c) `spawn_enemy` 内で `connect`（binds `[enemy]`）。 |
| 2026-12-06 23:32 | 実ファイル確認。手順19完了（(a)(b)(c)）。`spawn_enemy` で `enemy.connect("area_entered", self, "_on_enemy_area_entered", [enemy])`。`_on_enemy_area_entered` は `area.get_parent() == $Bullets` なら両方 `queue_free()`、`score += 100`、`update_ui()`。ユーザーが F5 でスコアが 100 ずつ増えることを確認。**Cline のミス**: connect のプロンプトで、既存の「ファイル全体を書き直さない」ルールがあるのに `write_to_file` で `Game.gd` を丸ごと作り直した。中身は正しかったが、空行が詰まり、改行が CRLF になった。チェック出力はまた SUMMARY だけを貼った。新しいルールは足さず、対策はプロンプトごとに Cline の「＋ New Task」（長い会話で `gpt-oss:20b` がルールを落とすため）と、プロンプトへ `write_to_file は使わない` と書くこと。Git: 公開リポジトリ https://github.com/teamoo24/shooting-godot を 2026-12-06 に作成し `master` へ push。`.gitignore` は `*.bak` を無視。方針は、確認済みの Cline 手順のたびにこの bot がコミットして push する。記録済みコミットは `8a21003`（手順19まで）と `5a5f6ae`（手順19完了、エディタが末尾改行を追加）。次は手順20a（作業中、プロンプト送信済み）: `Player.gd` に `var invincible = false` と `is_invincible()`。20b は `start_invincible()`（2秒、alpha 0.3、`yield`）。 |
| 2026-12-07 01:11 | 手順20b〜24完了を記録。コミット: `bb7f869`（20a）、`cf05d54`（20b）、`77de08e`（`is_invincible` の字下げをタブへ）、`7ab6716`（21a）、`e6afd03`（21b）、`d5315db`（22a）、`a860008`（22b）、`c348264`（22c）、`f633d33`（22d）、`e61409b`（23: `Bgm.gd` の `_ready` で `$AudioStreamPlayer.play()`）。ユーザーが 2026-12-07 に通しプレイし、次を確認した: 被弾でライフが減る、2秒間点滅して無敵、自機の弾は自機に当たらない、Title → Game → GameOver → Title のループが動きスコアとライフはリセットされる。BGM はシーンを跨いでも重ならずループする（Bgm Autoload、Autoplay オフ、mp3 import は `loop=true`）が、いまは Title から鳴り続けて止まらない。仕様を見直し、Game 入場で開始、ゲームオーバーで停止する（新しい手順25a〜25e、未着手）。本体の完成は手順25のあととする。学びとトラブルは 9節へ。次の候補は LLM 実験用 README（任意）と、先送りしたフォントサイズ。難易度アップと爆発は手順26・27（追加分）に繰り下げ。 |
| 2026-12-07 01:28 | 手順25完了。コミット: `14aedd8`（25a `play_bgm`）、`f360596`（25b `stop_bgm`）、`7304a45`（25c `_ready` を `pass`）、`fa608e8`（25d `Game._ready` で `Bgm.play_bgm()`）、`2bc349d`（25e ゲームオーバー直前に `Bgm.stop_bgm()`）。ユーザーが F5 で確認: Title は無音、Game 入場で BGM が始まり、ゲームオーバーで止まり、2回目も1本だけ先頭から鳴る。本体は完成（Phaser 版と同等の機能。BGM はゲーム中のみに見直した）。学び: 25a〜25e はプロンプトごとに New Task し、5本とも初回で通った。「ファイルの末尾」より「X の直下」が良く、25a の関数は `_ready` の下に置かれた。同じ行が2か所あるときは検索に `func` 行を含める。Autoload 呼び出しに `$` を付けない、と書いたことで以前の `$GameState` ミスを防げた。 |

以後、ユーザーが「終わった」と言った手順、実ファイルの確認結果、ルールに足した予防（足す前にルールをバックアップすること）をここに追記する。
