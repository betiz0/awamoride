## Deep Verification Report: add-models-json

- Verification target: `269fef6fb7ce52d9a455eb339e35642164980080a47e37e24bd02a5c459384c1`..`269fef6fb7ce52d9a455eb339e35642164980080a47e37e24bd02a5c459384c1`（未コミット変更: あり。既定ブランチは `origin/main`、追跡差分24ファイル、未追跡の実装3ファイル。）
- Test command: `almide check`、`almide test`、`ci/check.sh`（`openspec/config.yaml:7`）
- strict validation: `openspec validate add-models-json --strict`（成功、終了コード0）
- Convention registry: None
- verify1 report: None
- Mode: reverification（previous report: `openspec/changes/add-models-json/d-verify5.md`）

### Verdict
FAIL + BLOCKED + UNVERIFIED

アーカイブ不可。前回の CRITICAL 8件のうち C-7・C-18・C-20・C-21 は解消、C-1・C-5・C-13 は一部解消にとどまり、C-4 は途中表示から抜けられない経路が加わり悪化した。S-2 は方針未決。strict・型検査・実行可能な単体197件は成功したが、全体スイートと隔離環境での実測は未検証。

### Totals
| Viewpoint | Result |
|---|---|
| strict validation | 成功1 / 失敗0。`Change 'add-models-json' is valid` |
| test | 単体 成功197 / 失敗0。`almide test --ci --locked <file>` 49ファイルと `src/mcp.almd` の非Python 4件を個別実行。`almide check --locked` は62ファイル・エラー0。`bash -n ci/check.sh` と `git diff HEAD --check` は成功 |
| convention check | スキップ：レジストリなし |
| unverified | 3件（U-1〜U-3） |
| requirements | 全19件。変更候補・前回指摘に交差する経路を再判定し、全件の適合数は再集計せず |
| scenarios | 全46件。変更候補・前回指摘に交差する挙動と検査を照合し、全件の挙動適合数・検査実効数は再集計せず |
| out-of-spec changes | 前回の従来挙動の回帰2件は解消（C-18・C-20）。新たな独立計上なし。書式付き応答の回帰は既存 C-1・C-4 へ統合 |
| seams | 前回9群（Decision あり9 / なし0）を引き継ぎ。新たに見えた境界1群は X-5、対価未実現の新規計上0件 |
| duplication | 既存3件を再確認（W-4、W-5）。新たに見えた送信分岐の重複1件は X-6 |
| tasks | 36 / 36 チェック済み。改修後の関連挙動の不足は各指摘、10.1 の全体実行は U-1・U-2、10.2 は成功。10.3 は `apply-summary.md:219`、`:238` の過去の記録のみ確認し、接続先への再送はしていない |

計上: CRITICAL 4、WARNING 4、SPEC 1（needs user decision）、SUGGESTION 0。前回も同一 HEAD 上の未コミット状態で、前回のツリーを完全には再現できない。ベース差分と未追跡の実装を確認し、前回の位置と apply の変更箇所を候補に再判定した。未変更部分には前回の結論を引き継いだ。`convo.with_ids` の既存テストは引数が増えたが元の期待値は維持。しきい値の既存期待値も維持。検査を弱めた差分は確認しなかった。

