## Deep Verification Report: add-models-json

- Verification target: `269fef6fb7ce52d9a455eb339e35642164980080a47e37e24bd02a5c459384c1`..`269fef6fb7ce52d9a455eb339e35642164980080a47e37e24bd02a5c459384c1`（未コミット変更: あり。既定ブランチ `origin/main` との merge-base。追跡済み22ファイル、未追跡の実装3ファイル）
- Test command: `almide check`、`almide test`、`ci/check.sh`（`openspec/config.yaml:7`）
- strict validation: `openspec validate add-models-json --strict`（成功、終了コード0）
- Convention registry: None
- verify1 report: None
- Mode: reverification（previous report: `openspec/changes/add-models-json/d-verify3.md`）

### Verdict
FAIL + BLOCKED + UNVERIFIED

アーカイブ不可。前回の未解消17件を再判定し、6件が解消、11件が残存（うち C-13 は悪化）。認証の伏せ字、Responses の逐次表示・圧縮、壊れた定義での solve、再開時の思考レベルに停止条件が残る。同名モデルの保存方針は利用者判断待ち。strict・型検査・実行可能な単体197件は通過したが、全体テストは未検証。

### Totals
| Viewpoint | Result |
|---|---|
| strict validation | 成功1・失敗0 |
| test | 単体 成功197・失敗0。`almide test --ci --locked <file>` 49ファイルと `src/mcp.almd` の非Python 4ケースを個別実行。`almide check` は62ファイル・エラー0。`bash -n ci/check.sh`、`git diff HEAD --check` は成功 |
| convention check | 対象なし |
| unverified | 3件（U-1〜U-3） |
| requirements | 19件中、前回指摘と交差する経路を再判定。全件の適合数は未再集計 |
| scenarios | 46件中、前回指摘と交差する挙動・テストを再判定。全件の挙動適合数・テスト実効数は未再集計 |
| out-of-spec changes | 前回指摘の挙動変更2件は解消。新たに計上した挙動変更0件／非挙動変更0件 |
| seams | 前回の9群（Decision あり9／なし0）を引き継ぎ、変更と交差する境界を再確認。前回 C-11 の対価未実現1群は解消。新規計上0件 |
| duplication | 前回との増分は確定不能。残存する重複は W-4・W-5 と、C-4 の途中・確定解析、C-7 の経路判定、C-5 の定義取得で確認 |
| tasks | チェック済み36 / 36、未チェック0。未達の挙動は各指摘。10.1の全体実行は今回未検証、10.2は成功。10.3 は適用時の記録のみ確認し、今回実サービスには再送していない |

集計: CRITICAL 6、WARNING 4、SPEC 1（needs user decision）、SUGGESTION 0。前回も同じ HEAD 上の未コミット変更を検証しており、当時の作業ツリーを復元できない。`git diff 269fef6fb7ce52d9a455eb339e35642164980080a47e37e24bd02a5c459384c1` と未追跡ファイルを対象とし、前回の位置・根拠と現コードを照合した。新規の指摘は独立に計上せず、確認した反例は対応する前回項目の再判定に使った。増分を確認できない箇所の結論は前回を引き継いだ。

### Seams
| # | Seam | Kind | Location | Matching Decision | Related convention ID | Finding |
|---|---|---|---|---|---|---|
| N-1 | モデル定義と設定の読み取り・解決 | boundary | `src/registry.almd:29` | Decision 1・2・3・5・12 | None | C-7、S-2 |
| N-2 | 定義モデルの認証と HTTP/SSE | boundary | `src/direct.almd:485` | Decision 1・6・7・8 | None | C-1、C-5、W-3 |
| N-3 | Responses の入出力変換 | boundary | `src/wire_responses.almd:103` | Decision 1・4 | None | C-4 |
| N-4 | モデルの振り分けと errand の共有入口 | extension point | `src/model.almd:150` | Decision 1・5 | None | C-7 |
| N-5 | golemide への認証引き渡し | boundary | `src/solving.almd:158` | Decision 8・9 | None | None |
| N-6 | solve 可否とプロンプト・実行の接続 | boundary | `src/agent.almd:418` | Decision 10 | None | C-7、W-4 |
| N-7 | `/model` と `/thinking` 共用 picker | boundary | `src/editor.almd:343` | Decision 11 | None | None |
| N-8 | 会話記録の effort と再開判断 | boundary | `src/sessions.almd:19` | Decision 12・13 | None | C-12、C-13 |
| N-9 | 設定の読み取りから rename までの排他 | boundary | `src/registry.almd:542` | Decision 12 | None | None |

