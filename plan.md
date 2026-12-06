# shooting-godot 開発プラン

作成日: 2026-12-06（Asia/Tokyo, UTC+9）  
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

- エンジンは **Godot 3.6**（Standard）。
- **Godot 4 構文は禁止**（`await` / `@onready` / `@export` / `CharacterBody2D` など）。
- Godot 3.x 構文のみ使う（`KinematicBody2D`、`move_and_slide(velocity)`、`yield`、`onready var`、`export var`）。
- Cline は `.tscn` / `.tres` を絶対に編集しない。
- ノードは、プロンプトに書いたパス（ユーザーがエディタで作った実ツリーを確認したパス）以外使わない。
- Cline への依頼は **1プロンプト 1ファイル 1関数**。テンプレートは【対象】【原因】【修正】【確認】。

---

## 2. Phaser 版の仕様（現行ソース準拠）

以下は **実際に読んだファイルの内容** を正とする。Phaser 版 `plan.md` と違う点、ソースに無い点は推測せず、「要確認」または「plan にあるが未実装」と書いた。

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

- Title は `keydown-SPACE` のリスナーと `update()` 内の `JustDown` の **両方** で `scene.start('GameScene')` している（`TitleScene.js`）。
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
| 連射 | **現行コードは Space の `JustDown`（押した瞬間に1発）**。押しっぱなし連射や 0.15 秒間隔の処理はソースに無い |

※ Phaser 版 `plan.md` には「スペース長押しで 0.15 秒ごと」とあり、手順2は [x] になっている。**現行ソースと不一致**。Godot でどちらに合わせるかは要確認。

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

時間経過で出現間隔を短くする処理（Phaser 版 `plan.md` 手順12、最短 0.3 秒）は **現行ソースに無い**（要確認：Godot 版に入れるか）。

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
| ゲーム中の「SHOOTING」 | 画面中央に常時表示（`GameScene.create`）。消す処理は無い。意図的か残骸かは要確認 |

### 2.9 背景

出典: `src/scenes/GameScene.js`。

| 項目 | 値 |
|---|---|
| 種類 | `tileSprite(240, 360, 480, 720, 'bg')`、depth -1 |
| テクスチャ | `bg.png` は 512 × 768。タイルスプライトの表示領域 480 × 720 はどちらも 2:3 なので、倍率は 480/512 = 720/768 = **0.9375** |
| スクロール | 現行ソースでは `this.bg.tilePositionY += 1` が **`handlePlayerHit` の末尾にだけ** ある。`update()` には無い。つまり **被弾したときだけ 1px ずれる** |

※ Phaser 版 `plan.md` 手順10は「tileSprite で bg.png を下へスクロール」とあるが未チェックで、連続スクロールの速度数値も plan・ソースのどちらにも無い。Godot で連続スクロールにするかは要確認（するなら速度も要確認）。

### 2.10 BGM

出典: 現行 `src/scenes/GameScene.js`。古い実装は `src/scenes/GameScene.js.bak`。

| 項目 | 現行の値 |
|---|---|
| ファイル | `public/assets/audio/bgm.mp3` |
| 読み込み | `GameScene.preload` で `this.load.audio('bgm', '/assets/audio/bgm.mp3')` |
| 再生 | `create()` でまず `this.sound.stopAll()`、次に `this.bgm = this.sound.add('bgm', { loop: true })`、`this.bgm.play()` |
| 停止 | ライフ 0 で GameOver に行く直前に `this.bgm.stop()` |
| Title / GameOver | BGM の読み込み・再生・停止は無い |

シーン切り替えで止まらない問題と直し方は「6. 学び」を参照。

実ファイルの長さ: 約 **29.936 秒**、ビットレート表示は 247kbps、ファイルサイズ 942304 バイト。Phaser 版 `plan.md` の素材コマンドは `-Seconds 60` だが、今あるファイルは約 30 秒（要確認というより、実物が 30 秒に近い）。

### 2.11 素材（実サイズと表示スケール）

実測は Windows の `System.Drawing.Image`（画像）と `System.Windows.Media.MediaPlayer`（音声）。いずれも 24bpp RGB（アルファチャンネルなし）。

