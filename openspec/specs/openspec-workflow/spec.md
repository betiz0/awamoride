# openspec-workflow Specification

## Purpose

Awamoride の開発を、Awamoride 自身の上で OpenSpec を使って進められるようにする。spirits が pi の上で
行っていた OpenSpec の取り込み（CLI の検出、`/opsx-*` の供給、スキル本文の由来、プロジェクト初期化の
確認）を、comide にある仕組みのまま移す。

## Requirements

### Requirement: OpenSpec CLI の検出

システムは、`openspec --version` を 15 秒の期限つきで実行して版を読み、その版が 2.1.0 以上のときに
限って OpenSpec を導入済みと判定しなければならない。(SHALL)
判定はパッケージ名に依存してはならない。(MUST NOT)
実行できない、版を読み取れない、15 秒以内に終わらない、版が 2.1.0 未満の、いずれかの場合は
未導入と判定しなければならない。(SHALL)
検出は 1 プロセスにつき 1 回までとし、同じプロセスで 2 回目は実行しない。(SHALL)

#### Scenario: 版が 2.1.0 以上なら導入済み

- **WHEN** `openspec --version` が `2.4.2` を返す
- **THEN** OpenSpec は導入済みと判定される

#### Scenario: 旧版は未導入

- **WHEN** `openspec --version` が `2.0.4` を返す
- **THEN** OpenSpec は未導入と判定される

#### Scenario: 実行できなければ未導入

- **WHEN** `PATH` 上に `openspec` が無い、または実行が失敗する
- **THEN** OpenSpec は未導入と判定され、セッションは正常に始まる

#### Scenario: 検出は 1 プロセスに 1 回

- **WHEN** 同じプロセスで検出を複数回求める
- **THEN** `openspec --version` は 1 回だけ実行される

#### Scenario: 15 秒を超えたら未導入

- **WHEN** `openspec --version` が 15 秒以内に終わらない
- **THEN** OpenSpec は未導入と判定され、会話は始まる

### Requirement: `/opsx-*` コマンドの供給

システムは、下の対応表にあり、対応する OpenSpec スキルが読み込まれている `/opsx-*` だけを、
入力欄の補完と `/help` に出しなければならない。(SHALL)
対応するスキルが読み込まれていない名前を出してはならない。(MUST NOT)

#### Scenario: 読み込まれたスキルだけが出る

- **WHEN** `openspec-propose` と `openspec-apply-change` だけが読み込まれている
- **THEN** 補完と `/help` に出るのは `/opsx-propose` と `/opsx-apply` だけで、`/opsx-ff` は出ない

#### Scenario: スキルが無い環境では出ない

- **WHEN** OpenSpec のスキルが 1 つも読み込まれていない
- **THEN** `/opsx-*` は補完にも `/help` にも出ない

#### Scenario: 対応するスキルが無い `/opsx-*` は未知のコマンドのまま

- **WHEN** 対応するスキルが読み込まれていない、または対応表に無い `/opsx-*` を打つ
- **THEN** 既存の未知のコマンドと同じく「no command」と表示される

対応表は次の 12 行である。

| コマンド | OpenSpec スキル |
| --- | --- |
| `/opsx-propose` | `openspec-propose` |
| `/opsx-new` | `openspec-new-change` |
| `/opsx-continue` | `openspec-continue-change` |
| `/opsx-ff` | `openspec-ff-change` |
| `/opsx-apply` | `openspec-apply-change` |
| `/opsx-verify` | `openspec-verify-change` |
| `/opsx-archive` | `openspec-archive-change` |
| `/opsx-bulk-archive` | `openspec-bulk-archive-change` |
| `/opsx-sync` | `openspec-sync-specs` |
| `/opsx-update` | `openspec-update-change` |
| `/opsx-explore` | `openspec-explore` |
| `/opsx-onboard` | `openspec-onboard` |

### Requirement: プロンプト本文は読み込んだスキルから作る

システムは、`/opsx-<手順>` に入力 `X` を付けて打ったとき、対応するスキルの `SKILL.md` の本文全体と
`X` を 1 つの依頼としてモデルに渡さなければならない。(SHALL)
本文は読み込んだ `SKILL.md` から取らなければならず、Awamoride のソースに複製してはならない。(SHALL)
入力 `X` は依頼の末尾に残らなければならない。(SHALL)

#### Scenario: 本文と入力が 1 つの依頼になる

