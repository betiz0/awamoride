# Tasks

挙動は `specs/conversation-handover/spec.md`、方式は `design.md` の Decisions を参照。

## 1. 誰の言葉かの記録

- [x] 1.1 `src/exchange.almd` に、`origin` 付きのメッセージを作る関数（頼みごと、comide の文、メモ）と、読む関数と、外す `unmarked` を加える（Decision 1・2）。`almide test src/exchange.almd` で、`unmarked` の結果が `exchange.message` と等しいこと、`reasoning_content` と `tool_calls` は残ること、`origin` のないメッセージが変わらないことを確認する。
- [x] 1.2 `model.start_for`、`model.start_from`、`talk.stand_in`、`talk.stand_in_written`、`turn.needs_note` の見積もりで `unmarked` を使う（Decision 2）。`almide check` と、`src/turn.almd` に加える「`origin` の有無で見積もりの判定が変わらない」テストで確認する。
- [x] 1.3 `waiting.told` が、送る文と、前置きを除いた利用者の言葉を分けて返すようにする。`src/turn.almd` と `src/penned.almd` の `role: "user"` のメッセージすべてに `origin` を付け、`with_told` は言葉を `said` に足す（Decision 1）。`almide test` で、頼みごとの `said` に `Task Description:` とフックの追記が入らないこと、出力につないだ言葉が `said` に入り `by` は `comide` のままであることを確認する。
- [x] 1.4 `src/agent.almd` の `one_turn` から両方のループへ、利用者が打った行を送る文と別に渡し、`said` に入れる（Decision 1）。`ci/check.sh` で、`!echo x` の後の頼みごと、`/review src/a.py`、`-p` の `said` が、打った行だけになることを保存した会話で確認する。
- [x] 1.5 コマンドを断ったときの言葉を、両方のループで結果のメッセージの `said` に入れる（Decision 1）。`ci/check.sh` の断る会話のケースで、保存した会話の `said` にその言葉があることを両方の方式で確認する。
- [x] 1.6 `ci/check.sh` に、手元のサーバーで両方の方式の会話を行うケースを加える。コマンドを実行した後のリクエストに `origin` がなく、保存した会話には `origin` があることを確認する。

## 2. 要約係に渡すもの

- [x] 2.1 `src/handover.almd` の会話の書き出しを Decision 3 の表のとおりにする。`almide test src/handover.almd` で、20,000 字の出力が 2,000 字未満になり末尾の `[exit code 1]` が残ること、10,000 字の頼みごとが全文残ること、20,000 字の返答が 4,000 字未満になり先頭と末尾が残ること、途中の言葉と断ったときの言葉が `USER:` になること、`!` の出力と定型文が `USER:` に入らないこと、前のメモが `EARLIER NOTE:` で全文残ること、`origin` のない `user` が全文残ることを確認する。
- [x] 2.2 `WRITER` を Decision 4 の文に差し替え、会話の後ろに 1 行添える。`almide test src/handover.almd` で、リクエストに 5 つの見出しと、続きを書かない・未確認を終わったと書かない・前のメモを引き継ぐの 3 つの指示があることを確認する。

## 3. メモの採用と戻すもの

