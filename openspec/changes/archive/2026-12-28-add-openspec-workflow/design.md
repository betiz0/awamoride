# Design

## Context

この変更は comide の実装（`src/*.almd`）と、移植元の spirits の実装
（`packages/spirits/src/harness/openspec/`）の両方を読んで決める。Awamoride は comide 0.9.12 を
履歴ごと取り込んだ派生で（`docs/upstream.md`）、Almide 0.71.3 で書く（`docs/versions.md`）。pi や
Bun に固有の仕組みは持ってこない。Awamoride は comide からの派生なので、本体のソースを直接変更し、元の comide への再取り込みはしない。以下が判断の根拠になった。

- **C-1 検出は `openspec --version` の素の版番号で決める。** このマシンの `openspec --version` は
  `2.4.2` を返す（確認済み）。spirits も同じ形で、パッケージ名を見ない（spirits design Decision 1）。
- **C-2 Almide の `process.ProcessCommand` には `env` が無い。** フィールドは `cmd`・`args`・`dir`・
  `stdin`・`timeout_ms` だけである（`almide check` で確認済み。`env:` を書くと
  「`process.ProcessCommand` has no field 'env'」と落ちる）。したがって `OPENSPEC_TELEMETRY=0` は、
  comide が既にプログラムの有無を確かめるのと同じ `bash -c` の 1 行に埋め込む
  （`command -v ctxgate` と同じ形）。
- **C-3 スキルは `skills.almd` が読み込む。** 探す場所は `.claude/skills`・`.agents/skills`・
  `~/.config/comide/skills`・`~/.claude/skills`・`$COMIDE_SKILLS` で、`Setup.skills` に
  `(名前, SKILL.md のパス)` が入る。本文は `skills.body(text)` が front matter を除いたもの。
- **C-4 `skill` ツールの省略は `toolkit.capped` が原因。** `MAX_RESULT_CHARS = 16000` で、
  `tools.skill` は `toolkit.capped(s, skills.opened(...))` を返す。`openspec-propose` の本文は
  約 1.7 万字なので、約 5 千字が抜けてファイルに退く（実測）。
- **C-5 スラッシュコマンドは `agent.almd` の `COMMANDS`・`command_of`・`slash`・`told` で動く。**
  補完は `editor.prompt(..., commands, ...)` に渡す `COMMANDS` から作る（`editor.matching`）。
  `/help` は `ui.help` が固定の `HELP` 文字列を出す。`/init` と `/review` は
  `one_turn(t.opts, setup_now(t, place), s, REQUEST + arg)` で 1 つの依頼にしている。
- **C-6 対話の端末は `opts.tui`。** `options.Options` の `tui` は「comide が端末を 1 鍵ずつ
  受け取った会話」で、`asking.permitted` も確認を出すのに `opts.tui` を見る。`-p` は `live` が
  無く、`errand` は誰も見ていない。
- **C-7 このリポジトリの `openspec/config.yaml` は今コメントだけ。** `schema: spec-driven` が
  あり、`context` は無い。OpenSpec 2.4.2 が入っている。

## Goals / Non-Goals

**Goals:**

- OpenSpec CLI が 2.1.0 以上ある環境では、`/opsx-*` を入力欄の補完と `/help` から使える。
- `/opsx-*` は対応するスキルの本文全体を、入力と一緒に 1 つの依頼として送る。
- `skill` ツールは本文を省略しない。
- `openspec/` が無いプロジェクトでは、対話の端末で 1 回だけ初期化を尋ね、同意したときだけ
  `openspec init --scope project --tools agents` を実行する。
- OpenSpec が無い・壊れている環境で、comide の他の機能が落ちない。

**Non-Goals:**

- spirits 独自のスキル `sprt-*` の移植（次の change）。
- 役割の振り分け（strong / normal）。
- `/spirits-apply` にあたる分割実行、検証レポートの保存、HTML の表示。
- OpenSpec CLI 本体のインストールと自動更新。
- comide という名前の Awamoride への変更。
- OpenSpec のグローバル設定と profile の読み書き。

## Decisions

### Decision 1: 検出は `bash -c` に `OPENSPEC_TELEMETRY=0` を埋め込んで行う (C-1・C-2)

