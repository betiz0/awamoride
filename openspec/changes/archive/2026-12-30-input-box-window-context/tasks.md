# Tasks

対象の挙動は `specs/terminal-input-box/spec.md`、窓の選び方と記録の項目は `design.md` を参照。

## 1. 表示窓をカーソル中心にする

- [x] 1.1 `src/editor_test.almd` に、20 行の端末（`room = 18`）で折り返さない 30 行の本文の 20 行目へカーソルを置いたとき、12 行目から 29 行目が `Frame.lines` に含まれ、カーソル行の下に 9 行見えることを検査するテストを先に追加し、変更前の `frame` では 20 行目が下端になって下の行が出ず、このテストが失敗することを確認する。次に `src/editor.almd` の `frame` で、本文が `room` 行を超えるときの窓の先頭を `int.min(int.max(lay.row - (room - 1) / 2, 0), int.max(0, list.len(lay.rows) - room))` に変え、`frame.line` は `lay.row - start` のまま再計算する。`almide test` でこのテストが通ることを確認する。
- [x] 1.2 画面に収まらない本文の末尾にカーソルがあるとき、最終行が表示範囲の下端に来ることを `src/editor_test.almd` のテストで確認する（spec の「長い入力の末尾で入力する」に対応）。既存の `src/editor_test.almd` の「frame fits wide text, pasted controls, hints and the cursor in a long history」と、`ci/input-box.py` の `resized` がそのまま通ることも確認する。
- [x] 1.3 `ci/input-box.py` に、20 行の端末で折り返さない 30 行の本文を開き、20 行目へカーソルを移すと、12 行目から 29 行目が画面上の枠内に現れ、カーソル行の下に 9 行見えることを検査するケースを追加する。`ci/check.sh` で、既存の `narrow`・`resized`・`resize_case` が通ることも含めて確認する。
- [x] 1.4 `ci/input-box.py` に次の PTY ケースを追加する。80x24 で 30 行の本文を開いて 20 行目へカーソルを移し、80x20 に縮めて左キーで再描画し、80x24 に戻してもう一度左キーで再描画する。各再描画の後に、画面の入力枠が 1 つだけであること、カーソルが 20 行目にあること、その下の行が見えること、会話ログが元の順序で残ることを検査する。`ci/check.sh` で通ることを完了条件にする。
- [x] 1.5 `src/editor_test.almd` に、4 行の端末（`room = 2`）で折り返さない 30 行の本文の 20 行目へカーソルを置いたとき、20 行目と 21 行目が `Frame.lines` に含まれ、カーソル行の下に 1 行見えることを検査するテストを追加する。`almide test` で通ることを確認する。

## 2. `Position` から端末の高さを外す

- [x] 2.1 `src/editor.almd` の `Position` を `(Int, Int, Int)`（幅・above・行数）にし、`wipe` の分割代入から高さを外す。`redrawn` の返り値と `prompt` の初回値 `(0, 0, 0)` を合わせ、`src/editor_test.almd` の `wipe` のテストを `editor.wipe((80, 2, 12), 3, 35)` に更新する。`almide test` で通ることを確認する。
- [x] 2.2 リサイズ後もカーソルと枠の先頭の相対位置が保たれるという前提を、`Position` と `wipe` のコメントに書く。あわせて `redrawn` 直前のコメント「The last draw owns (rows, columns, cursor offset, line count)」を、高さを除いた記録（幅・カーソル位置・行数）に合わせて直す。`almide check` で型が一致することを確認する。

## 3. 回帰確認

- [x] 3.1 `almide check`、`almide test`、`ci/check.sh` を実行し、入力欄・補完・選択メニュー・待機行・パイプ入力の既存テストが通ることを確認する。
- [x] 3.2 `openspec validate input-box-window-context --strict` を通す。
