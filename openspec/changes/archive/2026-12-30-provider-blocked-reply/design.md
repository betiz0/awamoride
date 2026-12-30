# Design

## Context

動機は proposal.md の Why を参照。

- 失敗は `almai.core.error_text` が文字列にし、comide はその文字列だけを見る（`convo.retryable`）。
- almai は、本文に `content_filter`、`content_policy`、`safety system`、`flagged` などがあれば
  `content filtered: ...` にする。`Request blocked.` はどれにも当たらず、`status 400: ...` になる。
- 送り直しは 2 か所にある。`--loop tools` の `waiting.call_model` と、`--loop written` の `penned.heard`。
  どちらも `tries` を引数に持つ再帰で、上限は `convo.MODEL_TRIES`（7）。
- 終わるときの表示と理由も 2 か所にある（`turn.step` と `penned.turn`）。

ブロックした検査の名前は `hascot_v11` で、3 件とも `reasoning_effort` は `max` だった。名前からは思考過程の
漏れを見る検査と推測できるが、裏付けは無い。`effort` との関係も、成功した呼び出しと比べていない。

## Goals / Non-Goals

**Goals:**

- 失敗の見分け方と表示の文を 1 か所に置き、2 つのループで同じ動作にする。

**Non-Goals:**

- 2 つの送り直しの処理を 1 つにまとめること。
- 接続先ごとのブロックの文面を網羅すること。

## Decisions

### Decision 1: 見分け方は `convo.almd` の純粋関数に置く

- `reply_blocked(e)`: `status 400` で始まり、`Request blocked.` を含む。送り直しの対象。
- `blocked_in_stream(e)`: `status 0: api error: ` で始まり、`Request blocked.` を含む。HTTP 200 の
  ストリームの中で届いた同じブロックを、almai はこの形にする。
- `blocked(e)`: 上の 2 つか、`content filtered: ` で始まる。表示と理由の対象。

`retryable` は変えない。

- 代案: `retryable` に `status 400` を足す。誤ったリクエストを 7 回、約 4 分かけて送り直すので採らない。
- 代案: `code` の `invalid_response` で見分ける。ブロック以外にも使われうる名前なので採らない。
- 代案: almai の分類表に足す。依存の更新が要り、送り直す失敗と送り直さない失敗の区別も失うので採らない。

### Decision 2: 内容の方針で断られた失敗は送り直さない

`content filtered` は頼みごとの内容への拒否を含み、同じ内容を送り直しても通る見込みが薄い。almai も
送り直しではなく別のモデルを勧める分類（`wants_fallback`）にしている。

`Request blocked.` と `flagged` などが同じ文面にあれば、almai の分類が先に効いて `content filtered: ...` に
なるので、送り直さない。応答の側がブロックされた場合にも `the request` と表示されうるが、受け入れる。

### Decision 3: 送り直したかを `tries` とは別に持つ

2 つの再帰に `was_blocked: Bool` を加え、`reply_blocked(e) and not was_blocked` のときだけ送り直して `true` を
渡す。ほかの失敗で送り直すときは値をそのまま渡す。`tries` は共通に 1 増やし、全体の上限と待ち時間
（初回は約 5 秒）は今のものを使う。

- 代案: `tries == 0` のときだけ送り直す。500 の後の最初のブロックで送り直せないので採らない。

判定は `convo` の純粋関数 `try_again(e, tries, was_blocked)` にまとめ、両方のループから呼ぶ。

`retryable` は番号を文字列全体から探すので、接続先の文面にある `status 503` にも当たる。`try_again` は、
`reply_blocked` 以外のブロックと 400 を、`retryable` を見る前に外す。文面に `rate limit` などがある 400 は、
almai が利用制限と判定して `status 429: ...` にするので、今までどおり送り直す。

ストリームの中のブロックは送り直さない。実際に届いた例が無く、途中まで表示した答えが初めから出直す
おそれもあるので、表示と記録だけを正しくする。

### Decision 4: 終わるときの文は `convo.failure_line(e)` が作る

ブロックなら次の文、それ以外は今の `the model could not be reached: ` の文を返す。接続先の文面は、今と同じ
300 文字までにする。

```
the provider blocked the reply: <接続先の文面>
It may pass with a lower --effort, or with another --model (/model in a conversation).
```

`content filtered` では頼みごとの側が断られた場合もあるので、`the reply` を `the request` にする。会話中に
effort を変えるコマンドは無いので、起動時の指定だけを案内する。

### Decision 5: 理由の値は `blocked`

`options.ENDED_BLOCKED = "blocked"` を加える。失敗から理由を決めるのは `convo.failure_ended(e)` だけにし、
両方のループから呼ぶ。そのために `convo` は `options` を読む（`options` は `ui` しか読まないので循環しない）。
読み込みは文字列をそのまま受けるので、前の版もこの記録を
再開でき、`version` は 1 のままでよい。

## Risks / Trade-offs

- [接続先が文面を変えると見分けられない] → 今までの表示と `model_error` に戻るだけで、悪くはならない。
- [ブロックされた生成にも利用量がかかりうる。送り直しで最大 2 倍になる] → 1 度に限る。
- [`--effort` を下げても通らないことがある] → 断定しない文にし、別のモデルも並べて示す。
- [`--loop tools` では、途中まで表示した答えの後にブロックされると、送り直しで答えが初めから出る] →
  今の一時的な失敗の送り直しと同じ動作で、ここでは変えない。
