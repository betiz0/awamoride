/skill:openspec-apply-change add-models-json

d-verify9.md の C-1・C-4・C-13・S-2 を修正する。この指示は d-verify9.md の「Fix Instructions」に代わる。
反例ごとの分岐は足さず、下記の構造に置き換える。そのために必要なリファクタリングとテスト追加は行う。
行番号は 2026-12-30 07:35 時点のもの。ずれていたら関数名で探す。

## 進め方

1. 作業ツリーを読み、d-verify9.md の指示による修正が既に入っていれば、下記の構造に合わせて直す。
   S-3（`used_ids` の `exchange` への移動と Decision 1 への記録）は適用済みなので維持する。
2. `design.md`・`spec.md` を直し、`tasks.md` に「11. 深い検証の指摘の修正」を追加する。
3. C-13 → C-4 → C-1 → S-2 の順に進める。項目ごとにテストを先に書き、現在のコードで失敗することを
   確かめてから実装する。新しい関数がまだ無い場合は、既存の関数に対して反例を再現する。
4. 既存テストの期待値は緩めない。変える必要があれば、理由を報告する。

## C-13: 成功していない会話に、選択中のモデルを記録しない

対象: `src/agent.almd` の `save_pair`、`src/sessions.almd`、`src/model.almd` の `starting`・`for_resume`

- `Session.effort_model == ""` を「まだ成功した応答がない」の唯一の表現とする。
- 保存する組は常に `(s.effort_model, s.effort)` とし、`opts.model` で補わない。`save_pair` は不要なら消す。
- 組を更新するのは、応答を読めたときだけ（written は解析成功後、tools は `settle` 成功後）。現状を維持する。
- 組が未確定でも、依頼と履歴は保存する。記録の `model` と `effort` は空文字にする。
- `model` が空の記録を再開したら、記録のモデルは無いものとして扱う。`--continue`・`--resume` は通常の
  起動時の優先順位、`/resume` は今のモデルとレベルで続ける。モデルが使えないという警告は出さない。
- 会話の一覧と `/export` が、空のモデル名でも崩れないことを確かめる。

テスト:
- 初回失敗: 組は空のまま保存され、読み戻しても成功済みにならない。
- A で成功した後に B へ切り替えて失敗: A の組が残る。
- 従来モデルがレベル空で成功: モデル名が残り、未確定と区別される。
- `ci/check.sh`: 初回 401 と初回の未読応答を、written で確かめる。初回 401 は `--loop tools` でも確かめる。

## C-4: 途中表示と確定解析の規則を `said.almd` にまとめる

対象: `src/penned.almd` の `at_top_key`・`decoded_escape`・`analysis_value`・`top_analysis`・`partial_body`・
`partial_answer`、`src/said.almd` の `bodies_in`・`filled`

- 上記の部分解析を `said.almd` の純粋関数 `partial_answer(text)` に移し、`penned.almd` 側は消す。
- 本文の開始行・終了行の判定と名前の切り出しは小さな関数にし、`bodies_in` と部分解析の両方で使う。
- 文字列の復号は手書きしない。末尾の未完のエスケープを除いた部分を引用符で囲み、`json.parse` で読む。
  上位サロゲートだけが届いた段階も未完とする。対にならないサロゲートは `json.parse` の結果に合わせる。
  （現在の不具合は `int.parse("0x0041")` が失敗するため。Almide 0.71.3 で確認済み）
- 次のものは確定するまで出さない:
  - 未完のエスケープ
  - `@body:` の途中かもしれない先頭部分（例 `@bo`）と、本文がまだ届いていない参照
  - 終了行になり得る最後の行
  - 末尾の空白と改行（終了行が無い応答では、確定側が落とすため）
- `@body:` を参照とみなすのは、確定側と同じく値の先頭にあるときだけ。文中の `@body:` で切らない。
- 途中表示の伏せ字（`direct.safe_partial`）は、部分解析の後に掛ける今の順序を保つ。

テスト（`said.almd`）:
- 次の各応答を全文字位置で切り、`partial_answer(先頭部分)` が常に `read_reply(全文).analysis` の接頭辞であること:
  `\u0041`、サロゲートペア、`\n` と `\"`、`{a, b}` を含む文、文中の `@body:`、ネストした `analysis`、
  空の `analysis`、`<<<BODY  answer`（空白2つ）、本文が先でオブジェクトが後、終了行なし、
  `>>>BO` で始まる普通の行。
- 何も出さない実装が通らないよう、次も確かめる: `\u0041` の直後、サロゲートペアの完結直後、本文の途中で、
  それまでに確定した文字が出ている。

CI:
- `ci/fake-model.py` の応答に、チャンク間の待ちを任意で指定できるようにする。既定は今のまま待ちなし。
- 端末を使う既存の補助（`pdrive`）で、Responses の written の答えが完了イベントより前に画面へ出ることと、
  同じ答えが2回出ないことを確かめる。

## C-1: written の応答は一度だけ解析し、その結果を全出口で使う

対象: `src/direct.almd` の `finish`・`masked_folded`、`src/model.almd` の `settle`、`src/said.almd` の
`masked_written`、`src/penned.almd` の `heard` と応答処理、`src/talk.almd`、`src/errand.almd` の written ループ

