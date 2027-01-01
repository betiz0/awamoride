# Verification Report: unify-interactive-ui-rendering

## Summary

| Dimension    | Status |
|--------------|--------|
| Completeness | 9/9 tasks complete, 7 ADDED requirements implemented |
| Correctness  | 7/7 requirements mapped; 13/13 scenarios covered by code + tests |
| Coherence    | Followed (5 design decisions), 1 suggestion |

- 検証対象: `unify-interactive-ui-rendering` (schema `spec-driven`, planning complete)
- delta specs: `## ADDED Requirements` に 7 件、MODIFIED / REMOVED / RENAMED は 0 件
- 実行した検証: `almide check` (62 files, no errors)、`almide test` (237 tests / 50 files, 0 failed)、`ci/check.sh` (all checks passed)、`openspec validate --strict` (valid)

## Task Completion

`trackingFiles` = `openspec/changes/unify-interactive-ui-rendering/tasks.md`、apply `progress` は total 9 / complete 9 / remaining 0。全 9 タスクのチェックボックスが `[x]` で、説明も各タスクに存在するため Task Completion は評価可能。

- 1.1 共通動的レンダラー `redraw_frame` を作成し `prompt` を接続 → 実装あり (`src/editor.almd:266`)
- 1.2 `menu()` / `pick_lines()` を `menu_frame()` / `pick_frame()` へ改修 → 実装あり (`src/editor.almd:418`, `src/editor.almd:535`)
- 1.3 `term.input_size()` を毎回一度だけ取得 → 実装あり (`redrawn` / `choose` / `pick` の各ループ)
- 2.1 `choose()` を `menu_frame()` + 共通レンダラーへ接続、`drawing()` / `erase()` 参照なし → 実装あり
- 2.2 `pick()` を `pick_frame()` + 共通レンダラーへ接続、起動時 `term.size()` は廃止 → 実装あり
- 2.3 終了時消去を `wipe()` に統一 → 実装あり
- 3.1 `drawing()` / `erase()` を削除 → 削除済み（残留参照なし）
- 3.2 `ci/input-box.py` を `/model` / `/thinking` / 許可確認へ拡張、`ci/check.sh` から実行 → 実装あり
- 3.3 `almide check` / `almide test` / `ci/check.sh` 実行 → すべて緑で確認

なお `tasks.md` 末尾の「Workflow follow-up」は番号付きタスクではなく、アーカイブ手順のメモ。未チェックだが apply の tracking 対象 (9 件) には含まれないためタスク完遂度には影響しない。

## Spec Coverage

すべての ADDED 要件に実装候補が見つかった（CRITICAL なし）。

1. **対話入力画面は共通の動的描画規則を使う** — `prompt` → `redrawn` → `redraw_frame`、`choose` → `menu_frame` + `redraw_frame`、`pick` → `pick_frame` + `redraw_frame`。5 画面（入力欄・スラッシュ候補・`/model`・`/thinking`・許可確認）が同じ `Frame` / `Position` / `wipe()` / `paint()` 経路。`/model`・`/thinking` は `src/agent.almd:1000,1038`、許可確認は `src/asking.almd:43` / `src/agent.almd:806` / `src/openspec.almd:249` から `choose` / `pick` を呼ぶ。折り返し抑制と解除は `repaint` (`\u{1b}[?7l` … `\u{1b}[?7h`)。
2. **各再描画は現在の端末サイズに合わせ、折り返さない** — `redrawn` / `choose` / `pick` がそれぞれ `term.input_size()` を一度だけ取得し、同じ `(height, width)` を `Frame` 組み立てと `wipe()` に渡す。テスト「the common dynamic output suppresses wrapping around the paint」「menu frames fit the current size…」「pick frames keep the selected row…」で 35・80・120 桁と Various heights を確認。
3. **前の入力は置き換え、行を増やさない** — `redraw_frame` が `wipe(position, height, width)` を `paint` の前に置く。テスト「wipe keeps the old frame's row count…」「wipe for a menu or a list after a shrink…」で確認。
4. **画面を閉じるときはその画面だけ消す** — `choose` / `pick` の終了時に `io.print(wipe(position, height, width))`。`erase()` は削除済みで画面全体消去はなし。テスト「wipe after width shrink clears each row without sending the screen to tmux history」で `\u{1b}[J` 不発と tmux history への押し戻さないことを確認。
5. **収まらない高さは選択中やカーソルの行を含めて切り取る** — `menu_frame` は height 1/2 で選択行を優先、height≥3 で `window_start` を利用。`pick_frame` は height 1/2/3+ で選択行または「nothing matches」を優先し、`window_of` を再利用。テストで選択中行 (`option29` / `model-29`) の可視化と空結果表示を確認。
6. **既存のキー操作と終了の意味を変えない** — `menu_key` / `pick_key` / `on_key` / `on_list_key` は差分外（未変更）。`pick_key` の Tab は `(p, none)` で状態不変。`menu_key` は Esc / Ctrl+C で `-1`、`pick_key` は Esc / Ctrl+C で取消、Enter / Ctrl+S / 数字は従来どおり。テスト「a pick's Tab leaves the filter and the selection alone」「keys: Enter sends…」で確認。