依存定義の差分なし。`Setup.solve_defs` と `model.Call.effort` は、既存の実行・応答境界で判定済みの値を渡すための拡張で、別の実装切替点ではない。

### Findings

#### CRITICAL
- **[C-1] 成功応答の伏せ字が制御構造と呼び出しの一意性を保たない（未解消）**
  - Location: `src/direct.almd:178`、`:192`、`:200`–`:255`、`:545`、`:553`、`:582`、`src/said.almd:132`–`:150`、`src/convo.almd:16`–`:22`
  - Evidence: `take_end` に修正され、平文の末尾候補は保留するようになった。一方、`mask_value` は JSON の値だけでなく制御キーも置き換えるため、短い認証値と既知のキーが重なると `said.read_reply` が正しい `analysis` や `commands` を読めない。確定時に二度マスクし、置換 ID の一意性は1応答内の通し番号に依存する。変換不要の ID とも、別の応答で生成した ID とも衝突を照合しない。`convo.with_ids` は空 ID しか付け直さないので、同じ履歴に残る呼び出しと結果を一意に結べない。単体テスト `src/direct.almd:633` は平文置換だけを確かめる。
  - Unmet condition: 途中・確定の公開境界で認証値を伏せても、応答の制御構造と履歴内のツール呼び出し対応が維持されること。
  - Fix target: Implementation
  - Recommendation: 制御構造の解析を先に済ませ、表示・記録するデータを構造に沿って一度だけ伏せる。認証値を含む呼び出し ID は、既存の履歴用 ID 生成で重複しない識別子に置き換え、結果と同じ識別子を使う（規則1・3）。
- **[C-4] written の表示用解析と確定済み本文の対応がまだ崩れる（未解消）**
  - Location: `src/penned.almd:164`–`:242`、`:259`–`:295`、`:520`–`:526`、`:660`–`:663`、`:711`、`:757`–`:758`、`src/said.almd:49`–`:76`
  - Evidence: 参照本文と最後の増分を拾う処理が追加されたが、探索は直前が `{` または `,` かしか見ず、先行するネスト内の `analysis` も拾う。本文開始は行単位の名前一致ではなく部分文字列一致で、終了マーカーの一部が到着した段階では本文として表示される。確認応答の後に `first_said` を出す際には、別の応答の `shown` を渡すため、すでに表示した最初の回答を再掲する。さらに途中表示の API 判定は `model.start` に先立つ別の定義読込で、変更された API と一致する保証がない。
  - Unmet condition: 実際の Responses 呼び出しについて、確定時と同じ本文だけを段階的に表示し、その同じ回答の既出部分を繰り返さないこと。
  - Fix target: Implementation
  - Recommendation: `model.Call` の API を使い、`said` と同じ最上位フィールド・本文ブロックの規則で確定可能な範囲だけを表示し、既出範囲は同じ回答にひも付けて確定描画まで渡す（規則1・3）。
- **[C-5] 圧縮は送信直前に移ったが、必要な場合にも件数で抑止される（未解消）**
  - Location: `src/penned.almd:587`–`:614`、`src/turn.almd:76`–`:84`、`:147`–`:161`、`src/handover.almd:121`、`src/model.almd:152`、`src/direct.almd:485`–`:488`
  - Evidence: written の `with_told` 後に両ループとも一度判定するようになった。ただし `needs_note` が真でも4メッセージ以下なら呼ばない。小さなモデルで長めの1往復の直後に次の発言を送ると、`system / user / assistant / user` の4件のまま見積もりがしきい値を超える。さらに増えると、圧縮を試さず `direct.start` が送信を拒否する。また `handover.limit`・入力見積もり・送信は定義を別々に読み直し、編集をまたぐとしきい値と送信が一致しない。
  - Unmet condition: 両ループで、すでに要約できる会話履歴があり、送信する定義の容量に達する場合は、発言数だけで除外せず圧縮を一度判断すること。
  - Fix target: Implementation
  - Recommendation: `contextWindow` があるときは要約可能な履歴の有無で判定し、追加発言とツールを入れた入力に、送信と同じ定義のしきい値・最低出力余裕を使う。定義のない経路の旧条件は維持する（規則2・3）。
