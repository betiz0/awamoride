# Proposal

## Why

`/model` の一覧で上下キーを押すと、端末幅より長い操作ガイドが自動折り返しされ、前の描画分行が置き換わらず行が増えていく。`/model`、`/thinking`、許可確認メニューは旧来の `drawing()`/`erase()` 経路にあり、入力欄・スラッシュ候補だけが現在の端末サイズと折り返しを扱う `redrawn()`/`wipe()` 経路を使っている。この二重構造が、画面ごとに再描画の品質と不具合の再現条件を違えている。

## What Changes

- 対話入力を描画する5画面（通常入力欄、スラッシュ候補、`/model`、`/thinking`、許可確認メニュー）を、単一の動的描画経路に統一する。
- 画面ごとの純粋な `Frame` 組み立てと、端末への描画（現在寸法の一度の取得、同じ寸法を消去と組み立てに使う折り返し抑制、前回領域の消去、カーソル復元、終了時の消去）を分離する。
- 各画面を閉じるときも、その画面が描画した行だけを消去し、会話ログやスクロール履歴を破壊しない。幅が縮んだときは、入力欄の現行規則を維持し、一覧・確認メニューも現在カーソルより下の前回行を消去して新しい行を描く。
- 既存のキー操作・選択・履歴・補完・送信の仕様は変更しない。
- 旧来の `drawing()`/`erase()` を対話入力画面から排除し、重複した再描画ロジックを削除する。

## Capabilities

### New Capabilities

- `interactive-ui-rendering`: 対話入力の5画面が、端末サイズと折り返しを考慮して同じ規則で動的に再描画され、行の増加・残像・会話ログの破壊なしに選択・編集・終了できるようにする。

### Modified Capabilities

<!-- 既存の terminal-input-box の要件は変更せず、新しい共通描画能力として追加する。 -->

## Impact

- `src/editor.almd`: 共通 `Frame` 組み立て、`redrawn()`/`wipe()`/`paint()` への統合、`choose()`/`pick()` の描画経路変更、旧 `drawing()`/`erase()` の削除。
- `src/editor_test.almd`: 共通描画の純粋関数テスト、狭い端末・リサイズ・折り返し・終了時の消去テスト。
- `ci/input-box.py` と `ci/check.sh`: 既存の画面再現を `/model`、`/thinking`、許可確認へ拡張し、縮小直後の終了、改行・制御文字を含む貼り付け、Tab・履歴・送信、画面と履歴の順序を検証する。
- `src/asking.almd`、`src/openspec.almd`、`src/agent.almd` は呼び出し側として影響を受けるが、外部 API やキー仕様の破壊的変更は予定しない。
- 既存の `terminal-input-box`、`model-selection`、`request-completion`、`waiting-line` の仕様は維持する。
