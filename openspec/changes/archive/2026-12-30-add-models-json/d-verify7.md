## Deep Verification Report: add-models-json

- Verification target: `269fef6fb7ce52d9a455eb339e35642164980080a47e37e24bd02a5c459384c1`..`269fef6fb7ce52d9a455eb339e35642164980080a47e37e24bd02a5c459384c1`（未コミット変更: あり。既定ブランチ `origin/main`。追跡差分25ファイル、未追跡の実装3ファイル）
- Test command: `almide check`、`almide test`、`ci/check.sh`（`openspec/config.yaml:7`）
- strict validation: `openspec validate add-models-json --strict`（成功、終了コード0）
- Convention registry: None（変更の比較は対象外）
- verify1 report: None
- Mode: reverification（previous report: `openspec/changes/add-models-json/d-verify6.md`）

### Verdict
FAIL + BLOCKED + UNVERIFIED

アーカイブ不可。前回の CRITICAL 4件はいずれも部分修正を確認したが、解消には至っていない。S-2 の方針は未決。strict、型検査、実行可能な単体テスト197件は成功した。全体スイートと隔離環境での読取拒否は未検証。

### Totals
| Viewpoint | Result |
|---|---|
| strict validation | 成功1 / 失敗0。`Change 'add-models-json' is valid` |
| test | 単体 成功197 / 失敗0（`almide test --ci --locked` を49ファイルと `src/mcp.almd` の非Python 4件に分けて実行、計53回すべて終了コード0）。`almide check --locked` は62ファイル・エラー0。`bash -n ci/check.sh` と `git diff <base> --check` は成功 |
| convention check | スキップ：レジストリなし |
| unverified | 3件（U-1〜U-3） |
| requirements | 全19件。前回指摘と現行変更候補に交差する認証、API、容量、再開、既定保存を再判定。全件の適合数は再集計せず |
| scenarios | 全46件。対象経路の挙動と検査を照合。全件の適合数・検査実効数は再集計せず |
| out-of-spec changes | 独立計上は挙動変更0 / 非挙動0。書式・容量・記録の回帰は C-1、C-4、C-5、C-13 に統合 |
| seams | 前回の9群（Decision あり9 / なし0）と参考1群（なし1）を引き継ぎ。追加計上0、対価未実現の追加計上0 |
| duplication | 前回の指摘3箇所を再確認（W-4、W-5）。照合済み ID 採番の重複は C-1 に統合、送信分岐は X-6 を引き継ぎ |
| tasks | 36 / 36 チェック済み。10.1 の全体実行は U-1・U-2、10.2 は成功。10.3 は `apply-summary.md:219`、`:238` の実測記録を確認。今回は実接続先へ送信していない |

計上: CRITICAL 4、WARNING 4、SPEC 1（needs user decision）、SUGGESTION 0。前回も同一 HEAD 上の未コミット状態で、前回ツリーの完全な差分は取れない。前回報告の位置・記述と現行の変更箇所を候補に再判定し、その他の結論は引き継いだ。ベースと照合した既存テストの ID・しきい値・思考レベルの期待値は維持され、検査を弱めた差分は確認しなかった。成功した単体は主に個別の変換や往復を検証しており、今回の失敗分岐と対話の観測を代替しない。

### Seams
| # | Seam | Kind | Location | Matching Decision | Related convention ID | Finding |
|---|---|---|---|---|---|---|
| N-1 | モデル定義と設定の読み取り・解決 | boundary | `src/registry.almd:418` | Decision 1・2・3・5・12 | None | S-2 |
| N-2 | 定義モデルの認証・HTTP/SSE | boundary | `src/direct.almd:527` | Decision 1・6・7・8 | None | C-1、C-5、W-3 |
| N-3 | Responses の入出力変換 | boundary | `src/wire_responses.almd:102` | Decision 1・4 | None | C-4 |
| N-4 | モデルの振り分けと errand の入口 | extension point | `src/model.almd:173` | Decision 1・5 | None | C-5、X-6 |
| N-5 | golemide への認証引き渡し | boundary | `src/solving.almd:155` | Decision 8・9 | None | None |
| N-6 | solve の可否・案内・実行 | boundary | `src/agent.almd:445` | Decision 10 | None | W-4 |
| N-7 | `/model`・`/thinking` の picker | boundary | `src/editor.almd:343` | Decision 11 | None | None |
| N-8 | 会話記録の effort と再開 | boundary | `src/sessions.almd:57` | Decision 12・13 | None | C-13 |
| N-9 | 設定の読み取りから rename までの排他 | boundary | `src/registry.almd:541` | Decision 12 | None | None |
| N-10 | HTTP 送信層から written の本文書式への依存 | boundary | `src/direct.almd:27`、`:244` | None | None | X-5（実害は C-1） |