| ファイル | 実サイズ | ゲーム内の使い方 | 表示スケール |
|---|---|---|---|
| `public/assets/player.png` | 512 × 512 px、162288 バイト、Format24bppRgb | `setDisplaySize(32, 32)` | 32/512 = 0.0625 |
| `public/assets/enemy.png` | 512 × 512 px、136120 バイト、Format24bppRgb | `setDisplaySize(32, 32)` | 32/512 = 0.0625 |
| `public/assets/bg.png` | 512 × 768 px、534611 バイト、Format24bppRgb | tileSprite 480 × 720 | 0.9375 |
| `public/assets/audio/bgm.mp3` | 約 29.936 秒、942304 バイト | ループ再生 | — |

アルファが無いため、黒い余白は通常の透明では消えない。現行 Phaser は自機・敵に **ADD ブレンド** を掛けている（黒は加算しても 0 なので、暗い背景の上では余白が見えにくい）。Godot でも同じ見た目にするなら、加算ブレンドか、画像側で黒を透明にするかの対応が必要（要確認）。

Phaser 版 `plan.md` にあった生成プロンプト（参考、実装仕様ではない）:

- player.png（512×512）: `flat 2D game sprite, top-down view, small white fighter jet pointing up, centered, simple shapes, plain black background, no text`
- enemy.png（512×512）: `flat 2D game sprite, top-down view, red alien spaceship pointing down, centered, simple shapes, plain black background, no text`
- bg.png（512×768）: `seamless vertical space background, dark blue, small stars, top-down, no planets, no text`

### 2.12 Phaser 版 `plan.md` との差分（実装しない／まだ無いもの）

現行ソースに無く、Phaser 版 `plan.md` にだけある（またはチェックと実装が食い違う）項目。Godot 版に入れるかはすべて要確認。

| 内容 | Phaser 版 plan.md | 現行ソース |
|---|---|---|
| 弾の連射 | 長押しで 0.15 秒ごと。手順2は [x] | `JustDown` で1発ずつ。0.15 秒の処理は無い |
| 被弾・無敵・ゲームオーバー | 手順6は [ ] | 実装済み |
| シーン遷移 | 手順8は [ ] | 実装済み |
| 画像置き換え | 手順9は [ ] | 実装済み（setDisplaySize） |
| 背景スクロール | 手順10は [ ]、「下へスクロール」 | 被弾時にだけ `tilePositionY += 1` |
| BGM ループ | 手順11は [ ] | 実装済み（stopAll + 参照保持 + シーン退出時に stop） |
| 難易度 | 時間経過で出現間隔を短く、最短 0.3 秒 | 無し（常に 1 秒） |
| 爆発パーティクル | 手順12/13（チェック項目が重複している） | 無し |

---

## 3. Godot 3 での対応設計

Godot 4 のノード・構文は使わない。以下のノード名とパスは **仮名案**。ユーザーがエディタで作ったあと、実ツリー（名前と種類）をこの bot に見せて確認し、確定してから Cline のプロンプトに書く。確定前に Cline へパスを書かない。

素材のコピー先は、ユーザーがエディタ作業のときに `res://assets/`（例: `res://assets/player.png` など）へ置く想定。この bot は shooting-godot の plan.md 以外を触らない。

### 3.1 シーン一覧

| シーンファイル（案） | 役割 | Phaser 対応 |
|---|---|---|
| `Title.tscn` | タイトル。Space でゲーム開始 | TitleScene |
| `Game.tscn` | ゲーム本体。背景、自機、弾・敵の入れ物、UI、出現タイマー | GameScene |
| `Player.tscn` | 自機（インスタンスして Game に置く） | Player.js |
| `Enemy.tscn` | 敵（出現のたびにインスタンス） | Enemy.js |
| `Bullet.tscn` | 弾（発射のたびにインスタンス） | Bullet.js |
| `GameOver.tscn` | ゲームオーバー。スコア表示、Space でタイトルへ | GameOverScene |
| （未決）BGM 用 Autoload | 採用する場合のみ | `this.sound` がゲーム全体で共有されていたことへの対応 |

メインシーンは Title。Project Settings のウィンドウは 480 × 720、Stretch の扱い（viewport / 2d など）はユーザーがエディタで決める（要確認。Phaser は固定 480×720）。

スコアを Game → GameOver へ渡す方法は、Godot 3 の `change_scene` には Phaser のような data 引数が無い。Autoload（薄い GameState）、あるいは BGM Autoload に乗せる、などが候補。未決事項と一緒に決める。