### Seams
| # | Seam | Kind | Location | Matching Decision | Related convention ID | Finding |
|---|---|---|---|---|---|---|
| N-1 | モデル定義と設定の読み取り・解決 | boundary | `src/registry.almd:418` | Decision 1・2・3・5・12 | None | S-2 |
| N-2 | 定義モデルの認証・HTTP/SSE | boundary | `src/direct.almd:525` | Decision 1・6・7・8 | None | C-1、C-5、W-3 |
| N-3 | Responses の入出力変換 | boundary | `src/wire_responses.almd:103` | Decision 1・4 | None | C-4 |
| N-4 | モデルの振り分けと errand の入口 | extension point | `src/model.almd:161` | Decision 1・5 | None | C-5、X-6 |
| N-5 | golemide への認証引き渡し | boundary | `src/solving.almd:155` | Decision 8・9 | None | None |
| N-6 | solve の可否・案内・実行 | boundary | `src/agent.almd:439` | Decision 10 | None | W-4 |
| N-7 | `/model`・`/thinking` の picker | boundary | `src/editor.almd:343` | Decision 11 | None | None |
| N-8 | 会話記録の effort と再開 | boundary | `src/sessions.almd:56` | Decision 12・13 | None | C-13 |
| N-9 | 設定の読み取りから rename までの排他 | boundary | `src/registry.almd:541` | Decision 12 | None | None |
| N-10 | HTTP 送信層から written の制御書式パーサーへの依存 | boundary | `src/direct.almd:27`、`:243` | None | None | X-5（実害は C-1） |

外部依存の追加はない。ツリーを完全に再現できないため、N-10 の独立した設計指摘は参考扱いとし、応答処理の不一致は前回の C-1 として再判定した。

### Findings

#### CRITICAL
- **[C-1] 伏せ字の前後で written の本文参照・終了条件が変わる（未解消）**
  - Location: `src/direct.almd:193`–`:204`、`:211`–`:267`、`:286`–`:290`、`:557`–`:562`、`src/said.almd:51`–`:86`、`:135`–`:149`、`src/penned.almd:654`–`:664`
  - Evidence: 本文中の括弧で JSON の範囲を誤認する前回経路と、完結した JSON 値をリテラル検索で見落とす経路は修正された。ただし本文名はそのまま再出力する一方、それを指す値は通常の文字列として置換するため、書式上の参照と本文名が不一致になり、対象値が本文名として記録にも残り得る。さらに `mask_written` は終了理由を見ずに `bodies_in(..., true)` を使って閉じマーカーを再生成する。これにより `length` 終了の未完本文を、後段の `said.read_reply(..., false)` が拒否できなくなる。途中の Responses written は引き続き、未解析の文字列に対する伏せ字の後で本文を抽出する。対話 tools の ID 割り当ては改善したが、errand の tool 経路は `src/errand.almd:120` → `src/exchange.almd:24` で履歴・同一応答を見ずに補完する。既存単体 `src/direct.almd:670` は平文置換のみ。
  - Unmet condition: 書式の解析、本文の完全性、ツール対応を保ったまま、実際に表示・記録する値を伏せること。
  - Fix target: Implementation
  - Recommendation: 形式が分かる呼び出し側で、終了理由を保って参照と本文を解決し、解析済みの公開値を伏せてから表示・記録する。会話と errand の置換 ID は既存の履歴を見た割り当てを共用し、結果にも同じ ID を用いる（規則1・3）。
- **[C-4] 空または未到着の `analysis` で Responses の途中描画が止まる（悪化）**
  - Location: `src/penned.almd:166`–`:267`、`:286`–`:313`、`:539`–`:544`、`:651`–`:664`
  - Evidence: `top_analysis` のループは、深さ1で一致したとき `out` に代入するだけで `pos` を進めない。値の開始がまだ届いていない段階と、許される空文字の回答の両方で `analysis_value` は空を返し、ループが同じ位置を調べ続ける。`draw` 内で止まるため次の受信にもキー読み取りにも進まない。深さ判定は文字列内かどうかを呼び出し側に返さず、エスケープのデコードと本文ブロックの扱いも `said` と別規則。実際の API の引継ぎと、確認前の `first_shown` の保持は修正された。
  - Unmet condition: 空・未完の値でも表示処理が戻り、確定解析と同じ本文の確定済み部分だけを表示し、Esc と確定描画に進めること。
  - Fix target: Implementation
  - Recommendation: 空・未完でも各回で終了できる部分抽出を `said` の本文規則に揃え、確定済みの本文だけを返す。修正済みの API と表示済み範囲の引継ぎは保つ（規則1・3）。
