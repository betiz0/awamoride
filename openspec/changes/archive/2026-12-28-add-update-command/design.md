# Design

## Context

動機は proposal.md の Why を参照。

- `scripts/install.sh` は、取得、sha256 の照合、展開した版の `--version` の確認、
  `~/.awamoride/versions/<VERSION>/` への配置、リンクの切り替え、1 つ前の版の保持を既に行う。
- `bin/awamoride` はリンクをたどって自分の置き場所を見つけ、`--version` 以外を `bin/comide` に渡す。
  今の `awamoride update` は、comide が「unknown command」と答える。
- Awamoride の版はアーカイブの `VERSION` にある。`src/main.almd` の `VERSION` は comide の版 (0.9.12)。
- `install.sh` の最新版の検索は `curl` だけで、`gh` を使うのはダウンロードだけである。リポジトリは今
  非公開で、検索は 404 になる。
- `install.sh` は同じ版でも入れ直し、その版のディレクトリを一度消す。

## Goals / Non-Goals

**Goals:**

- 配置と検証の手順を `install.sh` の 1 か所に保つ。

**Non-Goals:**

- `awamoride --help` は comide の使い方をそのまま出す今の動作を変えない。`update` は README と
  `awamoride update --help` で知らせる。
- `install.sh` を直接使ったときの動作（同じ版の入れ直しを含む）は、最新版の検索と起動確認のほかは変えない。

## Decisions

### Decision 1: `bin/awamoride` で受け、`install.sh` に任せる

```
awamoride update [VERSION]
  bin/awamoride            引数の確認、置き場所の確認、VERSION を unset
    exec sh libexec/install.sh --update [VERSION]
      install.sh           版の決定と比較 --> 取得、照合、配置（今の処理）
```

`update` は最初の引数のときだけ受ける。`awamoride run update` などは今までどおり comide に渡る。

- 代案: `src/main.almd` に実装する。comide は Awamoride の版も配置も知らず、手順が 2 か所になるので採らない。

### Decision 2: `install.sh` をアーカイブの `libexec/` に同梱する

`build-release.sh` が `scripts/install.sh` を `libexec/install.sh` に写す。

- 代案: 実行のたびに `raw.githubusercontent.com` から取る。非公開の間は 404 になり、取ったものを照合する
  手段もないので採らない。

### Decision 3: 比べる相手は、リンクが指す版

`--update` のとき、`install.sh` は `~/.awamoride/bin/awamoride` のリンク先からインストール済みの版を読む。
1 つ前の版を残すために今も同じ読み方をしているので、それを前に移して共有する。古い版の
ディレクトリから直接起動された場合も、実際に使われている版と比べられる。版を読めなければ、比べずに入れる。

同じ版なら、指定の有無によらず何もしない。使用中のディレクトリを消さないためで、壊れた版の入れ直しは
`install.sh` を直接使う。新旧の比較で止めるのは、版の指定が無いときだけである。

### Decision 4: 比較は最初の `-` を `~` に替えて `sort -V`

GNU の `sort -V` は `~` を何よりも前に置くので、`0.1.1 < 0.2.0-rc.2 < 0.2.0-rc.10 < 0.2.0` の順になる
（手元で確認済み）。そのままの `-` では `0.2.0-rc.1` が `0.2.0` より後になる。対象は glibc の Linux
だけなので、coreutils に頼れる。

- 代案: 番号の比較を sh で書く。行数が増え、rc の扱いを誤りやすいので採らない。

### Decision 5: 最新版の検索にも `gh` を使う

`curl` の結果をいったん受けてから `tag_name` を取り出す。取れず、検索先が既定のままで、`gh` がログイン
済みなら `gh api repos/betiz0/awamoride/releases/latest --jq .tag_name` を使う。同じ API なので、
draft と prerelease が除かれる点も同じである。今はパイプの終了コードが `head` のものなので、`curl` の失敗が
「見つからない」に化けている。あわせて直す。

検査のために、検索先を `AWAMORIDE_RELEASE_LATEST_URL` で替えられるようにする。今の
`AWAMORIDE_RELEASE_BASE_URL` と同じ扱いで、替えたときは `gh` を使わない。

### Decision 6: 置き場所の確認は実体のパスで行う

`bin/awamoride` が、自分の根の親と `$HOME/.awamoride/versions` を、どちらも `pwd -P` で比べる。ホームが
リンクでも正しく判定できる。一致しないか、`libexec/install.sh` が無ければ断る。

### Decision 7: 起動確認は `--version` の終了コードも見る

`awamoride <版>` の行は、本体を起動する前に `bin/awamoride` が出す。1 行目だけでは、本体が起動できない
版も通ってしまう。`--version` の終了コードが 0 で、かつ 1 行目が入れる版と同じときだけ、配置に進む。
`install.sh` を直接使うときも同じ確認になる。

## Risks / Trade-offs

- [残すのは 1 つ前の版だけなので、会話を開いたまま 2 回更新すると、その会話が使う `golemide` が消える]
  → 既知の制限とする。1 回の更新なら動き続ける。その会話は開き直せば新しい版で動く。
- [更新するのは古い版に同梱された `install.sh` なので、将来アーカイブの形を変えると古い版から更新できなく
  なる] → アーカイブの名前と中の `bin/awamoride` の位置を保つ。変えるときは `install.sh` の取り直しを案内する。
- [認証なしの GitHub API には回数の制限がある] → 失敗として扱い、今の版を残す。`gh` があればそちらで続く。
- [sha256 はアーカイブと同じ場所から取るので、壊れは見つかるが、配布元の乗っ取りは防げない] → 今の
  `install.sh` と同じ水準で、この change では変えない。

## Migration Plan

1. この change を含む版をリリースする。
2. `update` を持たない版（`0.1.0-rc.2` など）からは、最初の 1 回だけ `install.sh` で入れる。
3. 引数なしの更新は、安定版が 1 つ公開されてから使える。それまでは版を指定する。

戻すときは `awamoride update <前の版>` を使う。`update` を持たない版に戻した後は、`install.sh` を使う。
