## Deep Verification Report: add-models-json

- Verification target: `269fef6fb7ce52d9a455eb339e35642164980080a47e37e24bd02a5c459384c1`..`269fef6fb7ce52d9a455eb339e35642164980080a47e37e24bd02a5c459384c1`（未コミット変更: あり。既定ブランチ `origin/main`、差分数25ファイル、未追跡の実装3ファイル）
- Test command: `almide check`、`almide test`、`ci/check.sh`（`openspec/config.yaml:7`）
- strict validation: `openspec validate add-models-json --strict`（成功、終了コード0）
- Convention registry: None（規約チェック対象外）
- verify1 report: None
- Mode: reverification（previous report: `openspec/changes/add-models-json/d-verify7.md`）

### Verdict
FAIL + BLOCKED + UNVERIFIED

アーカイブ不可。前回の CRITICAL 4件のうち C-5 は解消、C-1・C-4・C-13 は未解消（C-1 と C-4 には今回の修正で生じた回帰を含む）。S-2 の方針は未決。strict、型検査、実行可能な単体197件は成功した。全体スイート、CI 全体、隔離環境の実測は未検証。

### Totals
| Viewpoint | Result |
|---|---|
| strict validation | 成功1 / 失敗0。`Change 'add-models-json' is valid` |
| test | 非Python 単体 成功197 / 失敗0（49ファイルを個別実行、うち `src/mcp.almd` のPython起動1件を除く4件は `--run` で実行、計53回すべて終了コード0、1回の `--json` 実行で `src/ui.almd` のみ終了コード1となったが非JSON通常実行で6件成功を確認）。`almide check` は62ファイル・エラー0。`bash -n ci/check.sh` と `git diff HEAD --check` は成功 |
| convention check | スキップ：レジストリなし |
| unverified | 3件（U-1〜U-3） |
| requirements | 全19件。前回指摘と交差する認証、API、容量、再開、既定保存を再判定 |
| scenarios | 全46件。対象経路の実測3組と全単体を照合。全件の再集計はしない |
| out-of-spec changes | 今回の独立計上は挙動変更0 / 非挙動0。今回の修正による書式・表示・記録の回帰は C-1、C-4、C-13 に統合 |
| seams | 前回の10群（Decision あり9 / なし1）を引き継ぎ。追加計上0、対価未実現の追加計上0 |
| duplication | 前回の W-5 を再確認。ID 採番は3実装に分散したが C-1 に統合 |
| tasks | 36 / 36 チェック済み。10.1 の全体実行は U-1・U-2、10.2 は成功、10.3 は `apply-summary.md:219`、`:238` の実測記録を確認。今回は実接続先へ送信していない |

計上: CRITICAL 3（内 `needs user decision` なし）、WARNING 4、SPEC 1（needs user decision）、SUGGESTION 0。C-5 は完全解消。前回と同一 HEAD 上の未コミット状態で、前回ツリーの完全な差分は取れないため、前回報告の位置・記述を候補として再判定し、その他の結論は引き継いだ。既存テストの弱体化は `git diff HEAD` で確認しなかった（`src/said.almd:222` の既存ケースは維持、新規抑制なし）。

### Seams
| # | Seam | Kind | Location | Matching Decision | Related convention ID | Finding |
|---|---|---|---|---|---|---|
| N-1 | モデル定義と設定の読み取り・解決 | boundary | `src/registry.almd:418` | Decision 1・2・3・5・12 | None | S-2 |
| N-2 | 定義モデルの認証・HTTP/SSE | boundary | `src/direct.almd:527` | Decision 1・6・7・8 | None | C-1、W-3 |
| N-3 | Responses の入出力変換 | boundary | `src/wire_responses.almd:102` | Decision 1・4 | None | C-4 |
| N-4 | モデルの振り分けと errand の入口 | extension point | `src/model.almd:173` | Decision 1・5 | None | X-6 |
| N-5 | golemide への認証引き渡し | boundary | `src/solving.almd:155` | Decision 8・9 | None | None |
| N-6 | solve の可否・案内・実行 | boundary | `src/agent.almd:445` | Decision 10 | None | W-4 |
| N-7 | `/model`・`/thinking` の picker | boundary | `src/editor.almd:343` | Decision 11 | None | None |
| N-8 | 会話記録の effort と再開 | boundary | `src/sessions.almd:57` | Decision 12・13 | None | C-13 |
| N-9 | 設定の読み取りから rename までの排他 | boundary | `src/registry.almd:541` | Decision 12 | None | None |
| N-10 | 送信層から written の本文書式への依存 | boundary | `src/direct.almd:27`、`:244` | None | None | X-5（実害は C-1） |

