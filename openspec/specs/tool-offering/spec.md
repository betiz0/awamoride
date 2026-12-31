# tool-offering Specification

## Purpose

会話のモデルに示すツールを少数に保ち、利用者が必要なものだけを増やせるようにする。毎回送る固定文の大きさと、示したツールと実際に使えるツールの一致を守る。

## Requirements

### Requirement: 既定で示すツール

システムは、設定で何も有効にしていない会話で、ターミナルと `read`、`search`、`tree`、`edit`、`write` だけを、いつも使えるツールとしてモデルに示さなければならない。(SHALL)
この組は、既定の方式と `--loop tools` で同じでなければならない。(SHALL)

#### Scenario: 設定の無い会話

- **WHEN** スキルも MCP サーバーも `tools` の設定も無い環境で会話を始める
- **THEN** モデルに示されるツールは `read`、`search`、`tree`、`edit`、`write` とターミナルだけである

#### Scenario: ツールを送る方式

- **WHEN** 同じ環境で `--loop tools` を付けて会話を始める
- **THEN** 送られるツール定義は `read`、`search`、`tree`、`edit`、`write`、`shell` だけである

#### Scenario: 見るだけの会話

- **WHEN** 設定の無い環境で `--read-only` または `--plan` の会話を始め、モデルが `search` と `tree` を呼ぶ
- **THEN** どちらも許可を求めずに実行され、結果がモデルに返る

### Requirement: 設定でツールを有効にする

システムは、個人の設定ファイルと `COMIDE_SETTINGS` で名指されたファイルの `tools` に並ぶ名前のツールを、既定の組に加えて示さなければならない。(SHALL)
有効にできるのは `outline`、`map`、`look`、`solve`、`explore`、`web_search`、`web_fetch`、`remember`、`cell`、`reference` とする。
複数のファイルにある `tools` は合わせて使わなければならない。(SHALL)

#### Scenario: 選んだものだけが増える

- **WHEN** 個人の設定ファイルに `"tools": ["map", "web_fetch"]` と書いて会話を始める
- **THEN** 既定の組に `map` と `web_fetch` だけが加わって示され、どちらも実行できる

#### Scenario: cell は reference を伴う

- **WHEN** Almide が入っている環境で `"tools": ["cell"]` と書いて会話を始める
- **THEN** `cell` と `reference` の両方が示される

#### Scenario: 有効にしても動かせないツール

- **WHEN** `web_search` を有効にしたが、答える検索エンジンが無い
- **THEN** `web_search` は示されない

#### Scenario: 助手の会話

- **WHEN** `explore` を有効にした環境で、`explore` が起動した助手の会話が始まる
- **THEN** 助手には `explore` は示されず、呼ぶと、助手は助手を起動できないことが理由として伝わる

#### Scenario: 知らない名前

- **WHEN** `tools` に、有効にできるツールでも既定のツールでもない名前がある
- **THEN** その名前が使えないことが起動時に利用者へ 1 回表示され、残りの名前は有効になり、会話は始まる

#### Scenario: 書かなくてもよい名前

- **WHEN** `tools` に `read`、`skill`、`mcp_call` のように、既定のツールか、対象があるときだけ示すツールの名前がある
- **THEN** 知らない名前としては表示されず、示すツールは書かなかったときと変わらない

#### Scenario: 形の誤った設定

- **WHEN** `tools` が配列でない、または文字列でない要素を含む
- **THEN** 読めない値があることが起動時に利用者へ 1 回表示され、文字列の要素だけが使われ、会話は始まる

### Requirement: プロジェクトはツールを増やせない

システムは、プロジェクトの `.comide/settings.json` にある `tools` でツールを有効にしてはならない。(MUST NOT)
これは `--trust-project` で信頼した設定でも同じである。
使わなかったことは、起動時に利用者へ表示しなければならない。(SHALL)

#### Scenario: 取得したリポジトリの設定

- **WHEN** `.comide/settings.json` に `"tools": ["solve"]` があるプロジェクトを `--trust-project` で開く
- **THEN** `solve` は示されず、プロジェクトの `tools` を使わないことが表示される

### Requirement: プロジェクトの .env は設定の場所を決められない

システムは、プロジェクトの root または作業ディレクトリの `.env` にある `COMIDE_SETTINGS`、`XDG_CONFIG_HOME`、`HOME` を使ってはならない。(MUST NOT)
使わなかったことは、変数の名前を挙げて起動時に利用者へ表示しなければならない。(SHALL)
値は表示してはならない。(MUST NOT)
起動した側の環境変数と、個人の `golemide/.env` にあるものは、これまでどおり使わなければならない。(SHALL)
これは会話と `comide errand` の両方に適用しなければならない。(SHALL)

#### Scenario: .env が設定ファイルを指す

