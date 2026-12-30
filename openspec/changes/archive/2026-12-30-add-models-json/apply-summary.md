# Apply summary

- Change: add-models-json
- Progress: 36/36

## 1. 定義の読み取りと解決（`src/registry.almd`）

- Completed tasks: 1.1, 1.2, 1.3, 1.4, 1.5

### Decisions

### Deviations from design

### Interfaces for later chunks

### Remaining issues

## 2. 認証情報の解決と伏せ字

- Completed tasks: 2.1, 2.2, 2.3

### Decisions
- `src/direct.almd` の解析を `parse` に一本化し、pi と同じ変数名規則（先頭は英字/`_`、以降は英数字/`_`、`${...}` は全体一致）に合わせた。`COMMAND_LIMIT_MS = 10000` は後続節から使える公開定数として残した。
- タイムアウトは `process.output` が返す `err("exec timed out after …")` で判定する（`st.code == -2` は返らない）。
- `masked` は空でない解決値を長さに関係なくすべて `[hidden]` に置き換える。

### Deviations from design
None

### Interfaces for later chunks
`src/direct.almd`: `COMMAND_LIMIT_MS`, `HIDDEN`, `reads`, `missing`, `missing_note`, `command_of`, `expand`, `resolve(provider, value, limit_ms)`, `masked(text, values)`

### Remaining issues
None

検証: `almide check`（No errors found）、`almide test`（174 tests pass）、`ci/check.sh`（all checks passed）。tasks.md の 2.1〜2.3 を完了にした。

## 3. Chat Completions の本文

- Completed tasks: 3.1, 3.2

### Decisions
- `src/direct.almd` に `wire_openai.encode` の結果へ互換設定・上限・思考・`samplingParams` を重ねる純粋関数を追加した。ホスト表は小文字のホスト名への部分一致とし、`compat` の明記が優先する。
- `thinkingTokenBudgetField` は `supportsReasoningEffort` に依存させず、型が思考する模型的かつ `off` 以外のときに送る（答えに 1024 トークン残す）。

### Deviations from design
None

### Interfaces for later chunks
`src/direct.almd`: `CHAT_DEFAULT_MAX_TOKENS`, `CONTEXT_MARGIN`, `MIN_OUTPUT`, `ANSWER_ROOM`, `MAX_TOKENS_HOSTS`, `NO_EFFORT_HOSTS`, `host_of`, `max_tokens_field`, `supports_reasoning_effort`, `supports_usage_in_streaming`, `is_openrouter`, `thinking_format`, `request_headers`, `estimate_tokens`, `estimate_messages`, `cap_with_context`, `output_cap`, `sampling_of`, `body_of(d, messages, tools, requested, level)`

### Remaining issues
None

検証: `almide check`（No errors found）、`almide test`（180 tests pass、新規 6 件）、`ci/check.sh`（all checks passed）。`tasks.md` の 3.1・3.2 を完了にした。

## 4. Responses API の変換（`src/wire_responses.almd`）

- Completed tasks: 4.1, 4.2

### Decisions
- `src/wire_responses.almd` を新設し、Responses API の本文作成とイベント畳み込みを純粋関数にした。`direct.almd` との循環 import を避け、`cap` と `sampling` は呼び出し側から受け取る。
- `off` の送り方は pi に合わせ、`thinkingLevelMap.off` が文字列ならその値、無ければ `none`、明示 `null` なら `reasoning` を送らない。

### Deviations from design
None

### Interfaces for later chunks
`src/wire_responses.almd`: `MIN_OUTPUT_TOKENS`, `responses_effort(d, level)`, `encode(d, messages, tools, cap, level, sampling)`, `Reading`, `reading(text)`, `partial(text)`, `fold(text)`

### Remaining issues
None

検証: `almide check`（No errors found）、`almide test`（187 tests pass、新規 7 件）、`ci/check.sh`（all checks passed）。`tasks.md` の 4.1・4.2 を完了にした。

## 5. 送信経路をつなぐ

