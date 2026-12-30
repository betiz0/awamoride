# Design

## Context

動機と範囲は proposal.md、満たすべき振る舞いは specs/model-selection/spec.md にある。ここでは方法を
決める。根拠は、このリポジトリのソース、`almai` v0.6.0 のソース、pi 1.12.0 の文書とソースで確かめた。

- **C-1 `almai.live` には設定を渡せない。** `live.Request` が持つのは `model`・`messages`・`tools`・
  `max_tokens`・`effort`・`schema`・`session` だけで、接続先は `route.endpoint` が環境変数から決める。
  プロバイダ名は小文字にされる。`samplingParams` や `headers` を渡す口は無い。
- **C-2 `almai` の部品は直接使える。** `src/enclosed.almd` は `route.Endpoint`、`wire_openai.encode`、
  `http.start`、`answer.read_http` を組み合わせて送っている。`encode` は純粋関数で、本文を返す。
- **C-3 `almai` に Responses API は無い。** `kind` は `chat`・`anthropic`・`gemini`・`claude` の 4 つ。
- **C-4 モデルの呼び出し口は 2 つ。** 会話・メモ・画像は `model.start` を通る。`errand` は
  `src/talk.almd` から `live.start` を直接呼び、思考レベルを送らないことを意図して決めている。
- **C-5 `solve` は別プログラムの golemide がモデルを呼ぶ。** 分かるのは `almai` のモデル名と
  `NAME_BASE_URL` / `NAME_API_KEY` だけである。`edit` と `write` も golemide を通るが、モデルは呼ばない。
- **C-6 `process.ProcessCommand` に `env` は無い。** 前の change (add-openspec-workflow の C-2) で確認済み。
- **C-7 `Setup` は起動時に 1 回作られる。** `solve_model` と `explore_model` は `/model` の後も起動時の
  モデルのままである。システムプロンプトも起動時に作られ、`penned.system_prompt` は `without` で
  示さないツールを受け取る。`tools.definitions()` には除く仕組みが無い。
- **C-8 会話の記録にはモデル名がある。** `sessions.Kept.model` は読まれているが使われていない。思考
  レベルは保存されていない。
- **C-9 pi の `models.json` は厳密な JSON ではない。** pi は文字列の外の `//` コメントと末尾の
  カンマを取り除いてから読む。
- **C-10 一覧の部品は小さい。** `editor.choose` は番号つきの短い選択肢用で、絞り込みもスクロールも
  無い。端末は `-ixon` で開くので、Ctrl+S はキーとして届く。

## Goals / Non-Goals

**Goals:**

- 送信経路の違いを `model.start` の内側に閉じ、会話のループを変えない。
- 解決・変換・合成を純粋関数にし、ネットワーク無しで検査できるようにする。
- 今までのモデル名の経路 (`almai.live`) には手を入れない。

**Non-Goals:**

- `almai` と golemide の fork や変更。
- Responses API での推論内容の引き継ぎと、サーバー側での会話の保存。
- pi の `compat` の全項目への対応。

## Decisions

### Decision 1: 定義したモデルは awamoride が自分で送る (C-1・C-2)

`model.start` で名前を解決し、`models.json` の定義に一致すれば新しい送信経路、しなければ今までの
`almai.live` を使う。`model.Call` はどちらの呼び出し中かを持ち、`is_done`・`text_so_far`・`abandon`・
`settle` が振り分ける。返すのは今と同じ `model.Reply` なので、呼ぶ側は変わらない。

| モジュール | 役割 | 性質 |
|---|---|---|
| `src/registry.almd` | 2 つの JSON の読み取り、名前の解決、レベル、既定の保存 | 解釈は純粋、読み書きだけ effect |
| `src/wire_responses.almd` | Responses API の本文の作成と、応答の読み取り | 純粋 |
| `src/direct.almd` | 認証の解決、本文の合成、HTTP の開始・途中経過・中止・完了 | 本文の合成は純粋、送信は effect |
| `src/exchange.almd` | 会話・errand・送信経路で共有する呼出 ID の採番と既出 ID の収集 | 純粋 |

