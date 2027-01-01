# model-selection Specification

## Purpose

利用者が pi と同じ形式の `models.json` にモデルを定義し、会話で使うモデルと思考レベルを選び、保存し、
復元できるようにする。定義した設定が実際のリクエストに反映され、認証情報が漏れないことも扱う。

## Requirements

### Requirement: モデル定義の読み取り

システムは `~/.awamoride/agent/models.json` を pi の `models.json` と同じ形式で読まなければならない。(SHALL)
文字列の外にある `//` コメントと、末尾の余分なカンマを受け付けなければならない。(SHALL)
変更した内容は、再起動しなくても次のモデル呼び出しから使われなければならない。(SHALL)

#### Scenario: pi のファイルをそのまま使う

- **WHEN** pi で使っている、`providers` に `baseUrl`・`api`・`apiKey`・`models` を持つファイルを置く
- **THEN** 書き換えずに、その中のモデルを選んで会話できる

#### Scenario: コメントと末尾のカンマ

- **WHEN** `//` コメントと末尾のカンマがあり、`baseUrl` の値に `https://` を含むファイルを読む
- **THEN** コメントとカンマだけが無視され、`baseUrl` の値は変わらない

#### Scenario: ファイルが無い

- **WHEN** `models.json` が無い環境で起動する
- **THEN** 警告は出ず、今までのモデル名で会話が始まる

#### Scenario: ファイルが壊れている

- **WHEN** `models.json` が JSON として読めない状態で、`cf:glm-5.3` を使って起動する
- **THEN** ファイルの場所と理由が 1 回表示され、会話は始まる

### Requirement: プロジェクトの定義を読まない

システムは、プロジェクトの中にある `.awamoride/agent/models.json` と
`.awamoride/agent/settings.json` を読んではならない。(MUST NOT)

#### Scenario: 取得したリポジトリに定義がある

- **WHEN** `apiKey` に `!command` を書いた `.awamoride/agent/models.json` を含むプロジェクトで起動する
- **THEN** そのコマンドは実行されず、そのモデルは一覧にも出ない

### Requirement: モデルの指定

システムは、`プロバイダ/モデル` の形の指定が `models.json` の定義と大文字小文字まで一致したとき、
その定義を使わなければならない。(SHALL)
一致しない指定は、今までのモデル名として扱わなければならない。(SHALL)

#### Scenario: 空白や区切り文字を含む id

- **WHEN** `--model "Local/Qwen3.8 Flash Next"` または `/model my_openrouter/stealth/tinsel-alpha` と指定する
- **THEN** 最初の `/` より後ろ全体をモデルの id として、その定義が使われる

#### Scenario: 今までの指定

- **WHEN** `models.json` がある環境で `--model cf:glm-5.3` や `--model openai:gpt-5` と指定する
- **THEN** `models.json` が無いときと同じ接続先と環境変数が使われる

### Requirement: 二つの API を同列に扱う

システムは、`api` が `openai-completions` のモデルと `openai-responses` のモデルを、同じ一覧と同じ操作で
使えるようにしなければならない。(SHALL)
モデルの `api` と `baseUrl` は、プロバイダのものより優先しなければならない。(SHALL)
形式の選択は `api` の値だけで決め、モデル名で決めてはならない。(MUST NOT)

#### Scenario: 同じプロバイダに二つの API が混在する

- **WHEN** プロバイダの `api` が `openai-completions` で、その中の 1 つのモデルだけが `openai-responses` を指定している
- **THEN** そのモデルは `<baseUrl>/responses` へ、ほかのモデルは `<baseUrl>/chat/completions` へ送られる

#### Scenario: Responses のモデルで会話する

- **WHEN** `openai-responses` のモデルで依頼を送る
- **THEN** 答えは書かれるそばから表示され、使用トークン数が数えられ、Esc で止められる

#### Scenario: Responses のモデルでツールを呼ぶ

- **WHEN** `--loop tools` で、`openai-responses` のモデルがツールを呼ぶ
- **THEN** ツールが実行され、結果がその呼び出しに対応づけられて次のリクエストに入る

#### Scenario: Responses の応答が途中で終わる

- **WHEN** 終了を示すイベントが来ないまま応答が終わる
- **THEN** 完了した答えとして扱われず、失敗として伝えられる

### Requirement: 設定をリクエストに反映する

システムは、定義に書かれた `headers`、`maxTokens`、`samplingParams`、
`samplingParamsByThinkingLevel` をリクエストに反映しなければならない。(SHALL)
思考レベル別の値は、共通の `samplingParams` にキーごとに上書きしなければならない。(SHALL)
これはモデルを呼ぶ会話・助手・メモ・画像・errand のすべてに適用しなければならない。(SHALL)

#### Scenario: サンプリング設定の合成