新規の外部依存は確認されなかった。

### Findings

#### CRITICAL
- **[C-1] 書式を解釈する前の伏せ字と、未伏せ字の記録経路が残る（未解消）**
  - Location: `src/direct.almd:207`–`:269`、`:288`、`:559`–`:564`、`src/said.almd:51`–`:87`、`:135`–`:149`、`src/penned.almd:294`、`:667`–`:669`、`src/errand.almd:121`–`:144`
  - Evidence: `length` が本文分解に渡され、前回の未完本文に閉じ行を補う経路は塞がった。通常の本文名と参照先には同じ伏せ字を適用するようになり、errand の採番も履歴と応答内を見て結果に同じ ID を使う。一方、`mask_value` は JSON のキーや文字列以外の値をそのまま残し、written と tools の応答に残った値は記録される。また、伏せ字が制御用の参照接頭辞や参照対象の一意性を変え得る。途中描画は `text_so_far` の文字列伏せ字を通した後で本文参照を解釈するため、確定経路と順序が異なる。`src/direct.almd:672` の単体検査は平文のみを対象にする。
  - Unmet condition: 本文参照・完全性・ツール対応は元の書式で解決し、表示・ログ・記録に出る値に解決済みの認証情報を残さないこと。
  - Fix target: Implementation
  - Recommendation: 書式を知る呼び出し側で元の参照と終了理由を確定し、表示・記録に渡す値を、公開される自由形式のキーも含めて伏せる。表示途中にも同じ境界を使い、採番規則は会話と errand で共有する（規則1・3・4）。
- **[C-4] 描画の停止は解消したが、途中に出した本文を確定時に再表示する（未解消）**
  - Location: `src/penned.almd:186`–`:268`、`:294`–`:317`、`:544`–`:549`、`src/said.almd:91`–`:99`、`:135`–`:149`
  - Evidence: `top_analysis` は値が空・未到着でも毎回位置を進める。トップレベルの探索も文字列内の一致を除く。残る不一致は `analysis_value` が JSON の Unicode エスケープを復号せず、確定側は `json.parse` で正しく復号すること。正当なエスケープを含む応答で誤った文字列が先に描画され、確定本文が既出文字列を接頭辞に持たないと `answer` が全文を出す。また `partial_body` は改行で終了済みの行でも閉じマーカーの接頭辞なら捨てる一方、`said.bodies_in` は閉じマーカーとの完全一致だけで閉じる。実際の API と確認前の既出範囲を保持する修正は維持されている。
  - Unmet condition: 途中表示の文字列は確定本文の接頭辞であり、通常の JSON エスケープや本文ブロックを含んでも変質・二重表示しないこと。
  - Fix target: Implementation
  - Recommendation: 部分抽出に確定側と共通のエスケープ・本文境界の規則を使い、未完のエスケープとまだ確定していないマーカー候補だけを保留する（規則1・3・4）。
- **[C-5] 定義の共有はできたが、窓あり・履歴なしを従来の件数判定に落とす（未解消）**
  - Location: `src/handover.almd:62`–`:65`、`:115`–`:119`、`src/turn.almd:76`–`:81`、`:143`–`:173`、`src/penned.almd:620`–`:645`、`src/waiting.almd:160`–`:162`、`src/agent.almd:635`–`:639`
  - Evidence: 初回依頼と補足だけで入力推定による圧縮を始める前回例は解消した。両ループとも定義の読み取り結果を容量・レベル・要約・通常送信に共有し、別の要約モデル指定と圧縮後の容量拒否も維持する。ただし窓ありでも `has_history` が偽なら、`needs_note` は窓なし用の `last_in > too_long && 件数 > 4` に落ちる。`/clear` は過去のメッセージを消しても `last_in` を残す。クリア直前の値がしきい値超過で、その後 tools ループに応答を得ていない依頼・補足が4件以上残ると、圧縮対象のモデル応答がなくても要約に進む。
  - Unmet condition: 窓ありの圧縮では、消去済みの会話の計測値や、まだ応答されていない依頼・補足の件数を過去の対話履歴の代わりに使わないこと。
  - Fix target: Implementation
  - Recommendation: `contextWindow` の有無と圧縮対象の有無を別々に判定し、窓ありで対象がなければ圧縮しない。窓なしだけに従来の件数判定を残す（規則2・3）。
