# Spec Delta

## ADDED Requirements

### Requirement: ブロックされた応答の表示

接続先が応答または頼みごとを内容の検査でブロックしたことをエラーとして返し、それで頼みごとが終わるとき、
システムは、ブロックされたことと接続先が返した文面を表示しなければならない。(SHALL)
あわせて、`--effort` を下げることと別のモデルにすることを、試せることとして示さなければならない。(SHALL)
モデルに届かなかったと表示してはならない。(MUST NOT)

ブロックと見なすのは、次の 3 つとする。これ以外の文面の失敗は、今までどおりモデルに届かない失敗として扱う。

- HTTP 400 で、`Request blocked.` を含むもの
- HTTP 200 で始まったストリームの中のエラーで、`Request blocked.` を含むもの
- 内容の方針で断られたと判定されたもの（文面に `content_policy` や `flagged` などを含む）

#### Scenario: 応答がブロックされて終わる

- **WHEN** 接続先が HTTP 400 と `Request blocked.` を返し、送り直しても同じ失敗になる
- **THEN** ブロックされたこと、接続先の文面、`--effort` と `--model` の案内が表示される
- **AND** `the model could not be reached` は表示されない

#### Scenario: 内容の方針で断られて終わる

- **WHEN** 接続先が HTTP 400 と、`content_policy` を含む文面を返す
- **THEN** ブロックされたこととして、同じ案内が表示される

#### Scenario: ストリームの中でブロックされて終わる

- **WHEN** 接続先が HTTP 200 で始めたストリームの中で、`Request blocked.` のエラーを返す
- **THEN** 送り直さずに頼みごとを終え、応答がブロックされたことと、同じ案内が表示される
- **AND** `the model could not be reached` は表示されない

#### Scenario: ほかの 400

- **WHEN** 接続先が HTTP 400 と `no such parameter` を返す
- **THEN** 今までどおり `the model could not be reached` と、接続先の文面が表示される

### Requirement: ブロックされた応答の送り直し

接続先が HTTP 400 と `Request blocked.` を返したとき、システムは同じ内容を、1 回のモデル呼び出しにつき
1 度だけ自動で送り直さなければならない。(SHALL)
ただし、その呼び出しの試行が、ほかの一時的な失敗も合わせて上限の 7 回に達していれば、送り直さない。
送り直す前に、ブロックされたことと送り直すことを表示しなければならない。(SHALL)
この文面の無い 400（利用制限と判定されたものを除く）、内容の方針で断られた失敗、ストリームの中で届いた
ブロックは、接続先の文面に別のステータスの番号が含まれていても、送り直してはならない。(MUST NOT)
内容の方針で断られたと判定された失敗は、`Request blocked.` を含んでいても、内容の方針で断られた失敗として
扱わなければならない。(SHALL)

#### Scenario: 送り直して通る

- **WHEN** 1 回目が `Request blocked.` で失敗し、送り直しに正しい返答が届く
- **THEN** 頼みごとはその返答から続き、利用者の操作は要らない

#### Scenario: 送り直してもブロックされる

- **WHEN** 1 回目も送り直しも `Request blocked.` で失敗する
- **THEN** 3 回目は送らず、頼みごとを終える

#### Scenario: 間に別の一時的な失敗が挟まる

- **WHEN** `Request blocked.`、HTTP 500、`Request blocked.` の順に失敗する
- **THEN** 500 の後は今までどおり送り直し、2 度目の `Request blocked.` で頼みごとを終える

#### Scenario: ツールを送る方式でも送り直す

- **WHEN** `--loop tools` で、1 回目が `Request blocked.` で失敗する
- **THEN** 同じように 1 度だけ送り直す

#### Scenario: ほかの 400 は送り直さない

- **WHEN** 接続先が HTTP 400 と `no such parameter` を返す
- **THEN** 送り直さずに頼みごとを終える

#### Scenario: 文面に別のステータスの番号がある

- **WHEN** 接続先が HTTP 400 と、`no such parameter (upstream status 503)` または
  `refused by content_policy (upstream status 500)` を返す
- **THEN** 送り直さずに頼みごとを終える

#### Scenario: 両方の文面がある

- **WHEN** 接続先が HTTP 400 と `Request blocked. The output was flagged` を返す
- **THEN** 送り直さずに、頼みごとがブロックされたこととして終える

#### Scenario: 試行の上限で初めてブロックされる

- **WHEN** 一時的な失敗が 6 回続き、7 回目が `Request blocked.` で失敗する
- **THEN** 8 回目は送らず、ブロックされたこととして頼みごとを終える

## MODIFIED Requirements

### Requirement: 終わった理由の記録

システムは、会話の記録に、最後にモデルへ送った頼みごとが終わった理由を保存しなければならない。(SHALL)
理由は、答えが出た (`answer`)、ステップの上限 (`step_limit`)、モデルに届かない (`model_error`)、
接続先がブロックした (`blocked`)、利用者の中断 (`interrupted`)、読めない返答が続いた (`unreadable`)、
同じ呼び出しの繰り返し (`repeating`) のいずれかとする。

#### Scenario: 答えが出て終わる

- **WHEN** 頼みごとが最終回答で終わる
- **THEN** 記録の理由は `answer` になる

#### Scenario: 聞き直しをやめて終わる

- **WHEN** 読めない返答が続いて頼みごとが終わる
- **THEN** 記録の理由は `unreadable` になる

#### Scenario: 上限で終わる

- **WHEN** `--max-steps 1` で、1 回目の返答がコマンドを実行して頼みごとが終わる
- **THEN** 記録の理由は `step_limit` になる

#### Scenario: 利用者が止めて終わる

- **WHEN** 利用者が Esc で、またはコマンドを止めて別のことを言うために、頼みごとを終える
- **THEN** 記録の理由は `interrupted` になる

#### Scenario: ツールを送る方式でも記録する

- **WHEN** `--loop tools` の頼みごとが最終回答で終わる
- **THEN** 記録の理由は `answer` になる

#### Scenario: ブロックされて終わる

- **WHEN** 接続先のブロックで頼みごとが終わる
- **THEN** 記録の理由は `blocked` になる

### Requirement: 終わった理由の記録の範囲

システムは、終わった理由の記録に、モデルや接続先が返した文面を含めてはならない。(MUST NOT)
理由の無い前の版の記録も、今までどおり続きから再開できなければならない。(SHALL)

#### Scenario: モデルに届かない

- **WHEN** 接続先が、ブロックではない、再試行しないエラーを返して頼みごとが終わる
- **THEN** 記録の理由は `model_error` だけで、エラーの文面は理由に入らない

#### Scenario: ブロックの文面は残さない

- **WHEN** 接続先のブロックで頼みごとが終わる
- **THEN** 記録の理由は `blocked` だけで、接続先の文面は理由に入らない

#### Scenario: 前の版の記録を再開する

- **WHEN** 理由の項目が無い記録を `--continue` で再開する
- **THEN** 会話は今までどおり続きから始まる
