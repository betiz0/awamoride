## Deep Verification Report: add-models-json

- Verification target: `269fef6fb7ce52d9a455eb339e35642164980080a47e37e24bd02a5c459384c1`..`269fef6fb7ce52d9a455eb339e35642164980080a47e37e24bd02a5c459384c1`（既定ブランチ `origin/main`、未コミット変更あり：追跡済み26ファイル、未追跡の実装3ファイル）
- Test command: `almide check`、`almide test`、`ci/check.sh`（`openspec/config.yaml:7`）
- strict validation: `openspec validate add-models-json --strict`（成功、終了コード0）
- Convention registry: None（規約チェック対象外）
- verify1 report: None
- Mode: reverification（previous report: `openspec/changes/add-models-json/d-verify8.md`）

### Verdict
FAIL + BLOCKED + UNVERIFIED

アーカイブ不可。前回の C-1・C-4・C-13 は部分解消だが、各項目に再現する未解消点がある。S-2 の保存方針は未決。今回の共有ID実装で増えた依存方向には、設計への記録と整理が必要（S-3）。strict・型検査・非Python単体197件は成功。全体スイートと隔離の実測は未検証。

### Totals
| Viewpoint | Result |
|---|---|
| strict validation | 成功1 / 失敗0。`Change 'add-models-json' is valid` |
| test | 実行可能な単体：成功197 / 失敗0（49個のファイル全件、および `src/mcp.almd` の非Python4件、計53回の `almide test --ci --locked` が終了コード0）。`almide check` は62ファイル・エラー0。`bash -n ci/check.sh`、`git diff HEAD --check`、一時出力への `almide build --locked` は成功 |
| convention check | スキップ：レジストリなし |
| unverified | 3件（U-1〜U-3） |
| requirements | 全19件。前回指摘と交差する認証・二つの API・再開・既定保存を再判定。全件の再集計はしない |
| scenarios | 全46件。今回の再測定は模擬接続先のみ。前回指摘の対象ケースとテストの観測点を照合。全件の再集計はしない |
| out-of-spec changes | 今回の独立計上：挙動変更0 / 非挙動0。応答・記録の回帰は C-1・C-4・C-13 に統合 |
| seams | 前回の10群のうち `direct` → `said` を解消。共有ID処理で依存方向2件を追加（Decision なし2件、S-3 に集約）。対価未実現の追加計上0 |
| duplication | 新規1群：公開する値の伏せ字走査の規則が分岐（C-1 に統合）。前回 W-5 は未解消、ID採番の規則は一元化 |
| tasks | 36 / 36 チェック済み。10.1 の全体実行は U-1・U-2、9.1 の実測は U-3。10.2 は今回成功。10.3 は `apply-summary.md:219`、`:238` の記録を確認し、今回は実接続先へ送信していない |

計上：CRITICAL 3、WARNING 4、SPEC 2（decided 1 / needs user decision 1）、SUGGESTION 0。前回も同じ HEAD 上の未コミット状態で、前回ツリーそのものの差分は取れない。前回の位置・処理の記述と現状の差を調べ、未変更箇所の結論は引き継いだ。確認したベース差分に既存テストの削除・抑止・期待値の緩和はなかった。`src/said.almd:238` の既存テストは参照を一度だけ解決するテストであり、会話側の再解析までは通らない。

### Seams
| # | Seam | Kind | Location | Matching Decision | Related convention ID | Finding |
|---|---|---|---|---|---|---|
| N-1 | モデル定義・既定設定の読み取りと解決 | boundary | `src/registry.almd:418` | Decision 1・2・3・5・12 | None | S-2 |
| N-2 | 定義モデルの認証・HTTP/SSE | boundary | `src/direct.almd:499` | Decision 1・6・7・8 | None | C-1、W-3 |
| N-3 | Responses の入出力変換 | boundary | `src/wire_responses.almd:102` | Decision 1・4 | None | C-4 |
| N-4 | モデルの振り分けと errand の入口 | extension point | `src/model.almd:195`、`:217` | Decision 1・5 | None | X-6 |
| N-5 | golemide への認証引き渡し | boundary | `src/solving.almd:155` | Decision 8・9 | None | None |
| N-6 | solve の可否・案内・実行 | boundary | `src/agent.almd:445` | Decision 10 | None | W-4 |
| N-7 | `/model`・`/thinking` の picker | boundary | `src/editor.almd:343` | Decision 11 | None | None |
| N-8 | 会話記録の effort と再開 | boundary | `src/sessions.almd:57` | Decision 12・13 | None | C-13 |
| N-9 | 設定の読み取りから rename までの排他 | boundary | `src/registry.almd:541` | Decision 12 | None | None |
| N-11 | `direct` → `exchange`：共通のID生成 | boundary | `src/direct.almd:26`、`:225` | None | None | S-3 |
| N-12 | `errand` → `convo`：既出IDの収集 | boundary | `src/errand.almd:23`、`:121` | None | None | S-3 |