`openspec --version` を `bash -c 'OPENSPEC_TELEMETRY=0 openspec --version'` で実行し、出力が素の
`major.minor.patch` なら版として読み、2.1.0 以上で導入済みとする。`process.ProcessCommand` に
`env` が無いので (C-2)、変数は `bash -c` の 1 行に書く。これは comide が `command -v ctxgate`
でプログラムの有無を見るのと同じ形で、親の環境も OpenSpec の設定も変えない。
検出は 1 プロセスに 1 回まで、期限付きで行う。実行失敗・版が読めない・期限超過・2.1.0 未満は
未導入とする。パッケージ名は見ない。
**却下した案**: `env OPENSPEC_TELEMETRY=0 openspec --version` にする案（`env` が無い環境もあり、
`bash` の方が comide の既存の形に近い）。`ProcessCommand` に `env` を足す案（Almide 本体を変える
ことになり、対象外）。

下限を 2.1.0 にしたのは、`openspec init --scope` がこの版から使えるからである。期限を 15 秒に
したのは、spirits が同じ 2 つの呼び出し（`--version` と `init`）に 15 秒を使っているからである。
期限と下限版は定数にする（`OPENSPEC_TIMEOUT_S`、`OPENSPEC_MIN_VERSION`）。

**撤回条件**: `/opsx-*` を前提から外すときは、検出と初期化の確認を一緒に外す。

### Decision 2: `/opsx-*` は対応スキルが読み込まれていることだけを条件にする

spirits は「OpenSpec が導入されていて、かつ対応スキルが pi に読み込まれている」の両方を条件に
していた。Awamoride では対応スキルが読み込まれていることだけを条件にする。理由は、`/opsx-*` は
スキルの本文をモデルに渡すだけで `openspec` を呼ばないため、CLI が無くても送れること。スキルが
読み込まれていることは、`openspec init` が `.agents/skills` に置いた実績があり、実用的な判定に
なること。CLI の検出 (Decision 1) は初期化の確認 (Decision 6) の条件として使う。
対応表は spirits の `STEP_DEFINITIONS` の `opsx-` の 12 行に合わせ、`src/openspec.almd` に置く。
spirits の `REVIEW_STEP_NAME`・`STEP_NAME_VERIFY_DEEP`・`sprt-architecture-guards` は `opsx-` で
ないので対象外（`sprt-*` は次の change）。
**却下した案**: spirits と同じく CLI の導入も条件に足す案（スキルが無いのに CLI だけがある環境は
あり得るが、その場合は初期化の確認が先に動く）。

### Decision 3: 本文は送る時に `SKILL.md` から読む

`/opsx-<手順>` を打った時、`Setup.skills` から対応スキルの `SKILL.md` のパスを探し、
`fs.read_text` で読み、`skills.body` で front matter を除いた本文全体を、入力の前に置いて 1 つの
依頼にする。spirits が `resources_discover` の時点で本文を写して prompt template を書き出して
いたのと違って、Awamoride には prompt template の仕組みが無い (C-5)。代わりに送る時に読むので
`/reload` も要らない。Awamoride のソースに本文を複製しない。

### Decision 4: 送り方は既存の `one_turn` を使う

`/init` と `/review` がそうしているように、`/opsx-*` も
`one_turn(t.opts, setup_now(t, place), s, 本文 + "\n\n" + 入力)` で 1 つの依頼にする (C-5)。
`starts_turn` が `/opsx-` で始まる名前を依頼の始まりとして扱うようにし、`marked` でファイルの
状態を保持する。`slash` に分岐を足す。入力が空でも本文は送る（spirits の `opsx-propose` は
変更名をモデルに尋ねさせる）。

### Decision 5: `skill` ツールから `capped` を外す

`tools.skill` は `toolkit.capped(s, ...)` をやめ、`skills.opened(...)` をそのまま返す (C-4)。
`toolkit.capped` は他のツールの結果には残す。スキルの本文は手順そのもので、途中が欠けると
作業が進まない。16,000 文字を超える本文でも省略の印が出ないテストを書く。

**却下した案**: `MAX_RESULT_CHARS` を上げる案（ほかのツールの出力まで長くなる）。省略の印を
残して `read` で読み直させる案（手順の中間が抜けたまま、作業が始まりうる）。

### Decision 6: 初期化は `--scope project --tools agents` で、同意したときだけ