- **[C-5] 通常送信の容量ガードは戻ったが、履歴なし判定と定義の参照がまだ分かれる（未解消）**
  - Location: `src/handover.almd:63`–`:65`、`:114`–`:118`、`src/turn.almd:76`–`:82`、`:142`–`:165`、`src/penned.almd:610`–`:640`、`src/waiting.almd:160`–`:167`、`src/model.almd:181`–`:197`、`src/direct.almd:525`–`:528`
  - Evidence: しきい値・通常リクエスト本文は定義のスナップショットを共有し、tools 定義も送信に渡す。両ループは `oversize=false` の `start_from` を使うため、圧縮後も最小出力が収まらなければ送信しない。ただし tools は入力待ちで追加された文を別の user メッセージとして足し、`has_history` は最後の1件しか除かない。初回依頼とその補足だけでも元の依頼を過去の履歴と誤判定し、容量がしきい値を越えると要約を行う。tools の思考レベルは送信前に `effort_or_default` が定義を再読し、要約に会話と同じモデルを使う場合も `handover.written` が別に定義を読む。編集のタイミングによって選択するレベルや要約可否が判断時の定義と一致しない。
  - Unmet condition: 現在の依頼とその補足を過去の履歴と区別し、同じモデルを使う判定・要約・送信で同じ定義を使うこと。
  - Fix target: Implementation
  - Recommendation: 履歴の有無は依頼の境界と既存の応答から決め、現在の依頼の補足だけでは圧縮しない。読み取った定義から容量・レベル・同一モデルでの要約を決め、圧縮後の送信にも使う。別に指定された要約モデルとウィンドウなし経路の従来条件は維持する（規則2・3）。
- **[C-13] 同一モデルの記録は守るが、別モデルを指定した再開では成功送信前に保存済みの組を失う（未解消）**
  - Location: `src/agent.almd:328`–`:330`、`:555`–`:557`、`:883`–`:901`、`src/sessions.almd:56`–`:81`、`src/turn.almd:109`–`:110`
  - Evidence: tools は成功した応答の `effort_model` を `Session` に戻し、`/resume` は次回の選択レベルを `Options` のみに置く。同一モデルで旧実効値を未送信値に上書きする前回例は解消した。一方、`--model` で異なるモデルを選んで `/resume` すると、`Session` に旧モデルと実効値があるにもかかわらず、自動保存は同一の記録 ID に `opts.model` と空の `effort` を書く。新しいモデルで応答を得ず終了しても元の組が失われ、次回の `--continue` に影響する。
  - Unmet condition: 再開で選んだ未送信の設定によって、最後に成功したモデルと実効レベルの組が上書きされないこと。
  - Fix target: Implementation
  - Recommendation: 選択値は `Options` に残し、記録のモデルとレベルは同じ保存元から一組で選ぶ。新モデルで応答が成功するまでは元の組を保存する（規則1・3）。

#### WARNING
- **[W-1] CI の比較対象が実際の応答・送信値と一致しない（未解消）**
  - Location: `ci/check.sh:1043`–`:1071`、`:1096`–`:1111`、`:1399`–`:1428`、`:1513`–`:1516`、`ci/fake-model.py:21`–`:42`、`:48`–`:67`
  - Evidence: 401 の fixture は1件で2回目は500。従来モデルの比較は `COMIDE_FAKE` での保存値、疎なレベルは画面表示だけ。solve 切替前後は同じ URL・キー。Responses のチャンクは間隔なく出され、CI は確定後だけを比較する。
  - Fix target: Implementation
  - Recommendation: 既存ケースの観測点を、双方が実際に受けた401、送信されたレベル、異なる切替前後の接続設定、および確定前の表示にする。