Chat Completions の本文は `wire_openai.encode` の結果を JSON として読み、互換設定に合わせて項目を
差し替え、最後に `samplingParams` を重ねる。応答は `almai.answer` で読む。

`direct.almd` は、認証値を含む呼出 ID を差し替えるためだけに既存の `exchange.call_id` を参照する。
`exchange.almd` は会話と errand がすでに共有するデータモジュールであり、会話実装側 (`convo.almd`)
へ新しい依存を増やさずに、経路ごとに別々の番号規則を持たせないためである。

**却下した案**:
- 定義を環境変数に写して `almai.live` を使う案。サンプリング設定とヘッダーが黙って落ち、名前の
  大文字小文字も失われる。
- `almai` を fork する案。golemide との共有が崩れ、保守するものが増える。
- すべてのモデルを新しい経路に移す案。動いている経路まで変わる。
- 送信経路ごとに ID 採番を持つ案。会話・errand・直接送信で重複した ID が出て、ツール結果の対応が
  ずれる。

**対価**: 送信経路が 2 つになることと、`direct` → `exchange` の依存が 1 方向増えること。
**撤回条件**: `almai` が設定と Responses API に対応して送信経路を一本化できるとき、または共通の
呼出型で ID を一度だけ採番できるようになったときに、この共有依存を外す。

### Decision 2: ファイルは使うたびに読む

定義はモデルを呼ぶたびと、`/model`・`/thinking` を開くたびに読む。小さなファイルなので、呼び出しに
かかる時間に比べて無視できる。状態を `Options` や `Setup` に通さずに済み、編集がすぐ効く。会話の途中で
壊れたときは、その呼び出しを理由つきで失敗させる。
**却下した案**: 起動時に読んで引き回す案。`model.start` を呼ぶ全箇所の引数が増える。

### Decision 3: 名前は `プロバイダ/id`、一致は厳密に

最初の `/` で分け、大文字小文字を区別して比べる。`:` で区切った名前は `models.json` では引かない。
同じプロバイダ名が定義されていても、`openai:gpt-5` は今までの経路、`openai/gpt-5` は定義となり、
片方が使えなくなることがない。一致しないときは文字列を変えずに `almai` に渡す。
pi の `--model` にある、あいまいな一致と `:<レベル>` の後置は入れない。手元の id には `:` を含むものが
あり得るため、レベルは `--effort` で渡す。

### Decision 4: Responses API は `store: false` で毎回すべてを送る (C-3)

- `system` は `system` のまま、`user` と `assistant` の文は `input` の項目にする。
- ツール呼び出しは `function_call`、結果は `function_call_output` にし、`call_id` で対応づける。
- 画像 (`image_url`) は `input_image` にする。
- 出力上限は `max_output_tokens`（API の下限の 16 を下回らせない）、思考は `reasoning.effort`。
- `off` のときは、pi と同じく `thinkingLevelMap.off` の値、無ければ `none` を送る。`off` が `null`
  なら何も送らない。
- 推論内容は送り返さない。会話が持つ `reasoning_content` は変換のときに除く。

応答は `response.output_text.delta`・`response.refusal.delta`・推論の delta・
`response.function_call_arguments.*`・`response.output_item.*` を畳み込む。`response.completed` は完了、
`response.incomplete` は理由が `max_output_tokens` のときだけ `length`、それ以外の理由と
`response.failed`・`error` は失敗とする。終了のイベントが無ければ、途中で切れた失敗とする。

written の途中表示 (`said.partial_answer`) は、確定解析 `said.read_reply` と同じ本文の開始行・終了行・
`@body:` 参照の規則を使い、確定した文字だけを出す。未完のエスケープ、`@body:` の途中かもしれない
先頭部分、終了行になり得る最後の行、末尾の空白と改行は保留する。したがって途中表示は常に
確定本文の接頭辞であり、表示済みの文字を二重に出さない。

**却下した案**: 暗号化された推論内容を保存して送り返す案。会話の記録の形が接続先に依存し、モデルの
切り替え・書き出し・メモへの置き換えのすべてに影響する。
**対価**: 手順の間で推論が引き継がれず、長い作業の質とキャッシュの効率が下がりうる。

