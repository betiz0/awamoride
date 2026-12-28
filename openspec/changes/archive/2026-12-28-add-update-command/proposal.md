# Proposal

## Why

インストール済みの Awamoride を新しくするには、`install.sh` を取り直して実行するしかない。リポジトリが
非公開の間は、README の `curl ... | sh` も最新版の検索も認証なしでは通らず、版を調べて `VERSION` を
渡す必要がある。`awamoride update` だけで済むようにする。

## What Changes

- `awamoride update` を加える。最新の安定版を調べ、今の版より新しければ入れる。最新のときと、今の版の方が
  新しいときは、何も変えずに終了コード 0 で終わる。
- `awamoride update VERSION` で、指定した版を入れる。rc も、古い版へ戻すこともできる。
- `awamoride update --help` で使い方を出す。
- リリースのアーカイブに `install.sh` を同梱し、更新はそれを使う。
- 最新版を調べるとき、`curl` で取れなければ、ログイン済みの `gh` を使う。`install.sh` を直接使うときにも効く。
- 展開した版の本体が起動できないときは、入れずに今の版を残す。`install.sh` を直接使うときにも効く。
- `install.sh` で入れたものではない Awamoride（ソースからの実行など）では、理由を示して断る。

対象外（この change では行わない）:

- 起動時の更新の通知と、自動更新
- 引数なしの更新で rc を対象にすること（`--pre` など）
- 会話の中の `/update`
- Linux x86_64 以外の配布

## Capabilities

### New Capabilities

- `self-update`: インストール済みの Awamoride を、コマンドで別の版に替えること。版の選び方、替えない条件、
  失敗したときの扱い。

### Modified Capabilities

なし。

## Impact

- コード: `bin/awamoride`（`update` の受け付け）、`scripts/install.sh`（版の比較、最新版の検索、起動確認）、
  `scripts/build-release.sh`（同梱）。`src/*.almd` は変えない。
- 配布物: `awamoride-linux-x64.tar.gz` に `libexec/install.sh` が増える。
- 検査: `scripts/install.test.sh`。リリースの workflow が既に実行している。
- 文書: `README.md` と `README.ja.md`。
- 外部: GitHub の Releases API。`gh` は今までどおり任意で、必須にはしない。
