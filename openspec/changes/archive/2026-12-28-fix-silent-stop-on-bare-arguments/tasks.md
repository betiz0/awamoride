# Tasks

検証には本物のモデルを使わない。`almide test` と、`COMIDE_FAKE` でモデルを立てる `ci/check.sh` で行う。

## 1. 引数だけの返答を聞き直す

- [x] 1.1 `src/said.almd` の `read_reply` で、4 つの項目のどれも持たないオブジェクトを `err` にする。理由は
  固定の文で、ツールの有無で 2 種類にする (Decision 1, 3)。
  検証: `almide test` に、実記録の形（タグの中の `{"path","old","new"}`、`{"path","content"}`、
  `{"path"}`）が `err` になること、中身が違っても理由が同じこと、`{"analysis": "x"}` と、タグに包まれた
  正しい返答が `ok` のままであることを足して通ること。
- [x] 1.2 `src/charge.almd` の `unread_note` に、1.1 の理由のための文面を足す。ツールの書き方は、ツールの
  ある場だけに入れる。
  検証: `almide test` で、両方の文面に「何も実行していない」ことが入り、`"tool"` は片方だけに入ること。
- [x] 1.3 `ci/check.sh` に、会話での場面を足す。1 件目はコマンド、2 件目は引数だけの返答、3 件目は
  コマンド、その後は完了とする。もう 1 つ、中身の違う引数だけの返答が 3 回続く場面を足す。
  検証: 前者は 3 件目のコマンドが実行され、出力に `(done)` が無く、`request-3.json` の最後の文に `tool` と
  `args` の書き方があること。後者は 4 回目の呼び出しが無く、止めた理由が出て `(done)` が無いこと。
  1.1 の変更を外すと前者が失敗することも確かめる。

## 2. 空の返答を聞き直す

- [x] 2.1 `src/penned.almd` に、空の返答を読めなかった返答に変える純粋関数を書き、`turn` の `match` の前に
  挟む。`src/charge.almd` に専用の文面を足す (Decision 4)。
  検証: `almide test` で、空で完了でない返答、`plan` だけの返答、完了と言った空の返答、確かめた後で前の
  答えがある空の返答、コマンドのある返答の 5 つの判定を確かめる。
- [x] 2.2 `ci/check.sh` に、作業の途中で空の返答が届く場面と、確かめた後に空の返答が届く場面を足す。
  検証: 前者は聞き直された後のコマンドが実行されること。後者は前の答えが標準出力に出て、余分な呼び出しが
  無いこと。34e3d77 の `lost-work` と `lost-empty` も通ること。

## 3. 終わった理由を記録する

- [x] 3.1 `src/options.almd` の `Session` に `ended` と 6 つの値の定数を加え、`src/sessions.almd` で
  読み書きする (Decision 5)。
  検証: `almide test` で、値が往復することと、`ended` の無い記録が読めることを確かめる。
- [x] 3.2 `src/penned.almd` の終わる箇所のすべてに理由を入れる。
  検証: `ci/check.sh` で、1.3 の後者の記録が `unreadable`、普通に終わった会話が `answer`、
  `--max-steps 1` が `step_limit`、同じコマンドの繰り返しが `repeating` になること。
- [x] 3.3 `src/turn.almd` の終わる箇所のすべてに理由を入れ、中断と上限を分ける。
  検証: `ci/check.sh` の `--loop tools` の場面で `answer` が記録され、`pty-drive.py` で Esc を押す既存の
  場面を使って、両方のループで `interrupted` が記録されること。
- [x] 3.4 `ci/check.sh` で、再試行しないエラーを返す接続先を立て、`model_error` を確かめる。
  検証: 記録の `ended` が `model_error` で、エラーの文面を含まないこと。
- [x] 3.5 `README.md` と `README.ja.md` の「会話に戻る」の節に、記録に終わった理由が残ることと、6 つの値の
  意味を書く。
  検証: 両方の README に 6 つの値があることを `grep` で確かめる。

## 4. 全体の確認

- [x] 4.1 `almide check`、`almide test`、`ci/check.sh` を通す。
  検証: 3 つとも終了コード 0 で終わること。
