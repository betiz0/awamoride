# Tasks

検証には本物のモデルを使わない。`almide test` と、`ci/fake-model.py` を立てる `ci/check.sh` で行う。
`COMIDE_FAKE` は送り直しの処理を通らないので、ここでは使わない。

## 1. ブロックを見分けて 1 度だけ送り直す

- [x] 1.1 `src/convo.almd` に `reply_blocked`、`blocked`、`try_again` を足す (Decision 1, 2, 3)。
  検証: `almide test` に、実際の本文（`status 400: {"error":{"message":"Request blocked.",...}}`）、
  `content filtered: ...`、ほかの 400、429 の判定と、ブロックの 2 度目と `MODEL_TRIES` 回目で `try_again` が
  偽になることを足して通ること。
- [x] 1.2 `waiting.call_model` と `penned.heard` を `try_again` で判定するようにし、送り直したかを渡す。
  送り直しの前の表示は、ブロックなら `the provider blocked the reply; trying again in Ns` とする。
  検証: `almide check` が通ること。動作は 1.3 で確かめる。
- [x] 1.3 `ci/check.sh` に、ブロックの後に正しい返答が届く場面を、`--loop written` と `--loop tools` の両方で
  足す。`--loop written` では、ブロック・500・ブロックの順の場面も足す。
  検証: 前者は送り直しの表示が出て、答えが出力され、頼みごとが続くこと。後者は呼び出しが 3 回で終わること。
  1.2 の変更を外すと前者が失敗することも確かめる。

## 2. 終わり方を分ける

- [x] 2.1 `src/options.almd` に `ENDED_BLOCKED` を足し、`src/sessions.almd` のテストの一覧に加える
  (Decision 5)。
  検証: `almide test` で `blocked` が往復すること。
- [x] 2.2 `src/convo.almd` に `failure_line` を足し、`turn.step` と `penned.turn` の失敗の分岐で、表示と理由に
  使う (Decision 4)。
  検証: `almide test` で、`Request blocked.`、`content filtered`、ほかの 400 の 3 つの文を確かめること。
- [x] 2.3 `ci/check.sh` に、ブロックが続く場面を両方のループで、`content_policy` の 400 の場面を
  `--loop written` で足す。
  検証: ブロックが続く場面は呼び出しが 2 回、`content_policy` は 1 回で、どちらも `--effort` の案内が出て、
  `the model could not be reached` は出ず、記録の `ended` が `blocked` で、接続先の文面が記録に無いこと。
  今ある `refused` の場面が `model_error` のまま通ること。
- [x] 2.4 `README.md` と `README.ja.md` の `ended` の一覧に `blocked` を足す。
  検証: 両方の README に `blocked` の行があることを `grep` で確かめる。

## 3. 検証で見つかった点の修正

- [x] 3.1 `try_again` が、`Request blocked.` 以外のブロックと 400 を、文面にある番号によらず送り直さない
  ようにする (Decision 3)。
  検証: `almide test` と `ci/check.sh` で、`upstream status 500` / `503` を含む 400 の呼び出しが 1 回で
  終わること。
- [x] 3.2 ストリームの中の `Request blocked.` を `blocked` とする (Decision 1)。`ci/fake-model.py` に
  `stream_error` を足す。
  検証: `ci/check.sh` の両方のループで、呼び出しが 1 回、案内が出て、記録が `blocked` になること。
- [x] 3.3 終わった理由を `convo.failure_ended` で決め、`turn.step` と `penned.turn` から呼ぶ (Decision 5)。
  検証: `almide test` で、ブロックの 3 つの形とほかの 400 の理由を確かめること。

## 4. 全体の確認

- [x] 4.1 `almide check`、`almide test`、`ci/check.sh` を通す。
  検証: 3 つとも終了コード 0 で終わること。