### Decision 5: 思考レベルは pi の規則に合わせる

使えるレベルは `off`・`minimal`・`low`・`medium`・`high`・`xhigh`・`max` のうち、次を満たすもの。
`reasoning` が無ければ `off` だけ。`null` は除く。`xhigh` と `max` は対応があるときだけ。
使えないレベルは上へ、無ければ下へ寄せる。指定も既定も無ければ、pi と同じ `medium` から始める。
頼まれたレベルは覚えておき、モデルを変えるたびに寄せ直す。画面には実際のレベルを出す。

`thinkingTokenBudgetField` には pi の既定値（`minimal` 1024、`low` 2048、`medium` 8192、`high` 以上
16384）を入れ、答えに 1024 トークンを残す。`off` では送らない。

`models.json` のモデルでは、`--effort` にレベル名以外を渡すと起動時の誤りにする。今までのモデル名では
書かれたまま送る。`defaultThinkingLevel` は今までのモデル名には適用しない。`cf` 以外では、考えない
モデルに思考の指定を送ると誤りになるためである。

`errand` (C-4) は、今までのモデル名では何も送らないまま変えず、`models.json` のモデルでは保存された
既定に従う。そうしないと、レベル別のサンプリング設定を選べない。

### Decision 6: 書かれていない互換設定は接続先のホストから決める

`maxTokensField` と `supportsReasoningEffort` が無いときは、pi と同じホストの判定を小さな表で持つ。

| ホスト | `max_tokens` を使う | `reasoning_effort` を送らない |
|---|---|---|
| `api.x.ai` | | x |
| `z.ai`・`api.moonshot.`・together・`integrate.api.nvidia.com`・`gateway.ai.cloudflare.com`・`api.ant-ling.com` | x | x |
| `deepseek.com`・`chutes.ai` | x | |
| それ以外 | | |

`openrouter.ai` は `thinkingFormat` を `openrouter`（`reasoning.effort`）とし、費用の報告も求める。
`supportsDeveloperRole` と `supportsStore` は、awamoride が `developer` の役割も `store` も Chat
Completions に送らないので、書かれていても知らせない。ほかの `thinkingFormat` は反映できない項目として
知らせる。

### Decision 7: 出力上限と、メモのしきい値

`maxTokens` があればそれを、無ければ pi の既定の 16384 を会話の上限にする。メモや画像のように呼ぶ側が
小さい値を渡すときは、小さい方を使う。`contextWindow` があれば、入力の見積もり（UTF-8 のバイト数 / 3 を
切り上げ）と余白 4096 を引いた残りまで下げる。

メモのしきい値は、`COMIDE_COMPACT_TOKENS` があればその値、無ければ今の 120000 と `contextWindow` の
75% の小さい方にする。残りの 25% は、メモを書かせる依頼とその出力に使う。
`contextWindow` が書かれていないときは、どちらも調整しない。pi の既定の 128000 を仮定すると、書き
忘れただけの大きなモデルを狭めるためである。

### Decision 8: 認証情報は送る直前に解決し、外に出す前に消す

`$NAME`・`${NAME}`・`$$`・`$!`・`!command` を pi と同じ規則で読む。コマンドは `bash -c` で 10 秒の
期限つきで実行し、結果を残さない。選んだときの確認は、環境変数があるかだけを見る。`apiKey` が無い
モデルには `Authorization` を付けない（ローカルのサーバー用）。