- **WHEN** `samplingParams` が `temperature` 1.0 と `top_p` 0.95、`off` の上書きが `temperature` 0.7 のモデルを `off` で使う
- **THEN** リクエストには `temperature` 0.7 と `top_p` 0.95 が入る

#### Scenario: errand で使う

- **WHEN** `samplingParams` を持つモデルで `comide errand` を実行する
- **THEN** 会話のときと同じサンプリング設定がリクエストに入る

### Requirement: 接続先ごとの互換設定

システムは、`compat` の `maxTokensField`、`supportsReasoningEffort`、`supportsUsageInStreaming`、
`thinkingTokenBudgetField` と、`thinkingFormat` の `openai` と `openrouter` に従って
Chat Completions のリクエストを作らなければならない。(SHALL)

#### Scenario: 思考レベルを受け取らない接続先

- **WHEN** `supportsReasoningEffort` が `false` のモデルを思考レベル `high` で使う
- **THEN** `reasoning_effort` は送られず、`samplingParamsByThinkingLevel.high` は送られる

#### Scenario: 出力上限の項目名

- **WHEN** `maxTokensField` が `max_tokens` で `maxTokens` が 8192 のモデルを使う
- **THEN** `max_tokens` に 8192 が入り、`max_completion_tokens` は送られない

### Requirement: 文脈の大きさに合わせる

`contextWindow` があるモデルでは、システムは入力の見積もりと出力上限の合計が `contextWindow` を超えない
ように出力上限を下げなければならない。(SHALL)
会話をメモに置き換えるしきい値も `contextWindow` に収まるように下げなければならない。(SHALL)
ただし `COMIDE_COMPACT_TOKENS` があれば、その値を使わなければならない。(SHALL)

#### Scenario: 小さなローカルモデル

- **WHEN** `contextWindow` が 32768 のモデルで長い会話を続ける
- **THEN** 会話が 32768 トークンに達する前に、メモへの置き換えが行われる

#### Scenario: 大きなモデル

- **WHEN** `contextWindow` が 1048576 のモデルを、`COMIDE_COMPACT_TOKENS` なしで使う
- **THEN** しきい値は今までの既定のまま変わらない

### Requirement: 認証情報の解決

システムは `apiKey` と `headers` の値について、`$NAME` と `${NAME}` を環境変数に、`$$` と `$!` を
文字の `$` と `!` に、先頭が `!` の値をコマンドの標準出力に解決しなければならない。(SHALL)
コマンドはリクエストの時に実行し、10 秒で打ち切らなければならない。(SHALL)
一覧を出すためにコマンドを実行してはならない。(MUST NOT)

#### Scenario: 環境変数が無い

- **WHEN** `apiKey` が `$MY_KEY` で、`MY_KEY` が無いモデルを `/model` で選ぶ
- **THEN** `MY_KEY` が無いことが表示され、今のモデルのまま会話が続く

#### Scenario: コマンドの失敗

- **WHEN** `!command` が 0 以外で終わる、空を返す、または 10 秒以内に終わらない
- **THEN** リクエストは送られず、どのプロバイダの認証に失敗したかが表示される

### Requirement: 認証情報を漏らさない

システムは、解決した認証情報とヘッダーの値を、画面、会話の記録、書き出し、エラー文、プロセスの
コマンドラインに出してはならない。(MUST NOT)
`--confined` の端末からは `~/.awamoride/agent` を読めないようにしなければならない。(SHALL)

#### Scenario: 認証に失敗した応答

- **WHEN** 接続先が、送ったキーを含む 401 の本文を返す
- **THEN** 表示されるエラーと会話の記録に、そのキーは現れない

#### Scenario: 閉じ込めた端末

- **WHEN** `--confined` の会話で、モデルが `~/.awamoride/agent/models.json` を読むコマンドを書く
- **THEN** 読み取りは拒否される

### Requirement: 使えない定義を知らせる

システムは、対応していない `api` のモデルと、反映できない設定項目を、起動時にまとめて 1 行で
知らせなければならない。(SHALL)
値は表示してはならない。(MUST NOT)
その定義があっても、ほかのモデルは使えなければならない。(SHALL)

#### Scenario: 対応していない項目がある

- **WHEN** モデルの直下に、pi のリファレンスに無い `topP` が書かれている
- **THEN** 反映されない項目として `topP` の名前が知らされ、そのモデルは使える

#### Scenario: 対応していない api

- **WHEN** `api` が `anthropic-messages` のモデルがある
- **THEN** 一覧では理由つきで選べないものとして出て、ほかのモデルは選べる

### Requirement: 端末でのモデルの選択

対話の端末で引数の無い `/model` を打ったとき、システムは `models.json` のモデルと今のモデルを一覧で
出さなければならない。(SHALL)
一覧は、打った文字でプロバイダ・id・`name` から絞り込めなければならない。(SHALL)
Enter はこの会話のモデルを変え、Ctrl+S はそれに加えて既定として保存しなければならない。(SHALL)