- **[C-7] 従来の slash 名は復旧したが、strong 側の読込失敗が主 solve を止める（未解消）**
  - Location: `src/model.almd:69`–`:83`、`src/agent.almd:169`–`:177`、`:418`–`:434`、`openspec/changes/add-models-json/design.md:170`–`:174`
  - Evidence: 会話・errand の共通 dispatch は `live.endpoint` で有効な従来 slash 名を確認してから読込エラーを返す。たとえば既存の OpenRouter 名と従来の認証があれば進む。一方、主 solve が使える従来名でも、別設定の strong が定義名で `models.json` が壊れていると、`setup_now` は両者の読込失敗を一つの OR にまとめ、主 solve の提示まで止める。`solve_ok_now` は主だけ見るため、モデル変更時と次の依頼でも表示が食い違う。
  - Unmet condition: 有効な主モデルの solve は定義の読込失敗だけでは止めず、strong だけが使えない場合は主モデルに戻すこと。
  - Fix target: Implementation
  - Recommendation: 読込失敗の経路判定を主と strong に別々に適用し、strong だけが失敗したときは既存の主へのフォールバックを使う。同じ主の可否を切替表示と依頼の両方に渡す（規則2・3）。
- **[C-12] `--model` 単独での再開は同種経路のみ修正された（未解消）**
  - Location: `src/model.almd:118`–`:132`、`src/registry.almd:599`–`:606`、`openspec/changes/add-models-json/specs/model-selection/spec.md:282`–`:289`、`:304`–`:307`
  - Evidence: `/resume` が記録元の可否を `--model` と独立に確かめるようになり、定義→定義の前回例は解消した。ただし共通 `effort_for` は、選択したモデルと記録元が両方定義か両方従来でなければ、利用可能な元モデルの記録レベルも捨てる。例えば `high` で記録した有効な従来 `cf` の会話を、`high` を受け取れる定義モデルへ `--model` だけ付けて再開すると、記録の `high` ではなく保存した既定に進む。これは settings の保存既定を従来モデルに適用しない規定とは別である。
  - Unmet condition: `--model` だけの上書きで、利用可能な会話の有効な記録レベルが選択経路の種類だけを理由に失われないこと。
  - Fix target: Implementation
  - Recommendation: 両再開入口の共通判定で記録レベルを独立に選び、選んだモデルで使えるレベルへ既存の規則で合わせる。settings の既定を定義モデルに限る規則は維持する（規則2）。
- **[C-13] 実効レベルを応答から受け取るが、再開直後に記録から消せる（悪化）**
  - Location: `src/model.almd:150`–`:166`、`:207`–`:222`、`src/options.almd:37`–`:39`、`src/sessions.almd:56`–`:69`、`src/agent.almd:535`–`:536`、`:860`–`:871`
  - Evidence: `opts.effort` を送信前に上書きする前回の回帰は解消し、成功応答から両ループが実効レベルを受け取る。ただし読込時は `Kept.effort` にだけ値が入り、保存に使う `Kept.session.effort` は空文字の既定のまま。`/resume` はその Session を引き継ぎ、モデルを1回も呼ばないまま同じ記録へ空文字を保存する。次回は既定に戻り、記録した実効レベルを失う。ほかに `/model` の直後、レベルは直近の旧モデルの呼び出し、モデル名は切替後の値という組も保存される。
  - Unmet condition: 成功応答由来の保存レベルを再開だけで失わず、記録するモデルとそのレベルの対応も保つこと。
  - Fix target: Implementation
  - Recommendation: 記録から読み取った実効レベルを保存側が参照する Session に引き継ぎ、モデルを切り替えてまだ成功応答がない状態では、旧モデルの実効値を新モデルの値として保存しない（規則1・3）。