接続先のエラー本文にはキーが含まれうるので、`direct` は返す前に、解決した値をすべて伏せ字に置き換える。
エラー文と通常の応答、tools ループ・メモ・画像・errand の tools ループは、この伏せ字済みの
`model.settle` を使い続ける。written の成功応答だけは、元の制御本文を `said` で一度だけ解析して
`@body:` 参照を解決してから伏せる。先に生本文へ置換すると制御構造や本文名と参照の対応が壊れ、
解析済みの値を再び制御書式として読むと `@body:` で始まる本文が消えるためである。
その対価として、伏せる前の本文を返す出口が `model.settle_written` の 1 つだけ増える。
会話と errand の written ループだけがこれを使い、表示・実行・記録・書き出しのすべてに同じ
解析済みの伏せ字結果を使う。記録用の本文は、秘密値が無ければ元の本文をそのまま残し、あれば
伏せた `Said` から書き直す (`@body:` で始まる値は `BODY` に書いて参照で指す)。
**撤回条件**: written の制御書式をやめて通常のテキスト応答に統一したとき。
`src/confined.almd` の読み取り拒否の一覧に `~/.awamoride/agent` を足す。

### Decision 9: golemide には専用のプロバイダ名と 0600 のファイルで渡す (C-5・C-6)

golemide には `--model awamoride:<id>` を渡し、`AWAMORIDE_BASE_URL` と `AWAMORIDE_API_KEY` をその
プロセスだけに設定する。専用の名前にするので、利用者のプロバイダ名の大文字小文字や記号、既にある環境
変数とぶつからない。`COMIDE_SOLVE_STRONG_MODEL` が別の定義なら `awamoride-strong`
（`AWAMORIDE_STRONG_*`）を使う。キーが無ければ、`almai` が空を拒むので `none` を渡す。

`ProcessCommand` に `env` が無いので、値を scratch の 0600 のファイルに書き、`bash` の 1 行で読んで
から `exec` する。`src/confined.almd` がトークンを渡すのと同じ形である。`--runner` があるときは、
この 1 行を runner の外側に置く。ファイルは終わったら消す。

**却下した案**: `env.set` で自分の環境に置く案。以後に起動するすべてのコマンドにキーが渡る。
`env NAME=値` で起動する案。コマンドラインに値が載る。
**残る差**: `samplingParams` と思考レベルは `solve` には効かない。README に書く。

### Decision 10: `solve` を示すかは、呼べるかどうかの 1 つの関数で決める

判定は `registry` の純粋関数にし、起動時・`/model`・`/resume`・ツールの実行時で同じものを使う。
今までのモデル名は、すべて呼べるものとする。`COMIDE_SOLVE_STRONG_MODEL` だけが呼べないときは、
`solve` のモデルを代わりに使い、起動時に知らせる。

呼べないときは次のすべてで `solve` を外す。

- 書いて頼むループのツール一覧（`without`）と、`solve` の使い方の行
- `--loop tools` のツール定義と、`solve` に任せるよう書いた文
- 失敗したテストに付ける `solve_hint` と、`watch` の「solve can take it」
- 実行の入口（呼ばれたら、理由と直接編集することを返す）

`Place` には、`solve` がある版と無い版のシステムプロンプトを持たせ、切り替えたら会話の先頭を差し替える。
`/clear` と `/resume` も今の版を使う。`setup_now` は `solve_model` と `explore_model` を今のモデルから
決め直す (C-7)。

**対価**: 先頭が変わるので、接続先のキャッシュは切り替えのときに外れる。モデルが変われば、もともと外れる。

### Decision 11: 一覧は `editor` に新しい部品として足す (C-10)

`editor.pick` を加える。打った文字での絞り込み、端末の行数に合わせたスクロール、Enter・Ctrl+S・Esc を
扱う。キーから状態への変化は純粋関数にする。`/model` と `/thinking` の両方で使う。数字は id の絞り込みに
使うので、番号での選択は付けない。`editor.choose` はそのまま残す。

選べないモデル（対応していない `api`、環境変数が無い）は、理由つきで薄く出す。Enter では選べない。

### Decision 12: 既定は隣の `settings.json` に、壊さないように書く

今までのモデル名は、最初の区切りで `defaultProvider` と `defaultModel` に分けて保存する。読むときは
`プロバイダ/モデル` が定義にあればそれを、無ければ `プロバイダ:モデル` を使う。`claude` は
`defaultModel` を空にする。書くときは、読んだ内容の該当するキーだけを変え、同じディレクトリの一時
ファイルに書いて名前を変える。読めないファイルには書かない。
`~/.config/comide/settings.json` は権限とフックのためのもので、comide と共有しているので使わない。