### 3.2 各シーンの想定ノードツリー（仮名）

`RectangleShape2D` の `extents` は Godot 3 では **半分のサイズ**（幅 25.6 なら extents は 12.8）。CollisionShape2D は **スケールした Sprite の子にしない**。Area / Body の直子にして、Sprite と兄弟にする（512px 縮小問題の Godot 側の予防。詳細は「7. 注意点」）。

#### Title.tscn（仮）

```
Title (Node2D)                    … スクリプト Title.gd
└── StartLabel (Label)            … 中央、テキスト "PRESS SPACE TO START"、24px 相当、白色
```

#### Game.tscn（仮）

```
Game (Node2D)                     … スクリプト Game.gd
├── Background (Sprite)           … bg.png。タイル／リージョンで縦スクロール。z_index = -1
├── CenterTitle (Label)           … "SHOOTING"（入れるかは要確認。現行 Phaser は出している）
├── Player (Instance of Player.tscn)  … 位置 (240, 700)
├── Bullets (Node2D)              … 弾の親
├── Enemies (Node2D)              … 敵の親
├── UI (CanvasLayer)              … 層をゲーム物より前に
│   ├── ScoreLabel (Label)        … 左上 (10, 10)、"Score: 0"、20px、白
│   └── LivesLabel (Label)        … 右上寄せ、"Lives: 3"、20px、白
└── SpawnTimer (Timer)            … wait_time = 1.0、loop（Autostart はエディタか _ready かは未決）
```

背景のスクロール実装（Sprite の region、ParallaxBackground 等）は、連続スクロールにするかが決まってからユーザーがノードを決める。

#### Player.tscn（仮）※ Player のルート種類は未決（KinematicBody2D or Area2D）

```
Player (KinematicBody2D または Area2D)   … スクリプト Player.gd
├── Sprite (Sprite)                     … player.png、scale = (0.0625, 0.0625)、z_index = 0
│                                         加算ブレンドは CanvasItemMaterial（blend_mode add）をユーザーが付ける想定
└── CollisionShape2D (CollisionShape2D) … RectangleShape2D、extents (12.8, 12.8)（見た目 32 の 80% = 25.6 の半分）
```

#### Enemy.tscn（仮）

```
Enemy (Area2D)                      … スクリプト Enemy.gd（敵同士・弾との overlap が主なので Area2D を推奨）
├── Sprite (Sprite)                 … enemy.png、scale = (0.0625, 0.0625)、z_index = 1、加算ブレンド
└── CollisionShape2D (CollisionShape2D) … RectangleShape2D、extents (12.8, 12.8)
```

#### Bullet.tscn（仮）

```
Bullet (Area2D)                     … スクリプト Bullet.gd
├── ColorRect (ColorRect)           … 8×8、色 #ffff00（または Polygon2D）。画像ファイルは使わない
└── CollisionShape2D (CollisionShape2D) … RectangleShape2D、extents (4, 4)
```

ColorRect の位置は中心が弾の原点になるよう、ユーザーがエディタで合わせる（rect なら位置を (-4, -4) にする、など）。確定した値をプロンプトに書く。

#### GameOver.tscn（仮）

```
GameOver (Node2D)                   … スクリプト GameOver.gd
├── OverLabel (Label)               … "GAME OVER"、32px 相当、赤、画面中央より少し上
├── ScoreLabel (Label)              … "Score: 0"、24px、白
└── HintLabel (Label)               … "PRESS SPACE TO RETURN"、20px、白
```

#### BGM Autoload を採用する場合（仮）

```
Bgm (Node)                          … スクリプト Bgm.gd、Project Settings で Autoload
└── AudioStreamPlayer (AudioStreamPlayer)  … stream に bgm.mp3、ループ
```

### 3.3 スクリプト一覧と関数一覧（案）

関数は「1プロンプトで1関数」に分解するための案。名前も確定前の仮。Cline に渡すときは、その時点で確定したノードパスだけを書く。