- **[W-3] HTTP 開始の同期エラーで一時ファイルが残る（未解消）**
  - Location: `src/direct.almd:540`–`:548`、`:565`、`:605`–`:608`
  - Evidence: ファイルを作った後の `http.start` の `err` 分岐では `Call` が返らず、削除処理に到達しない。
  - Fix target: Implementation
  - Recommendation: 同期エラーを返す前に、その枝で作成済みファイルを削除する（規則4）。
- **[W-4] `write` の solve 案内を文言の一致で外す（未解消）**
  - Location: `src/tools.almd:47`–`:57`、`:85`
  - Evidence: 定義本体と削除側が別々に同じ文を持つ。現時点では単体は成功したが、片方の変更で非対応時にも案内が残る。
  - Fix target: Implementation
  - Recommendation: `write` の説明に、solve が使える場合だけ案内を足す（規則4）。
- **[W-5] 引用処理と設定ディレクトリの定義が重複する（未解消）**
  - Location: `src/solving.almd:133`、`src/toolkit.almd:73`、`src/registry.almd:418`、`:467`、`src/confined.almd:151`
  - Evidence: 引用関数が2か所にあり、設定のパスと隔離側の保護パスも別の文字列から作る。
  - Fix target: Implementation
  - Recommendation: 引用は既存関数に揃え、設定の読み取り先と保護対象は同じディレクトリ定義を参照する（規則4）。

#### SPEC
- **[S-2] 同名の定義モデルと従来モデルを保存時に区別できない（未解消）**
  - Location: `openspec/changes/add-models-json/specs/model-selection/spec.md:201`–`:204`、`:265`–`:270`、`openspec/changes/add-models-json/design.md:197`–`:203`、`src/agent.almd:948`–`:961`、`src/registry.almd:497`–`:519`
  - Evidence: 両経路は同じ `defaultProvider`・`defaultModel` になり、読み戻しは定義側を優先する。仕様は Ctrl+S の対象と次回起動のモデルを同一とするが、実装では従来経路の選択を識別できない。利用者の回答はない。
  - Fix target: spec
  - Question: 衝突時の既定保存をどう扱うか。
  - Options: 1. **経路を保存する（推奨）**: 衝突時のみ専用の経路情報を保存して選んだ経路を復元し、pi のキーと専用情報の併存は衝突時に限る。2. **Out of scope**: 衝突時は現在の会話だけを切り替え、保存されない旨を仕様と画面に示す。追加キーはなく、衝突時の永続化だけが後続に残る。
  - Ruling: needs user decision

#### SUGGESTION
なし。

### Resolved Previous Findings
| 前回ID | 判定 | 根拠 |
|---|---|---|
| C-7 | 解消 | `src/agent.almd:169`–`:185` は定義読込に失敗した strong を `strong_defined` が空でも主に戻し、従来経路が使える strong は維持する。起動時は `:254`–`:255` で理由を表示、ターンは `:439`–`:452` の名前を `src/solving.almd:179`–`:186` に渡す。 |
| C-18 | 解消 | `src/penned.almd:616`–`:624` が `src/turn.almd:76`–`:82` の共通判定を通る。ウィンドウなしでは前回使用量がしきい値を超え、件数も4件超のときに要約する。 |
| C-20 | 解消 | `src/turn.almd:164`–`:177` は累積ステップで空 ID を補完し、`src/convo.almd:15`–`:39` で履歴と同じ応答の割り当て済み値を除外する。結果は `src/turn.almd:362` で同じ ID を使う。errand は C-1。 |
| C-21 | 解消 | `src/model.almd:138`–`:143` と `src/registry.almd:598`–`:607`。元の使用可能なモデルを採用する場合、記録にレベルがなければ現在の選択値を移さず、定義モデルの保存既定または従来経路の既定に任せる。元のモデルが利用不可の場合の枝は維持。 |

前回解消済みの C-12 は引き続き `src/registry.almd:598`–`:607` で記録レベルがある場合に経路をまたいで適用される。C-11・C-14・C-17・C-19 等のうち今回触れていない部分は前回結論を引き継ぐ（C-17 の実行は U-2）。