前回 N-10（`direct` → `said`）は削除された。`said` は伏せ字関数を引数で受け取り、`direct` を import しない。外部依存の追加はない。

### Findings

#### CRITICAL
- **[C-1] written 応答を一度だけ解析して伏せる条件を満たさず、本文が失われ、errand では認証値が見える（未解消）**
  - Location: `src/direct.almd:196`–`:210`、`:245`–`:266`、`src/said.almd:44`–`:80`、`:141`–`:197`、`src/penned.almd:704`–`:725`、`src/talk.almd:32`–`:45`、`src/errand.almd:55`–`:60`、`:225`–`:234`
  - Evidence: 前回の通常の `read` 引数は構造化オブジェクトのまま保存され、`read(example.txt)` と表示された。この環境では `hew` がないため、そのコマンドによるファイル読取自体は確認していない。一方、参照先のファイル本文がリテラルの `@body:` で始まる正当な回答は、`said.masked_written` が参照を解決・直列化した後、`penned` がその直列化結果を `said.read_reply` で再解析し、存在しない別参照として拒否した。次の応答へ進み、依頼された書き込みは実行されなかった。また `direct` が生の制御本文を先に伏せるので、本文名と参照の同じ文字が異なる JSON 表現の場合に一致が壊れ、模擬応答の本文は表示されず参照文字列が出た。既定の `errand`（writing）でも、ダミー認証値を含む正常応答を与えると、復号後の値が標準出力と標準エラーに表示され、`COMIDE_LOG_DIR/transcript.json` を JSON として読んでも復号できた。`errand` は同じ解析済み伏せ字境界を通らない。加えて、`said.masked_value` は数値等も比較するが `direct.mask_value` はそのまま通す。
  - Unmet condition: 本文参照・終了理由・引数を元の応答から一度だけ解決し、その構造を壊さず、会話と errand の表示・実行・記録・書き出しに解決済み認証値を出さないこと。
  - Fix target: Implementation
  - Recommendation: written の両入口に、元の応答で解決済みの値とそこから作る伏せ字済みの記録を渡す。解決済みの値を制御書式として再解析せず、記録・書き出しでも解決済みの値を参照と見なさない。構造値の伏せ字は既存関数の一つに揃え、書式を壊す生本文の先行置換を、当該 written 応答の公開境界での処理に移す（規則1・3・4）。
- **[C-4] Unicode エスケープと有効な本文マーカーの後ろが、応答完了まで表示されない（未解消）**
  - Location: `src/penned.almd:187`–`:248`、`:276`–`:311`、`:334`–`:354`、`src/said.almd:89`–`:109`、`openspec/changes/add-models-json/specs/model-selection/spec.md:74`–`:77`
  - Evidence: 前回の分割された `>>>BO` は画面に出なくなり、`Alpha line` は一度だけ出た。`Set notation: {a, b}` も再解析エラーなしで一度だけ出た。一方、遅延させた SSE で `\u0041` の後ろのテキストを終端イベント前に送っても、約0.19秒で `ASCII: ` まで表示された後は約1.40秒の完了まで `A then before finish` が出なかった。サロゲートペア全体が揃っても同様で、絵文字を含む残りは約2.0秒の完了時に初めて出た。`int.parse("0x" + hex)` の枝で復号が進まない。さらに `<<<BODY  answer` は確定側が名前の先頭空白を落として受理するが、部分抽出は連結したリテラルで開始行を比較し、本文が終端前に届いても一切表示しなかった。前回の二重表示・波括弧の再解析失敗は解消したが、同じシナリオの逐次表示要件は残る。
  - Unmet condition: 確定側で有効な応答の本文を、部分入力の時点でも同じ規則で読み、未確定の部分だけ保留して完了前から表示すること。
  - Fix target: Implementation
  - Recommendation: 部分抽出の Unicode コード単位を実際に16進で読み、ペアが揃えば直ちに出す。本文の開始・終了名も `said.bodies_in` と同じ切り出し・空白処理を使い、未完のエスケープとマーカー候補だけを保留する（規則1・3・4）。