| スクリプト | 関数（案） | 内容 |
|---|---|---|
| `Title.gd` | `_ready()` | 必要ならラベル参照だけ確認する |
| `Title.gd` | `_process(delta)` または `_input(event)` | Space の押した瞬間で `Game.tscn` へ `change_scene` |
| `Player.gd` | `_ready()` | 参照の取得。速度などの export 既定値は 300 |
| `Player.gd` | `_physics_process(delta)` または `_process(delta)` | 矢印キーで移動。画面内に収める。斜め正規化は Phaser に合わせて行わない |
| `Player.gd` | `start_invincible()` | 無敵フラグを立て、2秒間アルファ点滅（0.3、0.2秒、往復）、終了で解除 |
| `Player.gd` | `is_invincible()` | フラグ参照（ヒット処理側から使う） |
| `Enemy.gd` | `_ready()` | 下方向の速度 100 を持たせる |
| `Enemy.gd` | `_process(delta)` | 下へ移動。`position.y > 720 + 32` で `queue_free()` |
| `Bullet.gd` | `_ready()` | 上方向の速度 500 を持たせる |
| `Bullet.gd` | `_process(delta)` | 上へ移動。`position.y < -10` で `queue_free()` |
| `Game.gd` | `_ready()` | タイマー開始、BGM 再生、シグナル接続（コード側にした場合）、スコア/ライフ初期化 |
| `Game.gd` | `_process(delta)` | Space の押した瞬間に弾を生成（現行 Phaser に合わせる場合）。背景の連続スクロールを入れるならここ（要確認） |
| `Game.gd` | `spawn_enemy()` | X を 16〜464 の乱数、Y = -32 で Enemy を Enemies の子に追加 |
| `Game.gd` | `fire_bullet()` | Player の位置から `(x, y - 20)` に Bullet を Bullets の子に追加 |
| `Game.gd` | `on_bullet_hit_enemy(...)` | 弾と敵を消し、スコア +100、UI 更新 |
| `Game.gd` | `on_player_hit_enemy(...)` | 無敵中は何もしない。そうでなければ敵を消し、ライフ -1、無敵開始。ライフ 0 なら BGM 停止して GameOver へ |
| `Game.gd` | `update_ui()` | Score / Lives テキストを更新 |
| `GameOver.gd` | `_ready()` | 渡されたスコアを Label に出す |
| `GameOver.gd` | `_process` または `_input` | Space で Title へ |
| `Bgm.gd`（採用時） | `play_loop()` | 再生前に他の音を止め、ループ再生 |
| `Bgm.gd`（採用時） | `stop_bgm()` | 停止。シーンを抜ける前に呼ぶ |
| （任意）`GameState.gd` | スコアの保持と受け渡し | GameOver へスコアを渡す方法として使う場合 |

UI を独立スクリプトに分ける必要は、現行 Phaser（`UI.js`）に合わせるならあり。Cline の負荷を下げるなら Game.gd に `update_ui` を置く方がステップが少ない。どちらにするかは未決に近いが、推奨は **最初は Game.gd に置き、ファイルが膨らんだら分ける**。

---

## 4. 未決事項（先に決める）

実装に入る前に、ユーザーが選ぶ。推奨は「Cline が `.tscn` を触らなくて済む」方向。

### 4.1 シグナル接続（area_entered など）

| 選択肢 | 内容 |
|---|---|
| A. エディタ側 | ユーザーが Godot エディタの Node ドックで接続する。メソッド名を Cline に正確に伝える。接続情報は `.tscn` に保存される |
| B. コード側（推奨） | `_ready()` で `connect("area_entered", self, "_on_...")` する。Cline は `.gd` だけ直せばよい |

推奨: **B**。分担（`.tscn` はユーザー、`.gd` は Cline）と相性が良い。エディタ接続にすると、Cline がメソッド名を変えたときに `.tscn` 側がずれ、Cline はそれを直せない。

### 4.2 export 変数の値

| 選択肢 | 内容 |
|---|---|
| A. エディタで入れる | ユーザーが Inspector で 300 や 100 を入れる。コードの既定が 0 だと、付け忘れで動かない |
| B. コードの既定値（推奨） | `export var speed = 300` のように Phaser の数値を既定にする。必要なら後からエディタで上書き |

推奨: **B**。ゲームはアタッチしただけで Phaser と同じ数値で動く。チューニングは後から Inspector でできる。

### 4.3 BGM を Autoload にするか

