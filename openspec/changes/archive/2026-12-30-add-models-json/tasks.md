# Tasks

検証には本物のモデルを使わない。`almide test`、または `ci/check.sh` と `ci/fake-model.py` で行う。
認証情報を扱う検査には、作り物の値と一時的な `HOME` を使う。

## 1. 定義の読み取りと解決（`src/registry.almd`）

- [x] 1.1 `//` コメントと末尾のカンマを取り除く純粋関数を書く。
  検証: `almide test` で、文字列の中の `https://` と `,]` が変わらず、外のコメントとカンマだけが消えること。
- [x] 1.2 `models.json` を解釈し、プロバイダとモデルの設定を合わせた定義の一覧と、知らせる項目の名前を
  返す純粋関数を書く。`api`・`baseUrl` はモデル側を優先し、`headers`・`compat` はキーごとに重ねる。
  検証: `almide test` で、`api` の混在、対応していない `api`、`topP` の知らせ、`models` の無い
  プロバイダ、知らせに値が含まれないことを確かめる。
- [x] 1.3 `プロバイダ/id` を厳密に引く関数を書く (Decision 3)。
  検証: `almide test` で、空白・`/`・`:` を含む id、大文字小文字の違い、`openai:gpt-5` が一致しない
  ことを確かめる。
- [x] 1.4 使えるレベル、寄せ方、送る値を決める純粋関数を書く (Decision 5)。
  検証: `almide test` で、spec の「思考レベルの選択」「思考レベルの対応づけ」の各場合が通ること。
- [x] 1.5 `~/.awamoride/agent/models.json` を読む effect を書く。無ければ空、壊れていれば場所と理由を返す。
  検証: `almide test` で、一時的な `HOME` を使い、無い・壊れている・プロジェクトの中だけにある、の
  3 つを確かめる。

## 2. 認証情報の解決と伏せ字

- [x] 2.1 `$NAME`・`${NAME}`・`$$`・`$!`・`!command` の解決を `src/direct.almd` に書く。環境変数の有無
  だけを見る確認は、コマンドを実行しない別の関数にする。
  検証: `almide test` で、各記法、無い変数の名前が返ること、コマンドの失敗と空の出力が誤りになること、
  確認ではコマンドが実行されないことを確かめる。
- [x] 2.2 コマンドを 10 秒で打ち切る。
  検証: 期限を引数に取る内側の関数を `almide test` で短い期限で呼び、誤りが返ること。
- [x] 2.3 解決した値を文から伏せる純粋関数を書く。
  検証: `almide test` で、キーを含むエラー本文から値が消え、空の値では文が変わらないこと。

## 3. Chat Completions の本文

- [x] 3.1 `wire_openai.encode` の本文に、互換設定・出力上限・思考・`samplingParams` を重ねる純粋関数を
  書く (Decision 1・5・6・7)。
  検証: `almide test` で、spec の「設定をリクエストに反映する」「接続先ごとの互換設定」の各場合、
  ホストの表、`thinkingTokenBudgetField`、OpenRouter の `reasoning.effort` を確かめる。
- [x] 3.2 入力の見積もりから出力上限を下げる純粋関数を書く。
  検証: `almide test` で、`contextWindow` の有無、日本語の入力、残りがほとんど無い場合を確かめる。

## 4. Responses API の変換（`src/wire_responses.almd`）

- [x] 4.1 会話の `messages` と `tools` から本文を作る純粋関数を書く (Decision 4)。
  検証: `almide test` で、文・ツール呼び出しと結果の対応・画像・`store: false`・`reasoning.effort`・
  `max_output_tokens` の下限・`reasoning_content` が入らないことを確かめる。
- [x] 4.2 応答のイベントを `wire.Folded` に畳み込む純粋関数を書く。
  検証: `almide test` で、文、複数のツール呼び出し、使用量、`max_output_tokens` での打ち切り、
  `response.failed`、`error`、終了のイベントが無い場合、途中までの読み取りを確かめる。

## 5. 送信経路をつなぐ

- [x] 5.1 `src/direct.almd` に、開始・完了の判定・途中の文・中止・完了を書く。時間の制限は `model.almd` の
  `limits()` と同じ値を使い、エラーは `core.error_text` の言い方に揃えて 2.3 を通す。
  検証: 5.4 の検査が通ること。
- [x] 5.2 `model.almd` の `Call` と `start`・`is_done`・`text_so_far`・`abandon`・`settle`・`endpoint_of`・
  `effort_or_default` を 2 つの経路に振り分ける。
  検証: 既存の `almide test` と `ci/check.sh` が、`models.json` の無い環境で今までどおり通ること。