#### Scenario: 絞り込んで選ぶ

- **WHEN** 一覧で `luna` と打って Enter を押す
- **THEN** `my_hyper/gpt-6-luna` に切り替わり、保存された既定は変わらない

#### Scenario: 既定として保存する

- **WHEN** 一覧でモデルを選んで Ctrl+S を押す
- **THEN** この会話がそのモデルに切り替わり、次に起動する新しい会話もそのモデルで始まる

#### Scenario: やめる

- **WHEN** 一覧で Esc を押す
- **THEN** モデルも既定も変わらない

#### Scenario: 画面に収まらない数

- **WHEN** 端末の行数より多いモデルがある
- **THEN** 選択に合わせて一覧が動き、すべてのモデルを選べる

### Requirement: 端末でないときのモデルの一覧

システムは `--list-models` で、使えるモデルの名前を標準出力に 1 行ずつ出して終わらなければならない。(SHALL)
モデルを呼んではならない。(MUST NOT)
対話の端末でない会話での引数の無い `/model` は、今のモデルと一覧を文字で出さなければならない。(SHALL)

#### Scenario: 一覧を出して終わる

- **WHEN** `comide --list-models` を実行する
- **THEN** `models.json` の使えるモデルが `プロバイダ/モデル` の形で出て、終了コード 0 で終わる

### Requirement: 思考レベルの選択

システムは `/thinking [レベル]` で、この会話の思考レベルを変えられるようにしなければならない。(SHALL)
`models.json` のモデルでは、選べるのは `thinkingLevelMap` と `reasoning` が許すレベルだけでなければ
ならない。(SHALL)
対話の端末で引数が無ければ一覧を出し、Ctrl+S で既定として保存しなければならない。(SHALL)

#### Scenario: 選べるレベル

- **WHEN** `off`・`minimal`・`xhigh` が `null`、`max` が文字列の `thinkingLevelMap` を持つモデルで `/thinking` を打つ
- **THEN** `low`・`medium`・`high`・`max` だけが出る

#### Scenario: 考えないモデル

- **WHEN** `reasoning` が無いモデルで `/thinking` を打つ
- **THEN** 選べるのは `off` だけである

#### Scenario: 今までのモデル名

- **WHEN** `cf:glm-5.3` で `/thinking high` と打つ
- **THEN** `--effort high` で起動したときと同じ値が次の呼び出しから送られる

### Requirement: 思考レベルの対応づけ

`models.json` のモデルでは、システムは `thinkingLevelMap` の文字列を接続先に送らなければならない。(SHALL)
選んだレベルが使えないモデルでは、それより上で最も近いレベル、無ければ下で最も近いレベルを
使わなければならない。(SHALL)

#### Scenario: Responses での送り方

- **WHEN** `thinkingLevelMap.high` が `"high"` の `openai-responses` のモデルを `high` で使う
- **THEN** リクエストの `reasoning.effort` は `high` になる

#### Scenario: 使えないレベルから切り替える

- **WHEN** 思考レベル `xhigh` の会話で、`xhigh` が `null` で `max` が使えるモデルに切り替える
- **THEN** `max` が使われ、実際に使うレベルが表示される

### Requirement: 既定の保存

システムは既定を `~/.awamoride/agent/settings.json` の `defaultProvider`、`defaultModel`、
`defaultThinkingLevel` に保存しなければならない。(SHALL)
ほかのキーを変えてはならない。(MUST NOT)
読めない `settings.json` を上書きしてはならない。(MUST NOT)

#### Scenario: ほかのキーを残す

- **WHEN** `enabledModels` を含む `settings.json` がある状態で、既定のモデルを保存する
- **THEN** `enabledModels` は元の値のまま残る

#### Scenario: 壊れたファイル

- **WHEN** `settings.json` が JSON として読めない状態で、既定を保存する
- **THEN** ファイルは変わらず、保存できなかった理由が表示され、切り替えはこの会話で有効になる

#### Scenario: 同名の定義がある従来モデル

- **WHEN** `models.json` に `P/m` が定義されている状態で、従来モデル `P:m` を Ctrl+S で選ぶ
- **THEN** `settings.json` は変わらず、同名の定義があるため既定にはできない理由が表示され、この会話では `P:m` に切り替わる

### Requirement: 起動時のモデルの優先順位

システムは起動時のモデルを、`--model`、再開する会話のモデル、保存された既定、`cf:glm-5.3` の順に
決めなければならない。(SHALL)
思考レベルも、`--effort`、再開する会話のレベル、保存された既定の順に決めなければならない。(SHALL)
保存された思考レベルは `models.json` のモデルだけに適用しなければならない。(SHALL)