- **[C-13] 成功した応答が一度もない会話に、選択したモデルが成功済みの組として残る（未解消）**
  - Location: `src/penned.almd:725`–`:747`、`src/agent.almd:237`–`:239`、`:333`–`:336`、`:561`–`:564`、`src/sessions.almd:52`–`:80`
  - Evidence: 旧モデル `Demo/demo` に `medium` で成功し、`Demo/second` に切り替えて `high` を送った場合、未読応答・HTTP 401 後も旧組を保持した。ここは前回から解消。一方、最初の依頼の未読応答、初回から HTTP 401 の二条件では、成功応答がないのに `model: Demo/demo, effort: ""` として保存された。`penned` が成功まで組を更新しないのに、`save_pair` は組の出所がない場合に `opts.model` を補い、保存はユーザー発言の有無だけで決まる。次回読み取りは保存モデルを成功済みの出所として扱う。
  - Unmet condition: 成功した応答を解析したときだけ model と effort の組を確定し、初回の失敗・中断では成功済みの組を作らないこと。
  - Fix target: Implementation
  - Recommendation: 保存時は最後に成功した組だけを使い、組が未確定なら選択値で補わない。依頼や履歴はそのまま保存し、組が未確定の記録は再開時に通常の既定解決へ渡す。成功した従来モデルの実効レベルが空の記録とは区別する（規則1・3）。

#### WARNING
- **[W-1] CI の比較対象が実際の応答・送信値と一致しない（未解消）**
  - Location: `ci/check.sh:1043`–`:1071`、`:1096`–`:1111`、`:1399`–`:1433`、`:1513`–`:1516`、`ci/fake-model.py:21`–`:42`、`:48`–`:67`
  - Evidence: 401 は1回分だけで対話側の2回目は固定500。従来モデルでは `COMIDE_FAKE` の保存値、疎なレベルへの切替は画面だけを比較。solve 切替前後の URL とキーは共通。Responses はチャンク間の待ちや完了前の観測がない。今回の遅延 SSE は既存 CI 外で実行した。
  - Fix target: Implementation
  - Recommendation: 既存ケースの観測を、両経路の実401・送信レベル・切替前後で異なる接続設定・終端イベント前の描画に合わせる（規則3）。
- **[W-3] HTTP 開始の同期エラーで空の一時ファイルが残る（未解消）**
  - Location: `src/direct.almd:515`–`:524`、`:539`–`:543`、`:577`–`:579`
  - Evidence: `create_temp_file` 後に `http.start` が同期エラーを返す分岐では `Call` が返らず、完了・中止の削除処理へ入らない。
  - Fix target: Implementation
  - Recommendation: 同期エラーを返す枝で作成済みの一時ファイルを削除する（規則4）。
- **[W-4] `write` の solve 案内が文言の一致に依存する（未解消）**
  - Location: `src/tools.almd:47`–`:66`、`:85`
  - Evidence: 説明に含める文と非対応時に削る文が同じリテラルで別々にある。現行の非対応時の単体は成功したが、元の説明だけを変更すると除去が働かない。
  - Fix target: Implementation
  - Recommendation: solve が使えるときだけ `write` の説明に案内を足す（規則4）。
- **[W-5] 引用処理と設定ディレクトリの定義が重複する（未解消）**
  - Location: `src/solving.almd:133`、`src/toolkit.almd:73`、`src/registry.almd:418`、`:467`、`src/confined.almd:146`–`:153`
  - Evidence: Bash の引用処理が2か所にあり、設定ファイルの読取先と隔離の保護対象も別々のリテラルから組み立てる。
  - Fix target: Implementation
  - Recommendation: 引用は既存関数に揃え、設定の読み取り先と保護対象は同じディレクトリ定義を参照する（規則4）。

#### SPEC
- **[S-2] 同名の定義モデルと従来モデルを既定に保存すると区別できない（未解消）**
  - Location: `openspec/changes/add-models-json/specs/model-selection/spec.md:201`–`:204`、`:265`–`:270`、`openspec/changes/add-models-json/design.md:197`–`:203`、`src/agent.almd:963`–`:968`、`src/registry.almd:497`–`:519`
  - Evidence: `provider/id` と `provider:id` は同じキーと値になり、読み取りは定義側を選ぶ。従来モデルを Ctrl+S で選んだとき、選択した経路を次の起動で再現できない。今回も方針への回答はない。
  - Fix target: spec
  - Question: 同名衝突時に選んだ経路を保存するか、会話内の切り替えだけにするか。
  - Options: 1. **経路を保存する（推奨）**：衝突時だけ経路情報を保存して選択どおり復元し、pi のキーと専用情報の併存は衝突時に限る。2. **Out of scope**：衝突時は会話内でのみ切り替え、保存しないことを仕様と画面に示し、追加キーは作らず衝突時の永続化だけを後続に残す。
  - Ruling: needs user decision