## Requirement Implementation Mapping

7/7 を対応付け。乖離は検出せず。

- 共通レンダラー: `src/editor.almd:266-278` (`redraw_frame`, `redrawn`)
- 折り返し抑制付き出力: `src/editor.almd:89-91` (`repaint`)
- 入力欄の `Frame` 組み立て: `src/editor.almd:42-77` (`frame`)
- メニュー組み立て: `src/editor.almd:418-440` (`menu_frame`)
- 一覧組み立て: `src/editor.almd:535-565` (`pick_frame`, `pick_row`)
- 終了時消去: `choose` 終了 (`src/editor.almd:404`) / `pick` 終了 (`src/editor.almd:579`)
- 画面再現テスト: `ci/input-box.py` の `pick_navigation`, `thinking_navigation`, `permission_navigation`, `pick_resize_after_resize`, `pick_exit_after_resize`, `permission_exit_after_resize`, `pick_paste`

## Scenario Coverage

13 シナリオすべてがコードとテストでカバーされている（WARNING なし）。

- 5画面を同じ規則で開く / 閉じて結果に戻る: `pick_navigation` / `thinking_navigation` / `permission_navigation`、プロンプト終了の `wipe` + `echo`、`pick_exit_after_resize` / `permission_exit_after_resize`
- 80桁より長い操作ガイド: `menu_frame` / `pick_frame` の幅テストと `pick_navigation`
- 端末を縮めた後に上下キー: `pick_resize_after_resize`
- 改行と制御文字を含む貼り付け: `pick_paste`（`[200~` … `[201~`、`\r\n`、`[2J` を含む）と `menu_frame` / `pick_frame` の制御文字テスト
- 80桁で `/model` の上下キーを 10 回: `pick_navigation`
- 会話ログの上で `/model` を選ぶ: `pick_exit_after_resize` がログの順序保持とガイド 0 件を確認
- 縮小直後に `/model` を閉じる: `pick_exit_after_resize` / `permission_exit_after_resize`
- 1行の端末で一覧の末尾へ: `menu_frame` / `pick_frame` の height=1 テスト
- 2行の端末で検索結果 0 件: `pick_frame` の height=2 + 空検索テスト
- 候補を表示できない高さで入力欄: `frame()` の既存規則（`src/editor.almd:42`）で height 4 では候補を出さず `listed=false`。既存テスト「a four-row window still shows the line below the cursor」で担保
- `/model` のキー操作を維持: `pick_key` の Tab / Enter / Esc / Ctrl+S / Ctrl+C + 新テスト
- 入力欄のキー操作を維持: `on_key` 未変更 + 既存テスト

## Design Adherence

5 つの Decision はいずれも-follow。

- Decision 1: 共通静的 `Frame` と動的レンダラー → `redraw_frame` + `menu_frame` / `pick_frame` / `frame` で実現
- Decision 2: 寸法は毎回 `term.input_size()` から一度だけ → 各ループで一度の取得。起動時 `term.size()` は `pick` から削除
- Decision 3: `textbox.single_line()` → `ui.fit()` → 装飾 → `menu_frame` / `pick_frame` / `pick_row` / `frame` が同じ順序。`window_of` / `window_start` を再利用
- Decision 4: 終了時も `wipe()`、`erase()` は不使用 → 削除済みで確認
- Decision 5: 既存の純粋キー処理は不変 → `menu_key` / `pick_key` / `on_key` / `on_list_key` は差分外

## Code Pattern Consistency

既存パターンと一致。`effect fn` / `Frame` / `Position` / `ui.dim` / `ui.cyan` / `ui.bold` / `textbox.single_line` / `ui.fit` / `window_of` / `window_start` を既存と同じ形で使用。`ci/input-box.py` の拡張も既存の `Screen` / `drive` / `feed_frames` パターンに揃っている。重大な逸脱はなし。

## Issues by Priority

### CRITICAL

なし。

### WARNING

なし。

### SUGGESTION

1. `design.md` Decision 1 の図は `prompt_frame(...)` を個別の純粋関数として示すが、実装は Migration Plan どおり既存 `frame()` を維持している。図と実装の対応が読み手に伝わりにくいため、design の図に「prompt は既存 `frame()` を使用」と一行補足すると良い。実装の誤りではなく、アーカイブ後の文書整合性の向上为目的。

## Final Assessment

No critical issues or warnings. 1 suggestion(s) to consider. Ready for archive (with noted improvements).