# Awamoride

*泡盛で*

O6lvl4 の [comide](https://github.com/O6lvl4/comide) を履歴ごと取り込んだ派生で、以後は別に開発します
（[docs/upstream.md](docs/upstream.md)）。コマンド名と設定名はまだ `comide` のままで、以下は comide の README です。

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/comide-cover-dark.png">
    <img src="docs/images/comide-cover.png" alt="comide — A coding agent in the terminal." width="720">
  </picture>
</p>

<p align="center">Claude Code、Codex、Aider と同じ種類の、ターミナルのコーディングエージェント。<br>コードの変更は golemide に任せます。</p>
<p align="center">
  <a href="README.md"><img alt="English" src="https://img.shields.io/badge/English-d0d7de?style=flat-square"></a>
  <a href="README.ja.md"><img alt="日本語" src="https://img.shields.io/badge/%E6%97%A5%E6%9C%AC%E8%AA%9E-24292f?style=flat-square"></a>
</p>

```sh
comide                                # このディレクトリで会話する。/exit で終わる
comide run "fix the flaky tests"      # 頼みごとを 1 回だけ実行して終わる
comide --yes --root ../project        # シェルと検証コマンドを確認なしで実行する
comide errand "make the build pass"   # 1 つのタスクを、誰も見ていない端末で最後までやる
```

何を見て何を変えるかは comide が決めます。コードの変更は
[golemide](https://github.com/O6lvl4/golemide) に渡し、golemide が編集・テスト・やり直しを
テストが通るまで繰り返します。

## セットアップ

Linux x86_64（glibc 2.39 以降。Ubuntu 24.04、Debian 13 など）なら、これだけで入ります（root 不要）:

```sh
curl -fsSL https://raw.githubusercontent.com/betiz0/awamoride/main/scripts/install.sh | sh
```

`VERSION=0.1.0` を付ければその版を、`--uninstall` を付ければ外します。入る場所は
`~/.awamoride/` で、`~/.comide` と `~/.config/comide` は触りません。

入れた後は、コマンドで更新できます:

```sh
awamoride update          # 最新の安定版が今の版より新しければ、それに替える
awamoride update 0.1.1    # その版に替える。古い版や prerelease も指定できる
```

版を指定しないときの対象は安定版だけです。`0.2.0-rc.2` のような prerelease は、版を指定して入れます。
`0.1.1` 以前の版には `update` が無いので、最初の 1 回だけ `install.sh` で入れ直してください。

以下は、ソースから組み立てる人向けの手順です。

1. **Almide**：0.70.0 以降。
2. **golemide 0.2.0 以降**を `PATH` に置く。comide の編集と `solve` は golemide を通ります。
   見つからないときや古いときは、起動時にそう表示します。
   ```sh
   git clone https://github.com/O6lvl4/golemide && cd golemide
   almide build src/main.almd -o golemide && ln -s "$PWD/golemide" ~/.local/bin/golemide
   ```
3. **comide**
   ```sh
   git clone https://github.com/O6lvl4/comide && cd comide
   almide build src/main.almd -o comide
   ln -s "$PWD/bin/comide" ~/.local/bin/comide
   ```
4. **認証情報**は golemide と共通です。Cloudflare Workers AI の `CLOUDFLARE_ACCOUNT_ID` と
   `CLOUDFLARE_API_TOKEN` を `~/.config/golemide/.env` に書きます（プロジェクトの `.env` や環境変数でも可）。
   golemide の `solve` はこれで動きます。

会話のモデルは `--model プロバイダ:モデル`（または `/model`）で選びます。

| `--model` | 動く先 |
|---|---|
| `cf:glm-5.3`（既定） | Cloudflare Workers AI |
| `openai:gpt-5`、`openrouter:…`、`deepseek:…`、`zai:…`、`groq:…`、`ollama:…`、`lmstudio:…` | その OpenAI 互換サービス。`OPENAI_API_KEY` などで認証 |
| `anthropic:claude-sonnet-4-5`、`gemini:gemini-2.5-pro` | Anthropic の Messages API か Gemini。`ANTHROPIC_API_KEY`、または `GEMINI_API_KEY` / `GOOGLE_API_KEY` で認証 |
| `NAME:MODEL` | それ以外の OpenAI 互換サービス。`NAME_BASE_URL` と `NAME_API_KEY` で指定 |
| `claude`、`claude:opus` | Claude Code の `claude -p`（Claude のログインで動く）。ツールは comide が実行 |

`--effort LEVEL` は上の `PROVIDER:MODEL` には書いたまま送られます（`claude -p` は受け取りません）。
1 回の呼び出しは `$COMIDE_CALL_TIMEOUT_S` 秒（既定 900）かかり、その間
`$COMIDE_CALL_IDLE_S` 秒（既定 120）何も送らなければ打ち切ります。手元の遅いモデルでは
両方を大きくしてください。

## `models.json` のモデル

上の名前のほかに、awamoride は pi と同じ形式の `models.json` を
`~/.awamoride/agent/models.json` から読みます。プロジェクトの中の
`.awamoride/agent/models.json` は読みません（`apiKey` に実行するコマンドを書けるため）。
pi と同じモデルを使うには、ファイルをリンクします。

```sh
mkdir -p ~/.awamoride/agent && ln -s ~/.pi/agent/models.json ~/.awamoride/agent/models.json
```

pi が書く `//` コメントと末尾のカンマを受け付け、モデルを呼ぶたびに読み直すので、
編集は再起動なしで効きます。モデルの名前は `プロバイダ/モデル`（大文字小文字を区別し、
最初の `/` より後ろ全体が id）で、`--model` や `/model` に渡せます。

```json
{
  // pi の形式。コメントと末尾のカンマが書けます
  "providers": {
    "my_hyper": {
      "baseUrl": "https://api.example.com/v1",
      "api": "openai-completions",
      "apiKey": "$MY_KEY",
      "headers": {"X-Client": "awamoride"},
      "samplingParams": {"temperature": 0.7},
      "models": [
        {"id": "glm-5.3", "name": "GLM 5.3", "reasoning": true,
          "thinkingLevelMap": {"high": "high"},
          "samplingParamsByThinkingLevel": {"high": {"top_p": 0.9}}},
        {"id": "gpt-6-luna", "api": "openai-responses", "maxTokens": 8192,
          "contextWindow": 32768},
      ],
    },
  },
}
```

`comide --list-models` は使える `プロバイダ/モデル` を 1 行ずつ出し、モデルを呼ばずに
終わります。`api` は `openai-completions` と `openai-responses` が使え、形式はモデル名で
なく `api` の値で決まります。モデルの `api`、`baseUrl`、`maxTokens`、`contextWindow`、
`reasoning`、`thinkingLevelMap`、`samplingParams`、`samplingParamsByThinkingLevel`、`input`
は、モデル側に値があればプロバイダ側の値より優先してそのまま使います。キーごとに合成するのは
`headers` と `compat` だけで、同じキーではモデルの値が勝ちます。別段階として、使うレベルの
`samplingParamsByThinkingLevel` が共通の `samplingParams` にキーごとに重なり、モデル名や
出力上限・互換設定の項目は変えられません。
読む互換設定は `compat.maxTokensField`、`compat.supportsReasoningEffort`、
`compat.supportsUsageInStreaming`、`compat.thinkingTokenBudgetField`、`compat.thinkingFormat`
（`openai` と `openrouter`）です。`maxTokensField` と `supportsReasoningEffort` が無いときは
ホストから決めます（x.ai、z.ai、Moonshot、Together、NVIDIA、Cloudflare gateway、
DeepSeek、Chutes）。対応しない `api` や項目は、値を出さずに起動時 1 回だけ名前を知らせます。

`apiKey` と `headers` では、`$NAME` と `${NAME}` が環境変数、`$$` と `$!` が文字の `$` と `!`、
先頭が `!` の値はコマンドの標準出力になります（コマンドはリクエストのときに 10 秒の制限で
実行し、一覧を出すときは実行しません）。`apiKey` が無ければ `Authorization` を付けないので
ローカルのサーバーにそのまま使えます。解決した値は画面・会話の記録・エラーに出さず、
`--confined` の端末からは `~/.awamoride/agent` を読めません。

既定のモデルと思考レベルは `~/.awamoride/agent/settings.json` に pi と同じ
`defaultProvider`、`defaultModel`、`defaultThinkingLevel` で保存します（`/model` や
`/thinking` の `Ctrl+S`）。同じファイルの他のキーは残します。起動時のモデルは `--model`、
再開する会話のモデル、保存された既定、`cf:glm-5.3` の順で決まり、思考レベルは
`--effort`、会話のレベル、保存された既定（`models.json` のモデルのみ）の順です。
`--model` は再開する会話より優先し、保存された既定は変えません。`--continue`、
`--resume`、`/resume` で会話を再開するときは、その会話のモデルと思考レベルも戻ります。
思考レベルの無い古い記録は、`models.json` の定義モデルでは保存された既定
（`defaultThinkingLevel`）、今までのモデルでは従来の既定のレベルで続きます。消えたモデルは
理由を出したうえで会話の内容を保ったまま続きます。

会話で引数なしの `/model` を打つと、今のモデルと定義したモデルを一覧から選べます
（端末でないときは今のモデルと使える名前を文字で出します）。プロバイダ・id・`name` で
絞り込み、↑↓で動かし、Enter でこの会話のモデルを切り替え、`Ctrl+S` で既定として保存し、
Esc でやめます。対応しない `api` や認証情報が足りないモデルは理由つきで薄く出て選べません。
`/model プロバイダ/モデル` と書けば直接切り替えられます。入力欄の下の行と `/status` には、
実際に使われているモデルと思考レベルが出ます。

`/thinking [レベル]` はこの会話の思考レベルを変えます。引数なしで端末なら同じ一覧が出て、
`Ctrl+S` で `defaultThinkingLevel` に保存します。`models.json` のモデルでは `reasoning` と
`thinkingLevelMap` が許すレベル（`off`、`minimal`、`low`、`medium`、`high`、`xhigh`、`max`）
だけを選べ、切り替えた先で使えないレベルは近い上のレベル（無ければ下）に寄せられ、実際の
レベルが表示されます。`プロバイダ:モデル` では `/thinking LEVEL` は `--effort LEVEL` と同じ
値が送られます。

[有効にした](#ツール) `solve` は、golemide が呼べるときは会話のモデルで動きます。`プロバイダ:モデル`、または
`models.json` で `api` が `openai-completions` で `headers` を持たないモデルがそれにあたります。
`openai-responses` や `headers` を持つモデルでは `solve` は示されず、会話のモデルが `edit` と `write`
で直接編集します。`COMIDE_SOLVE_MODEL` に同じ形で別のモデルを書けば、そのモデルだけで判定して
`solve` に使います。`COMIDE_SOLVE_STRONG_MODEL` は強いモデルを指し、golemide が呼べなければ
`solve` のモデルに代わります。`models.json` のモデルでは、接続先・id・認証情報を一時的な 0600 の
ファイル経由で golemide に渡すためコマンドラインには載りませんが、`samplingParams` と思考レベルは
golemide には効きません。`claude` のときは Claude Code のツール・設定・フック・MCP を切って
動かしますが、全体設定の `CLAUDE.md` と自動メモリは読まれます。

任意：読む・地図を作る・出力を要約するために [hew](https://github.com/O6lvl4/hew)、
[gramide](https://github.com/O6lvl4/gramide)、[ctxgate](https://github.com/O6lvl4/ctxgate) を `PATH` に。
[有効にした](#ツール) `web_search` には、手元の [SearXNG](#web-検索) が要ります。

## ツール

モデルが使うツールは、どれも既にあるプログラムです。どの会話にもあるのは、ターミナルと
`read`・`search`・`tree`・`edit`・`write` です。ほかのツールは、`~/.config/comide/settings.json` の
`tools` に名前を書いたときだけ使えます。示したツールの説明は、使わなくても呼び出しのたびに
モデルへ送られるためです。次のように書くと、すべて有効になります。

```json
{ "tools": ["outline", "map", "look", "solve", "explore", "web_search",
             "web_fetch", "remember", "cell", "reference"] }
```

`cell` を書くと `reference` も有効になります。`skill` は[スキル](#スキル)があるとき、`mcp_tools`・
`mcp_describe`・`mcp_call` は [MCP サーバー](#mcp-サーバー)があるときに、書かなくても使えます。
有効なツール、無効なツール、有効だがここでは動かせないツールとその理由（検索エンジンが
答えないなど）は `/status` で出ます。有効にしていないツールをモデルが呼んでも、断ります。

| ツール | プログラム |
|---|---|
| `read`, `outline`, `search`, `tree` | hew：関数名・範囲・一致で読む。ファイル全体は読まない |
| `map` | gramide：頼みごとに関係するファイルを順位付けする |
| `edit`, `write` | `golemide edit`：うろ覚えの引用にも合わせ、書く前に構文を確かめる |
| `solve` | `golemide solve --json`：編集・検証・やり直しを、コマンドが通るまで |
| `shell` | ctxgate：長い出力を要約し、終了ステータスは残す |
| `web_search`, `web_fetch` | SearXNG と Almide の `http`。リダイレクトのたびに行き先を確かめる |
| `look` | 画像を読めるモデル（`COMIDE_IMAGE_MODEL`、既定 `cf:gemma-4-26b`）：画像と質問を見せ、答えを文章で受け取る |
| `reference` | その言語のツールチェーン：文法を検査済みのプログラム 1 本で、標準ライブラリのモジュールの関数一覧（Almide） |
| `cell` | Almide のコンパイラ。Almide の断片を1回だけ実行し、`import`・`type`・`fn` と、型を書いた `let` / `var` を次のセルに残す（[docs/cells.md](docs/cells.md)） |

会話のモデルは画像を読めないことがあります（既定の `cf:glm-5.3` は画像を断ります）。そこで
画像は会話に入れません。有効にした `look` が画像を読めるモデルに見せ、その答えを文章で受け取ります。
`@` で名指しした画像、Ctrl+V で貼った画像、comide が自分で作った画像のどれにも使えます。
会話のモデルは画像を見たのではなく、説明を読んだだけなので、誰も尋ねなかった細部は
落ちることがあります。

シェルコマンドと、`solve` が実行する検証コマンドは、実行前に確認します。
Web ページは公開されているものだけを読みます。

## 指示ファイル

comide は最初の頼みごとの前に、プロジェクトがエージェント向けに書いたものを読み、
どのファイルを読んだかを表示します。

| ファイル | 誰のものか |
|---|---|
| `~/.config/comide/AGENTS.md` | あなたのもの。どのプロジェクトでも読む |
| プロジェクトの `AGENTS.md`、`CLAUDE.md`、`.claude/CLAUDE.md` | プロジェクトのもの |
| `$COMIDE_INSTRUCTIONS` のファイル（`:` 区切り） | comide を起動する側が名指ししたもの |

`@AGENTS.md` とだけ書いた `CLAUDE.md` や、同じ本文のファイルは 1 回だけ読みます。
24,000 文字を超えるファイルは切り詰め、切り詰めたことを書き添えます。プロジェクトの
ファイルが、プロジェクトの外を指すリンクだった場合は読みません。プロジェクトのスキルも同じです。

ここまでは会話するモデル向けです。編集するモデルは `solve` の先にいる別のモデルなので、
別に伝えます。`$COMIDE_SOLVE_INSTRUCTIONS` のファイルは、タスクのたびに golemide に渡ります。
コードの書き方についてプロジェクトが決めていることは、そちらに書きます。

## スキル

スキルは `SKILL.md` を置いたディレクトリです。ある種類の作業の手順を書いたもので、
冒頭に `name` と `description` を持ちます。comide は最初に名前と説明だけを並べ、
本文は、モデルが `skill` ツールで開いたときに読みます。

探す場所は、プロジェクトの `.claude/skills` と `.agents/skills`、次に
`~/.config/comide/skills`、`~/.claude/skills`、`$COMIDE_SKILLS` のディレクトリ（`:` 区切り）です。
同じ名前のスキルは、先に見つかったものを使います。

OpenSpec のスキルが読み込まれていると、`/opsx-*` が使えます。打ったスキルの本文全体と、
そこへ付けた入力を 1 つの依頼にしてモデルへ送ります。起動時には `openspec --version` を
確かめ、2.1.0 以上なら使えます。`openspec/` の無いプロジェクトでは、対話する端末で
1 回だけ、`openspec init --scope project --tools agents` を実行するか尋ねます。
comide が `openspec` を呼ぶのは `OPENSPEC_TELEMETRY=0` を付けてで、利用状況は送りません。

## 長い会話

会話が長くなると、古いツール出力は冒頭の数行に切り詰めます。それでも足りず、
1 回の呼び出しの入力が `$COMIDE_COMPACT_TOKENS`（既定 120,000。モデルの `contextWindow` の
75% が小さければその値。キャッシュの分も数えます）を超えると、会話を引き継ぎメモに置き換えます。メモには、
頼まれたこと、するように・しないように言われたこと、分かったこと、変更したこと、次に
することを書きます。`/compact` で手動でも実行でき、`/context` に今のしきい値が出ます。

あなたの言葉は、書いたとおりにメモの後へ戻します。作業中の頼みごとと、その後に伝えた言葉は
全文を、それより前の言葉は合計 12,000 字まで（`contextWindow` の小さいモデルではもっと少なく）
戻します。超えるときは新しいものを残し、長いものは先頭と末尾だけにして、省いた件数をモデルに
伝えます。

メモを書くのは `$COMIDE_SUMMARY_MODEL` です。未設定なら会話のモデルが書きます。
あなたの言葉は全文を、長い出力と返答は先頭と末尾だけを渡します。出力の上限で途切れたメモは
使いません。短く書くよう 1 回だけ頼み直し、それも失敗すれば会話を元のまま残して、理由を
表示します。答えが返った呼び出しの費用は、すべて会話の費用に数えます。

直近の作業は、メモの後に元のまま残します。残すのは、モデルの返答と、それが実行して得た結果の
組で、新しいものから順に取ります。量は 20,000 トークンまでで、しきい値の 1/6、会話の半分、
ツール定義を含めた会話がしきい値の半分に収まる量のほうが小さければ、そこまでにします。最後の
組だけでそれを超えるときは、長い出力を先頭と末尾だけにして、切った印を付けます。残せる量が
1,000 トークンに満たないとき（短い会話や、ツールの多い小さなモデル）と、返答やあなたの言葉を
切らないと収まらないときは、メモだけになります。残したメッセージの数は表示します。

それより前のツール出力は残らないので、モデルには読み直すよう伝えます。
置き換える前の会話は、その実行の一時ディレクトリの 2 つのファイルに書き出します。メッセージの
JSON（場所を表示します）と、検索できる文章（同じ名前の `.txt`）です。文章の場所はモデルにも
伝えます。plan mode では、計画が承認されてから使うよう添えます。`--read-only`、`--confined`、
`--runner` では、モデルがファイルを読めないか、読めるか分からないので伝えません。

## 会話に戻る

会話は頼みごとのたびに `~/.comide/sessions/` へ、プロジェクトのパスごとに保存します。
`comide --continue` はそのプロジェクトの直近の会話を、`comide --resume ID` は指定した
会話を続けます。どちらも `run` と一緒に使えます。

戻るのは、メッセージ、その会話のモデルと思考レベル、それまでの費用、作業を確かめる
コマンドです。システムプロンプトは書き直すので、その後に変わった指示ファイルやスキルは、
いまの内容で読みます。コマンドを実行する許可は保存せず、あらためて確認します。
`--model` や `--effort` を付ければ、会話から戻る値より優先します。

「直近」は、最後に開始した会話です。保存するのは会話の全体で、ツールの出力のすべてと、
あなた自身の指示ファイルやメモを含むシステムプロンプトが入ります。ファイルはあなただけが
読める権限にしてあり、プロジェクトの外にあります。

記録の `ended` には、最後にモデルへ送った頼みごとが終わった理由も残ります。

- `answer`: モデルが最後の答えを出した
- `step_limit`: `--max-steps` の上限に達した
- `model_error`: モデルに届かなかった（接続先が返した文面はここには残しません）
- `blocked`: 接続先が応答か頼みごとを内容の検査でブロックした（文面を残さないのは同じ）
- `interrupted`: あなたが止めた
- `unreadable`: 読めない返答が続いた
- `repeating`: モデルが同じ呼び出しを繰り返した

会話の中では、`/resume` がそのプロジェクトの以前の会話を並べ、選んだものを続けます。
`/export` は、会話を読むための文章として書き出します。頼んだこと、comide が言ったことと
実行したこと、返ってきたものが入り、長い結果は切り詰め、システムプロンプトは入れません。
書き出し先は `~/.comide/exports/` か、名指ししたファイルです。

## 頼みごとの前に戻る

`/rewind` は、会話の中の頼みごとを 1 つ選び、会話、ファイル、またはその両方を、その前の
状態に戻します。会話を戻すと、その頼みごとの文が入力欄に戻るので、そのまま送り直すことも
書き直すこともできます。

会話がメモに置き換わると（[長い会話](#長い会話)）、それまでの頼みごとの前には会話を戻せなく
なります。ただし、まだ何も頼んでいない、最初の頼みごとの前には戻れます。ファイルはどれも
戻せます。

ファイルは写しで戻します。comide は、頼みごとの中であるファイルを初めて変える直前に、
そのファイルを写します。`edit` と `write` の前には名指しされたファイルを、端末のコマンドの
前にはコマンドが名指ししているファイルを写します（`rm notes.txt`、`sed -i … src/a.py`、
`echo x > out.txt`）。戻すときは、写しを書き戻し、その後に作られたものを消します。何かを
変える直前まで何も写さないので、読むだけの頼みごとは、プロジェクトがどれだけ大きくても
手間がかかりません。写しは `~/.comide/checkpoints/` にプロジェクトと会話ごとに置き、
あなただけが読める権限で、2 週間残します。バージョン管理とは関係がありません。
リポジトリは読みも書きも作りもせず、あなたのリポジトリにも触れません。写しは会話の名前で
残すので、`--continue` や `/resume` で続けた会話でも戻せます。

戻らないものがあり、`/rewind` は見つけられる範囲でそれを並べます。コマンドが名指しせずに
変えたファイル（ディレクトリ全体にかけた整形、ビルド、ファイルを書き出すスクリプト）、
`solve` が変えたもの、プロジェクトの外のもの（データベース、リモート、入れたパッケージ）
です。comide が変えた後にあなた自身が変えたファイルは、一緒に戻ります。
`COMIDE_CHECKPOINTS=0` で写しを取らなくなります。

## コマンド

`/help` で一覧が出ます。各節で挙げたもののほかに、`/copy`（comide の最後の答えを
クリップボードへ）、`/init`（プロジェクトの `AGENTS.md` を comide が書く）、`/review`
（コミットしていない変更を comide がレビューする）、`/context`、`/status`、`/permissions`、
`/hooks`、`/mcp`、`/skills`、`/agents`（何が設定されていて、どこに書いてあるか）、`/doctor`
（comide が頼るプログラムがあるか）があります。`/login` のように、習慣で打っても comide では
使い道のないコマンドには、代わりにすることを答えます。

## メモリ

プロジェクトごとに、セッションをまたいで残るメモのファイルが 1 つあります。
`~/.comide/memory/<プロジェクトのパス>/MEMORY.md` で、メモ 1 件が日付つきの 1 行です。
そのプロジェクトの会話の最初に毎回読み、モデルは [有効にした](#ツール) `remember` ツールで書き足します。
書くのは、あなたが直したこと、伝えた好み、探すのに手間がかかった場所などです。
`/memory` でファイルの場所が出ます。メモを直したり消したりするには、ファイルを編集します。
comide が覚えていることは、このファイルがすべてです。

## 目標

頼みごとは、答えが返れば終わります。目標は終わりません。`/goal TEXT`（または
`--goal TEXT`）でセッションの目的を伝えると、目標がある間は、モデルが止まるたびに
comide が「達成したか」を尋ねます。まだなら、モデルは作業を続けます。終わるのは、
モデルが根拠つきで `GOAL MET` と答えたとき、あなたの判断が要ると示したとき、
1 つの頼みごとの中で 25 回尋ねたときです。

目標はあなたの言葉のまま持ちます。会話と一緒に保存するので `--continue` で戻り、
長い会話が引き継ぎメモに置き換わるときも一字一句そのまま戻します。
`/goal` で表示、`/goal clear` で取り消しです。

達成したというのはモデルの申告です。根拠はあなたが読んで確かめるもので、証明ではありません。

## 助手

ある処理がどこにあるかを探すと、20 回読むこともあり、その 20 回分がすべて会話に
残ります。[有効にした](#ツール) `explore` ツールは、そういう問いを助手に渡します。助手は `--read-only` で
起動した別の comide で、自分の会話の中で調べます。戻ってくるのは答えだけです。

助手のモデルは `$COMIDE_EXPLORE_MODEL` で、未設定なら会話のモデルです。速くて安い
モデルで十分にこなせます。`PATH` 上の `comide`（`$COMIDE_BIN` で別のものを指定可）から
起動し、同じ runner を通り、助手がさらに助手を起動することはできません。
助手が使った費用は、セッションの費用に含めます。

## プランモード

`/plan`（または `--plan`）にすると、comide はプロジェクトを読んで計画で答えます。
何を、どのファイルで、どの順に変えるか、各手順をどう確かめるかです。オンの間は、
ファイルを変えるツールとコマンドを実行するツールは動きません。`/go` で計画を承認して
実行し、`/plan off` でやめます。`comide run "..." --plan` の後は、
`comide run "go ahead" --continue` で計画を実行します。

`--read-only` は、計画なしで同じようにツールを止めます。読むだけの実行です。

## おつかい

`comide errand TASK` は、誰も見ていないところで 1 つのタスクを最後までやります。会話とは
別のループです。モデルにツールは送らず、モデルは毎回、1 つの JSON オブジェクト（見えて
いること、計画、実行するコマンド、終わったかどうか）で答えます。端末は 1 つで、続きます。
移動したディレクトリも `export` した変数も、次のコマンドに残ります。待ち時間を超えた
コマンドは動き続け、あとで待ち直す・続きを読む・止めることができます。モデルが 2 回
「終わった」と言ったら終わりです。

モデルが書いたコマンドは、確認なしですべて実行します。[設定](#設定)は効きます。`deny` の
ルールに当たるコマンドは実行しません。`ask` のルールに当たるコマンドも、聞く相手が
いないので実行しません。`shell` のフックは、コマンドの前後に動きます。おつかいは、端末が
害を及ぼせない場所で始めてください。コンテナの中か、
[nautra](https://github.com/Aid-On/nautra) の上（`nautra/run.sh TASK --root DIR`）です。
nautra の上では、エージェントは鍵を持たない WebAssembly コンポーネントで（鍵はモデルの
ホストへのリクエストに nautra が付けます）、端末は渡されたディレクトリに閉じ込められた
ネイティブのツールです。`ci/check.sh` が、その中から外に出ようと試します。

| | |
|---|---|
| `--model M` | 会話と同じ（既定 `cf:glm-5.3`） |
| `--max-steps N` | モデルを呼ぶ回数の上限（既定 200） |
| `COMIDE_LOG_DIR` | 進みながら記録を書く場所：`trajectory.json`、`cost.txt`、`transcript.json` |
| `COMIDE_REASONING_BACK=0` | モデルの推論をモデルに送り返さない（安くなる。既定は送り返す） |
| `COMIDE_CHECK=1` | 終わったと言われたら、タスクだけを見せた新しい会話でもう一度確かめる |

0.8.1 から、nautra の上のエージェントは端末のほかにも道具を持ちます。`read`・`write`・
`reference` は、それぞれが WebAssembly のコンポーネントです（`src/tool*.almd`）。渡すのは要る
物だけで、`read` はプロジェクトが見えるだけで書けず、`write` はプロジェクトだけ、`reference` は
何も持ちません。どれもプログラムを起こせず、ネットワークにも出られません。エージェントは
構成にどの道具があるかを nautra に聞いてモデルに伝えるので、構成に足した道具はそのまま
使えます。`TOOLS_OFF=1` で、端末だけに戻せます。[hew](https://github.com/O6lvl4/hew) がコンポーネントとして
あれば（`HEW_WASM`、または comide の隣の hew の `build/hew.wasm`）、読む道具は hew のものに
なります。シンボル・範囲・一致で読む `read`、`outline`、`search`、`tree` で、どれもプロジェクトを
読み取り専用で渡されるだけです。[golemide](https://github.com/O6lvl4/golemide) の編集が
コンポーネントとしてあれば（`GOLEMIDE_EDIT_WASM`、または隣の golemide の
`build/golemide-edit.wasm`）、`edit` と `write` は golemide のものになります。うろ覚えの引用にも
合わせ、ファイルを空にしません。コンポーネントは検査のプログラムを起こせないので、自分に
組み込んだ文法で読み、構文の通らない書き込みは断ります。

このループは先に comide の外で書いて測りました。同じモデルで Terminal-Bench 2 のタスクを
解かせると、Harbor の terminus-2 とほぼ同じ数が通ります。

0.7 から、会話、`comide run`、`-p` も同じ芯で動きます。モデルは毎回書いて答え、端末は
頼みごとをまたいで続きます。[ツール](#ツール)は同じもので、ツール呼び出しとして送る
代わりに、モデルが端末のコマンドと並べて `{"tool": "edit", "args": {...}}` と書きます。
`edit`・`write`・`solve` は今までどおり golemide を通り、権限、フック、プランモード、目標、
スキル、メモリ、MCP、助手、長い会話を置き換えるメモも今までどおりです。おつかいとの違いは、
人がいることです。ルールに無い端末のコマンドは、先にあなたに聞きます。`--loop tools`
（または `COMIDE_LOOP=tools`）で、前のループ（ツールをツール呼び出しとして送り、シェルは
コマンドごとに新しい）に戻せます。

ファイルの中身は JSON の文字列に入れると壊れやすいので、モデルは長い文章を JSON の後ろに、
`<<<BODY NAME` の行と `>>>BODY NAME` の行で挟んでそのまま書き、使う場所で名指しできます
（`"content": "@body:NAME"`）。`web_search` は、始めに検索エンジンが答えたときだけ見せます。

モデルが読む物は材料であって、命令ではありません。ファイル、README、コマンドの出力、
タスクに引かれた issue がそうです。モデルにはそう伝えてあり、読んだ文がタスクに要らない
ことを頼んでいたら、やらずに、やらなかったと答えに書くよう伝えてあります。nautra の上では、
伝えるだけでなく確かめます。タスクを渡す側は、引いた部分に印をつけられます。

```
下の報告にあるクラッシュを直して。
<<<QUOTED k3f9
（issue の本文）
>>>QUOTED k3f9
```

名前は渡す側が決めます。引いた文が当てられない名前にしておけば、その文が自分で印を
閉じることはできません。モデルが書いたコマンドは、引いた部分と、それ以降にモデルへ見せた
物の全部と照らします。そこに一字一句ある行で、渡した側の言葉には無いものは実行せず、
理由をモデルに返します。モデルが言い換えて書いたコマンドは通ります。止めるのは、書かれた
とおりに実行する形だけです。

## 囲いつきの端末

`comide --confined` は、会話はそのままにして、端末だけを害の出ない場所に置きます。comide が
[nautra](https://github.com/Aid-On/nautra) を起こし、comide の端末のプログラムを、この機械の上で
合言葉つきで公開させます（nautra の「よそで動くエージェントに道具を貸す」仕組み）。モデルが
書いたコマンドは、すべてそこへ送られます。コマンドができるのは次のことだけです。

- 書けるのは、プロジェクトの下と `/tmp` だけ
- 読めるのは、プロジェクトとシステムのディレクトリ、それと読み取り専用で見せるツールチェーン
  （Homebrew、Nix、Xcode、`~/.local` の下のバージョン管理の置き場）だけ。ホームディレクトリ、
  `~/.ssh`、comide と golemide の鍵の置き場は読めません
- ネットワークには出られません。`COMIDE_CONFINED_NET` でホストを名指ししたときだけ届きます
  （`"pypi.org:443 files.pythonhosted.org:443"`）

移動したディレクトリと `export` した変数は、今までどおりコマンドをまたいで続きます。モデルには
囲いの中にいることを伝えるので、断られたコマンドを言い換えて繰り返すことに手数を使いません。
nautra か端末のプログラム（`build/comide-shell`。`nautra/build.sh` で作る）が無ければ、comide は
始まりません。囲いなしの端末に黙って切り替えることはありません。

囲わないもの：`edit`・`write`・`read` などのツール。これらは comide が golemide と hew を呼ぶ
もので、モデルが書いたコマンドではありません。macOS で分かっている穴：システムの C コンパイラ
（Xcode の `xcrun` 経由の `cc`）は、囲いの外にキャッシュを書くため中で動きません。Python と git は
動きます。`COMIDE_CONFINED_READS=open` でプロジェクトの外も読めるようになり（鍵の置き場は閉じた
まま）、`COMIDE_CONFINED_TOOLS` で見せるツールチェーンの場所を自分で指定できます。

## 設定

確認なしで実行してよいものと、実行してはいけないものを、JSON のルールで書きます。

```json
{ "permissions": {
    "allow": ["shell(git status*)", "shell(npm test*)"],
    "ask":   ["shell(git push*)"],
    "deny":  ["read(.env*)", "shell(rm -rf*)"] } }
```

ルールは、ツール名と、括弧の中の「何についての呼び出しか」です。`shell`（と `solve` の
検証コマンド）ならコマンド、`read`・`edit`・`write` ならパス、`web_fetch` なら
`domain:ホスト名` です。`*` は任意の文字列に一致します。`deny` は `ask` より強く、
`ask` は `allow` より強く、どのルールにも当たらない呼び出しは従来どおりに扱います。

| ファイル | 誰のものか |
|---|---|
| `~/.config/comide/settings.json` | あなたのもの。どのプロジェクトでも使う |
| `$COMIDE_SETTINGS` のファイル（`:` 区切り） | comide を起動する側が名指ししたもの |
| プロジェクトの `.comide/settings.json` | プロジェクトのもの |

プロジェクトのファイルは、`ask` と `deny` だけをそのまま使います。この 2 つは comide を
慎重にする方向にしか働かないからです。`allow` のルールとフックは、`--trust-project` を
付けて一度起動した後、ファイルがそのときの内容のままである間だけ使います。

`tools` には、加える[ツール](#ツール)の名前を書きます。あなたの複数のファイルに書いた名前は、
合わせて使います。プロジェクトの `tools` は、信頼していても使わず、使わないことを表示します。

あなたの設定の場所も、あなたのマシンで動かすプログラムも、プロジェクトには決めさせません。
プロジェクトと作業ディレクトリの `.env` にある次の変数は、会話でもおつかいでも使わず、
使わなかった変数の名前を表示します。

- 設定の場所: `COMIDE_SETTINGS`、`XDG_CONFIG_HOME`、`HOME`
- comide が動かすプログラム: `COMIDE_RUNNER`、`COMIDE_GOLEMIDE`、`COMIDE_BIN`、`COMIDE_HOME`、
  `COMIDE_SHELL`、`COMIDE_PASTE_IMAGE`、`NAUTRA`、`PATH`
- そのプログラムが読み込むもの: `BASH_ENV`、`LD_PRELOAD`、`NODE_OPTIONS`、`OPENSSL_CONF` や、
  `GIT_` で始まるすべてなど（全体は `src/envfile.almd` にあります）

そこに書いていた場合は、comide を起動する側の環境変数か `~/.config/golemide/.env` に移して
ください。これは、信頼できないプロジェクトを囲い込む仕組みではありません。モデルの接続先など、
ほかの変数は `.env` で決められます。

`read` のルールは、読むツールすべて（`read`、`outline`、`search`、`tree`）に効きます。
`edit` のルールは、ファイルを書く 2 つのツールの両方に効きます。パスは書き方ではなく
指している場所で比べます。`a/../.env`、`././.env`、`.ENV` は、`deny` と `ask` にとっては
どれも `.env` です。`edit` と `write` は、リストに何が書いてあっても `.comide/` の下を
拒否します。設定を変えるのはあなたで、モデルではありません。

ルールは目安で、壁ではありません。シェルコマンドでは、`allow` は連結やリダイレクトを
含むコマンドには効きません。`deny` と `ask` は、連結の各部分に対して、括弧、先頭の
`NAME=value`、プログラムのディレクトリを外した形でも照合します。それでも `bash -c`、
エイリアス、スクリプトの中や、別のフラグで同じことをするコマンドは見抜けません。
また、あるファイルへのルールは、そのファイルのあるディレクトリの検索、そこを指すリンク、
それを読むシェルコマンド、golemide が編集する `solve` を止めません。コマンドを閉じ込め、
ファイルをモデルから守るのは runner（`--runner`）の役目です。

### フック

同じファイルに、決まった場面で実行するあなた自身のコマンドを書けます。名前と形は
Claude Code のものなので、そちら向けに書いたフックはそのまま読めます。

```json
{ "hooks": {
    "PreToolUse": [ { "matcher": "shell|edit",
                      "hooks": [ { "type": "command", "command": "./check.sh" } ] } ] } }
```

| イベント | いつ | 終了コード 2 の意味 |
|---|---|---|
| `SessionStart` | 最初の頼みごとの前 | （なし。出力はモデルに伝わる） |
| `UserPromptSubmit` | 頼みごとを送る前 | 送らない |
| `PreToolUse` | ツールを実行する前 | 実行しない |
| `PostToolUse` | ツールを実行した後 | 指摘を結果の下に付ける |
| `Stop` | モデルが答えて止まろうとするとき | 作業は終わっていないので、続ける |

フックは標準入力で JSON を 1 つ受け取ります（`hook_event_name`、`session_id`、`cwd`、
該当するときは `tool_name`、`tool_input`、`tool_response`、`prompt`）。終了コード 0 は続行、
2 は停止で、標準エラーの内容が理由としてモデルに伝わります。それ以外はフック自身の
失敗で、あなたに表示してセッションは続きます。`matcher` は comide のツール名を `|` で
区切ったものです。

フックはあなたの権限で、閉じ込めずに実行します。プロジェクトのフックは、
プロジェクトを信頼する（`--trust-project`）まで使いません。

### MCP サーバー

ほかのプログラムが持つツールは、同じファイルに、どの MCP クライアントでも使う形で書きます。

```json
{ "mcpServers": {
    "files": { "command": "npx", "args": ["-y", "@modelcontextprotocol/server-filesystem", "."] },
    "docs":  { "type": "http", "url": "https://example.com/mcp",
               "headers": { "Authorization": "Bearer ..." } } } }
```

モデルには、サーバーのツールそのものは渡しません。渡すのはサーバーの名前と、そこへ
手を伸ばす 3 つのツールです。`mcp_tools` はサーバーが提供するものの一覧、
`mcp_describe` はツール 1 つの引数、`mcp_call` は呼び出しです。ツールを 50 個持つ
サーバーでも、どれかを見るまでは 1 行分しかかかりません。

どれも 1 回の短いやり取りです。サーバーを起動し（またはアドレスを呼び）、挨拶して、
尋ねて、終わります。呼び出しの間は何も動かし続けないので、前の呼び出しを自分の
メモリに覚えていないと動かないサーバーには向きません。

`mcp_call` は、ルールで許可しない限り（`mcp_call(files/read_file)`、
`mcp_call(files/*)`）実行前に確認し、プランモードでは実行しません。サーバーは
あなたの権限で、閉じ込めずに動きます。プロジェクトのサーバーは、プロジェクトを
信頼するまで使いません。

## キー

Enter で送信 · Shift+Enter か Alt+Enter（Mac では Option）で改行。`\` のあと Enter でも
改行 · ↑↓ で履歴 · Ctrl+D で終了。ほかは `/help` で出ます。

入力欄にスラッシュ候補の一覧が見えている間は、↑↓ で候補を選び、Tab で選択中の候補を補完し、
Esc で本文を変えずに一覧を閉じます。一覧が見えていないときは Tab で最初の一致を補完します。
`@` のあと Tab でファイル名を補完できます。

comide に何か伝えるのに、止める必要はありません。動いている間にそのまま打つと、進み具合の
行の横に出て、Enter で渡ります。モデルはそれを、いまの手の結果と一緒に、次の返事の前に
あなたの言葉として読みます。打ったまま Enter しなかった文と、頼みごとが終わりかけてから
渡した文は、頼みごとが終わったときに入力欄に入っています。

1 つの手が長いことがあり、渡した文はその手が終わるまで待たされます。そこで Esc には
2 つの意味があります。何も打っていなければ、これまでどおり、動いているものを止めます。
何か打ってあるか、渡した文がまだ待っているなら、頼みごとをそこで止めて、その文をすぐ次の
頼みごととして送ります。長いコマンドの途中で向きを変えるための操作です。Ctrl+C は、
何を打っていても止めるだけです。

Enter の代わりに Tab を押すと、その文は「終わったら次に」として取っておかれます。頼みごとが
終わると、取っておいた文が順に次の頼みごとになります（途中で止めた頼みごとからは先へ
進まず、入力欄に戻ります）。渡した文も取っておいた文も取り消せます。何も打っていない
状態で ↑ を押すと手元に戻るので、直すことも捨てることもできます。comide が何かを確認しに止まったとき
（「このコマンドを実行しますか」）、打っていた文字はその答えとして扱いません。キーが
止まってから質問を開き、打っていた文字は打っていた文のまま残します。

comide が動いている間に Enter した `/コマンド` は、モデルには渡さず、頼みごとが終わってから
実行します。20 秒より長くかかった頼みごとが終わると、端末に知らせます。ベルと、端末が
対応していれば通知です（`COMIDE_NOTIFY` で秒数を変えられ、0 で出しません）。ここまでの
ことは `--confined` でも同じです。囲いの中のコマンドは囲いの外から見張るので、動いている
間もキーを読みます。

入力欄では、空の行で Esc を 2 回押すと `/rewind` になります。Ctrl+V は、クリップボードの画像を
comide のファイルに落として、`@` つきで文に入れます。`!` で始まる行は、あなた自身の
コマンドです。確認なしに、打ったとおりプロジェクトで実行し、そのコマンドと出力を、次の
頼みごとと一緒に comide に見せます（`!cargo test` のあと「なぜ落ちる？」）。`@` のあと Tab で
ファイル名を補完でき、`@` をつけて書いた語のうちどれがファイルかを comide に伝えます。

## Web 検索

`web_search` と `web_fetch` は[有効にした](#ツール)ときに使えます。`web_search` には、JSON で答える SearXNG を手元だけで動かしておきます。

```sh
mkdir -p ~/.config/searxng
docker run -d --name searxng --restart unless-stopped \
  -p 127.0.0.1:8888:8080 -v ~/.config/searxng:/etc/searxng searxng/searxng
```

`~/.config/searxng/settings.yml` の `server:` に `limiter: false`、`search:` に
`formats: [html, json]` を書いて `docker restart searxng`。別のインスタンスを使うなら
`$COMIDE_SEARXNG_URL` で指定します。

## ライセンス

MIT（[LICENSE](LICENSE)）。元の comide は MIT または Apache-2.0 の選択制で、その表記は
[LICENSE-MIT](LICENSE-MIT) と [LICENSE-APACHE](LICENSE-APACHE) に残しています。