- **[S-3] 共有ID処理の新しい依存方向が Decision に記録されていない**
  - Location: `src/direct.almd:26`、`:220`–`:229`、`src/exchange.almd:25`–`:47`、`src/errand.almd:23`、`:121`、`src/convo.almd:16`–`:20`、`openspec/changes/add-models-json/design.md:45`–`:64`
  - Evidence: 前回の3実装に分散した採番は `exchange.call_id` に統一された。定義モデルの送信層がこれを参照する新しい方向は Decision 1 の役割表にない。また errand は既出IDを収集するためだけに `convo` を参照する。`convo` は `model` を取り込み、既存の errand 共通データモジュール `exchange` で収集できる情報に会話実装側への依存が付いた。
  - Fix target: Implementation / Documents only
  - Recommendation: 既出IDの収集を既存の `exchange` に置いて `errand` → `convo` を除き、共有採番に必要な `direct` → `exchange` だけを Decision 1 に記録する。経路別採番へ戻すと一致を維持できないこと、依存が一方向増えるコスト、共通の呼出型で一度だけ採番できるようになれば外すという撤回条件を明記する（規則4）。
  - Ruling: decided

#### SUGGESTION
なし。

### Resolved Previous Findings
- C-1：通常のオブジェクト型引数、`said` → `direct` の逆依存、採番規則の分散は部分解消。本文参照の二度読みと errand の伏せ字が残るため、項目全体は未解消。
- C-4：分割した閉じマーカーの早期出力、波括弧入り回答の破損、サロゲートの断片の画面出力は解消。Unicode 復号後の文字と確定側で有効な本文ブロックの逐次表示は未解消。
- C-13：成功済みの会話を別モデルの未読応答・401で上書きしなくなった。初回失敗時は未解消。
- W-1・W-3・W-4・W-5・S-2：未解消。前回解消済みの C-5・C-7・C-18・C-20・C-21 は、今回の判明した差から覆す根拠がなく、結論を引き継いだ。

### Findings Not Counted
- **[X-1] 巡回選択・費用計算・推論の引き継ぎ**（reference: SUGGESTION / reason: Next candidates）
  - Location: `openspec/changes/add-models-json/proposal.md:34`–`:40`、`openspec/changes/add-models-json/tasks.md:145`–`:146`
  - Reason: 対象外・後続候補として記録済み。必要なら別変更で扱う。
- **[X-2] Responses の SSE エラー分類**（reference: WARNING / reason: Out of reverification scope）
  - Location: `src/direct.almd:254`–`:261`、`:549`–`:565`
  - Reason: 前回の参考判定を引き継ぐ。別変更では解析時の理由を伏せて分類へ渡す。
- **[X-3] tools の Responses の途中行と残りの表示の分離**（reference: WARNING / reason: Out of reverification scope）
  - Location: `src/waiting.almd:143`–`:154`、`src/turn.almd:239`–`:245`
  - Reason: 前回の参考判定を引き継ぐ。別変更では実際に表示した位置から残りを描画する。
- **[X-4] 隔離でモデル定義を直接検査する CI ケースがない**（reference: WARNING / reason: Out of reverification scope）
  - Location: `ci/check.sh:1667`–`:1688`、`src/confined.almd:221`–`:228`
  - Reason: 前回の参考判定を引き継ぐ。別途、無害な設定ファイルの読み取り拒否を実測する。
- **[X-6] スナップショット送信と通常送信の API 振り分けが重複する**（reference: WARNING / reason: Out of reverification scope）
  - Location: `src/model.almd:173`–`:210`
  - Reason: 前回の参考判定を引き継ぐ。別変更では内部の共通入口に読み取り済みの定義を渡す。

前回 X-5 の `direct` → `said` は削除済み。この一覧から除外した。

### Unverified Items
- **[U-1] `almide test` 全体**
  - Reason: `src/mcp.almd:230`–`:235` の1件が Python を起動する。このセッションでは実行が許可されない。非Python197件は今回成功。`test -e openspec/changes/add-models-json/suite-run.log` は終了コード1。
  - Needs: Python を実行可能な環境で全体を実行し、対象ツリーの指紋付き `suite-run.log` を用意する。