- **WHEN** `/opsx-propose add-example` と打つ
- **THEN** 送られる依頼は `openspec-propose` の `SKILL.md` の本文を含み、その後に `add-example` が残る

#### Scenario: ソースに本文の複製が無い

- **WHEN** Awamoride のソースを読む
- **THEN** `openspec-propose` の本文は `SKILL.md` の外に存在しない

#### Scenario: 起動後に SKILL.md を読めなくなったら

- **WHEN** 起動した後に、対応するスキルの `SKILL.md` を読めなくなっている
- **THEN** スキル名と理由が 1 回表示され（文言は既存の `skill` ツールがスキルを読めないときの失敗に
  揃える）、モデルへの依頼は送られず、会話は続く

### Requirement: スキル本文を省略しない

`skill` ツールは、開いたスキルの本文全体をモデルに渡さなければならない。(SHALL)
本文の長さによって途中を省略してはならない。(MUST NOT)

#### Scenario: 長いスキルでも途中が抜けない

- **WHEN** 16,000 文字を超える本文のスキルを `skill` ツールで開く
- **THEN** 結果に省略の印が現れず、本文の末尾まで含まれる

### Requirement: 初期化の確認は対話の端末で 1 回だけ

システムは、対話の端末で起動したときに限り、OpenSpec が導入済みで `openspec/` が無いプロジェクトで、
セッションにつき 1 回だけ初期化するかを尋ねなければならない。(SHALL)
対話の端末でない起動、OpenSpec が未導入の環境、`openspec/` があるプロジェクトでは尋ねてはならない。
(MUST NOT)

#### Scenario: 端末の起動で 1 回尋ねる

- **WHEN** 対話の端末で、OpenSpec が導入済みで `openspec/` が無いディレクトリで会話を始める
- **THEN** 初期化するかの確認が 1 回だけ出る

#### Scenario: 対話でない起動では尋ねない

- **WHEN** `comide -p` や `comide errand` のように対話の端末でない形で起動する
- **THEN** 確認は出ず、`openspec init` も実行されない

#### Scenario: 既にルートがあるプロジェクトでは尋ねない

- **WHEN** `openspec/` があるディレクトリで会話を始める
- **THEN** 確認は出ず、`openspec init` は実行されない

### Requirement: 同意したときだけ初期化する

システムは、同意が得られたときに限って `openspec init --scope project --tools agents <プロジェクト>` を
実行しなければならない。(SHALL)
同意が得られなかった場合、`openspec init` を実行してはならず、そのプロジェクトについて以後の確認を
行わないように記録しなければならない。(SHALL)

#### Scenario: 同意すると初期化する

- **WHEN** 確認に同意する
- **THEN** `openspec init --scope project --tools agents <プロジェクト>` が実行され、結果が 1 回の通知になる

#### Scenario: 断ると何も起きず、次は尋ねない

- **WHEN** 確認を断る
- **THEN** `openspec/` は作られず、次の起動ではそのプロジェクトの確認は出ない

### Requirement: OpenSpec の呼び出しは利用統計を送らない

システムは、Awamoride から起動する `openspec` プロセス（版の検出と同意後の `init`）には
`OPENSPEC_TELEMETRY=0` を渡さなければならない。(SHALL)
その際、Awamoride 自身の環境と OpenSpec のユーザー設定を変更してはならない。(MUST NOT)

#### Scenario: 検出と init は統計を送らない

- **WHEN** 版の検出と同意後の `init` を実行する
- **THEN** どちらの呼び出しも `OPENSPEC_TELEMETRY=0` の環境で起動される

#### Scenario: 親の環境はそのまま

- **WHEN** 初期化の確認を終えたあとの Awamoride プロセスの環境を読む
- **THEN** `OPENSPEC_TELEMETRY` の値は起動前と変わらず、OpenSpec の設定ファイルも変更されない

### Requirement: OpenSpec の有無でほかの機能が落ちない

OpenSpec が無い、検出できない、初期化に失敗した場合でも、システムはセッションの開始と他の機能を
維持しなければならない。(SHALL)

#### Scenario: OpenSpec が無くても会話は動く

- **WHEN** OpenSpec が導入されていない環境で会話を始める
- **THEN** セッションは開始し、`/opsx-*` 以外の機能はそのまま使える

#### Scenario: 初期化が失敗しても会話は続く

- **WHEN** 同意した `openspec init` が失敗する、または 15 秒以内に終らない
- **THEN** 失敗が 1 回通知され、再試行や強制はされず、セッションはそのまま使える