#### WARNING
- **[W-1] CI の確認対象が実際の応答・送信値と一致しない（未解消）**
  - Location: `ci/check.sh:1096`–`:1109`、`:1400`–`:1410`、`:1419`–`:1427`、`:1510`–`:1513`、`ci/fake-model.py:25`–`:29`、`:44`–`:54`
  - Evidence: 401 の fixture は errand と会話で1件を共用し、2件目の会話に返るのは fixture 不在の500。`cf` の比較は `COMIDE_FAKE` 下の記録値だけ。solve 切替は同じ URL・キーの2モデルで、切替前後の接続設定の比較がない。Responses の fake はすべてのチャンクを間を空けず出すので、確定前の表示は検査しない。疎なレベル対応の単体はあるが、そのまま実送信されるかの検査はない。
  - Fix target: Implementation
  - Recommendation: 既存のテストで、会話が受けた401、実送信のレベル値、異なる切替前後の接続設定、確定前の表示を直接比較する。
- **[W-3] HTTP 開始の同期エラーで一時ファイルが残る（未解消）**
  - Location: `src/direct.almd:500`–`:506`
  - Evidence: ファイルの作成後に `http.start` がエラーを返すと `Call` がなく、`finish`・`abandon` による削除に届かない。同期エラーは今回誘発していない。
  - Fix target: Implementation
  - Recommendation: `http.start` が同期エラーを返す枝で、作成したファイルを削除してからエラーを返す。
- **[W-4] `write` から solve を外す処理が文言の完全一致に依存する（未解消）**
  - Location: `src/tools.almd:47`–`:55`、`:85`
  - Evidence: 説明本体と削除対象が別の文字列。説明だけ変えると solve 不可時にも案内を残せる。現状の単体テストは成功した。
  - Fix target: Implementation
  - Recommendation: `write` の説明の生成時に、利用可能なときだけ solve の案内を足す。
- **[W-5] 引用処理と設定ディレクトリの知識が重複する（未解消）**
  - Location: `src/solving.almd:133`、`src/toolkit.almd:73`、`src/registry.almd:418`、`:467`、`src/confined.almd:146`–`:153`
  - Evidence: 引用は同じ処理が二か所。定義と設定を読む場所、隔離側で守る場所も個別にハードコードされ、片方の変更に追従しない。
  - Fix target: Implementation
  - Recommendation: 引用は既存関数を使い、設定の読み取り先と保護対象は同じパス定義を参照する。

#### SPEC
- **[S-2] 同名の定義モデルと従来モデルを保存時に区別できない（未解消）**
  - Location: `openspec/changes/add-models-json/specs/model-selection/spec.md:201`–`:204`、`:270`–`:275`、`src/registry.almd:497`–`:520`
  - Evidence: `provider:id` と `provider/id` が同じキー・値になる。読取時は定義側が優先されるため、現在の従来モデルを Ctrl+S しても新しい会話が別経路で起動する。どちらを許すかの回答は確認できない。
  - Fix target: spec
  - Question: pi と同じ既定キーを維持しながら、衝突時だけ awamoride 専用の経路識別情報を加えてよいか。
  - Options: 1. **経路を保存する（推奨）**: 衝突時だけ経路の情報を残し、Ctrl+S で両経路を復元する。衝突時に限り、pi の3キーと専用情報の併存が残る。2. **Out of scope**: 衝突時は会話内だけ切り替え、保存されない旨を画面と仕様に明記する。設定形式は増えず、衝突時の永続化は後続変更に残る。
  - Ruling: needs user decision

#### SUGGESTION
なし。