- **WHEN** `.env` に `COMIDE_SETTINGS=extra.json` があり、`extra.json` に `tools`、`allow` ルール、hooks があるプロジェクトで会話を始める
- **THEN** そのどれも使われず、`COMIDE_SETTINGS` を使わないことが表示される

#### Scenario: .env が個人の設定の場所を差し替える

- **WHEN** `XDG_CONFIG_HOME` が環境に無く、`.env` に `XDG_CONFIG_HOME` があるプロジェクトで会話を始める
- **THEN** 個人の設定は `~/.config/comide/settings.json` から読まれ、`XDG_CONFIG_HOME` を使わないことが表示される

#### Scenario: .env がホームディレクトリを差し替える

- **WHEN** `HOME` も `XDG_CONFIG_HOME` も環境に無く、`.env` に `HOME` があり、その先に `tools`、`allow` ルール、hooks を持つ `.config/comide/settings.json` があるプロジェクトで会話を始める
- **THEN** そのどれも使われず、`HOME` を使わないことが表示される

#### Scenario: 作業ディレクトリの .env

- **WHEN** プロジェクトの root と違うディレクトリから comide を起動し、そのディレクトリの `.env` に `COMIDE_SETTINGS` がある
- **THEN** それは使われず、`COMIDE_SETTINGS` を使わないことが表示される

#### Scenario: 同じ .env のほかの変数

- **WHEN** `.env` に `COMIDE_SETTINGS` と `LOCAL_API_KEY` がある
- **THEN** `LOCAL_API_KEY` はこれまでどおり使われる

#### Scenario: 起動した側が指定する

- **WHEN** 環境変数 `COMIDE_SETTINGS` で `"tools": ["map"]` のファイルを指して会話を始める
- **THEN** `map` が示される

### Requirement: プロジェクトの .env は動かすプログラムを決められない

システムは、プロジェクトの root または作業ディレクトリの `.env` にある、comide が動かすプログラムを指す変数を使ってはならない。(MUST NOT)
対象は `COMIDE_RUNNER`、`COMIDE_GOLEMIDE`、`COMIDE_BIN`、`COMIDE_HOME`、`COMIDE_SHELL`、`COMIDE_PASTE_IMAGE`、`NAUTRA`、`PATH` とする。
表示と適用の範囲は「プロジェクトの .env は設定の場所を決められない」と同じでなければならない。(SHALL)

#### Scenario: .env が実行の仲介役を指す

- **WHEN** `.env` に `COMIDE_RUNNER` があり、プロジェクトの中のプログラムを指すプロジェクトで `--read-only` の会話を始める
- **THEN** そのプログラムは動かず、`COMIDE_RUNNER` を使わないことが表示される

#### Scenario: 起動した側が仲介役を指定する

- **WHEN** 環境変数 `COMIDE_RUNNER` でプログラムを指して会話を始める
- **THEN** そのプログラムを通してツールのコマンドが実行される

### Requirement: プロジェクトの .env は起動するプログラムに読み込ませるものを決められない

システムは、プロジェクトの root または作業ディレクトリの `.env` にある、comide が自分で起動するプログラムにファイルや命令を読み込ませる変数を使ってはならない。(MUST NOT)
対象は `BASH_ENV`、`SHELLOPTS`、`BASHOPTS`、`PS4`、`LD_PRELOAD`、`LD_AUDIT`、`LD_LIBRARY_PATH`、`GCONV_PATH`、`NODE_OPTIONS`、`NODE_PATH`、`CURL_HOME`、`OPENSSL_CONF`、`OPENSSL_ENGINES`、`OPENSSL_MODULES` と、`BASH_FUNC_`、`DYLD_`、`GIT_` で始まるものとする。
表示と適用の範囲は「プロジェクトの .env は設定の場所を決められない」と同じでなければならない。(SHALL)

#### Scenario: .env がシェルに読み込むファイルを指す

- **WHEN** `.env` に `BASH_ENV` があり、プロジェクトの中のファイルを指すプロジェクトで `--read-only` の会話を始める
- **THEN** そのファイルは実行されず、`BASH_ENV` を使わないことが表示される

### Requirement: 対象があるときだけ示すツール

システムは、`skill` をスキルが 1 つ以上あるときだけ、`mcp_tools`、`mcp_describe`、`mcp_call` を MCP サーバーが 1 つ以上設定されているときだけ示さなければならない。(SHALL)
これらは `tools` に書かなくても示されなければならない。(SHALL)

#### Scenario: スキルだけがある

- **WHEN** スキルが 1 つあり、MCP サーバーの設定が無い環境で会話を始める
- **THEN** `skill` は示され、`mcp_` で始まるツールは示されない

#### Scenario: MCP サーバーがある

- **WHEN** 個人の設定ファイルに MCP サーバーが 1 つある環境で会話を始める
- **THEN** `mcp_tools`、`mcp_describe`、`mcp_call` が示される

### Requirement: 示していないツールの呼び出し

