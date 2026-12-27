# Proposal

## Why

Awamoride は comide から始まったターミナルのコーディングエージェントで、このリポジトリの開発を
OpenSpec の上で進めたい。spirits は pi の上で OpenSpec を取り込み、`/opsx-*` の step starter と
プロジェクト初期化の確認を持っている。Awamoride にはその入口が無く、`openspec-propose` のような
スキルが読み込まれていても、`skill` ツールが長い本文の途中を省略して渡すため手順の一部が欠けた
まま作業が進む。spirits が pi の上で行っている OpenSpec の取り込みを、comide にある仕組み
（`skills.almd`、`agent.almd` のコマンド、`ci/check.sh`）に合わせて Awamoride へ移す。

## What Changes

- OpenSpec CLI の検出を加える。`openspec --version` を実行し、2.1.0 以上のときだけ導入済みとする。
  Awamoride から呼ぶ `openspec` には `OPENSPEC_TELEMETRY=0` を付ける。openspec が無くても、他の
  機能は今までどおり動く。
- `/opsx-*` コマンドを加える。`/opsx-propose <入力>` のように打つと、対応する OpenSpec スキル
  （`openspec-propose` など）の本文全体と入力を、1 つの依頼としてモデルに渡す。出すのは、対応する
  スキルが読み込まれているコマンドだけにする。対応表は spirits の `STEP_DEFINITIONS`
  （`packages/spirits/src/constants.ts`）の `opsx-` の行に合わせる。本文は読み込んだ `SKILL.md`
  から取り、Awamoride のソースに複製しない。入力欄の補完と `/help` に出す。
- `skill` ツールの本文の省略をなくす。今は長い本文の途中を省略して渡す（実測で、約 1.7 万字の
  `openspec-propose` から約 5 千字が抜ける）。手順の一部が欠けたまま作業が進まないようにする。
- OpenSpec が無いプロジェクトの初期化を、対話の端末で起動したときに 1 回だけ尋ねる。同意したとき
  だけ `openspec init --scope project --tools agents <プロジェクト>` を実行する。断られたら、次の
  起動では尋ねない。
- このリポジトリの `openspec/config.yaml` に `context` を書く（Awamoride の概要、Almide の版、
  検査の方法、comide 由来であること、対象外の事項）。

## Capabilities

### New Capabilities

- `openspec-workflow`: OpenSpec CLI の検出、`/opsx-*` コマンドの供給と本文の由来、`skill` ツールの
  本文の省略の撤廃、OpenSpec が無いプロジェクトの初期化の確認と実行条件、利用統計を送らない呼び出し、
  OpenSpec の有無で他の機能が落ちないこと。

### Modified Capabilities

なし（このリポジトリに既存の spec は無い）。

## Impact

- コード（新規）: `src/openspec.almd`。OpenSpec CLI の検出、`opsx-` の接続表と供給する名前の判定、
  初期化の確認と拒否の記録を置く。既存の `skills.almd` と `agent.almd` のコマンドの仕組みだけを使う。
- コード（既存の改修）:
  - `src/tools.almd`: `skill` ツールから `toolkit.capped` を外し、本文を省略せず渡す。
  - `src/agent.almd`: `/opsx-*` を入力欄の補完と `/help` に足し、`slash` で本文と入力を 1 つの
    依頼（既存の `one_turn`）にする。対話の端末の起動で初期化を 1 回だけ尋ねる。`starts_turn` が
    `/opsx-*` を依頼の始まりとして扱うようにする。
  - `src/ui.almd`: `/help` に `/opsx-*` の行を足せるようにする（今は固定の `HELP` 文字列）。
- 設定: `openspec/config.yaml` の `context` に、Awamoride の概要・Almide の版・検査の方法・
  comide 由来であること・対象外の事項を書く。
- ドキュメント: `README.ja.md` のスキルの節に、`/opsx-*`、検出、初期化の確認、利用統計を送らない
  こと、`OPENSPEC_TELEMETRY=0` を書く。
- テスト: `almide test`（`src/openspec.almd` の単体、`skill` ツールの本文、供給する名前の判定）、
  `ci/check.sh`（`COMIDE_FAKE` で `/opsx-*` が 1 つの依頼になること、OpenSpec が無くても会話が
  始まること）。
- 外部コマンド: `openspec --version`（検出）、`openspec init`（同意後）。呼ぶときは
  `OPENSPEC_TELEMETRY=0` を付ける。
- 配布物: Node と Bun は実行時の必須にしない。実装は Almide 0.71.3 だけで書く。
