# self-update Specification

## Purpose

インストール済みの Awamoride を、利用者がコマンド 1 つで別の版に替えられるようにする。どの版を選ぶか、いつ
何も変えないか、失敗したときに今の版をどう守るかを定める。

## Requirements

### Requirement: 最新の安定版への更新

システムは、`awamoride update` が引数なしで実行されたとき、公開済みの最新の安定版を調べ、インストール済みの
版より新しければ、その版に替えなければならない。(SHALL)
rc などの prerelease を対象にしてはならない。(MUST NOT)

#### Scenario: 新しい安定版がある

- **WHEN** `0.1.1` が入っていて最新の安定版が `0.2.0` のときに、`awamoride update` を実行する
- **THEN** 終了コード 0 で終わり、次の `awamoride --version` の 1 行目は `awamoride 0.2.0` になる

#### Scenario: rc から同じ番号の正式版へ

- **WHEN** `0.2.0-rc.2` が入っていて最新の安定版が `0.2.0` のときに、`awamoride update` を実行する
- **THEN** `0.2.0` に替わる

#### Scenario: 新しい rc だけがある

- **WHEN** `0.1.1` が入っていて、最新の安定版が `0.1.1`、それより新しい公開版が `0.2.0-rc.1` だけのときに、
  `awamoride update` を実行する
- **THEN** `0.1.1` のまま変わらない

### Requirement: 更新が要らないとき

システムは、引数なしの更新で、インストール済みの版が最新の安定版と同じか、それより新しいとき、
何もダウンロードせず、何も変えずに、その旨を表示して終了コード 0 で終わらなければならない。(SHALL)

#### Scenario: すでに最新

- **WHEN** 最新の安定版 `0.2.0` が入っているときに、`awamoride update` を実行する
- **THEN** 最新であることが表示され、アーカイブは取得されず、終了コード 0 で終わる

#### Scenario: 今の版の方が新しい

- **WHEN** `0.2.0-rc.1` が入っていて最新の安定版が `0.1.1` のときに、`awamoride update` を実行する
- **THEN** `0.2.0-rc.1` のまま変わらず、両方の版が表示され、終了コード 0 で終わる

### Requirement: 指定した版への更新

システムは、`awamoride update VERSION` が実行されたとき、新旧と prerelease かどうかを問わず、その版に
替えなければならない。(SHALL)
その版がすでに使われているときは、何も変えずに終了コード 0 で終わらなければならない。(SHALL)

#### Scenario: rc を指定する

- **WHEN** `0.1.1` が入っているときに、`awamoride update 0.2.0-rc.1` を実行する
- **THEN** `0.2.0-rc.1` に替わる

#### Scenario: 古い版へ戻す

- **WHEN** `0.2.0` が入っているときに、`awamoride update 0.1.1` を実行する
- **THEN** `0.1.1` に替わる

#### Scenario: 今の版を指定する

- **WHEN** `0.2.0` が入っているときに、`awamoride update 0.2.0` を実行する
- **THEN** アーカイブは取得されず、`0.2.0` のまま終了コード 0 で終わる

### Requirement: 環境変数 VERSION の影響を受けない

システムは、`awamoride update` の対象の版を引数だけで決め、環境変数 `VERSION` を使ってはならない。(MUST NOT)

#### Scenario: 別の目的の VERSION が設定されている

- **WHEN** 環境変数 `VERSION` が `9.9.9` のシェルで、`awamoride update` を実行する
- **THEN** 最新の安定版が対象になり、`9.9.9` を取得しようとしない

### Requirement: 失敗したときに今の版を残す

システムは、最新版の検索、取得、sha256 の照合、展開した版の起動確認のどれかに失敗したとき、理由を標準エラーに
出して 0 以外で終わり、インストール済みの版を使える状態のまま残さなければならない。(SHALL)

#### Scenario: sha256 が合わない

- **WHEN** 取得したアーカイブの sha256 が公開された値と合わない
- **THEN** 0 以外で終わり、`awamoride --version` は前と同じ版を示す

#### Scenario: 展開した版が起動できない

- **WHEN** sha256 は合うが、展開した版の本体が起動に失敗する
- **THEN** 理由が標準エラーに出て 0 以外で終わり、`awamoride --version` は前と同じ版を示す

#### Scenario: 最新の安定版を調べられない

- **WHEN** ネットワークに出られないか、安定版がまだ公開されていないときに、`awamoride update` を実行する
- **THEN** 最新の安定版が分からなかったことが表示され、0 以外で終わり、今の版は変わらない

### Requirement: 非公開リポジトリでの最新版の検索

システムは、最新の安定版を認証なしで調べられず、`gh` が使えてログイン済みのとき、`gh` で調べなければ
ならない。(SHALL)
`gh` が無いことだけを理由に、認証なしで調べられる更新を失敗させてはならない。(MUST NOT)

#### Scenario: 非公開で gh にログインしている

- **WHEN** 認証なしの検索が 404 になり、`gh` がログイン済みのときに、`awamoride update` を実行する
- **THEN** `gh` で得た最新の安定版が対象になる

#### Scenario: gh が無い

- **WHEN** 認証なしの検索が成功し、`gh` が入っていないときに、`awamoride update` を実行する
- **THEN** 更新は `gh` なしで進む

### Requirement: インストーラで入れたものだけを更新する

システムは、実行された Awamoride がインストーラの置き場所（`~/.awamoride/versions/`）のものでないとき、
何も変えずに、更新できない理由を表示して 0 以外で終わらなければならない。(SHALL)

#### Scenario: ソースのチェックアウトから実行する

- **WHEN** リポジトリの `bin/awamoride update` を実行する
- **THEN** インストーラで入れたものではないことが表示され、0 以外で終わり、`~/.awamoride` は変わらない

#### Scenario: リンクをたどって実行する

- **WHEN** `~/.local/bin/awamoride` から `~/.awamoride/bin/awamoride` へのリンクで `awamoride update` を
  実行する
- **THEN** インストーラで入れたものとして更新される

### Requirement: update の使い方と引数の誤り

システムは、`awamoride update --help` で使い方を表示して終了コード 0 で終わらなければならない。(SHALL)
知らないオプション、2 つ以上の版、版の形をしていない引数には、使い方を標準エラーに出して終了コード 2 で
終わり、何も変えてはならない。(SHALL)

#### Scenario: 使い方を見る

- **WHEN** `awamoride update --help` を実行する
- **THEN** 使い方が表示され、通信は行われず、終了コード 0 で終わる

#### Scenario: 引数の誤り

- **WHEN** `awamoride update --pre` または `awamoride update latest` を実行する
- **THEN** 使い方が標準エラーに表示され、終了コード 2 で終わる