- Completed tasks: 5.1, 5.2, 5.3, 5.4

### Decisions
- `src/direct.almd` は `http.start`＋一時ファイル追記で送信し、制限は `model.almd` の `limits()` をそのまま受け取った。Chat Completions は `almai.answer.read_http`、Responses は `wire_responses.fold` で読み、`core.error_text` に揃えた上で解決済みの全値を伏せ字にした。
- `model.Call` を `Legacy` / `Defined` の和型にし、`effort_or_default` は `registry` を読む effect へ変更（`waiting.almd`・`handover.almd` に `!` を追加）。
- `src/talk.almd` は定義一致時のみ新経路を使い、errand のレベルは現状 `registry.start_level(d)` とする。

### Deviations from design
None

### Interfaces for later chunks
- `src/direct.almd`: `Call`, `Reply`, `endpoint_of`, `body_for`, `check`, `start`, `is_done`, `text_so_far`, `abandon`, `finish`
- `src/model.almd`: `Legacy` / `Defined`, `definition_of`, effect 化した `effort_or_default`
- `src/registry.almd`: `level_for`
- `ci/fake-model.py`: `/responses`、`path` / `headers` 記録、`status` 応答

### Remaining issues
- 6〜7 節で、`settings.json` の既定思考レベルと `/thinking` を errand・会話へ接続する必要がある（現状は `start_level` / `snap` のみ）。
- 実物の Responses API への送信は 10.3 の了承待ちで未確認。

検証: `almide check`（No errors found）、`almide test`（188 tests pass、新規 1 件）、`ci/check.sh`（all checks passed）。`tasks.md` の 5.1〜5.4 を完了にした。

## 6. 起動時のモデル、既定、再開

- Completed tasks: 6.1, 6.2, 6.3, 6.4, 6.5, 6.6

### Decisions
- `registry` に `settings.json` の読み書きと起動時の優先順位を決める純粋関数 `start_with` を置き、エンドポイント確認は `model.starting` から渡した。
- `Options` に `model_given` / `effort_given` を追加し、`/resume` が起動時フラグを上書きしないようにした。
- `COMIDE_FAKE` は会話の `effort` を必ず空で記録するため、`/resume` のレベル復元は HTTP の偽サーバーで検証した。

### Deviations from design
None

### Interfaces for later chunks
- `src/registry.almd`: `Defaults`, `empty_defaults`, `settings_path`, `defaults_of`, `SettingsFile`, `load_settings`, `split_default`, `model_changes`, `thinking_changes`, `default_spec`, `with_changes`, `save_defaults`, `FALLBACK_MODEL`, `Startup`, `start_with`, `notice`, `ModelsFile.notes`
- `src/model.almd`: `starting`, `for_resume`, `available`, `list_names`
- `src/options.almd`: `Options.model_given`, `Options.effort_given`, `with_effort`
- `src/sessions.almd`: `Kept.effort`, `save`/`document` の `effort` 引数
- `ci/check.sh`: `fake_done`、起動・既定・再開の節、README の例の検査

### Remaining issues
None

検証: `almide check`（No errors found）、`almide test`（190 tests pass）、`ci/check.sh`（all checks passed）。`tasks.md` の 6.1〜6.6 を完了にした。実物の Responses API への送信は 10.3 の了承待ちで未確認。

## 7. `/model` と `/thinking`

- Completed tasks: 7.1, 7.2, 7.3, 7.4, 7.5

### Decisions
- `editor.pick` は `Item{label,value,search,note,enabled}` と純粋な `rows_of`・`window_of`・`pick_key`、effect `pick` で構成。端末行数が 0 のときは 24 行として枠を計算した。
- `Options.effort` は頼まれたレベルを保ち、送信・表示時に `model.effort_or_default` で現在のモデルへ寄せる。`/model` 切替後も実際のレベルを表示する。
- errand も起動時のレベルを `talk.ask` へ渡し、`models.json` のレベル別設定を効かせた（`live` 経路は不変）。
- `handover.limit(model)` は `COMIDE_COMPACT_TOKENS` が無ければ `min(120000, contextWindow × 75%)` を使う。