- [x] 5.3 `src/talk.almd` で、定義に一致するモデルを新しい経路で送る。それ以外は今の `live` のまま、
  時間の制限と `COMIDE_FAKE` も変えない。
  検証: 5.4 の errand の検査が通ること。
- [x] 5.4 `ci/fake-model.py` に `/responses` の応答と、受け取ったパスとヘッダーの記録を足し、
  `ci/check.sh` に節を加える。
  検証: `ci/check.sh` で、2 つの `api` が混在するプロバイダのそれぞれのパス、`samplingParams` と
  `headers` の到達、`--loop tools` でのツールの往復、errand、キーを含む 401 が画面と記録に出ないことを
  確かめる。

## 6. 起動時のモデル、既定、再開

- [x] 6.1 `settings.json` の読み取りと、キーを残す書き込みを `registry` に書く (Decision 12)。
  検証: `almide test` で、ほかのキーが残ること、壊れたファイルが変わらないこと、`cf:glm-5.3` と
  `claude` と `Local/Qwen3.8 Flash Next` が往復することを確かめる。
- [x] 6.2 `sessions` に `effort` を保存し、無い記録も読めるようにする。
  検証: `almide test` で往復と古い記録を確かめる。
- [x] 6.3 起動時のモデルとレベルを spec の優先順位で決める純粋関数を書き、`agent.cli` と `errand.cli` で
  使う。`--effort` の誤りもここで返す。
  検証: `almide test` で優先順位の全段と、既定が消えている場合を確かめる。
- [x] 6.4 `--continue`・`--resume`・`/resume` でモデルとレベルを戻す。使えないときは理由を出して続ける。
  検証: `ci/check.sh` で、再開した呼び出しのモデル、`--model` の優先、消えたモデルの 3 つを確かめる。
- [x] 6.5 起動時に、使えない定義と項目を 1 行で知らせる。`--list-models` を加え、`--help` に書く。
  検証: `ci/check.sh` で、知らせが 1 行で値を含まないこと、`--list-models` がモデルを呼ばずに
  終了コード 0 で終わること、壊れた `models.json` でも `cf` の会話が始まることを確かめる。
- [x] 6.6 `README.md` と `README.ja.md` に、置き場所、例、対応する `api` と項目、認証の書き方、既定と
  優先順位、再開の変化、pi のファイルへのリンクを書く。
  検証: 書いた例を一時的な `HOME` に置き、`comide --list-models` にそのモデルが出ること。

## 7. `/model` と `/thinking`

- [x] 7.1 `editor.pick` を書く (Decision 11)。
  検証: `almide test` で、絞り込み、0 件、スクロール、選べない行、Enter・Ctrl+S・Esc を純粋関数で
  確かめる。
- [x] 7.2 `/model` を、引数なしは一覧（端末でなければ文字の一覧）、引数ありは切り替えにする。切り替えたら
  実際の思考レベルも示す。
  検証: `ci/check.sh` で `ci/pty-drive.py` を使い、絞り込んで Enter、Ctrl+S の後の新しい起動、Esc を
  確かめる。
- [x] 7.3 `/thinking [レベル]` を加え、補完と `/help` に出す。入力欄の下の行と `/status` に、実際の
  レベルを出す。
  検証: `ci/check.sh` で、使えるレベルだけが出ること、変えた値が次のリクエストに入ること、`cf` の
  モデルで `--effort` と同じ値が送られることを確かめる。
- [x] 7.4 メモのしきい値を今のモデルの `contextWindow` から決め、`/context` に出す (Decision 7)。
  検証: `almide test` で、小さい・大きい・書かれていない・`COMIDE_COMPACT_TOKENS` ありの 4 つを確かめる。
- [x] 7.5 `README.md` と `README.ja.md` に `/model` と `/thinking` の操作を書く。
  検証: `grep` で両方の README に `/thinking` と `Ctrl+S` が出ること。

## 8. `solve` と `explore`

- [x] 8.1 golemide が呼べるかの判定を `registry` に書く (Decision 10)。
  検証: `almide test` で、2 つの `api`、`headers` あり、今までのモデル名、`COMIDE_SOLVE_MODEL` の指定を
  確かめる。
- [x] 8.2 `setup_now` で `solve_model` と `explore_model` を今のモデルから決める。
  検証: `ci/check.sh` で偽の golemide を使い、`/model` の後の `solve` が新しいモデルを受け取ること。
