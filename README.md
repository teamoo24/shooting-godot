# shooting-godot

練習用の縦シューティングを Godot 3.6.3 で作り直したプロジェクトです。ゲームの GDScript はすべてローカル LLM（Ollama `gpt-oss:20b` ＋ VS Code Cline）が書き、シーン（`.tscn` / `.tres`）は人がエディタで作りました。

## 遊び方

- 移動: カーソルキー（Godot 標準の入力アクション `ui_left` / `ui_right` / `ui_up` / `ui_down`）
- ショット / 決定: スペース（入力アクション `shoot`）
- 画面の流れ: タイトル → ゲーム → ゲームオーバー → タイトル
- ライフは 3。敵を弾で倒すと 100 点。被弾すると 2 秒間無敵（点滅）になります
- BGM はゲーム中のみ鳴り、ゲームオーバーで止まります

タイトルは「PRESS SPACE TO START」、ゲームオーバーは「GAME OVER」「Score: …」「PRESS SPACE TO RETURN」を表示します。

## 動かし方

Godot 3.6.x（Standard）でこのプロジェクトを開き、F5 で実行します。

## 実験のねらい

目的はゲームを完成させることより、ローカル LLM を育てること、そして『`.tscn` / `.tres` は人がエディタで作り、`.gd` は Cline が書く』分担が使えるかを確かめることです。

先に Phaser 版の練習用縦シューティングがありました。2026年11月末〜12月初めに Godot 4 で同じ分担を試しましたがうまくいかず、3 と 4 の構文が混ざるのを避けるため、今回は Godot 3 で再挑戦しています。

## 役割分担

- 人: Godot エディタで `.tscn` / `.tres` を作る。Cline はこれらのファイルを編集しない
- Cline: `.gd` だけを書く。依頼は **1プロンプト 1ファイル 1関数**。テンプレートは【対象】【原因】【修正】【確認】
- 確認: Cline の報告を受けたあと、実ファイルを `git diff` と構文チェックスクリプトで確認し、手順ごとにコミットする

## うまくいったコツ

- プロンプトごとに Cline の新しいタスク（＋ New Task）を始める
- 完了報告を 3 項目に固定する（【変えた関数】【チェック出力】【結果】）
- 挿入位置は「ファイルの末尾」より「X の直下」と書く
- 同じ行が 2 か所あるときは、検索文字列に `func` の行を含める
- Autoload（`Bgm` や `GameState`）の呼び出しに `$` を付けない、と明示する
- この進め方で、BGM の作り直し（手順 25a〜25e）は 5 本とも初回で通った

## つまずいたこと

- Godot の `--check-only -s` は Autoload を登録しないため、「identifier not declared」という偽のエラーが出た。チェックスクリプトは通常起動＋`load()` に変更した
- その偽エラーへの対応で、Cline が `GameState` を `$GameState` に書き換えたことがあった
- Cline が `read_file` の行番号や、リテラルの `\t` をソースに書き、コードを消したまま「完了」と報告したことがあった（`git restore` で戻した）
- 字下げをスペースにしたことがあり、タブに直した
- `write_to_file` でファイル全体を書き直したことがあった。既存ファイルでは使わないようにした

## 構成

```
scenes/
  Title.tscn      タイトル。スペースでゲーム開始
  Game.tscn       ゲーム本体（背景、自機、弾・敵の入れ物、UI、出現タイマー）
  Player.tscn     自機
  Enemy.tscn      敵
  Bullet.tscn     弾
  GameOver.tscn   ゲームオーバー。スコア表示、スペースでタイトルへ
  Bgm.tscn        Autoload。BGM 用の AudioStreamPlayer
scripts/
  Title.gd        タイトルの入力とシーン切り替え
  Game.gd         敵の出現、射撃、背景スクロール、スコア・ライフ、当たり判定
  Player.gd       移動と無敵
  Enemy.gd        下方向への移動
  Bullet.gd       上方向への移動
  GameOver.gd     スコア表示とタイトルへ戻る
  Bgm.gd          BGM の再生・停止（Autoload）
  GameState.gd    シーンをまたいでスコアを渡す（Autoload）
assets/
  player.png / enemy.png / bg.png / audio/bgm.mp3
```

## 素材

画像と BGM は、以前作った Phaser 版プロジェクトの素材を使っています。

素材のライセンス: 自作（ComfyUI で生成）

## 環境

- Godot 3.6.3（Standard）
- Ollama `gpt-oss:20b`
- VS Code Cline 4.1.28
- Windows
