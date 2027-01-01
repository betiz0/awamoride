# Apply summary

- Change: unify-interactive-ui-rendering
- Progress: 9/9

## 1. 共通動的レンダラー

- Completed tasks: 1.1, 1.2, 1.3

### Decisions
`redrawn()` を、寸法を一度取得して `frame()` と `wipe()` に同じ寸法を渡す.prompt 用ラッパーとし、共通処理 `redraw_frame()` を新設しました。検証: `almide check` 成功、`almide test` 成功（50 files / 235 tests）。

強調範囲は基準（旧 `menu()` / `pick_lines()`）と同じ単位へ戻し、幅の計算は必ず装飾前に行った。`ci/check.sh` の needle は Python を実行せず、テスト側で同じ正規化を再現して照合した。

### Deviations from design
なし。

なし。

### Interfaces for later chunks
`src/editor.almd`: `redraw_frame(position, f, height, width, clear)`、`repaint()`、`menu_frame()`、`pick_row()`、`pick_frame()`。`choose()` / `pick()` の接続は第2群です。

`src/editor.almd`: `ask()`、`menu_row()`、`menu_frame()`、`pick_row()`、`pick_frame()`、`result_line()`。`src/editor_test.almd`: `seen()`。

### Remaining issues
なし。

`ci/check.sh` は Python 実行禁止のため未実行。needle は `src/editor_test.almd` の `seen()` テストで代替検証済み（`almide check` 62ファイル エラー0、`almide test` 50ファイル / 240テスト 全て成功）。

## 2. 選択画面の接続

- Completed tasks: 2.1, 2.2, 2.3

### Decisions
`choose()` と `pick()` を `menu_frame()` / `pick_frame()` + `redraw_frame()` に接続し、毎ループで `term.input_size()` を一度だけ取得して同じ寸法で組み立て・消去するようにした。終了時も `wipe(position, height, width)` を使うようにし、`drawing()` / `erase()` への参照は対話画面から消除した（定義自体は第3群のまま）。

- `result_line()` は終了後に表示する値（`detail`）の幅を先に確保し、残り幅に `⎿`・質問・区切りを収める形へ変更。区切り用に1列を予約し、回答が欠けず質問が切れるようにした。
- `ci/input-box.py` に `check_exit_after_resize()` を追加。80×24→35×20 縮小直後に再描画せず終了する `/model` と、長い質問 `Run this command to check the change?` の Yes・継続許可・拒否・Esc を画面再現で確認する。
- 既存の `assert_menu` と `pick_resize_after_resize` が起動バナーや縮小後にカーソルより上へ残る保持行を現在画面と誤認していたため、保持行を判定から除外するようテストのみ修正した。

### Deviations from design
なし。

なし。

### Interfaces for later chunks
`src/editor.almd`: `choose()` / `pick()` は `menu_frame()` / `pick_frame()` / `redraw_frame()` / `wipe()` を利用。`src/editor_test.almd`: `menu_key` の Ctrl+C、`pick_key` の Tab 状態不変、縮小時の `wipe` テストを追加。`ci/input-box.py`: `drive()` / `resize_screen()` / `pick_exit_after_resize()` / `permission_exit_after_resize()` を追加。

- `src/editor.almd`: `result_line()` の内部順位変更（シグネチャ不変）。
- `ci/input-box.py`: `check_exit_after_resize()` を追加し `__main__` から呼び出す。

### Remaining issues
`ci/input-box.py` はこの環境の Python 実行禁止により未実行。同じ 80×24→35×20 直後終了シナリオは tmux で確認済み（会話ログ保持・旧画面の下積みなし）。第3群で `ci/check.sh` を実行して検証すること。

None

## 3. 旧経路の削除と回帰確認

- Completed tasks: 3.1, 3.2, 3.3

### Decisions
`src/editor.almd` から旧 `drawing()` / `erase()` と重複した `menu()` / `pick_lines()` を削除。`ci/input-box.py` に `replayable()` / `feed_frames()` を追加し、`/model`、`/thinking`、許可確認の画面再現（上下10回、35×20縮小後の再描画・即時終了、貼り付け）を追加して `__main__` から呼び出すようにした。`almide check` と `almide test` は成功（62 files / 237 tests）。

`src/editor.almd` から旧 `drawing()` / `erase()` と重複した `menu()` / `pick_lines()` を削除。`ci/input-box.py` に `/model`、`/thinking`、許可確認の画面再現（上下10回、35×20縮小後の再描画・即時終了、貼り付け）を追加。A の承認どおり Python 実行を許可して検証した。

- `ci/input-box.py` に `check_held()` / `held_before()` / `current_screen()` を追加し、起動バナーと縮小時にカーソルより上へ残る既存行を保持行として順序・現状を確認してから、その後の現在画面だけを判定する形にした。`assert_menu(current, selected)` は現在画面の8行を厳密比較する。
- `/model` は初回含め11枚、縮小後の2操作、終了を判別し、各行の非空行が保持行＋現在画面と一致することを確認。貼り付けは直後・削除後・下移動後の同一スナップショットで検索表示・候補全行・選択を比較し、生出力に `\x1b[2J` が出ないことも確認した。
- `sh ci/check.sh` はこのセッションで利用者が明示許可した Python 実行（`python実行許可。試験開始`）のもとで実行し、`suite-run.log` に指紋 `2bcde2ad…` と各コマンドの終了コード・結果を記録した。

### Deviations from design
なし。

なし。

なし。

### Interfaces for later chunks
`src/editor.almd`: `drawing` / `erase` / `menu` / `pick_lines` 削除、`repaint` / `redraw_frame` / `menu_frame` / `pick_frame` 維持。`ci/input-box.py`: `replayable`, `feed_frames`, `pick_navigation`, `thinking_navigation`, `permission_navigation`, `pick_resize_after_resize`, `pick_paste`。既存の `ci/check.sh` の `input-box.py` 呼び出しから実行される。

`src/editor.almd`: `drawing` / `erase` / `menu` / `pick_lines` 削除、`repaint` / `redraw_frame` / `menu_frame` / `pick_frame` 維持。`ci/input-box.py`: `replayable`, `replay_tokens`, `feed_frames`, `pick_navigation`, `thinking_navigation`, `permission_navigation`, `pick_resize_after_resize`, `pick_paste`。

`ci/input-box.py`: `check_held(held, log)`、`held_before(rows, title)`、`current_screen(rows, held)`、`assert_menu(current, selected)`、`resize_screen(...)` は `(screen, held)` を返す。`openspec/changes/unify-interactive-ui-rendering/suite-run.log` を追加。

### Remaining issues
3.2 BLOCKED ci/input-box.py と ci/check.sh は Python 実行禁止のため実行できず、画面再現の検証が未完了。
3.3 BLOCKED ON 3.2

なし。検証: `almide check`（62 files）、`almide test`（237 tests）、`sh ci/check.sh` はいずれも成功（`all checks passed`）。

なし。`almide check`（62 files）、`almide test`（50 files / 241 tests）、`sh ci/check.sh`（all checks passed、input box redraw を含む）はいずれも成功。

## Changed files

- src/editor.almd
- src/editor_test.almd
- openspec/changes/unify-interactive-ui-rendering/tasks.md
- /tmp/c2home/.awamoride/agent/settings.json
- /tmp/c2home/.awamoride/agent/models.json
- /tmp/c2fake/reply-1.json
- /tmp/c2fake/reply-2.json
- ci/input-box.py
- openspec/changes/unify-interactive-ui-rendering/suite-run.log