- [x] 8.3 定義したモデルの接続先とキーを golemide に渡す (Decision 9)。
  検証: `ci/check.sh` で、偽の golemide が `AWAMORIDE_BASE_URL`・`AWAMORIDE_API_KEY`・`--model` を
  受け取ること、`ps` の出力にキーが無いこと、終わった後にファイルが残らないこと、`--runner` があっても
  同じことを確かめる。
- [x] 8.4 呼べないときに `solve` を示さず、呼ばれたら断る。切り替えでシステムプロンプトを差し替え、
  利用者に 1 回知らせる。
  検証: `almide test` で、両方のループのプロンプト・ツール定義・`solve_hint`・`watch` の文に `solve` が
  出ないこと。`ci/check.sh` で、切り替えの次のリクエストと、断ったときに golemide が起動しないことを
  確かめる。
- [x] 8.5 `README.md` と `README.ja.md` の `solve` の説明に、使える条件、`COMIDE_SOLVE_MODEL`、
  サンプリング設定と思考レベルが効かないことを書く。
  検証: `grep` で両方の README の該当する節に `openai-responses` が出ること。

## 9. 閉じ込めた端末

- [x] 9.1 `src/confined.almd` の読み取り拒否に `~/.awamoride/agent` を足す。
  検証: 拒否の一覧を作る部分を純粋関数にし、`almide test` で含まれることを確かめる。nautra がある環境
  では、`ci/check.sh` で読み取りが拒否されることも確かめる。

## 10. 全体の確認

- [x] 10.1 `almide check`、`almide test`、`ci/check.sh` を通す。
  検証: どれも終了コード 0 で、`ci/check.sh` が `all checks passed` と出ること。
- [x] 10.2 `openspec validate add-models-json --strict` を通す。
  検証: 終了コードが 0 であること。
- [x] 10.3 利用者の了承を得てから、実物の `openai-completions` と `openai-responses` のモデルに 1 回ずつ
  短い依頼を送る。了承が無ければ実行せず、未確認と報告する。
  検証: 両方で答えと使用トークン数が出ること、または未確認と記録されていること。

## 11. 深い検証の指摘の修正

- [x] 11.1 [C-13] `Session.effort_model == ""` を未成功の唯一の表現にし、保存する組を常に
  `(s.effort_model, s.effort)` にする。空のモデル記録を再開するときは記録のモデルを無いものとして
  通常の優先順位で続ける。
  検証: `almide test` で、初回失敗・A 成功後の切替失敗・レベル空の従来モデルの成功・空モデルの
  往復と一覧と `/export` を確かめる。`ci/check.sh` で、初回 401 と初回の未読応答を written と
  `--loop tools` で確かめる。
- [x] 11.2 [C-4] 途中表示の解析を `said.partial_answer` に移し、本文マーカーの規則を `bodies_in` と
  共有する。エスケープは `json.parse` で復号し、未完のものだけ保留する。
  検証: `almide test` で、全文字位置の切りで確定本文の接頭辞になることと、確定した文字が直ちに
  出ることを確かめる。`ci/check.sh` で、任意の待ちを持つ `ci/fake-model.py` と `pdrive` を使い、
  完了イベント前の表示と二重表示なしを確かめる。
- [x] 11.3 [C-1] `model.settle_written` を 1 つだけ足し、written の応答を一度だけ解析して伏せた
  結果を表示・実行・記録・書き出しで共用する。記録用の本文は秘密値が無ければ元のまま、あれば
  伏せた `Said` から書き直す。伏せ字の再帰処理を `direct.mask_value` に一本化する。
  検証: `almide test` で、`@body:` で始まるファイル本文と JSON エスケープされた秘密値を会話と
  errand で確かめる。`ci/check.sh` で、作り物の秘密値が画面・記録・復号後にも残らず、
  `@body:` で始まる書き込みが実際のファイルになることを確かめる。
- [x] 11.4 [S-2] 既定を保存する前に `default_spec` で読み戻し、選んだ名前と一致しなければ保存せず
  理由を表示する。会話内の切り替えは有効にし、独自キーは足さない。
  検証: `almide test` で、同名の定義モデルは保存されずファイルが変わらないこと、保存できる
  場合を確かめる。
- [x] 11.5 `design.md`（Decision 4・8・12・13）と `spec.md`（「既定の保存」「再開した会話のモデル」）
  を更新する。
  検証: `openspec validate add-models-json --strict` が終了コード 0 であること。

## Workflow follow-up

- 実装と検証が終わったら、この change を archive して `openspec/specs/model-selection/` に反映する。
- 次の change の候補: Ctrl+P での巡回と `/scoped-models`、`cost` による費用の計算、Responses API での
  推論内容の引き継ぎ。
