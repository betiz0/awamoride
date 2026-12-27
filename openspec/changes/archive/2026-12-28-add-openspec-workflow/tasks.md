# Tasks

検証は本物のモデルを使わない。`almide test`、または `COMIDE_FAKE` でモデルを立てる
`ci/check.sh` の検査で行う（文書と設定は `openspec` のコマンドと `grep` で確かめる）。
外部コマンドの実行と確認は `process.output` と `editor.choose` を直接呼び、run や confirm の注入は
しない。実際に 15 秒待つ検証は書かない。

## 1. `src/openspec.almd` の土台（接続表と名前の判定）

- [x] 1.1 `src/openspec.almd` を新規に作り、spirits の `STEP_DEFINITIONS` の `opsx-` 12 行に合わせた
  接続表と、下限版 `2.1.0`・環境変数名 `OPENSPEC_TELEMETRY`・その値 `0`・期限 `15` 秒の定数を置く
  （`opsx-propose`→`openspec-propose`、`opsx-new`→`openspec-new-change`、
  `opsx-continue`→`openspec-continue-change`、`opsx-ff`→`openspec-ff-change`、
  `opsx-apply`→`openspec-apply-change`、`opsx-verify`→`openspec-verify-change`、
  `opsx-archive`→`openspec-archive-change`、`opsx-bulk-archive`→`openspec-bulk-archive-change`、
  `opsx-sync`→`openspec-sync-specs`、`opsx-update`→`openspec-update-change`、
  `opsx-explore`→`openspec-explore`、`opsx-onboard`→`openspec-onboard`）。
  検証: `almide test` が通り、接続表の行数が 12 であるテストがあること。
- [x] 1.2 読み込まれたスキルの名前のリストから、出すべき `/opsx-*` の名前と説明だけを返す
  `fn commands(loaded: List[String]) -> List[(String, String)]` を書く。
  検証: `almide test` に、`openspec-propose` と `openspec-apply-change` を渡すと `/opsx-propose` と
  `/opsx-apply` だけが返り、`openspec-ff-change` を渡すと `/opsx-ff` が返るテストを足して通ること。
- [x] 1.3 `/help` に足す行を返す `fn help_lines(loaded: List[String]) -> List[String]` を書く。
  検証: 1.2 のテストに、スキルが無いとき `[]`、あるとき `/opsx-` の行が増えることを足し、
  `almide test` が通ること。

## 2. OpenSpec CLI の検出

- [x] 2.1 `effect fn detect() -> Bool` を書く。`bash -c 'OPENSPEC_TELEMETRY=0 openspec --version'` を
  15 秒の期限付きで走らせ、`process.output` の戻り値を 2.2 の純粋関数に渡して判定する。
  検証: 2.2 のテストが `almide test` で通ること。
- [x] 2.2 版の判定は、`process.output` の戻り値（`Result[ProcessStatus, String]`）を受け取って
  導入済みかを返す純粋関数 `fn installed(result) -> Bool` にする。run の注入や `min` 引数は作らない。
  単体テストは 5 つ: `err`（起動失敗と期限切れ）、0 以外の終了コード、版として読めない出力、
  `2.1.0` 未満、`2.1.0` 以上。
  検証: `almide test` が通ること。

## 3. `/opsx-*` コマンド（補完・`/help`・本文と入力の 1 つの依頼）

- [x] 3.1 入力欄の補完と `/help` に `/opsx-*` を足す。`agent.almd` の `next_line` が `editor.prompt`
  に渡す `COMMANDS` に `openspec.commands(...)` を足し、`slash` の `/help` 分岐で
  `openspec.help_lines(...)` を 1 行ずつ出す（必要なら `ui.almd` に足し方の補助を置く）。
  検証: 8 の ci case で `/help` の出力に `/opsx-propose` と説明が出ること。
- [x] 3.2 `slash` に `/opsx-*` の分岐を足し、`starts_turn` が `/opsx-` で始まる名前を依頼の始まりと
  扱うようにする。分岐は `openspec.request(place.setup.skills, c.name, c.arg)`（対応する `SKILL.md`
  を読み、`skills.body` で本文を取り、`本文 + "\n\n" + 入力` を返す）を `one_turn` に渡して 1 つの
  依頼にする。起動後に `SKILL.md` が読めなくなっているときは、スキル名と理由を 1 回表示し
  （文言は既存の `skill` ツールの失敗に揃える）、モデルへの依頼を送らず、会話を続ける。
  検証: 3.3 の単体テストと 8 の ci case が通ること。
- [x] 3.3 `SKILL.md` が読めない場合の処理の単体テストを 1 つ足す。`SKILL.md` を消して
  `openspec.request(...)` を呼ぶと、スキル名と理由が返り、依頼は送られないこと。
  検証: `almide test` にそのテストを足して通ること。