### Findings

#### CRITICAL
- **[C-1] 書式解決を先にしたことで、通常のツール呼び出しと回答本文の表示・記録が壊れる（悪化）**
  - Location: `src/said.almd:16`、`:45`–`:64`、`:115`–`:126`、`:161`–`:174`、`src/penned.almd:685`–`:710`、`src/errand.almd:227`–`:250`、`src/direct.almd:168`–`:244`、`:534`–`:540`、`src/turn.almd:176`–`:182`
  - Evidence: `said.masked_written` が `read_reply` の結果を組み直す際、`o.args` を `value.string(o.args)` としているため、通常の `{"tool":"read","args":{"path":"example.txt"}}` が記録では `"args":"{\"path\":\"example.txt\"}"` という JSON 文字列に変わる。ローカルビルドで `cf:glm-5.3` にその応答を与えたところ、ユーザーには `read(.)` と表示され、記録のツール呼び出しは `read "{\"path\":\"example.txt\"}"`、実行結果は `No such file or directory (os error 2)` になった。`masked_written` は `direct.mask_value` に依存するため `said` → `direct` の逆方向依存が加わり、`direct.safe_partial` は `show` と `finish` で別々の境界を使う。数値の認証値や errand の `as_kept` 記録経路も残る。前回の「元の書式で参照と完全性を解決する」趣旨は `read_reply` の段階では達したが、組み直しで元の `args` 型を失い、表示・実行・記録が不一致になった。
  - Unmet condition: 元の書式で本文参照・完全性・ツール引数を解決し、公開される値を伏せたうえで、表示・実行・記録が同じ引数と答えを持つこと。
  - Fix target: Implementation
  - Recommendation: 書式を知る `said` で元の参照と完全性を解決した後、`args` は元の値の型を保って伏せ字だけを適用し（文字列化しない）、`direct` と `said` の双方向依存を解く。途中表示にも同じ伏せ字境界を使い、会話と errand の ID 採番を共有する（規則1・3・4）。
- **[C-4] 途中表示のエスケープ・本文境界・表示済み本文の扱いが確定側と食い違い、回答が二重表示または読み取り失敗になる（未解消・悪化）**
  - Location: `src/penned.almd:189`–`:239`、`:244`–`:280`、`:283`–`:292`、`:309`–`:343`、`:568`–`:573`、`:685`–`:710`、`src/said.almd:146`–`:174`
  - Evidence: ローカルビルドの Responses モックで3件を実測した。(1) 完全な `>>>BODY answer` 行の前半 `>>>BO` を先に見たポーリングでは `Alpha line` と `>>>BO` を描画し、確定後は `said.bodies_in` が行を本文境界として扱うため `Alpha line` が再度表示された。(2) `\uD83D` と `\uDE00` に分かれたサロゲートペアは途中で `An emoji: uD83D` → `An emoji: uD83DuDE00` と描画され、確定側は `An emoji: 😀` を出すため二重表示になった。(3) `{"analysis":"Set notation: {a, b}",...}` では、表示済みの `Set notation: {a, b}` を `src/penned.almd:688` で確定 JSON の先頭に連結し直すため `the reply is not valid JSON: json: unquoted key at pos 1` となり、`nothing was run in this request` で応答を失った。`analysis_value` のサロゲートペア未結合、未確定マーカー候補の早期出力、再解析時の表示済み本文混入が原因。`ci/check.sh:1043`–`:1071` と `ci/fake-model.py:48`–`:67` は完了前に描画を観測しないためこれらを検出しない。
  - Unmet condition: 途中表示は確定本文の接頭辞であり、正当な JSON エスケープ、本文ブロック、波括弧を含む通常の回答でも変質・二重表示・再解析失敗を起こさないこと。
  - Fix target: Implementation
  - Recommendation: 部分抽出に確定側と共通のエスケープ（サロゲートペアを含む）と本文境界の規則を使い、未完エスケープと未確定のマーカー候補だけを保留する。確定解析には表示済み文字列を連結せず元の応答を使い、未出力の残りだけを表示する（規則1・3・4）。