### Resolved Previous Findings
| 前回ID | 判定 | 根拠 |
|---|---|---|
| C-11 | 解消 | `src/agent.almd:418`–`:434` が同じ定義一覧と専用名を `Setup` に保持し、`src/solving.almd:137`–`:150`、`:187`–`:190` はその一覧から認証記法だけを解決する。待機中の定義変更で認証の接続先を取り直さない。strong の可否は C-7 に分けた。 |
| C-14 | 解消 | `src/registry.almd:150`–`:186`。Responses は Chat 専用の互換項目を未反映と知らせ、`supportsDeveloperRole` と `supportsStore` は例外扱い。非対応 API の理由は固定文のまま。registry 単体は成功。 |
| C-17 | 検査コード上は解消 | `ci/check.sh:1417`、`:1440`–`:1454`、`:1469`–`:1505`。CI ごとの一時領域を `TMPDIR` にし、実行前に対象の一時ファイルを消して連続実行する。偽 golemide が見たパスのモードと終了後の不存在を runner 有無で照合する。実行結果は U-2。 |
| C-18 | 解消 | `src/turn.almd:76`–`:84`。定義に `contextWindow` がない場合は見積もりで圧縮を追加せず、従来の前回使用量で判定。両ループがこの条件を使う。 |
| C-19 | 解消 | `src/waiting.almd:143`–`:154`。実際の `Call` の種別で Responses だけを部分行表示し、従来 tools の行単位 `convo.answer_lines` は HEAD と同じ。 |
| W-8 | 解消 | `openspec/changes/add-models-json/design.md:210` と `src/registry.almd:533`–`:549`、`:579` が、外部 `mkdir`・`fs.remove`・最大2秒と20 ms間隔で一致する。 |
| C-10、C-16、W-2、W-7、S-5 | 解消を維持 | `src/agent.almd:1120`–`:1127`、`src/model.almd:167`–`:180`、`README.ja.md:115`–`:119`、`README.md:138`–`:142`、`README.ja.md:137`–`:142`、`openspec/changes/add-models-json/design.md:197`–`:214` を確認。 |

### Findings Not Counted
- **[X-1] 巡回選択・費用計算・推論内容の引き継ぎ**（reference: SUGGESTION / reason: Next candidates）
  - Location: `openspec/changes/add-models-json/proposal.md:34`–`:40`、`openspec/changes/add-models-json/tasks.md:145`–`:146`
  - Reason: proposal が対象外と明記する機能。必要な場合は別の変更として扱う。

### Unverified Items
- **[U-1] `almide test` 全体**
  - Reason: `src/mcp.almd:230`–`:235` の1件が Python を子プロセスとして起動するため、このセッションの実行制約により全体は実行不可。他の197件は個別実行し成功。指紋付き `suite-run.log` は存在しない。
  - Needs: Python 実行が許可された環境で全体実行し、現作業ツリーの指紋と一致するログを残す。
- **[U-2] `ci/check.sh` 全体（HTTP・PTY・認証ファイル）**
  - Reason: `ci/check.sh:37`、`:47`、`:1012`、`:1338` は Python を直接または全体テスト経由で実行するため、このセッションでは実行不可。シェルの構文検査のみ成功。
  - Needs: 実行可能な環境で全体を走らせ、現作業ツリーの指紋と一致するログを残す。
- **[U-3] `--confined` での読み取り拒否の実測**
  - Reason: `command -v nautra` は終了コード1、`NAUTRA` も未設定。`src/confined.almd:221` の拒否リストの単体検査は成功したが、実際の拒否は未測定。
  - Needs: nautra が利用できる環境で、無害なファイルを使った既存の拒否検査を実行する。

### Intent Comparison
no intent.md。`proposal.md` の Why / What Changes を基準に確認した。前回から追跡できる応答・圧縮・復元・solve・CI の修正はその範囲内。

### Comparison with verify1
引数指定がないため省略した。