## 4. スキル本文の省略をなくす

- [x] 4.1 `tools.almd` の `skill` から `toolkit.capped` を外し、`skills.opened(...)` をそのまま返す。
  検証: `almide test` に、17,000 文字の本文のスキルを TempDir に置いて `skill(...)!` を呼び、
  `[…` の省略印が無く末尾まで含まれるテストを足して通ること。

## 5. OpenSpec が無いプロジェクトの初期化の確認

- [x] 5.1 `openspec/` をプロジェクト直下と祖先で見る `fn root_absent(dir: String) -> Bool` と、
  拒否の記録（`~/.comide/openspec-refused.json` のリスト）の `refused(file, dir)` と
  `record(file, dir)` を書く。
  検証: `almide test` の単体テストで、TempDir に `openspec/` を置く/置かないで結果が変わり、
  記録した dir が 2 回目で `true` になることを通ること。
- [x] 5.2 `effect fn offer(...)` を書く。`opts.tui` で無い・未導入・`openspec/` がある・記録済みの
  どれかなら何もしない。それ以外は `editor.choose` で尋ね、同意したときだけ `process.output` で
  `bash -c 'OPENSPEC_TELEMETRY=0 openspec init --scope project --tools agents <root>'` を 15 秒の
  期限付きで 1 回呼び、結果を 1 回通知し、断ったら記録する。confirm や run の注入はしない。
  検証: `almide test` に、同意→`process.output` が 1 回・引数が `init --scope project --tools
  agents <root>`・2 回目は何もしない、拒否→`process.output` 0 回・記録が増える、tui で無い→
  `editor.choose` も `process.output` も 0 回、のテストを足して通ること。
- [x] 5.3 `chat` の先頭で `openspec.detect()` を 1 回だけ呼び、`place.setup.root` と `opts0.tui` を
  使って `openspec.offer(...)` を呼ぶ。
  検証: 8 の ci case で、`comide -p` では `init` が無く、`--version` が 1 回だけ
  `OPENSPEC_TELEMETRY=0` で呼ばれることを通ること。

## 6. `openspec/config.yaml` の `context`

- [x] 6.1 `openspec/config.yaml` の `context` に、Awamoride の概要（ターミナルのコーディング
  エージェント、comide 由来）、Almide の版（0.71.3）、検査の方法（`almide check`・`almide test`・
  `ci/check.sh`）、対象外の事項（Windows は対象外、Node と Bun は実行時の必須でない）を書く。
  検証: `openspec instructions create --json` の `context` に `0.71.3` と `ci/check.sh` が出ること。

## 7. 文書

- [x] 7.1 `README.ja.md` の「スキル」の節に、`/opsx-*`（読み込まれた OpenSpec スキルの本文と入力を
  1 つの依頼にする）、検出（`openspec --version` が 2.1.0 以上）、初期化の確認（対話の端末で
  1 回、`openspec init --scope project --tools agents`）、`OPENSPEC_TELEMETRY=0` を書く。
  検証: `grep` で `/opsx-` と `OPENSPEC_TELEMETRY` が `README.ja.md` に出ること。

## 8. `ci/check.sh` の case

fake の `openspec` と `COMIDE_FAKE` を使い、確認への入力は `ci/pty-drive.py` で行う。

- [x] 8.1 12,000 文字を超えるスキル本文の全文と引数が、`/opsx-*` でモデルへの依頼に入る。
- [x] 8.2 読み込まれていない `/opsx-*` は「no command」になる。
- [x] 8.3 `openspec` が無い環境で会話が動く（終了コード 127 を返す fake で代用してよい）。
- [x] 8.4 同意すると `init` が実行され、`init` が失敗しても会話が続く。
- [x] 8.5 拒否すると、次の起動で尋ねない。
- [x] 8.6 `OPENSPEC_TELEMETRY=1` で起動したとき、fake が受け取る値は 0、同じ会話の
  「`!printenv OPENSPEC_TELEMETRY`」は 1 になる。事前に置いた OpenSpec の設定ファイルも変わらない。
- 検証: `ci/check.sh` が `all checks passed` で終わること。

## 9. ゲート

- [x] 9.1 `almide test` を走らせる。検証: 終了コードが 0 であること。
- [x] 9.2 `ci/check.sh` を走らせる。検証: 終了コードが 0 で `all checks passed` と出ること。
- [x] 9.3 `openspec validate add-openspec-workflow --strict` を走らせる。検証: 終了コードが 0 で、
  WARNING が出ないこと。

## Workflow follow-up

- 実装と検証が終わったら、この change を archive して `openspec/specs/openspec-workflow/` に
  反映する。
- 次の change で spirits 独自のスキル `sprt-*` を移植する。