- **[C-13] 成功応答を解析できない場合に、最後に成功したモデルとの組が上書きされる（未解消）**
  - Location: `src/penned.almd:670`–`:710`、`:865`–`:866`、`src/agent.almd:235`–`:239`、`:563`–`:564`、`src/sessions.almd:63`–`:80`
  - Evidence: 前回の「空レベルでも組を保持し、新モデルの成功応答まで更新しない」は、`said.read_reply` が成功する通常経路では実測で確認できた（401 では旧 `local:stand-in` が維持）。しかし `src/penned.almd:706` は `waiting.call_model` が `ok(h)` を返した時点で `effort_model = opts.model` に更新する。別モデルへ切り替えた後に、HTTP は成功したが制御 JSON を読めない応答（`Not a written control object`）が来ると、`nothing was run in this request: a reply of the model could not be read` となるにもかかわらず、記録は `local:stand-in, ""` から `Demo/demo, "off"` へ書き換わった。会話内容も新しいユーザー依頼と未読応答を含むため、再開時に成功していないモデルの会話として復元される。加えて、一度も成功がない新規セッションで最初の依頼が失敗・中断してもユーザー消息が残るため、選択したモデルが保存されうる。
  - Unmet condition: 応答が読めて会話が成立したときだけ、モデルと実効レベルの組を更新すること。
  - Fix target: Implementation
  - Recommendation: `effort_model` と `effort` の更新を応答の解析成功まで遅らせ、未読・中断・失敗では前回成功した組を維持する。成功が一度もない会話の保存方針は保存条件側で扱う（規則1・3）。

#### WARNING
- **[W-1] CI の比較対象が実際の応答・送信値と一致しない（未解消）**
  - Location: `ci/check.sh:1043`–`:1071`、`:1096`–`:1111`、`:1399`–`:1428`、`:1513`–`:1516`、`ci/fake-model.py:21`–`:42`、`:48`–`:67`
  - Evidence: 401 が1回分しかなく対話側の2回目は500。従来モデルは `COMIDE_FAKE` の保存値、疎なレベルへの切替は画面だけを比較する。solve 切替の前後で URL とキーが共通。Responses は間隔を設けずにチャンクを返し、完了前の描画を検証しない。
  - Fix target: Implementation
  - Recommendation: 既存ケースの観測を、両経路の実401、送信されたレベル、異なる切替前後の接続設定、完了前の描画に合わせる（規則3）。
- **[W-3] HTTP 開始の同期エラーで空の一時ファイルが残る（未解消）**
  - Location: `src/direct.almd:518`–`:525`、`:543`–`:546`、`:583`–`:587`
  - Evidence: `create_temp_file` 後に `http.start` が同期エラーを返すと `Call` が作られず、後始末を行う中止・完了処理に到達しない。
  - Fix target: Implementation
  - Recommendation: 同期エラーを返す枝で作成済みの一時ファイルを削除する（規則4）。
- **[W-4] `write` の solve 案内が文言の一致に依存する（未解消）**
  - Location: `src/tools.almd:47`–`:57`、`:85`
  - Evidence: 説明に含める側と非対応時に削る側で同じ文を持つ。現行単体は成功したが、説明の片方だけを変更すると非対応モデルにも案内が残る。
  - Fix target: Implementation
  - Recommendation: solve が使えるときだけ `write` の説明に案内を足す（規則4）。
- **[W-5] 引用処理と設定ディレクトリの定義が重複する（未解消）**
  - Location: `src/solving.almd:133`、`src/toolkit.almd:73`、`src/registry.almd:418`、`:467`、`src/confined.almd:146`–`:153`
  - Evidence: 同じ引用処理が2か所にあり、設定ファイルの読取先と隔離側の保護対象も別々の文字列から組み立てる。
  - Fix target: Implementation
  - Recommendation: 引用は既存の関数に揃え、設定の読み取り先と保護対象は同じディレクトリ定義を参照する（規則4）。

