# Tasks

検証は `scripts/install.test.sh` で行う。一時的な `HOME` と手元の HTTP サーバーを使い、本物の
`~/.awamoride` と GitHub には触れない。先に `scripts/build-release.sh VERSION OUT` でアーカイブを作る。

## 1. install.sh の更新用の動作

- [x] 1.1 `scripts/install.sh` の最新版の検索を直す。`curl` の失敗を見分け、`gh` に切り替え、
  `AWAMORIDE_RELEASE_LATEST_URL` で検索先を替えられるようにする (Decision 5)。先頭の説明も直す。
  検証: `install.test.sh` に、手元の検索先から版が決まること、404 のとき理由が出て 0 以外で終わること、
  失敗する偽の `curl` とログイン済みの偽の `gh` を `PATH` に置くと `gh` の版が選ばれること、
  `gh` の無い `PATH` でも、`curl` で調べられれば更新できることを足して通ること。
- [x] 1.2 `scripts/install.sh` に `--update [VERSION]` を加える。リンクが指す版と比べ、同じ版なら何もせず、
  版の指定が無く今の方が新しいときも何もしない (Decision 3, 4)。`--help` の文も直す。
  検証: `install.test.sh` で、アーカイブの `VERSION` だけを替えて詰め直した複数の版を配り、
  `0.1.1 < 0.2.0-rc.2 < 0.2.0-rc.10 < 0.2.0` の隣り合う組について、上がることと下がらないことを確かめる。
  何もしない場合は、HTTP サーバーの記録にアーカイブの取得が無いこと。`--update` なしの同じ版の
  入れ直しが、今までどおり動くこと。
- [x] 1.3 `scripts/install.sh` の起動確認で、`--version` の終了コードも確かめる (Decision 7)。
  検証: `install.test.sh` に、本体が起動に失敗し sha256 は合う版を足す。`awamoride update` と、`--update`
  なしの `install.sh` のどちらも、理由を出して 0 以外で終わり、前の版が動くこと。

## 2. awamoride update

- [x] 2.1 `scripts/build-release.sh` で `scripts/install.sh` を `libexec/install.sh` に同梱する (Decision 2)。
  検証: 作ったアーカイブの `tar tzf` に `awamoride-linux-x64/libexec/install.sh` があること。
- [x] 2.2 `bin/awamoride` に `update` を加える。使い方、引数の誤り、置き場所の確認、環境変数 `VERSION` の
  除去、同梱の `install.sh` の呼び出し (Decision 1, 6)。先頭の説明も直す。
  検証: `install.test.sh` に次を足して通ること。
  - 引数なしで新しい安定版に替わり、`--version` の 1 行目がその版になる
  - rc の指定と、古い版の指定で替わる
  - 今の版の指定では何も取得しない
  - `VERSION=9.9.9` があっても最新の安定版が選ばれる
  - sha256 の合わない版では 0 以外で終わり、前の版が動く
  - 別の場所からのリンクを通しても更新できる
  - リポジトリの `bin/awamoride update` は断られ、`~/.awamoride` が変わらない
  - `update --help` は 0、`update --pre`・`update latest`・版が 2 つのときは 2 で終わる
- [x] 2.3 `README.md` と `README.ja.md` の Setup の節に、`awamoride update`、版の指定、安定版だけが対象で
  あること、`update` の無い版からは最初に `install.sh` が要ることを書く。
  検証: 両方の README に `awamoride update` があることを `grep` で確かめ、書いたコマンドが 2.2 の検査に
  あること。

## 3. 全体の確認

- [x] 3.1 アーカイブを作り直し、`scripts/install.test.sh` と `ci/check.sh` を通す。
  検証: どちらも終了コード 0 で終わり、本物の `~/.awamoride/bin/awamoride` のリンク先が前後で変わらないこと。

## Workflow follow-up

- リリース後、実際の環境で `awamoride update` を実行し、GitHub から更新できることを確かめる。