- **[C-13] 別モデルへの初回送信が失敗・中断すると、最後に成功した組が失われる（未解消）**
  - Location: `src/agent.almd:237`–`:239`、`:460`、`:563`–`:564`、`:619`–`:622`、`:903`–`:909`、`src/sessions.almd:57`–`:67`、`src/turn.almd:166`–`:179`、`src/penned.almd:645`–`:666`
  - Evidence: `/resume` で別モデルを選ぶだけなら、読み込んだ旧モデルとレベルを `save_pair` が保存する。一方、次のターンでは `setup_now` が記録元のモデルを `Setup` に転記し、`one_turn` が新モデルの応答を待つ前に組を空にする。初回呼び出しが失敗・中断しても保存側まで戻り、新モデルと空レベルで同じ記録を更新する。加えて両ループとも、実効レベルが空の従来モデルでは成功時にもモデル名を空にするため、その直後の送信を伴わない `/model` でも元のモデルを保存できない。
  - Unmet condition: 実効レベルが空でもモデルとの組を保持し、新しいモデルで成功応答を得るまでその組を更新しないこと。
  - Fix target: Implementation
  - Recommendation: 選択値は `Options` に留め、セッションの組は成功応答を受けたときだけモデルとレベルを同時に記録する。空レベルでもモデル名を保持し、保存時はその組を使う（規則1・3）。

#### WARNING
- **[W-1] CI の比較対象が実際の応答・送信値と一致しない（未解消）**
  - Location: `ci/check.sh:1043`–`:1071`、`:1096`–`:1111`、`:1399`–`:1428`、`:1513`–`:1516`、`ci/fake-model.py:21`–`:42`、`:48`–`:67`
  - Evidence: 401 が1回分しかなく、対話側の2回目は500。従来モデルは `COMIDE_FAKE` の保存値、疎なレベルへの切り替えは画面だけを比較する。solve 切替の前後で URL とキーが共通。Responses は間隔を設けずにチャンクを返し、終了前に表示されたかを検証していない。
  - Fix target: Implementation
  - Recommendation: 既存ケースの観測を、両経路の実401、送信されたレベル、異なる切替前後の接続設定、完了前の描画に合わせる（規則3）。
- **[W-3] HTTP 開始の同期エラーで空の一時ファイルが残る（未解消）**
  - Location: `src/direct.almd:542`–`:549`、`:566`–`:568`、`:604`–`:606`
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
今回、新たに完全解消した前回計上項目はない。C-1 の本文終了条件と errand の ID、C-4 の停止、C-5 の初回補足と定義の再読、C-13 の未送信 `/resume` は部分解消として各項目に記録した。前回すでに解消した C-7・C-18・C-20・C-21 は結論を引き継いだ。窓なしの件数・しきい値式と累積 ID も現行コードで確認した。

### Findings Not Counted
- **[X-1] 巡回選択・費用計算・推論の引き継ぎ**（reference: SUGGESTION / reason: Next candidates）
  - Location: `openspec/changes/add-models-json/proposal.md:34`–`:40`、`openspec/changes/add-models-json/tasks.md:145`–`:146`
  - Reason: 対象外と後続候補に明記済み。必要なら別変更で扱う。
- **[X-2] Responses の SSE エラー分類**（reference: WARNING / reason: Out of reverification scope）
  - Location: `src/direct.almd:283`–`:286`、`:578`–`:591`
  - Reason: 異常終了の通知自体は残る。伏せ字済みの理由が分類まで届かない点は前回の参考判定を引き継ぐ。別途扱うなら解析時の理由を伏せて分類へ渡す。
- **[X-3] tools の Responses の途中行と残りの表示の分離**（reference: WARNING / reason: Out of reverification scope）
  - Location: `src/waiting.almd:43`–`:48`、`:143`–`:154`、`src/turn.almd:239`–`:245`
  - Reason: 既出位置と最後に読んだ本文末尾で改行基準が異なるという前回の参考判定を引き継ぐ。別途扱うなら実際の表示位置から残りを描く。