### Findings Not Counted
- **[X-1] 巡回選択・費用計算・推論の引き継ぎ**（reference: SUGGESTION / reason: Next candidates）
  - Location: `openspec/changes/add-models-json/proposal.md:34`–`:40`、`openspec/changes/add-models-json/tasks.md:145`–`:146`
  - Reason: 範囲外・後続候補として記載済み。必要なら別変更で扱う。
- **[X-2] Responses の SSE 失敗理由の一般化**（reference: WARNING / reason: Out of reverification scope）
  - Location: `src/direct.almd:272`–`:284`、`:576`–`:591`
  - Reason: 異常終了の通知自体は残る。分類理由の欠落について前回の参考判定を維持。別途扱うなら、伏せ字を保って解析エラーの理由を分類に渡す。
- **[X-3] tools の Responses の途中行と残りの表示の分離**（reference: WARNING / reason: Out of reverification scope）
  - Location: `src/waiting.almd:43`–`:48`、`:143`–`:153`、`src/turn.almd:239`–`:245`
  - Reason: 既出位置と最後に読んだ本文末尾で改行基準が異なるという前回の参考判定を維持。別途扱うなら実際の表示位置から残りを描画する。
- **[X-4] 隔離でモデル定義を直接検査する CI ケースがない**（reference: WARNING / reason: Out of reverification scope）
  - Location: `ci/check.sh:1667`–`:1688`、`src/confined.almd:221`–`:228`
  - Reason: 拒否リストの単体と一般のホーム拒否の CI までという前回の参考判定を維持。別途扱うなら無害な設定ファイルで実測する。
- **[X-5] 送信層が written の制御書式へ依存する**（reference: SPEC / reason: Out of reverification scope）
  - Location: `src/direct.almd:27`、`:243`–`:258`
  - Reason: Decision 1 の役割分担に、送信層がアプリの本文ブロックを再構成する判断はない。前回ツリーが未コミットで独立した新規 SPEC は計上しない。境界は規則4により残さず、実害を除く C-1 の修正で、書式を知る側に処理を戻す。
- **[X-6] スナップショット送信と既存送信の API 振り分けが重複する**（reference: WARNING / reason: Out of reverification scope）
  - Location: `src/model.almd:161`–`:197`
  - Reason: レベル決定、定義モデル送信、従来送信の3処理が並行し、片側だけ変更すると会話と errand・画像等で挙動が分かれる。前回ツリーを復元できないため独立計上しない。別途扱うなら既存の共通入口に読み取り済み定義を渡す。

### Unverified Items
- **[U-1] `almide test` 全体**
  - Reason: `src/mcp.almd:230`–`:235` に Python を子プロセスにする1件があり、このセッションでは不可。非Python 197件は実行済み。`suite-run.log` は存在しない。
  - Needs: Python を実行できる環境で全体を実行し、対象ツリーの指紋とコマンド・結果を `suite-run.log` に記録する。
- **[U-2] `ci/check.sh` 全体**
  - Reason: `ci/check.sh:37`、`:47`、`:1012`、`:1338` 等で Python を起動する。このセッションでは起動せず、シェル構文検査のみ成功。
  - Needs: 実行できる環境で全体を実行し、同じツリーの指紋付きログを残す。
- **[U-3] `--confined` の読み取り拒否の実測**
  - Reason: `command -v nautra` は検出なし、`NAUTRA` は未設定。拒否リスト単体は成功、実環境の拒否は未測定。
  - Needs: nautra が使える環境で、実認証を置かず対象ディレクトリの検査を行う。

### Intent Comparison
no intent.md。`proposal.md` の Why / What Changes を基準とした。送信・認証、圧縮、再開、solve に関する改修は同変更に結び付く。書式付き応答と再開記録の回帰は C-1・C-4・C-13 に含めた。