#### SPEC
- **[S-2] 同名の定義モデルと従来モデルを既定に保存すると区別できない（未解消）**
  - Location: `openspec/changes/add-models-json/specs/model-selection/spec.md:201`–`:204`、`:265`–`:270`、`openspec/changes/add-models-json/design.md:197`–`:203`、`src/agent.almd:963`–`:968`、`src/registry.almd:497`–`:519`
  - Evidence: どちらの経路でも保存するキーと値が同じで、読取時は定義側を優先する。従来側を Ctrl+S で選んだ際に、その選択どおり次の起動で復元するという期待を満たせない。今回も方針の回答は与えられていない。
  - Fix target: spec
  - Question: 同名が衝突したとき、選んだ経路を保存するか、会話内の切り替えだけにするか。
  - Options: 1. **経路を保存する（推奨）**: 衝突時のみ専用の識別情報を保存して選択どおりに復元し、pi のキーと専用情報の併存は衝突時だけにする。2. **Out of scope**: 衝突時は会話内の切替だけ行い、保存しないことを仕様と画面に示し、追加キーの重複は作らず衝突時の永続化だけを後続に残す。
  - Ruling: needs user decision

#### SUGGESTION
なし。

### Resolved Previous Findings
- **[C-5] 解消**: `src/turn.almd:76`–`:82`、`:144`–`:165`、`src/penned.almd:637`–`:655`、`src/handover.almd:62`–`:65` により、窓ありで `has_history` が偽なら圧縮しない。`/clear` 相当で `last_in=150000` と未応答の依頼4件だけが残る記録を用意し、`COMIDE_COMPACT_TOKENS=50` で両ループを実測したところ、いずれも要約モデルを呼ばずに通常の応答を返した。窓なしの従来件数判定も維持。前回すでに解消した C-7・C-18・C-20・C-21 の結論を引き継いだ。
- C-1・C-4・C-13 は部分修正を確認したが未解消（C-1・C-4 は新たな回帰を実測）。W-1・W-3・W-4・W-5・S-2 は未解消。

### Findings Not Counted
- **[X-1] 巡回選択・費用計算・推論の引き継ぎ**（reference: SUGGESTION / reason: Next candidates）
  - Location: `openspec/changes/add-models-json/proposal.md:34`–`:40`、`openspec/changes/add-models-json/tasks.md:145`–`:146`
  - Reason: 対象外と後続候補に明記済み。必要なら別変更で扱う。
- **[X-2] Responses の SSE エラー分類**（reference: WARNING / reason: Out of reverification scope）
  - Location: `src/direct.almd:283`–`:286`、`:578`–`:591`
  - Reason: 前回の参考判定を引き継ぐ。別途扱うなら解析時の理由を伏せて分類へ渡す。
- **[X-3] tools の Responses の途中行と残りの表示の分離**（reference: WARNING / reason: Out of reverification scope）
  - Location: `src/waiting.almd:43`–`:48`、`:143`–`:154`、`src/turn.almd:239`–`:245`
  - Reason: 前回の参考判定を引き継ぐ。別途扱うなら実際の表示位置から残りを描く。
- **[X-4] 隔離でモデル定義を直接検査する CI ケースがない**（reference: WARNING / reason: Out of reverification scope）
  - Location: `ci/check.sh:1667`–`:1688`、`src/confined.almd:221`–`:228`
  - Reason: 前回の参考判定を引き継ぐ。別途扱うなら無害な設定ファイルの読取拒否を実測する。
- **[X-5] 送信層が written の制御書式へ依存する**（reference: SPEC / reason: Out of reverification scope）
  - Location: `src/direct.almd:27`、`:244`–`:258`
  - Reason: 依存方向は前回からあり独立計上しない。C-1 を直す際、規則4により書式を知る側で解釈する。
- **[X-6] スナップショット送信と通常送信の API 振り分けが重複する**（reference: WARNING / reason: Out of reverification scope）
  - Location: `src/model.almd:173`–`:210`
  - Reason: 前回からの2入口の重複。別途扱うなら内部の共通入口に読み取り済み定義を渡す。