### Deviations from design
None

### Interfaces for later chunks
- `src/editor.almd`: `Item`, `Pick`, `Row`, `Picked`, `rows_of`, `window_of`, `pick_key`, `pick_lines`, `pick`
- `src/model.almd`: `choices`, `levels`
- `src/handover.almd`: `limit(model)`, `limit_from`, `cap_of`
- `src/agent.almd`: `model_items`, `apply_model`, `switch_model`, `apply_thinking`, `set_thinking`, effect 化した `status_of`
- `src/talk.almd` / `src/errand.almd`: `ask` と `work` / `work_written` の `effort` 引数
- `ci/check.sh`: `pdrive` と `/model`・`/thinking` の節

### Remaining issues
None

検証: `almide check`（No errors found）、`almide test`（193 tests pass、新規 3 件）、`ci/check.sh`（all checks passed）。tasks.md の 7.1〜7.5 を完了にした。実物の Responses API への送信は 10.3 の了承待ちで未確認。

## 8. `solve` と `explore`

- Completed tasks: 8.1, 8.2, 8.3, 8.4, 8.5

### Decisions
- `registry.solve_for` / `solve_names` を純粋関数にし、callability と golemide への名前 (`awamoride:<id>`, `awamoride-strong:<id>`) を一か所で決めた。
- `solving.defined_env` が認証を `$SOLVE_KEY` 等から解決し、scratch の 0600 ファイルを bash が source して golemide を exec する。runner はラッパーの外側に置き、終わったらファイルを消す。
- `Place` に `solve` あり/なしのシステムプロンプトを持たせ、`Options.solve_ok` と `Setup.solve_reason` で両ループのツール定義・ヒント・拒否を揃えた。

- `registry.solve_for` / `solve_names` を純粋関数にし、golemide が呼べるかの判定と専用名（`awamoride:<id>` / `awamoride-strong:<id>`）を一か所に集約した。
- 定義モデルの認証は `solving.defined_env` で解決し、scratch の 0600 ファイルを bash が source して golemide を exec。`--runner` はラッパーの外側に置き、終了時に削除する。
- `Place` に `solve` あり/なしのシステムプロンプトを持たせ、`Options.solve_ok` と `Setup.solve_reason` で両ループのツール定義・ヒント・拒否・切替告知を揃えた。

### Deviations from design
None

None

### Interfaces for later chunks
- `src/registry.almd`: `golemide_ok`, `golemide_reason`, `solve_for`, `SolveNames`, `solve_names`
- `src/solving.almd`: `defined_env`, `run_golemide`, `solve_hint(command, solve_ok)`
- `src/toolkit.almd`: `Setup.solve_reason`, `Setup.solve_defined`, `Setup.solve_strong_defined`
- `src/options.almd`: `Options.solve_ok`, `with_solve_ok`
- `src/tools.almd`: `definitions_without`, `changed` の solve 拒否
- `src/agent.almd`: `system_for`, `solve_ok_now`, effect 化した `setup_now`, `Place.system_with` / `system_without`
- `src/watch.almd`: `check_failed_note`, `still_failing_note` の `solve_ok` 引数

- `src/registry.almd`: `golemide_ok`, `golemide_reason`, `solve_for`, `SolveNames`, `solve_names`
- `src/solving.almd`: `defined_env`, `run_golemide`, `solve_hint(command, solve_ok)`
- `src/toolkit.almd`: `Setup.solve_reason`, `solve_defined`, `solve_strong_defined`
- `src/options.almd`: `Options.solve_ok`, `with_solve_ok`
- `src/tools.almd`: `definitions_without`, `changed` の solve 拒否
- `src/agent.almd`: `system_for`, `solve_ok_now`, effect 化した `setup_now`, `Place.system_with` / `system_without`
- `src/watch.almd`: `check_failed_note`, `still_failing_note` の `solve_ok` 引数
- `ci/check.sh`: `solve_run`, `sdrive` と `solve` の節