| 選択肢 | 内容 |
|---|---|
| A. Autoload（推奨） | `AudioStreamPlayer` を Autoload にし、`play_loop()` / `stop_bgm()` を明示的に呼ぶ。Phaser の「sound がゲーム全体で共有される」状態に近いが、止める責任を API に固定できる |
| B. 各シーンに AudioStreamPlayer | Game.tscn に置く。シーンを離れるとノードごと消えるので止まりやすいが、Title へ戻って再入場するときに二重再生しないよう、やはり停止・開始をコードで書く |

推奨: **A**。学び（シーンを跨いでも音が残る／重ねて鳴る）を、止める・鳴らす関数として先に固定できる。B でも「Game を抜ける前に必ず stop」を守れば足りる。

### 4.4 Player を KinematicBody2D にするか Area2D にするか

Phaser の自機は「速度で動き、ワールド境界にぶつかり、敵とは overlap（押し合いなし）」である。

| 選択肢 | 内容 |
|---|---|
| A. KinematicBody2D | `move_and_slide(velocity)` で動かす。画面端は壁の StaticBody、または移動後に座標を clamp。敵・弾とのヒットは子の Area2D か、相手側の `body_entered` が必要になり、ノードが一段増える |
| B. Area2D（推奨） | 敵・弾と同じ overlap の考え方。移動は `position += direction * speed * delta`、画面内は座標 clamp。シグナルは `area_entered` に揃えられる |

推奨: **B（Area2D）**。現行 Phaser が overlap 中心であること、ローカル LLM が KinematicBody2D と Area2D を混在させやすいことから、自機・敵・弾をすべて Area2D に揃える方が安全。画面端は clamp で再現する。

---

## 5. ステップ表

1ステップは「ユーザーがエディタで作る物」または「Cline の 1プロンプト 1ファイル 1関数」。ユーザーが「終わった」と言ったら、この bot が実ファイルを確認して状態を更新し、次のプロンプトを出す。

状態: 未着手 / 完了（必要なら「作業中」を追記する）。