同じディレクトリへの一時ファイルと `rename` は 1 回の書き込みを壊さないが、複数の会話が同時に
既定を保存すると、それぞれが読んだ古い内容に自分のキーだけを足して置換するため、相手のキー更新を
失う。そこで読み取りから `rename` までを、隣のロックディレクトリを `mkdir` で作って直列化する
(排他が無いと更新が消えるため)。

保存する前に、書く値を `default_spec` で読み戻し、選んだ名前と一致しなければ保存しない。
`P/m` が定義されているときに従来モデル `P:m` を選んでも、保存されるキーと値は定義モデルと同じで
次回の起動では定義側が選ばれるため、この会話内での切り替えだけにして理由を表示する。
`settings.json` に独自のキーは足さない。後から同名の `models.json` の定義を足した場合は、
読み取りの規則どおり定義側が選ばれる。

**対価**: 外部コマンドの `mkdir` と `fs.remove` による解放、最大 2 秒・20 ms 間隔の待機が保存のたびに増える。
取得待ちが切れると保存は失敗し、プロセスが異常終了してロックディレクトリが残ると、手動で消すまで
保存できない。**撤回条件**: Almide の既存 API で、読取りから置換までを一体に扱える排他的な
読み書きやファイルロックが提供されたとき、または既定の保存が単一の直列化された経路に一本化された
ときに、この外部ロックを外す。

### Decision 13: 会話の記録に思考レベルを足す (C-8)

`sessions` の文書に `effort` を加える。無い記録は「指定なし」と読む。`--model` と `--effort` は、書かれて
いたときだけ再開する会話より優先するので、`Options` に「書かれていたか」を持たせる。使えるかどうかは、
再開するときに `model.endpoint_of` で確かめる。

`Session.effort_model == ""` を「まだ成功した応答がない」の唯一の表現とし、保存する組は常に
`(s.effort_model, s.effort)` とする。選択中の `opts.model` で補わないため、初回の失敗や中断では
依頼と履歴だけを残し、記録の `model` と `effort` は空になる。組が空の記録を再開したら、記録の
モデルは無いものとして扱い、`--continue`・`--resume` は通常の起動時の優先順位、`/resume` は今の
モデルとレベルで続ける。成功した従来モデルのレベル空の記録とは区別される。

## Risks / Trade-offs

- **[Risk] Responses API は手元の接続先で実際に試していない** → 変換は純粋関数の検査と、
  `ci/fake-model.py` に足す `/responses` で確かめる。実物での確認は費用がかかるので、最後に利用者の
  了承を得て 1 回だけ行う。
- **[Risk] `openai-completions` の経路が 2 つになり、挙動がずれる** → 本文の作成と応答の読み取りは
  `almai` の同じ関数を使い、差し替える項目だけを自分で持つ。
- **[Risk] トークンの見積もりが外れる** → 多めに見積もり、余白 4096 を置く。外れたときは接続先の誤りが
  そのまま伝わる。
- **[Risk] pi の形式が変わる** → 知らない項目は名前を知らせて無視する。
- **[Trade-off] モデルの直下の `temperature`・`topP`・`reasoning_effort` は反映しない** → pi 1.12.0 の
  リファレンスに無い項目で、正式な書き方は `samplingParams` である。起動時に名前を知らせる。
- **[Trade-off] 再開した会話のモデルが戻るようになる** → 今までの動きに頼っていた人は、`--model` を
  付ければ同じになる。
- **[Trade-off] `solve` のキーは、golemide が走らせる検証コマンドの環境にも入る** → 今の
  `NAME_API_KEY` と同じ条件である。

## Migration Plan

`models.json` が無ければ、モデルの指定と送信は今と変わらない。変わるのは、再開した会話のモデルと、
`/model` の後の `solve`・`explore` のモデルである。pi の利用者は、ファイルを写すか、
`~/.pi/agent/models.json` へのリンクを置けば使える。戻すときは前の版を入れる。会話の記録に増えた
`effort` は、前の版では無視される。