spirits は `openspec init --scope global --tools pi <cwd>` にしていたが、Awamoride では
`openspec init --scope project --tools agents <プロジェクト>` にする。理由は、`--tools agents` が
書く `.agents/skills` を `skills.almd` が読む場所に含めていること (C-3)、project scope なので
プロジェクトの外を変えないこと、comide に pi が無いこと。spirits がしていた既存生成物の事前確認
（spirits Context F-2・F-12）は、project scope で他の生成物を触らないこの形では要らない。
確認は対話の端末 (`opts.tui`) の起動で 1 回だけ、`openspec/` が無いプロジェクトで出す (C-6)。
確認には `editor.choose` を使い、同意したときだけ
`bash -c 'OPENSPEC_TELEMETRY=0 openspec init --scope project --tools agents <プロジェクト>'`
を実行して結果を 1 回通知する。断ったら、`~/.comide/openspec-refused.json` にその
プロジェクトを記録し、次の起動では尋ねない。
置き場所を `~/.comide/` にしたのは、comide が自分で書く記録（`src/settings.almd` の `trust_copy`）と
同じ場所に揃えるためである。記録を消せば、次の起動でまた尋ねる。`openspec/` はプロジェクト直下と
祖先を見る。
**却下した案**: `--scope global` にする案（`~/.agents/skills` を変え、他の製品からも見える）。
既存生成物の事前確認を足す案（project scope では触らない領域なので、確認の少ない形を選ぶ）。
記録せず毎回尋ねる案（spec の「以後の確認を行わないように記録」に反する）。
**対価**: 状態ファイルが 1 つ増える。
**撤回条件**: 起動時の確認をやめるとき。`/opsx-*` を前提から外すときは、検出と `init` を一緒に外す。

### Decision 7: 新しいモジュールは `src/openspec.almd` の 1 つだけ

検出・接続表・供給する名前の判定・初期化の確認・拒否の記録を `src/openspec.almd` に集める。
comide の仕組み（`skills.almd`、`agent.almd` の `one_turn`・`slash`・`starts_turn`、`editor.choose`、
`ui`、`fs`・`json`）は写さず使う。新規レイヤや新しい依存は増やさない。`toolkit.capped` の撤廃と
`/opsx-*` の分岐は既存ファイルの少しの改修に留める。

呼ぶのは `src/agent.almd`（`/opsx-*` の分岐と起動時の確認）と `src/tools.almd` である。
**却下した案**: `agent.almd` と `tools.almd` に直接書く案（供給と初期化の確認が同じ検出結果を
使い、判定が分散する）。
**対価**: モジュールと import が 1 つずつ増える。
**撤回条件**: 呼び出し元が 1 か所になったとき。

### Decision 8: `openspec/config.yaml` の `context` はこの change の作業の 1 つにする

`context` に Awamoride の概要、Almide の版（0.71.3）、検査の方法（`almide check`・`almide test`・
`ci/check.sh`）、comide 由来であること、対象外の事項を書く。OpenSpec の artifact がこの
リポジトリの事実に当たらないようにする。設定は `openspec context --json` で読める。

## Risks / Trade-offs

- **[Risk] `openspec --version` が応答しないと起動が遅れる** → Mitigation: 期限付きで、1 プロセスに
  1 回。時間切れは未導入として扱い、他の機能は動く。
- **[Risk] `openspec` の版番号の形式が変わると検出が黙って未導入になる** → Mitigation: 素の
  `major.minor.patch` だけを版として読み、それ以外は未導入とする。検出のテストで押さえる。
- **[Risk] `.agents/skills` に置くと他のエージェント製品からも見える** → Mitigation: 初期化の
  確認で同意を取ってから `--tools agents` を書く。
- **[Risk] `--tools agents` の install がプロジェクトの `.agents/skills` の既存スキルを整理しうる**
  → Mitigation: `openspec/` が無いプロジェクトで、明示的な同意のあとでのみ実行する。実行結果は
  1 回通知し、失敗しても再試行・強制をしない。
- **[Trade-off] `/opsx-*` は CLI が無くても出す** → スキルが読み込まれていることだけを条件にする
  (Decision 2)。CLI が無いと手順の中の `openspec` のコマンドは失敗するが、入口は残る。
- **[Risk] スキル本文を省略しないと会話が長くなる** → Mitigation: スキルは手順そのもので、欠けると
  作業が進まない。長さの上限は読み込むスキルの数に依存する。

## Open Questions

なし。判断が要る点は、`/opsx-*` を CLI の導入にも条件にするか (Decision 2) と、初期化の scope
(Decision 6) の 2 つで、どちらも本 change の範囲として決めた。