- **[X-4] 隔離でモデル定義を直接検査する CI ケースがない**（reference: WARNING / reason: Out of reverification scope）
  - Location: `ci/check.sh:1667`–`:1688`、`src/confined.almd:221`–`:228`
  - Reason: 拒否リストの単体と一般のホーム拒否 CI までという前回の参考判定を引き継ぐ。別途扱うなら無害な設定ファイルの読取拒否を実測する。
- **[X-5] 送信層が written の制御書式へ依存する**（reference: SPEC / reason: Out of reverification scope）
  - Location: `src/direct.almd:27`、`:244`–`:258`
  - Reason: 依存方向は前回からあり独立計上しない。C-1 を直す際、規則4により書式を知る側で解釈する。
- **[X-6] スナップショット送信と通常送信の API 振り分けが重複する**（reference: WARNING / reason: Out of reverification scope）
  - Location: `src/model.almd:173`–`:210`
  - Reason: 前回からの2入口の重複。片側だけの改修で会話と errand・画像の送信がずれる。別途扱うなら内部の共通入口に読み取り済み定義を渡す。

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
no intent.md。`proposal.md` の Why / What Changes を基準とした。変更候補の送信・応答、容量、永続化はいずれも提案に対応する。対象外を新たに実装した変更は確認しなかった。

### Comparison with verify1
引数指定がないため省略した。

### Failure Patterns
認証値の伏せ字が出力境界の一部にしかない | review, apply | 元の書式で参照と終了条件を解釈してから、公開される値を表示・記録の両方で伏せる。 | C-1
応答のストリームと表示用の答えを混同する | review, apply | 空・未完の入力での停止だけでなく、正当なエスケープと本文ブロックで途中表示が確定本文の接頭辞になることを確認する。 | C-4
実送信より少ない入力で容量を判断する | review, apply | 容量の分岐と履歴の有無を分け、過去の計測値と今回の入力を取り違えない。 | C-5
保存値が実効値と一致しない | review, apply | 実効レベルが空の成功と新モデルの失敗・中断も含め、成功応答までモデルとレベルの組を維持する。 | C-13

### Next Steps
- FAIL: 下記4件を apply で修正し、このレポートを指定して再検証する。
- BLOCKED: S-2 の回答を修正指示の後に追記する。
- UNVERIFIED: 実行できる環境で検査し、対象ツリーの指紋付き `suite-run.log` を置いて再検証する。

### Fix Instructions
~~~text
/skill:openspec-apply-change add-models-json
深い検証の指摘のうち以下だけを修正する。一覧にない修正・リファクタリング・テスト追加は行わない。intent.md は変更しない。

## Fix implementation
- [C-1] `src/direct.almd:207`、`:244`、`src/penned.almd:294`、`:667`: 元の応答から本文参照と終了理由を解決し、公開される自由形式のキーを含め、表示・記録に渡す値を伏せる。途中表示にも同じ境界を使い、会話と errand で ID の採番を共有する（規則1・3・4）。
- [C-4] `src/penned.almd:186`、`:241`: 部分抽出のエスケープと本文境界を確定側と揃え、未完エスケープと未確定の閉じマーカー候補だけを保留する（規則1・3・4）。
- [C-5] `src/turn.almd:76`、`:159`、`src/penned.almd:625`: 窓ありで圧縮対象がない場合に圧縮せず、従来の件数判定は窓なしのみに適用する。共有する定義、別の要約モデル指定、圧縮後のサイズ拒否を維持する（規則2・3）。
- [C-13] `src/agent.almd:237`、`:619`、`src/turn.almd:179`、`src/penned.almd:666`: 最後に成功したモデルとレベルを空レベルも含めて同じ組で保持し、新モデルの成功応答を受けたときだけ更新する（規則1・3）。

## Items needing a user decision
- [S-2] 衝突時は、1. 専用の経路情報を保存して選択どおり復元する（推奨）、2. Out of scope: 会話内の切替のみを行い、保存しないことを仕様と画面に示す、のどちらにするか。
- 回答がこの後にあれば従い、回答のない項目は修正しない。

## Not Fixing
- W-1、W-3、W-4、W-5、X-1〜X-6

## When done
- `openspec validate add-models-json --strict`、`almide check`、`almide test`、`ci/check.sh` を実行できる環境で実施し、項目ごとに変更ファイルと結果を報告する。
- git 操作、`openspec archive`、`openspec sync` は実行しない。
~~~