| 手順 | 担当（ユーザー/Cline） | 内容 | 完了条件 | 状態 |
|---|---|---|---|---|
| 0 | ユーザー | 未決事項 4.1〜4.4 を決める。ついでに「連射 0.15 秒にするか」「背景を連続スクロールするか（するなら速度）」「中央の SHOOTING を出すか」「難易度・爆発を今やるか」も決める | 決定内容がこのプランの未決欄または進捗ログに書かれている | 未着手 |
| 1 | ユーザー | Project Settings: ウィンドウ 480×720、メインシーンを Title にする（Title がまだなら仮で後から設定でも可）。Godot 3.6 であること | 実行時の画面が 480×720。project.godot の feature が 3.x | 未着手 |
| 2 | ユーザー | Phaser 版の `player.png` / `enemy.png` / `bg.png` / `audio/bgm.mp3` を Godot プロジェクトの assets へコピーし、インポートする（Filter の要否は見た目を見て判断） | 4ファイルが res:// から参照できる。サイズが Phaser 版と同じであること | 未着手 |
| 3 | ユーザー | `Player.tscn` を仮ツリーどおり作る（ルート種類は手順0の決定に従う）。Sprite の scale 0.0625、CollisionShape2D は Sprite の兄弟、extents 12.8、加算ブレンド | ノードツリー（名前と種類）をこの bot に見せ、パスを確定した | 未着手 |
| 4 | ユーザー | `Enemy.tscn` を同様に作る（推奨は Area2D） | 実ツリーを確認してパス確定 | 未着手 |
| 5 | ユーザー | `Bullet.tscn` を作る（8×8 黄、判定 8×8、中心が原点） | 実ツリーを確認してパス確定 | 未着手 |
| 6 | ユーザー | `Title.tscn` を作り、スクリプト枠 `Title.gd` をアタッチ（中身はまだ空または pass でよい） | 実ツリーを確認してパス確定 | 未着手 |
| 7 | ユーザー | `GameOver.tscn` を作り、`GameOver.gd` をアタッチ | 実ツリーを確認してパス確定 | 未着手 |
| 8 | ユーザー | `Game.tscn` を作り、Player インスタンス・Bullets・Enemies・UI・Timer・背景を置く。`Game.gd` をアタッチ。位置 (240, 700) など数値を合わせる | 実ツリーを確認してパス確定。メインシーンまたは Title からの遷移先として使える | 未着手 |
| 9 | ユーザー | 手順0で Autoload を使う場合、Bgm（と必要なら GameState）を作り、Project Settings に登録 | Autoload が起動時に載る | 未着手 |
| 10 | Cline | `Player.gd` の `_ready()` のみ | 構文チェックを通し、出力を貼る。他関数は触らない | 未着手 |
| 11 | Cline | `Player.gd` の移動関数（矢印、速度 300、画面内に収める） | エディタ実行で自機だけ矢印移動できる。構文チェック出力あり | 未着手 |
| 12 | Cline | `Title.gd` の Space で Game へ遷移する関数 | Title → Game に入れる。構文チェック出力あり | 未着手 |
| 13 | Cline | `Enemy.gd` の `_ready()` または速度の初期化 | 構文チェック出力あり | 未着手 |
| 14 | Cline | `Enemy.gd` の移動と画面外 `queue_free()` | 手動で置いた敵が下に消え、画面下で消える。構文チェック出力あり | 未着手 |
| 15 | Cline | `Game.gd` の `spawn_enemy()`（X 16〜464、Y -32、1秒タイマー） | 1秒ごとに敵が出る。構文チェック出力あり | 未着手 |
| 16 | Cline | `Bullet.gd` の移動と画面外削除（速度 -500、y < -10） | 構文チェック出力あり | 未着手 |
| 17 | Cline | `Game.gd` の `fire_bullet()`（Space の JustDown、位置 y-20） | 自機から黄色い弾が上に出る。連射仕様は手順0の決定に従う。構文チェック出力あり | 未着手 |
| 18 | Cline | `Game.gd` の弾×敵ヒット（両方消し、スコア +100、UI 更新）。シグナルは手順0の決め方 | 弾を当てると敵が消えスコアが増える。構文チェック出力あり | 未着手 |
| 19 | Cline | `Player.gd` の `start_invincible()`（2秒、点滅） | 単体で呼べば点滅して2秒で戻る。構文チェック出力あり | 未着手 |
| 20 | Cline | `Game.gd` の自機×敵ヒット（無敵中は無視、ライフ -1、0 で GameOver） | 3回当たると GameOver に行く。構文チェック出力あり | 未着手 |
| 21 | Cline | `GameOver.gd` のスコア表示と Space で Title へ | スコアが出て、Title に戻り、再開できる。構文チェック出力あり | 未着手 |
| 22 | Cline | BGM の再生と、GameOver 遷移直前の停止（Autoload ならその API）。再生前に既存の音を止める | ゲーム中だけループし、GameOver / 再入場で重ならない。構文チェック出力あり | 未着手 |
| 23 | Cline | 背景スクロール（手順0で連続スクロールにした場合のみ。速度はそこで決めた値） | 決めた通りに動く。構文チェック出力あり | 未着手 |
| 24 | ユーザー | 通しプレイ（移動・発射・敵・スコア・ライフ・無敵・BGM・リトライ） | 気づいた不具合を進捗ログに書く。この bot が実ファイルを確認して手順の [完了] を更新 | 未着手 |

手順12以降の「難易度」「爆発」は、手順0で「今はやらない」なら表に追加しない。やることになったら、完了条件を数値つきで追記してから Cline に出す。

Cline プロンプトは毎回次の型:

```
【対象】ファイルパスと関数名（1つだけ）
【原因】なぜその関数を足す／直すか（仕様の数値と確定済みノードパス）
【修正】その関数だけに入れる処理。Godot 3 構文のみ。他関数・.tscn は触らない
【確認】編集後に構文チェックを実行し、出力をそのまま貼る
```

---

## 6. Phaser 版で起きた学び（git は無し）

`C:\Users\dripc\Documents\project\shooting` に `.git` は無かった。代わりに次を読んだ。

- 現行 `src/scenes/GameScene.js`（最終更新 2026-12-02 18:36:20）
- 古い `src/scenes/GameScene.js.bak`（2026-12-02 17:20:57）
- Cline ルール `phaser-comfyui.md`（当たり判定の節は 2026-12-02 11:24 頃のバックアップから存在、BGM とシーン切り替えの節は 2026-12-02 18:29 頃から存在。Player.js / GameScene.js の更新時刻と近い）