### Unverified Items
- **[U-1] `almide test` 全体**
  - Reason: `src/mcp.almd:230`–`:235` の1件が Python を起動する。このセッションでは Python を実行できないため全体コマンドは未実行。非Python 197件は成功。`suite-run.log` はない。
  - Needs: Python を実行できる環境で全体を実行し、対象ツリーの指紋と結果を `suite-run.log` に記録する。
- **[U-2] `ci/check.sh` 全体**
  - Reason: `ci/check.sh:37` が U-1 を呼び、`:47` 以降にも Python を直接起動する処理があるため未実行。`bash -n ci/check.sh` は成功。指紋付きログはない。
  - Needs: 実行できる環境で CI 全体を実行し、対象ツリーの指紋と結果を `suite-run.log` に記録する。
- **[U-3] `--confined` の設定ファイル読取拒否**
  - Reason: `command -v nautra` と `printenv NAUTRA` はともに終了コード1。拒否リストの単体は成功したが、隔離環境での実測はしていない。
  - Needs: nautra が使える環境で、無害な設定ファイルの読取拒否を確認する。

### Intent Comparison
no intent.md。`proposal.md` の Why / What Changes を基準とした。今回の変更候補の送信・応答、容量、永続化はいずれも提案に対応する。対象外を新たに実装した変更は確認しなかった。

### Comparison with verify1
引数指定がないため省略した。

### Failure Patterns
元の応答を組み直すときに既存の型・制約を保たない | review, apply | 伏せ字や引用の後に必ず既存の型と表示・実行・記録の一致を検査する。 | C-1
応答のストリームと表示用の答えを混同する | review, apply | 空・未完の入力での停止だけでなく、正当なエスケープと本文ブロックで途中表示が確定本文の接頭辞になることを確認する。 | C-4
保存値が実効値と一致しない | review, apply | 実効レベルが空の成功と新モデルの失敗・中断も含め、成功応答までモデルとレベルの組を維持する。 | C-13

### Next Steps
- FAIL: 下記3件を apply で修正し、このレポートを指定して再検証する。
- BLOCKED: S-2 の回答を修正指示の後に追記する。
- UNVERIFIED: 実行できる環境で検査し、対象ツリーの指紋付き `suite-run.log` を置いて再検証する。

### Fix Instructions
~~~text
/skill:openspec-apply-change add-models-json
深い検証の指摘のうち以下だけを修正する。一覧にない修正・リファクタリング・テスト追加は行わない。intent.md は変更しない。

## Fix implementation
- [C-1] `src/said.almd:45`、`:59`、`src/penned.almd:685`: 元の書式で本文参照と完全性を解決した後、`args` を元の値の型のまま伏せ、表示・実行・記録が同じ引数を持つようにする。`said` → `direct` の逆方向依存を解き、途中表示にも同じ伏せ字境界を使い、会話と errand で ID の採番を共有する（規則1・3・4）。
- [C-4] `src/penned.almd:189`、`:266`、`:688`: 部分抽出のエスケープ（サロゲートペアを含む）と本文境界を確定側と揃え、未完エスケープと未確定のマーカー候補だけを保留する。確定解析には元の応答を使い、表示済み本文を連結しない（規則1・3・4）。
- [C-13] `src/penned.almd:706`: 応答が読めて会話が成立したときだけモデルと実効レベルの組を更新し、未読・中断・失敗では前回成功した組を維持する（規則1・3）。

## Items needing a user decision
- [S-2] 衝突時は、1. 専用の経路情報を保存して選択どおり復元する（推奨）、2. Out of scope: 会話内の切替のみを行い、保存しないことを仕様と画面に示す、のどちらにするか。
- 回答がこの後にあれば従い、回答のない項目は修正しない。

## Not Fixing
- W-1、W-3、W-4、W-5、X-1〜X-6

## When done
- `openspec validate add-models-json --strict`、`almide check`、`almide test`、`ci/check.sh` を実行できる環境で実施し、項目ごとに変更ファイルと結果を報告する。
- git 操作、`openspec archive`、`openspec sync` は実行しない。
~~~