- **[U-2] `ci/check.sh` 全体**
  - Reason: `ci/check.sh:37` が U-1 を呼び、`:47` 以降には Python の直接起動もある。`bash -n ci/check.sh` は成功したが、CI 実行の代わりにはならない。
  - Needs: 実行可能な環境で CI 全体を実行し、対象ツリーの指紋付き `suite-run.log` を用意する。
- **[U-3] `--confined` の設定ファイル読取拒否**
  - Reason: `command -v nautra` と `printenv NAUTRA` はともに終了コード1。`src/confined.almd:221` の拒否リストの単体は成功したが、実際の隔離下では確認できない。
  - Needs: nautra が使える環境で、無害な設定ファイルの読み取り拒否を確認する。

今回の検証前後のツリー指紋：`a7e73625aaea1a866d4784c82f94edee944e0f6083c6b6f173203822683a75e6`。過去の実行記録を現ツリーのスイート結果としては採用していない。

### Intent Comparison
no intent.md。`proposal.md` の Why / What Changes を基準にした。今回確認した公開値の伏せ字、定義した Responses モデルの表示、会話再開時のモデル・レベルは提案と仕様に対応する。共有ID処理はこれらを支えるが、新たな依存方向の設計判断が欠けている。新たな対象外の機能は確認しなかった。

### Comparison with verify1
指定されなかったため省略。

### Failure Patterns
元の応答を組み直すときに既存の型・制約を保たない | review, apply | 本文参照を解決した値は制御書式として読み直さず、画面・実行・記録・書き出しを同じ解決結果から検査する。 | C-1
応答のストリームと表示用の答えを混同する | review, apply | 遅延した応答で通常のエスケープが解決した直後と終端イベントの直前を観測し、確定本文と照合する。 | C-4
保存値が実効値と一致しない | review, apply | 既存の成功済み組がある場合だけでなく、初回失敗で組が未確定の場合にも保存と再開を照合する。 | C-13

### Next Steps
- FAIL：下記の C-1・C-4・C-13、S-3 を apply で直し、このレポートを指定して再検証する。
- BLOCKED：S-2 の回答を修正指示の後に追記する。
- UNVERIFIED：実行可能な環境で検査を行い、対象ツリーの指紋を1行目に持つ `suite-run.log` を置いて再検証する。

### Fix Instructions
~~~text
/skill:openspec-apply-change add-models-json
深い検証の指摘のうち以下だけを修正する。一覧にない修正・リファクタリング・テスト追加は行わない。intent.md は変更しない。

## Decisions
- [S-3] `src/direct.almd:26`、`src/errand.almd:23`、`openspec/changes/add-models-json/design.md:45`: 共有IDの依存方向が未記録で、errand は会話実装側へ依存する必要がない。既出ID収集を既存の `exchange` に置いて `errand` → `convo` を除き、必要な `direct` → `exchange` の理由、依存コスト、撤回条件を Decision 1 に記録する（規則4）。

## Fix implementation
- [C-1] `src/direct.almd:245`、`src/said.almd:64`、`src/penned.almd:708`、`src/errand.almd:225`: written の会話と errand は元の応答で参照・終了理由・引数を一度だけ解決し、解決済みの型を保持して伏せ字を適用する。表示・実行・記録・書き出しは解決済みの値を使い、伏せ字を入れた生制御本文や、参照がない形式へ直列化した値を再解析しない（規則1・3・4）。
- [C-4] `src/penned.almd:202`、`:276`: 部分抽出で Unicode を16進復号し、サロゲートペアが揃った時点で表示する。本文マーカーも確定側と同じ切り出し・空白規則を使い、未完のエスケープとマーカー候補だけを保留する（規則1・3・4）。
- [C-13] `src/agent.almd:237`、`src/sessions.almd:57`、`:74`: 成功応答が一度もない会話では選択モデルで記録の組を補わない。依頼と履歴は保持し、未確定の組を再開時の通常の既定解決へ渡す。成功済みの空レベルの組は維持する（規則1・3）。

## Items needing a user decision
- [S-2] 衝突時は、1. 経路情報を衝突時のみ保存して選択どおり復元する（推奨）、2. Out of scope: 会話内でだけ切り替え、保存しないことを仕様と画面に示す、のどちらにするか。
- 回答がこの後にあれば従い、回答のない項目は修正しない。

## Not Fixing
- W-1、W-3、W-4、W-5、X-1〜X-4、X-6

## When done
- `openspec validate add-models-json --strict`、`almide check`、`almide test`、`ci/check.sh` を実行できる環境で実施し、項目ごとに変更ファイルと結果を報告する。
- git 操作、`openspec archive`、`openspec sync` は実行しない。
~~~