### Comparison with verify1
引数指定がないため省略した。

### Failure Patterns
認証値の伏せ字が出力境界の一部にしかない | review, apply | 本文参照と終了条件の解決後に公開値を伏せ、記録とツール結果にも同じ契約を適用する。 | C-1
応答のストリームと表示用の答えを混同する | review, apply | 空・未完の本文でも描画が止まらず、確定本文と表示済み範囲が一致することを確認する。 | C-4
実送信より少ない入力で容量を判断する | review, apply | 依頼とその補足を過去の履歴から区別し、単一の定義と実送信データで圧縮・容量を判定する。 | C-5
設定の読込失敗を空一覧と混同する | review, apply | 空の定義一覧と読込失敗を区別し、主と補助の選択へ別々に伝える。 | C-7
保存値が実効値と一致しない | review, apply | 選択しただけの設定と最後に成功したモデル・レベルの組を分離し、無送信の再開で記録を失わないようにする。 | C-13
共通化で従来経路の呼び出し条件が変わる | review, apply | 共通の圧縮判定へ移すときはウィンドウなしの両ループを従来の判定と比較する。 | C-18
共通化で従来経路の呼び出し条件が変わる | review, apply | 補完 ID の元情報が各送信経路で累積ステップを維持していることを確認する。 | C-20
保存値が実効値と一致しない | review, apply | レベルのない旧記録の再開では移動元の選択値ではなく、再開先の既定を使う。 | C-21

### Next Steps
- FAIL: 下記の4件を apply で修正し、このレポートを指定して再検証する。
- BLOCKED: S-2 の回答を修正指示の後に追記する。
- UNVERIFIED: 実行可能な環境で検査し、対象ツリーの指紋付き `suite-run.log` を置く。

### Fix Instructions
~~~text
/skill:openspec-apply-change add-models-json
深い検証の指摘のうち以下だけを修正する。一覧にない修正・リファクタリング・テスト追加は行わない。intent.md は変更しない。

## Fix implementation
- [C-1] `src/direct.almd:243`、`src/penned.almd:664`、`src/errand.almd:120`: 終了理由と本文参照を解析時に保ち、途中・確定表示と記録は書式を解釈した公開値を伏せる。会話と errand の置換 ID は履歴と同一応答に対して一意に補完し、結果にも同じ ID を使う（規則1・3）。
- [C-4] `src/penned.almd:216`: 部分抽出を空・未完でも終了させ、確定と同じ本文規則に従って確定済み範囲だけを表示する。修正済みの API と既出範囲の引継ぎは維持する（規則1・3）。
- [C-5] `src/turn.almd:142`、`src/handover.almd:63`、`src/waiting.almd:160`: 現依頼とその補足だけでは圧縮しない。同一モデルの容量・レベル・要約・通常送信に判定時の定義を使う。別の要約モデルとウィンドウなしの従来条件、圧縮後のサイズ拒否は維持する（規則2・3）。
- [C-13] `src/agent.almd:555`、`:895`: 保存するモデルと実効レベルを同じ保存元から選び、新モデルに切り替えても成功応答までは元の組を保つ（規則1・3）。

## Items needing a user decision
- [S-2] 同名の定義モデルと従来モデルの衝突時に、1. 専用の経路情報を保存して正しく復元する（推奨）、2. Out of scope: 会話内の切替だけを行い、保存しない旨を仕様と画面に示す、のどちらにするか。
- 回答がこのテキストの後にあれば従い、回答のない項目は修正しない。

## Not Fixing
- W-1、W-3、W-4、W-5、X-1〜X-6

## When done
- `openspec validate add-models-json --strict`、`almide check`、`almide test`、`ci/check.sh` を実行可能な環境で実施し、項目ごとに変更ファイルと結果を報告する。実行できないものは未検証とする。
- git 操作、`openspec archive`、`openspec sync` は実行しない。
~~~