### Remaining issues
None

検証: `almide check`（No errors found）、`almide test`（197 tests pass、新規 4 件）、`ci/check.sh`（all checks passed）。tasks.md の 8.1〜8.5 を完了にした。実物の Responses API への送信は 10.3 の了承待ちで未確認。

None

検証: `almide check`（No errors found）、`almide test`（197 tests pass、新規 4 件）、`ci/check.sh`（all checks passed）。`tasks.md` の 8.1〜8.5 を完了にした。実物の Responses API への送信は 10.3 の了承待ちで未確認。

## 9. 閉じ込めた端末

- Completed tasks: 9.1

### Decisions
- `src/confined.almd` に読み取り拒否ディレクトリを返す純粋関数 `deny_dirs(home)` を追加し、`~/.awamoride/agent` を含めた。`open` はその結果を `fs.exists` で絞るだけにした。
- `deny_dirs` に `~/.awamoride/agent` が含まれることを確認するテストを追加した。

### Deviations from design
None

### Interfaces for later chunks
- `src/confined.almd`: `deny_dirs(home: String) -> List[String]`

### Remaining issues
- この環境には nautra が無く `ci/check.sh` の nautra 節は `skipped` のため、`--confined` 実環境での読み取り拒否の実測は未確認（`almide check` / `almide test` 198 件 / `ci/check.sh` は通過）。10.3 の実物 Responses API 送信はこの段階では了承待ちだった（最終結果は §10 の末尾を参照）。

## 10. 全体の確認

- Completed tasks: 10.1, 10.2, 10.3

### Decisions
- （途中段階の記録）10.1・10.2 を完了にした。10.3 はこの時点では利用者の了承が無いため実物のモデル呼び出しを行わず、未確認として記録した。

- （最終段階）10.3 を実行し、完了にした。`~/.awamoride/agent/models.json` を pi の定義への一時シンボリックリンクとして置き、実物へ 1 回ずつ送信した後、リンクとディレクトリを削除して環境を戻した。

### Deviations from design
None

None

### Interfaces for later chunks
None

None

### Remaining issues
- （途中段階の記録）10.3 は当初 BLOCKED（利用者の了承が必要で、実物の `openai-completions` と `openai-responses` への送信は未実行・未確認）だったが、下記の実測により解消済み。
- 10.1 検証: `almide check`（No errors found）、`almide test`（198 tests in 50 files）、`ci/check.sh`（all checks passed、FAIL 0、nautra 節は `skipped`）。
- 10.2 検証: `openspec validate add-models-json --strict`（`Change 'add-models-json' is valid`、終了コード 0）。

None

実物の検証結果: `my_hyper/glm-5.3` (`openai-completions`) は `OK`、`1 step · 5.0k in · 16 out`；`my_hyper/gpt-6-luna` (`openai-responses`) は `OK`、`1 step · 4.7k in · 121 out`。いずれも終了コード 0 で、答えと使用トークン数が出た。10.1・10.2 も通過済み（`all checks passed` / `Change 'add-models-json' is valid`）。

## Changed files

- src/direct.almd
- openspec/changes/add-models-json/tasks.md
- src/wire_responses.almd
- /tmp/probe_http.almd
- src/registry.almd
- src/model.almd
- src/waiting.almd
- src/handover.almd
- src/talk.almd
- ci/fake-model.py
- ci/check.sh
- src/sessions.almd
- src/agent.almd
- src/options.almd
- src/errand.almd
- /tmp/repro3.sh
- /tmp/repro_resume.sh
- /tmp/section6.sh
- README.md
- README.ja.md
- src/editor.almd
- src/editor_test.almd
- src/penned.almd
- src/turn.almd
- src/ui.almd
- /tmp/section7.sh
- /tmp/section7b.sh
- src/toolkit.almd
- src/solving.almd
- src/tools.almd
- src/watch.almd
- /tmp/repro8.sh
- /tmp/repro8b.sh
- src/confined.almd