#### Scenario: 一度だけ別のモデルを使う

- **WHEN** 既定が保存されている状態で `--model cf:glm-5.3` を付けて起動する
- **THEN** `cf:glm-5.3` で始まり、保存された既定は変わらない

#### Scenario: 保存された既定が消えている

- **WHEN** 既定のモデルが `models.json` から消えていて、今までのモデル名としても使えない
- **THEN** そのことが 1 回表示され、`cf:glm-5.3` で始まる

### Requirement: 再開した会話のモデル

システムは `/resume`、`--continue`、`--resume` で会話を再開するとき、その会話のモデルと思考レベルを
戻さなければならない。(SHALL)
そのモデルが使えないときは、理由を示して、会話の内容を保ったまま、再開しなかった場合のモデルで
続けなければならない。(SHALL)

#### Scenario: 別のモデルの会話に戻る

- **WHEN** `cf:glm-5.3` の会話から、`my_hyper/gpt-6-luna` の `high` で保存された会話を `/resume` で選ぶ
- **THEN** `my_hyper/gpt-6-luna` の `high` で続く

#### Scenario: 思考レベルの無い古い記録

- **WHEN** この変更より前に保存された会話を再開する
- **THEN** モデルは戻り、`models.json` の定義モデルでは保存された既定、今までのモデルでは従来の既定の思考レベルで続く

#### Scenario: 使えなくなったモデル

- **WHEN** `models.json` から消えたモデルの会話を `/resume` で選ぶ
- **THEN** 理由が表示され、今のモデルのまま、その会話の内容で続く

#### Scenario: 成功した応答のない会話

- **WHEN** 一度も成功した応答がない会話を `--continue`・`--resume` または `/resume` で再開する
- **THEN** 依頼と履歴を保ち、モデルが使えないという警告は出さず、再開しなかった場合のモデルとレベルで続く

### Requirement: solve を使えるモデル

システムは、設定で `solve` を有効にしていて、golemide が呼べるモデルのときだけ、`solve` をモデルに示さなければならない。(SHALL)
`models.json` のモデルで golemide が呼べるのは、`api` が `openai-completions` で `headers` を持たない
ものとする。`COMIDE_SOLVE_MODEL` があれば、会話のモデルではなくその指定で判定しなければならない。(SHALL)
別のモデルへ自動で切り替えてはならない。(MUST NOT)

#### Scenario: Responses のモデル

- **WHEN** `solve` を有効にし、`COMIDE_SOLVE_MODEL` が無く、`openai-responses` のモデルで会話する
- **THEN** `solve` の説明も `solve` を勧める文もモデルに示されず、モデルは `edit` と `write` で編集できる

#### Scenario: solve のモデルが指定されている

- **WHEN** `solve` を有効にし、`COMIDE_SOLVE_MODEL=cf:glm-5.3` で、`openai-responses` のモデルで会話する
- **THEN** `solve` は示され、`cf:glm-5.3` で実行される

#### Scenario: 示していない solve を呼ぶ

- **WHEN** `solve` が示されていない会話で、モデルが `solve` を呼ぶ
- **THEN** golemide は起動されず、使えない理由と直接編集することがモデルに伝えられる

#### Scenario: 会話の途中で切り替える

- **WHEN** `solve` を有効にした会話で、`openai-completions` のモデルから `openai-responses` のモデルへ `/model` で切り替える
- **THEN** 次の依頼から `solve` は示されず、使えなくなったことが利用者に 1 回表示される

#### Scenario: solve を有効にしていない

- **WHEN** `solve` を有効にしていない会話で、golemide が呼べるモデルから呼べないモデルへ `/model` で切り替える
- **THEN** `solve` は切り替えの前も後も示されず、`solve` が使えなくなったという表示も出ない

#### Scenario: solve を有効にしていない会話の開始と再開

- **WHEN** `solve` を有効にしていない会話で、最初の依頼を送る、または `/resume` で別のモデルの会話に移る
- **THEN** `solve` の可否についての表示は出ない

### Requirement: 定義したモデルでの solve

システムは、`models.json` のモデルで `solve` を実行するとき、その接続先・モデルの id・認証情報を
golemide に渡さなければならない。(SHALL)
`solve` と `explore` の既定のモデルは、`/model` での切り替えに追従しなければならない。(SHALL)

#### Scenario: 切り替えた後の solve

- **WHEN** `cf:glm-5.3` で始めた会話を `my_hyper/glm-5.3` に切り替えてから `solve` が呼ばれる
- **THEN** golemide は `my_hyper` の接続先に `glm-5.3` を要求する

#### Scenario: 認証情報はコマンドラインに載らない

- **WHEN** `models.json` のモデルで `solve` が動いている間に、プロセスの一覧を見る
- **THEN** 認証情報はどのコマンドラインにも現れない