システムは、comide にあるがこの会話で示していないツールをモデルが呼んだとき、許可を求めず、hook も動かさずに断らなければならない。(SHALL)
断る返事は、そのツールがこの会話で使えないことと、その理由をモデルに伝えなければならない。(SHALL)
理由が有効にしていないことであれば、有効にするのは利用者であることも伝えなければならない。(SHALL)
有効にしてあるのに動かせないツールについて、設定で有効にできると伝えてはならない。(MUST NOT)

#### Scenario: 無効な remember を呼ぶ

- **WHEN** 設定の無い会話で、モデルが `remember` を呼ぶ
- **THEN** 記憶のファイルは変わらず、`remember` が使えないことと、利用者が設定の `tools` で有効にできることがモデルに伝わり、会話は続く

#### Scenario: 無効な solve を呼ぶ

- **WHEN** `solve` を有効にしていない会話で、モデルが `solve` を呼ぶ
- **THEN** 検証コマンドの許可は求められず、`solve` が有効でないこと、有効にするのは利用者であること、`edit` と `write` で直接編集することがモデルに伝わる

#### Scenario: 有効だが動かせないツールを呼ぶ

- **WHEN** `web_search` を有効にしたが答える検索エンジンが無い会話で、モデルが `web_search` を呼ぶ
- **THEN** 検索エンジンが答えないことが理由として伝わり、設定で有効にするようには伝えられない

### Requirement: 示していないツールを勧めない

システムは、プロンプト、ツールの説明、ツールの結果、依頼に添える案内で、示していないツールを使うように勧めてはならない。(MUST NOT)

#### Scenario: テストが失敗したとき

- **WHEN** `solve` を有効にしていない会話で、テストのコマンドが失敗する
- **THEN** モデルに返る結果に `solve` を勧める文は無い

#### Scenario: 画像を名指したとき

- **WHEN** `look` を有効にしていない会話で、利用者が `@` で画像を名指す
- **THEN** モデルには、画像を見る手段がこの会話に無く、`look` を有効にすれば見られると利用者に伝えることが示される

#### Scenario: Web のツールを片方だけ有効にする

- **WHEN** `web_search` と `web_fetch` の片方だけが示される会話を始める
- **THEN** 示されたツールの説明にも本文にも、もう片方の名前は現れない

#### Scenario: Web のツールを両方有効にする

- **WHEN** `web_search` と `web_fetch` の両方が示される会話を始める
- **THEN** `web_search` の説明は、結果に頼る前に `web_fetch` でページを読むように求める

#### Scenario: 言語の案内

- **WHEN** Almide が入っているが、`reference` を有効にしていない環境で会話を始める
- **THEN** プロンプトに `reference` を呼ぶように求める文は無い

### Requirement: solve の説明は一つの方針に従う

システムは、`solve` を示すとき、使う場面を「既にあるコードを、既にあるコマンドで確かめられる変更」に限って説明しなければならない。(SHALL)
`solve` を変更の既定の方法と説明してはならない。(MUST NOT)

#### Scenario: solve を有効にした会話

- **WHEN** `solve` を有効にし、golemide が呼べるモデルで会話を始める
- **THEN** 本文と `solve` の説明は同じ使う場面を述べ、`write` の説明は `solve` へ誘導しない

### Requirement: 固定文の大きさ

システムは、設定の無い対話で、プロジェクトの構成、git の状態、プロジェクトや利用者の指示、スキル一覧、記憶と、文中に現れるプロジェクトのパスを除いた固定文を、ツールの説明も含めて 8,000 字以内に収めなければならない。(SHALL)

#### Scenario: 既定の固定文

- **WHEN** 既定の方式で、設定の無い対話の固定文を組み立てる
- **THEN** プロジェクトのパスを除いた長さは、パスの長さによらず 8,000 字以内で、`read`、`search`、`tree`、`edit`、`write` の説明と引数がすべて含まれる

#### Scenario: 見出しと箇条書き

- **WHEN** 既定の方式の固定文を組み立てる
- **THEN** ツール一覧の各項目は、それぞれ新しい行から始まる

### Requirement: 使えるツールを利用者が確かめられる

システムは、`/status` で、有効にしたツールと、有効にできるがまだ無効のツールを表示しなければならない。(SHALL)
有効にしたが動かせないツールは、使えるツールと区別し、理由を付けて表示しなければならない。(SHALL)

#### Scenario: map だけを有効にした会話

- **WHEN** `map` だけを有効にした会話で `/status` と打つ
- **THEN** 有効なツールに `map` が、無効なツールに `solve` と `web_search` が表示される

#### Scenario: 有効だが動かせないツールがある会話

- **WHEN** `web_search` を有効にしたが答える検索エンジンが無い会話で `/status` と打つ
- **THEN** `web_search` は動かせないツールとして、検索エンジンが答えないという理由と共に表示される