- 既定の `model.settle` は、今までどおり伏せ字済みの応答を返す。tools ループ、メモ、画像、errand の tools
  ループはこれを使い続ける。
- 伏せる前の本文を返す出口を1つだけ、`model.settle_written` として足す。使ってよいのは会話と errand の
  written ループだけ。推論・呼び出し ID・エラー文は、この出口でも伏せて返す。秘密値も一緒に渡す。
- `said.almd` に、本文・伏せ字関数・`whole`・`tools` を受け取り、次の2つを返す純粋関数を作る:
  - `Result[Said, String]`: 元の本文を一度だけ解析し、参照を解決した後の値を伏せたもの。誤りの文も伏せる。
  - 記録用の本文: 下記の規則で作る。
- 会話も errand も、表示と実行にはこの `Said` を使う。記録用の本文を同じ処理の中で再び解析しない。
- errand では、`charge.step_record`・`transcript.json`・標準出力・標準エラーのすべてに、伏せた後の値だけを
  渡す。errand の `whole = false`、`tools = false` という読み方は変えない。
- `masked_written` は消す。伏せ字の再帰処理は `masked_value` と `direct.mask_value` を1つにまとめる。
  `said` から `direct` を import しない。数値などの中の秘密値も伏せる。

記録用の本文の規則:
- 元の本文にも、復号後のキー・値・`BODY` の本文にも秘密値が無ければ、元の本文をそのまま記録する。
- 秘密値があれば、伏せた `Said` から書き直す。`args` はオブジェクトのままにする。
- 書き直すとき、`@body:` で始まる値は、ほかと重ならない名前の `BODY` に書き、参照で指す。`/export` と再開が
  記録を `said.read_reply` で読むため、普通の文字列で書くと未解決の参照になる。
- 解析できない応答は、本文を文字列として伏せて記録する。

テスト（`said.almd`）:
- ファイル本文が `@body:x` で始まる `write` を読め、実行する値がその本文と一致する。
- 上の応答に秘密値が含まれる場合も、記録用の本文を `read_reply` で読むと、伏せた `Said` と同じ内容になる。
- JSON のエスケープで書かれた秘密値が、`Said` にも記録用の本文にも残らない。
- 秘密値が `analysis` などの制御キーや本文名と同じでも、正しく読める。
- 秘密値が無い応答は、記録用の本文が元と完全に一致する。
- `whole = false` で終了行の無い応答は、誤りのままになる。

CI:
- 作り物の秘密値を JSON エスケープで含む正常応答を、会話と既定の errand に返す。画面と記録を、JSON として
  復号した後も含めて調べ、値が無いことを確かめる。
- ファイル本文が `@body:` で始まる書き込みが、実際のファイルになることを確かめる。

## S-2: 区別できない既定は保存しない

対象: `src/registry.almd` の `model_changes`・`default_spec`、`src/agent.almd` の `apply_model`

- 保存する前に、書く値を `default_spec` で読み戻す。選んだ名前と一致しなければ保存しない。
- そのときも切り替えはこの会話で有効にし、同名の `models.json` の定義があるため既定にできないことを表示する。
- `settings.json` に独自のキーは足さない。

テスト: `P/m` が定義されているとき、`P:m` は保存されずファイルが変わらない。`P/m` は保存できる。
定義と重ならない `P:m` は今までどおり保存できる。

## 文書

- `design.md` Decision 8: エラー文と通常の応答は `direct` で伏せること、written の成功応答だけは解析後に
  `said` で伏せること、その理由（先に伏せると制御構造と参照が壊れる）、対価（伏せる前の本文を返す出口が
  1つ増える）、撤回条件（written の書式をやめたとき）を書く。
- `design.md` Decision 4: written の途中表示は `said` の確定解析と同じ規則を使い、確定本文の接頭辞だけを
  出すことを書く。
- `design.md` Decision 12: S-2 の扱いを書く。後から同名の定義を足した場合は、定義側が選ばれることも書く。
- `design.md` Decision 13: 組が空なら未成功を表すことを書く。
- `spec.md`: 次のシナリオを足す。
  - 「既定の保存」: 同名の定義がある従来モデルは保存されず、理由が表示され、会話では切り替わる。
  - 「再開した会話のモデル」: 成功した応答が無い会話は、内容を保ち、再開しなかった場合のモデルで続く。

## 行わないこと

- W-3、W-4、W-5、X-1〜X-4、X-6。W-1 は上記の CI 項目だけを行う。
- `intent.md` の変更、git 操作、`openspec archive`、`openspec sync`。

## 完了条件

- `openspec validate add-models-json --strict`、`almide check`、`almide test`、`ci/check.sh` を実行し、
  終了コードを報告する。実行できないものは成功扱いにせず、未検証と書く。
- 全体の実行結果を、深い検証が求める形式（1行目が対象ツリーの指紋）で
  `openspec/changes/add-models-json/suite-run.log` に残す。指紋の計算方法が分からなければ推測で書かず、報告する。
- 項目ごとに、変更したファイル、先に失敗を確認したテスト、修正後の結果を報告する。
- `--confined` の実測（U-3）は nautra が無ければ未検証のまま報告する。
