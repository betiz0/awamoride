# Tasks

対象の挙動は `specs/terminal-input-box/spec.md`、方式は `design.md` の Decisions を参照。

## 1. 候補の描画

- [x] 1.1 `src/editor.almd` の `frame` から表示範囲の先頭を求める計算を `window_start` に取り出し、本文の表示に使う（Decision 5）。`almide test` で、`src/editor_test.almd` の表示窓に関する既存テストが期待値を変えずに通ることを確認する。
- [x] 1.2 `Frame` に `listed`、`frame` に `pick` を加え、選択マークと、選択中の候補を含む範囲を描く（Decision 2・5）。`src/editor_test.almd` の `frame` の呼び出しを更新し、26 件の候補で 9 件目と末尾を選んだ場合、高さ 5 行で 1 件だけ見える場合、高さ 4 行と幅 8 桁未満で `listed` が偽になる場合、色なしでマークが 1 行だけに付く場合のテストを追加して、`almide test` で通ることを確認する。

## 2. 選択と開閉

- [x] 2.1 `Box` に `pick` と `shut` を加え、編集、カーソル移動、履歴の呼び出し、下書きへの復帰での変化を実装する（Decision 1・4）。`src/editor_test.almd` に、`/` から `/m` への絞り込みで先頭に戻ること、`/opsx` から `/opsx-` で選択が保たれること、左右キーで開閉も選択も変わらないこと、履歴と下書きでは閉じ、Backspace で開くことのテストを追加して、`almide test` で通ることを確認する。
- [x] 2.2 `on_list_key` を加え、上・下・Tab・Esc を実装する（Decision 3）。`src/editor_test.almd` に、両端で回ること、本文・カーソル・履歴の位置が変わらないこと、Tab で選択中の候補名と空白になること、Esc で本文が残って閉じること、Enter では `none` を返し `on_key` が元の本文を送ることのテストを追加して、`almide test` で通ることを確認する。

## 3. 入力欄への組み込み

- [x] 3.1 `redrawn` が一覧の表示有無も返すようにし、`prompt` で一覧が見えているときだけ `on_list_key` を先に呼ぶ。`initial` が空でなければ閉じた状態で始める（Decision 2〜4）。`ci/input-box.py` に次のケースを追加し、`ci/check.sh` の「input box redraw」が通ることを確認する。
  - 80 桁 × 24 行で `/` を入力して下キーを 8 回押すと、`/yes` にマークが付き、一覧は 8 行、枠は 1 つで、事前の会話ログが元の順序で残る。先頭で上キーを押すと `/exit` が最後の行に見える。
  - `/m` で Esc を押すと本文が残って一覧の行が消え、上キーと下キーで履歴と `/m` を往復する。
  - 履歴 `first`、`/help`、`/model` を上下キーで往復する間、一覧が一度も出ない。
  - 80 桁 × 4 行で `/m` を入力して上キーを押すと履歴が呼び出され、`/mo` で Tab を押すと `/model ` になる。
- [x] 3.2 `ci/check.sh` の既存の擬似端末テストで Esc 2 回の `/rewind` が通ることを確認し、`/init` の依頼を `/rewind` で戻したとき、入力欄に `/init` が入り候補の一覧が出ないことを確認するケースを追加する。`ci/check.sh` で通ることを確認する。
- [x] 3.3 キー操作の案内を更新する。対象は `src/agent.almd` の `KEYS_HELP`、`README.md` の「Keys」、`README.ja.md` の「キー」、`src/editor.almd` 冒頭のコメントとし、候補が見えている間の上下キー・Tab・Esc を書く。README にある未コミットの変更は残す。`git diff` で 4 か所の内容が一致していることと、`almide check` が通ることを確認する。

## 4. 全体の確認

- [x] 4.1 `almide check`、`almide test`、`ci/check.sh` を実行し、既存の補完・選択メニュー・待機行・パイプ入力のテストも含めてすべて通ることを確認する。
- [x] 4.2 `openspec validate navigate-slash-suggestions --strict` が通ることを確認する。