### Failure Patterns
認証値の伏せ字が出力境界の一部にしかない | review, apply | 途中・確定の両境界で認証値を外し、制御構造とツール対応が変わらないことを確認する。 | C-1
応答のストリームと表示用の答えを混同する | review, apply | 本文参照と確認応答を含め、表示済み範囲を元の回答に結び付けて確認する。 | C-4
実送信より少ない入力で容量を判断する | review, apply | 少数の長い発言も含め、送信と容量判定が追加発言・ツール・モデル定義を共有することを確認する。 | C-5
設定の読込失敗を空一覧と混同する | review, apply | 読み取り失敗時は主と補助の経路を別々に確かめ、使える従来経路を保つ。 | C-7
表示・ツール定義・実行可否の決定元がずれる | review, apply | 判定に使用した定義を実行まで渡し、待機後に取り直さない。 | C-11
独立したフラグの優先順位が一方に巻き込まれる | propose, review, apply | 片方のフラグだけを指定した場合を、モデル経路をまたぐ再開でも比較する。 | C-12
保存値が実効値と一致しない | review, apply | 送信で確定したレベルを保存・読み取り・再保存で追い、無送信の再開で値が消えないことを確認する。 | C-13
API ごとの適用項目と診断がずれる | review, apply | 診断上の対応項目を送信経路で実際に使う項目と例外に分けて照合する。 | C-14
検査が実際に使った一時ファイルを見ていない | review, apply | 専用一時領域で実ファイルを特定し、同じファイルの権限と後始末を確かめる。 | C-17
共通化で従来経路の呼び出し条件が変わる | review, apply | 文脈量の新しい圧縮条件を定義モデルに絞り、従来経路で余計な呼び出しが起きないことを確かめる。 | C-18
応答のストリームと表示用の答えを混同する | review, apply | 逐次表示を実際の呼び出し種別に限定し、従来形式の描画が変わらないことを確かめる。 | C-19

### Next Steps
- FAIL: 指定箇所のみ apply で修正し、再検証する。
- BLOCKED: S-2 の方針を修正指示の後に追記する。
- UNVERIFIED: 実行可能な環境で未検証項目を実行し、指紋付き `suite-run.log` を対象変更に置いて再検証する。

### Fix Instructions
~~~text
/skill:openspec-apply-change add-models-json
深い検証の指摘のうち以下だけを修正する。一覧にない修正・リファクタリング・テスト追加は行わない。intent.md は変更しない。

## Fix implementation
- [C-1] `src/direct.almd:200`: 制御構造の解析を先に済ませ、表示・記録するデータを一度だけ構造に沿って伏せる。伏せる呼び出し ID には履歴内で一意の識別子を割り当て、結果にもその ID を使う（規則1・3）。
- [C-4] `src/penned.almd:164`: 実際の `Call` の API を使い、確定解析と同じ最上位フィールドと本文ブロックだけを段階表示する。既出範囲は同じ回答にひも付けたまま確定時に使う（規則1・3）。
- [C-5] `src/turn.almd:159`、`src/penned.almd:598`: `contextWindow` がある場合は、要約できる履歴を件数だけで除外せず、追加発言とツールを反映して送信と同じ定義で一度圧縮判定する。定義のない経路は旧条件のままにする（規則2・3）。
- [C-7] `src/agent.almd:426`: 主と strong の可否を別に判定し、strong だけが使えないときは既存の主へのフォールバックを使う。切替表示と依頼は同じ主の可否を使う（規則2・3）。
- [C-12] `src/registry.almd:599`: 記録レベルをモデル経路の種類だけで落とさず、有効な記録レベルを選択モデルに合わせる。settings の既定を定義モデルに限る規定は維持する（規則2）。
- [C-13] `src/sessions.almd:56`、`src/agent.almd:535`: 保存側の Session に読込済み実効値を引き継ぎ、モデル切替後に成功した呼び出しがなければ旧モデルの値を新モデルの実効値として保存しない（規則1・3）。

## Items needing a user decision
- [S-2] 同名の定義／従来モデルを Ctrl+S したとき、1. 衝突時だけ専用経路を保存して正しく復元する（推奨）、2. Out of scope: 衝突時は会話内だけ切り替え、保存されない旨を画面・仕様に示す、のどちらにするか。
- このテキストの後に回答があれば従い、回答がない項目は修正しない。

## Not Fixing
- Next candidates: W-1、W-3、W-4、W-5、X-1

## When done
- `openspec validate add-models-json --strict`、`almide check`、`almide test`、`ci/check.sh` を実行可能な環境で実行し、項目ごとに変更ファイルと結果を報告する。
- git 操作、`openspec archive`、`openspec sync` は実行しない。
~~~