### 6.1 当たり判定と 512px 縮小

学び: Phaser の `body.setSize` は **元画像ピクセル** が基準で、`setDisplaySize` の倍率が後からかかる。表示の 32 をそのまま渡すと、512 画像では 32 × (32/512) ≈ **2px** の判定になる。

直し方（現行コードとルール）: `this.width * 0.8` のように元サイズからの割合で渡す。当たらないときは推測で直さず、Arcade の `debug: true` で枠を見てから原因を言う。

### 6.2 BGM とシーン切り替え

`GameScene.js.bak` は `this.sound.play('bgm', { loop: true })` だけで、GameOver へ `scene.start` するときに stop していない。

学び（ルール原文の要約）: `this.sound` はゲーム全体で共有され、`scene.start` しても鳴っている音は止まらない。`play` しっぱなしにしない。

現行の直し方:

1. 鳴らす前に `this.sound.stopAll()`（前のシーンの音が重ならないようにする）
2. `this.bgm = this.sound.add('bgm', { loop: true })` で参照を保持し `play()`
3. `scene.start('GameOverScene', ...)` の直前に `this.bgm.stop()`

### 6.3 その他、バックアップから分かること

- bak 側の `update()` は途中で壊れており、`handleBulletHit` が欠け、スコア加算の断片が `update` に残っている。現行は関数として分離されている。関数をまたいだ編集で壊れやすい、という教訓（Cline ルールにも「replace_in_file で関数を壊さない」がある）。
- bak のデバッグ描画は弾だけ。現行は敵（赤）と弾（青）の両方。
- group.create のあとで `setVelocityY(100)` しているのは、ルール「add / create の後に速度が初期化されることがあるので、setVelocity はその後に呼ぶ」と一致する。

---

## 7. 学びの Godot での注意点

- **当たり判定と scale**: Godot では CollisionShape2D の大きさは「今のノード空間の単位」。Sprite に scale 0.0625 を掛けた子に、表示ピクセル（12.8）で extents を入れると判定が極小になる。逆に、スケールしていない親に 512 基準（204.8）を入れると判定が画面より大きい。**CollisionShape2D はスケール済み Sprite の子にせず、Body/Area の直子（Sprite の兄弟）にし、extents は表示サイズ 32 の 80% である 25.6 の半分（12.8）** で入れる。Cline には「元画像 512 の半分」を書かない。
- **BGM とシーン切り替え**: Autoload の AudioStreamPlayer はシーンを跨いでも生き残る（Phaser の `this.sound` と同じ）。`play()` したまま `change_scene` しない。Game に入るとき既存再生を止めてからループ開始、Game を抜ける直前に stop。各シーンに置いた場合でも、抜ける前の stop を省略しない。
- **加算ブレンドとアルファ無し PNG**: player / enemy は 24bpp でアルファが無い。Phaser は ADD ブレンドで黒い余白を目立たなくしている。Godot でも CanvasItemMaterial の add、または画像の黒を透明化する（後者は素材変更なのでユーザー判断）。
- **1関数ずつ直す**: Phaser 版 bak は関数をまたいだ編集で GameScene が壊れている。Cline は関数をまたいで `replace_in_file` しない。編集前に必ず読む。
- **背景スクロールの置き場所**: Phaser 現行はスクロール更新が被弾処理に入っている。Godot で連続スクロールにするなら `_process` に置く。被弾関数に書かない。
- **グループ追加後の初期化**: 敵を `instance()` / `add_child()` したあとに速度や位置を付ける（Phaser の create 後 setVelocity と同じ）。
- **オーバーラップのコールバック**: 当たった後にしか呼ばれない。判定を広げる処理をコールバック内に書かない。形の大きさは CollisionShape2D で直す。

---

## 8. 進捗ログ

| 日時（Asia/Tokyo, UTC+9） | 内容 |
|---|---|
| 2026-12-06 14:23 以降 | Phaser 版ソース・素材・既存 plan.md・GameScene.js.bak・Cline ルール（学びの根拠）を読み、この plan.md を新規作成。Godot プロジェクトのコードには未着手。未決事項は未決定。 |

以後、ユーザーが「終わった」と言った手順、実ファイルの確認結果、ルールに足した予防（足す前にルールをバックアップすること）をここに追記する。
