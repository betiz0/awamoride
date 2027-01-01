# Tasks

## 1. 共通動的レンダラー

- [x] 1.1 `src/editor.almd` で既存 `redrawn()` を一般化し、`Frame` と `Position` を受け取る共通動的レンダラーを作成する。現在寸法を一度取得して同じ寸法を `Frame` 組み立てと `wipe()` に渡し、折り返し抑制と解除を共通出力処理で行う。既存 `prompt` を同じ経路に接続し、`almide test` で入力欄の再描画テストが全て通ることを確認する。
- [x] 1.2 既存 `menu()` と `pick_lines()` を `menu_frame()` / `pick_frame()` の `Frame` 組み立てへ改修し、`window_of()` を再利用する。質問・選択肢・検索欄・操作ガイド・ラベルは `textbox.single_line()` で単一行化してから `ui.fit()` で幅を制限し、装飾はその後に適用する。ただし既存の強調範囲は変更しない。特に、質問は淡色の `⎿` と太字のタイトル、選択行は番号を含む行全体のシアン、非選択行は番号だけの淡色と本文、検索欄は印と本文の区別、無効行は印とラベルの別々な淡色、注記は淡色を維持する。35・80・120桁、高さ1・2行、検索結果0件、高さに収まらない一覧、改行と制御文字を含む貼り付けを `almide test` で確認し、既存 `ci/check.sh` の `/model` 回帰検査で使う `×  my_hyper/nope` と `Choose a model   declined` のneedleも変更しない。
- [x] 1.3 `prompt`、`choose()`、`pick()` の各入口が `term.input_size()` を一度だけ呼び、その寸法を既存 `frame()` などの組み立てと `redraw_frame(position, f, height, width, clear)` に渡し、`(Position, Bool)` を受け取ることを確認する。縮小・拡張・高さ変更、縮小直後の再描画、および古い offset に依存しない現在カーソルからの消去について既存 `wipe()` の規則をテストで確認する。

## 2. 選択画面の接続

- [x] 2.1 `src/editor.almd` の `choose()` を `menu_frame()` と共通動的レンダラーへ接続し、`drawing()`/`erase()` への参照をなくす。許可確認メニューの上下・数字・Enter・Esc・Ctrl+C が既存どおり動くことをテストで確認する。
- [x] 2.2 `src/editor.almd` の `pick()` を `pick_frame()` と共通動的レンダラーへ接続し、起動時だけでなく毎再描画で現在寸法を使うようにする。`/model` の絞り込み、Tab による状態不変、Enter による現在会話の確定、Esc による取消し、Ctrl+S、Ctrl+C、上下キーが既存どおり動くことをテストで確認する。
- [x] 2.3 `choose()` と `pick()` の終了時消去を `wipe()` に統一し、終了後の結果1行表示と会話ログの保持を確認する。`result_line` は単一行化した終了後に表示する値の幅を先に確保し、残った幅に接頭辞・質問・区切りを収めること。これにより、質問が長いため結果全体をまとめて `ui.fit()` した場合と違い、末尾の回答だけが消えても選んだ値や取消しを識別できるようにする。80桁 × 24行から35桁 × 20行への縮小直後に再描画せず終了しても会話が失われず、旧画面が現在カーソルより下に積み重ならないことを `ci/input-box.py` の画面再現で確認し、とくに `Run this command to check the change?` の長い質問で Yes、継続許可、拒否、Escの各終了結果が残ることを確認する。

## 3. 旧経路の削除と回帰確認

- [x] 3.1 対話入力画面で使われなくなった `drawing()` と `erase()` を `src/editor.almd` から削除し、既存 `menu()` / `pick_lines()` の同責務実装が残っていないことを `almide check` と `almide test` で確認する。
- [x] 3.2 既存 `ci/input-box.py` の画面再現を `/model`、`/thinking`、許可確認へ拡張し、`ci/check.sh` から実行できるようにする。画面再現は、起動バナー、および縮小時にカーソルより上へ残る既存行を保持行として固定し、現在画面の判定から除外する。保持行の順序と現状を別々に確認したうえで、その後ろの現在画面だけを使い、初回含め11枚のメニュー、縮小後の2操作、終了を判別する。80桁 × 24行で `/model` の上下キーを10回押しても行が増えないこと、35桁 × 20行へ縮めた後の再描画でも行が増えないこと、縮小直後の終了で会話が失われないこと、改行と制御文字を含む貼り付けで描画行数と選択動作が変わらないことを、画面・履歴・会話順序の観点で確認する。貼り付けは別々の時点の部分一致ではなく、直後、削除後、下移動後の順に検索表示・候補全行・選択を同一スナップショットで比較し、再生前の生出力でも貼り付けた消去列が出力されていないことを確認する。
- [x] 3.3 `almide check`、`almide test`、`ci/check.sh` を実行し、既存の `terminal-input-box`、`model-selection`、`request-completion`、`waiting-line` の回帰がないことを確認する。Pythonの実行は許可されているので、修正後の同一ツリーで `ci/check.sh` 全体と個別のPTY再現を再実行し、再計算した作業ツリーの指紋を先頭行に、実行したコマンドと終了コードを後続行に記した `openspec/changes/unify-interactive-ui-rendering/suite-run.log` を残す。

## Workflow follow-up

- レビュー完了後、`openspec archive` でこの change をアーカイブし、`openspec/changes/archive/` に同期された仕様が残るか確認する。