- [x] 3.1 `NOTE_MAX_TOKENS` を 16,384 にし、`finish` が `length` なら 1 回だけ頼み直す。頼み直しには途切れたメモを含めない。失敗は理由と費用の組で返し、`turn.almd`、`penned.almd`、`agent.almd` で費用を足す（Decision 5）。`ci/check.sh` に、サーバーが 1 回目だけ途切れるケース、二度とも途切れるケース、途切れた後の頼み直しが失敗するケースと空で返るケースを加え、採用されるメモ、残る会話、呼び出しの回数、費用が spec のとおりであることを確認する。二度とも途切れるケースは、written ループ、tools ループ、`/compact` の 3 つで行う。
- [x] 3.2 利用者の言葉を原文で戻し、作業中の頼みごとの見出しを変える（Decision 6）。`almide test src/handover.almd` で、`continue` の前の頼みごとが残ること、作業中の頼みごとが二重に入らないこと、上限を超えると新しいものが残り省いた件数が書かれること、しきい値 24,576 で上限が 3,072 字になり 5,000 字の頼みごとの先頭と末尾が残ること、作業中の頼みごとの後の言葉がその後に全文で並び、同じ頼みごとの間の 2 回目の置き換えでも変わらないこと、省いた件数が 2 回の置き換えで合算されること、2 回の置き換えの後も最初の頼みごとが残ることを確認する。
- [x] 3.3 `before-note-N.txt` を書き、場所をモデルに伝える（Decision 7）。`ci/check.sh` で、置き換え後のリクエストにあるパスのファイルに切り詰めていない出力があることを確認する。`almide test src/handover.almd` で、書けなかったときとパスを渡さないときは前置きに場所が出ないことと、`--confined`・`--runner`・`--read-only`・plan mode・それ以外の 5 つの判定が Decision 7 の表のとおりであることを確認する。
- [x] 3.4 `README.md` と `README.ja.md` の「長い会話」に、原文で戻すもの、途切れたメモの扱い、読める保存を書く。`src/handover.almd` 冒頭のコメントも合わせる。両方の README の内容が一致し、`git diff` で他の節が変わっていないことを確認する。

## 4. 全体の確認

- [x] 4.1 `ci/check.sh` に、`COMIDE_COMPACT_TOKENS` を小さくした written ループの会話を加える。自動の置き換えと `/compact` の両方で、要約係へのリクエストに出力が `USER:` として出ず、置き換え後も作業が続くことを確認する。
- [x] 4.2 モデルの費用がかかることを利用者に伝え、了承を得てから、長い会話 1 件以上で新旧の指示文のメモを同じ入力・同じモデルで作って比べる。`/tmp/comide-6539dbb992f69c53/before-note-1798387156816.json` が残っていれば使う。依頼、禁止事項、未完了の作業、次の一手、誤って完了とした項目を数え、戻した言葉の量も見て、結果を `design.md` の Risks に書く（会話の中身は書かない）。新しい文が劣れば直して比べ直す。了承が得られなければ、行わなかったことを同じ場所に書いて完了とする。
- [x] 4.3 `almide check`、`almide test`、`ci/check.sh` がすべて通ることを確認する。
- [x] 4.4 `openspec validate improve-handover-note --strict` が通ることを確認する。

## 5. 検証で見つかった問題

- [x] 5.1 メモの呼び出しを `claude -p` の会話のセッションから分け、置き換えた後は会話のセッションを忘れさせる（Decision 5）。`ci/handover-check.sh` で、偽の `claude` を使い、`/compact` の成功後と二度の途切れの後の呼び出しを確認する。
- [x] 5.2 最後の返答の後に断ったときの言葉を会話に残す（Decision 1）。`ci/handover-check.sh` で、確認のコマンド（両方の方式）と最後の返答のコマンドを断った言葉が要約係に渡ることと、次の頼みごとと一緒にモデルに届くことを確認する。`almide test src/exported.almd` で、`/export` が利用者の発言として扱わないことを確認する。
- [x] 5.3 要約係に渡す本文の 2 行目以降を字下げし、`WRITER` に見出しの説明を加える（Decision 3・4）。`almide test src/handover.almd` と `ci/handover-check.sh` で、出力の中の `USER:` の行が見出しにならないことを確認する。
- [x] 5.4 `/compact` が失敗したとき、`/rewind` で戻れる位置を残す（Decision 5）。`ci/handover-check.sh` で、失敗した後は戻れ、置き換えた後は戻れないことを確認する。
- [x] 5.5 `--runner` の検査を `ci/handover-check.sh` に、`--confined` の検査を `ci/check.sh` の nautra の節に加える。`--runner` の検査が通ることを確認する。`--confined` の検査は nautra がないと実行できないので、未実行であることを design の Risks に書く。
- [x] 5.6 `almide check`、`almide test`、`ci/check.sh`、`openspec validate improve-handover-note --strict` がすべて通ることを確認する。
