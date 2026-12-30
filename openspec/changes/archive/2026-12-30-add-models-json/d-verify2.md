## Deep Verification Report: add-models-json

- Verification target: `269fef6fb7ce52d9a455eb339e35642164980080a47e37e24bd02a5c459384c1`..`269fef6fb7ce52d9a455eb339e35642164980080a47e37e24bd02a5c459384c1`（未コミット変更: あり。既定ブランチ `origin/main` との merge-base。追跡済み22ファイル、未追跡の実装3ファイル）
- Test command: `almide check`、`almide test`、`ci/check.sh`（`openspec/config.yaml:7`）
- strict validation: `openspec validate add-models-json --strict`（成功、終了コード0）
- Convention registry: None（規約検査なし）
- verify1 report: None（引数での指定なし。既存の `openspec/changes/add-models-json/verify1.md` は Phase C の参考資料に限った）
- Mode: reverification（previous report: `openspec/changes/add-models-json/d-verify1.md`）

### Verdict
FAIL + BLOCKED + UNVERIFIED

アーカイブ不可。前回25件のうち、解消10件、残存15件。残存のうち C-4・C-7・W-1 は修正後の悪化を含む。新たに、errand の旧経路の回帰と、認証ファイルを別名で探す CI の不整合を確認した。

前回も今回も同じ HEAD 上の未コミット差分を検証している。`git diff <previous HEAD>` は変更の全体であり、前回からの正確な増分ではない。新規の通常指摘は前回の指摘箇所と対象経路に限り、仕様外の振る舞い変更等の停止条件は別途計上した。前回未指摘で変化を特定できない箇所には、前回の結論を引き継ぎ、独立した全件再採点はしていない。

### Totals
| Viewpoint | Result |
|---|---|
| strict validation | 成功1・失敗0 |
| test | 成功197・失敗0（単体50ファイルを個別に実行。MCP 1ケースと統合スイートを除く）。`almide check` は62ファイル、エラー0。`bash -n ci/check.sh` と `git diff HEAD --check` は成功 |
| convention check | skipped |
| unverified | 3件 |
| requirements | 前回の意図どおり4 / 19から、モデル指定と返却診断に残存・回帰を確認。今回の再検証範囲に絞り全19件の再採点はなし |
| scenarios | 全46件。前回からの増分を特定できないため全件の振る舞い・テスト実効性の再集計なし。少なくとも 74・129・201・222 に不適合、167 は実測なし（番号は spec の見出し行） |
| out-of-spec changes | 仕様外の振る舞い変更1件（errand の既存経路、C-16）、非振る舞い変更0件を新たに計上 |
| seams | 前回10群から汎用型1群と errand の独立振り分け1群を撤去。設定保存の排他境界1群を追加。合計9群（既存 Decision に対応8、なし1）、対価未実現1群（C-11） |
| duplication | 前回指摘の重複は下記の再判定参照。今回の追加修正で、設定スナップショットを別取得する重複1群を確認（C-11） |
| tasks | チェック済み36 / 36、未チェック0。対応する実装が期待を満たさない箇所は各指摘。タスク10.1の全体実行は今回未検証、10.2は成功。10.3は過去の実測記録あり、今回は再送信していない |

集計: CRITICAL 11、WARNING 6、SPEC 2（decided 1、needs user decision 1）、SUGGESTION 0。単体の個別実行でテスト定義のない4ファイル（`talk`、`turn`、`errand`、`waiting`）は終了コード5（0件）だった。アサーション失敗ではない。過去の実測や適用ログは今回の全体実行の代用にしていない。

### Seams
| # | Seam | Kind | Location | Matching Decision | Related convention ID | Finding |
|---|---|---|---|---|---|---|
| N-1 | モデル定義と設定の読み取り・解決 | boundary | `src/registry.almd:26` | Decision 1・2・3・5・12 | None | C-7・C-14・S-2 |
| N-2 | 定義モデルの HTTP/SSE・認証 | boundary | `src/direct.almd:423` | Decision 1・6・7・8 | None | C-1・C-5・W-3 |
| N-3 | Responses の入出力変換 | boundary | `src/wire_responses.almd:103` | Decision 1・4 | None | C-4 |
| N-4 | `model.Call` の定義／従来切替と errand の接続 | extension point | `src/model.almd:29`、`src/talk.almd:32` | Decision 1・5 | None | C-7・C-16 |
| N-5 | golemide の認証引き渡し | boundary | `src/solving.almd:155` | Decision 8・9 | None | C-17 |
| N-6 | `solve` の利用可否を表示・実行に伝える経路 | boundary | `src/agent.almd:412`、`:566` | Decision 10 | None | C-11・W-4 |
| N-7 | `/model` と `/thinking` の選択部品 | boundary | `src/editor.almd:343` | Decision 11 | None | None |
| N-8 | 会話記録の `effort` と再開時の選択 | boundary | `src/sessions.almd:19`、`src/model.almd:104` | Decision 12・13 | None | C-12・C-13 |
| N-9 | 設定の read-modify-rename を外部 `mkdir` のロックで直列化 | boundary | `src/registry.almd:17`、`:525` | None（Decision 12 は一時ファイルと rename まで） | None | S-5 |

共有された `model.start_with` は errand の独立した送信判定を除いた。`editor.window_of` の利用型は `Row` へ限定され、両コマンドで同じ picker を使用する。新規パッケージなし。

### Findings

#### CRITICAL
- **[C-1] 認証値の伏せ字が成功応答の出口を覆い切っていない（未解消）**
  - Location: `src/direct.almd:177`、`:196`、`:483`、`src/convo.almd:16`
  - Evidence: 非2xxの本文は短縮前に伏せられるようになった。一方、部分表示の末尾判定は出力全体が認証値の先頭部分と一致する場合を含まず、未確定部分を表示できる。畳み込み後の処理はツール呼び出し ID を伏せず、その ID は会話に保存される。また、成功時の JSON を字句解析前に一律置換するため、短い認証ヘッダー値が応答の構造部分と重なるだけでも正常応答を壊しうる。
  - Unmet condition: 解析やツールの対応を壊さず、認証情報をすべての表示・会話記録の出口で除くこと。
  - Fix target: Implementation
  - Recommendation: 成功イベントは構造を保って解析し、途中表示の未確定な末尾と、記録へ渡る全文字列（対応を維持した呼び出し ID を含む）を出力境界で処理する。診断の短縮前の伏せ字は維持する（規則1・3）。
- **[C-4] Responses の逐次表示が制御 JSON をそのまま出し、tools 側は改行待ちのまま（悪化）**
  - Location: `src/penned.almd:162`、`:184`、`:615`、`src/waiting.almd:137`
  - Evidence: written は `model.text_so_far` の本文をそのまま出力する。本文は `said.read_reply` に渡る制御 JSON と同じで、コマンドやツール引数を含み、最終回答は別に描画される。tools は改行のない増分を逐次表示しない。トークン集計と Esc の経路自体はある。
  - Unmet condition: Responses の両ループで、制御用データではなく表示用の答えだけが届くそばから見えること。
  - Fix target: Implementation
  - Recommendation: written では表示用の答えの増分だけを読み取り、tools では未完の行も対象にし、最終表示で既出部分を繰り返さない（規則1・3）。
- **[C-5] 圧縮の判定が次の送信内容と一致しない（未解消）**
  - Location: `src/turn.almd:82`、`:142`、`src/waiting.almd:152`、`src/penned.almd:495`、`src/direct.almd:432`
  - Evidence: 両ループは前回使用量か「API の最小出力すら入らないか」で判断し、次の見積もりを圧縮しきい値と比較しない。tools の事前判定にはツール定義も入らず、後から加わる入力もある。実送信側ではその差を含めて拒否するため、メモにすれば続けられる長い会話でも圧縮せず失敗する。
  - Unmet condition: 実際に送る入力の見積もりで、現在のモデルと設定済みのしきい値に従って先に圧縮を試すこと。
  - Fix target: Implementation
  - Recommendation: 実送信と同じ入力・ツールから見積もり、既存のしきい値でメモ化を判断する。圧縮後も下限分が収まらない送信は引き続き止める（規則1・2）。
- **[C-7] 壊れた定義ファイルが有効な従来名まで止める（悪化を含む）**
  - Location: `src/model.almd:59`、`src/registry.almd:405`、`src/agent.almd:412`、`src/solving.almd:139`
  - Evidence: 読込診断は会話や errand の一部に届くようになったが、`definition_of` は文字列内の `/` の有無だけで定義モデルとみなす。従来形式の `プロバイダ:ID` で ID 自体に `/` を含む有効な名前や、旧来の slash 形式も壊れたファイルに巻き込まれる。一方、`solve` の設定取得は診断を捨て、解析失敗を空の定義一覧として扱う。
  - Unmet condition: 定義を選んだ経路では読込失敗を伝播し、従来モデルは壊れた定義ファイルだけを理由に止めないこと。
  - Fix target: Implementation
  - Recommendation: 選択したモデルの経路に基づいて読込失敗を扱い、会話・errand・solve に同じ分類を使う（規則1・2）。
- **[C-10] 一覧だけ `.env` 読み込み前の判定が残る（未解消）**
  - Location: `src/agent.almd:1106`、`:1114`、`src/model.almd:75`
  - Evidence: 会話の起動・再開では `.env` が先になった。`--list-models` は読み込みより先に戻るので、README に従い既存の `.env` にキーを置いた人には、普通の会話で選べるモデルが一覧に現れない。
  - Unmet condition: 一覧と会話起動が同じ認証変数で利用可否を判断し、一覧ではモデルも認証コマンドも呼ばないこと。
  - Fix target: Implementation
  - Recommendation: `--help` の早期終了後、一覧と会話の分岐より前に既存の `.env` 読み込みを一度行う（規則1・3）。
- **[C-11] ライブ変更後の `solve` 判定が対話状態に残らない（未解消）**
  - Location: `src/agent.almd:412`、`:492`、`:566`
  - Evidence: `one_turn` は変更時にプロンプトとローカルな `opts1` を直すが、呼出元に返すのは会話 `Session` だけ。Response 系へ定義を変更した後は通知が依頼ごとに繰り返され、提供可能に戻すと古い `t.opts.solve_ok` との比較が一致してプロンプトを戻さない。同一依頼の名前・理由も別々の定義読込で決まる。
  - Unmet condition: プロンプト・ツール定義・実行条件が一致し、状態の変化だけが一度通知されること。
  - Fix target: Implementation
  - Recommendation: 送信前に同一の定義読込で名前と利用可否を決め、更新した可否と先頭プロンプトを次の依頼に持ち越す（規則2・3）。
- **[C-12] 別モデルを固定した `/resume` が記録の思考レベルを復元しない（未解消）**
  - Location: `src/model.almd:104`、`:115`、`src/registry.almd:608`
  - Evidence: 即時 return はなくなったが、`/resume` は `chosen == kept_model` のときだけ記録レベルを採用する。利用可能な同種の別モデルを `--model` で固定した場合、起動からの再開は記録レベル、`/resume` は既定または現行のレベルになる。起動の組合せは `ci/check.sh:1224` 以降にも期待値がある。
  - Unmet condition: `--model` だけを指定しても思考レベルの優先順位は変わらず、再開手段で差が出ないこと。
  - Fix target: Implementation
  - Recommendation: モデルの復元可否・種別を含め、起動と `/resume` が同一の思考レベルの優先判定を使う（規則2）。
- **[C-13] 記録の思考レベルを実送信後に再計算する（未解消）**
  - Location: `src/model.almd:133`、`src/agent.almd:302`、`:523`
  - Evidence: 通常の暗黙レベルは非空で保存されるようになったが、保存の直前に定義を再読込する。応答を待つ間に `thinkingLevelMap` を編集すると、最後に送ったレベルではなく編集後に寄せ直した値が保存され、次回再開で別レベルになりうる。
  - Unmet condition: 新しい記録はそのリクエストで実際に決めたレベルを復元できること。
  - Fix target: Implementation
  - Recommendation: モデル送信時に決めた実効レベルを保存経路へ渡し、保存のためには定義を引き直さない（規則1・2）。
- **[C-14] 未反映項目の一部は検出されず、別の診断では値が出る（未解消）**
  - Location: `src/registry.almd:150`、`:172`、`:198`、`:263`
  - Evidence: 未知のモデル直下／`compat` のキーに検査は増えたが、列挙済みの Chat 専用互換設定を Responses に書いた場合は未反映でも通知されない。`golemide_reason` は `COMIDE_SOLVE_STRONG_MODEL` が未対応 API の定義を指す際の起動通知などで `d.api` の生値を出す。
  - Unmet condition: 実際に反映できない対象項目は、その名前と固定の理由だけを通知すること。
  - Fix target: Implementation
  - Recommendation: 適用先 API ごとに互換設定の対応を判定し、起動診断の理由に API の生値を使わない（規則1・2）。
- **[C-16] errand の共有化が従来の呼び出し設定を変えた（新規・停止条件）**
  - Location: `src/talk.almd:33`、`src/model.almd:142`
  - Evidence: 以前の errand は `live.Request` の空の `session` と空の effort を使った。現在は空の scratch から `/claude-session.json` を組み立てるため、`almai.live` は旧来の `claude -p` 用の保存なし指定を外し、ルートをセッションファイルの候補にする。また、ID 内に `/` がある従来名にも、名前の文字だけで effort を許す。Decision 1・5 とタスク5.3は従来経路の維持を求める。
  - Unmet condition: errand が送信振り分けを共用しても、従来モデルの非永続セッションと effort なしを維持すること。
  - Fix target: Implementation
  - Recommendation: 共有経路で従来／定義の実際の振り分け後に、errand の非永続セッションと空の legacy effort を適用する（規則2・3）。
- **[C-17] 認証ファイルの CI が実装と異なる名前を探す（新規・停止条件）**
  - Location: `src/solving.almd:158`、`ci/check.sh:1445`、`:1473`、`:1485`
  - Evidence: 実装は `fs.create_temp_file("comide-solve-env")`。Almide 0.71.3 を使った無害な一時ファイルの `strace` では、指定プレフィックスの直後に乱数が付き、`O_CREAT|O_EXCL, 0600` で作られた。CI は `solve-env-*` を数えて1件を要求し、終了後もその旧名だけを探す。クリーンな環境では最初の件数が合わず、後始末の検査も実ファイルを見ない。CI 全体の実行結果ではなく、ソースと一時ファイル API の実測による判定。
  - Unmet condition: タスク8.3・10.1の検査が実際に使った認証ファイルのモードと後始末を対象にすること。
  - Fix target: Implementation
  - Recommendation: 偽 golemide が当該呼び出しで使った一時ファイルを特定し、モード `0600` と終了後の不存在を `--runner` あり・なしで検査する（規則2・3）。

#### WARNING
- **[W-1] 前回のシナリオ検査不足が残り、修正した経路も測れていない（未解消・悪化）**
  - Location: `ci/check.sh:1096`、`:1265`、`:1399`、`:1498`、`src/registry.almd:741`
  - Evidence: 401 を会話側でも確実に受信したこと、`cf` の送信 effort、切替前後の異なる solve 接続先を直接比較しない。疎なレベルマップを許す修正が入ったのに、期待する通常レベルをテストデータで明示している。今回の表示とライブ編集の修正にも相当の実効検査がない。認証ファイルの誤った探索は C-17 に分離した。
  - Fix target: Implementation
  - Recommendation: 既存の統合・単体で、受信の有無、実リクエスト、切替後の状態を期待値として直接検査する。
- **[W-2] `README.ja.md` のプロバイダ／モデル優先順が逆に読める（未解消）**
  - Location: `src/agent.almd:1036`、`README.md:116`、`README.ja.md:115`
  - Evidence: `--help` の `PROVIDER/ID` と英語 README の合成説明は修正済み。日本語の「モデルの … はプロバイダの値を丸ごと優先し」はプロバイダ優先と読める。実装はモデル側があればそちらを採る。
  - Fix target: Documents only
  - Recommendation: 日本語 README に「モデル側の値があれば、それをプロバイダ側の値より優先する」と明記する（規則2）。
- **[W-3] HTTP 開始が同期エラーを返すと空の一時ファイルが残る（未解消）**
  - Location: `src/direct.almd:445`
  - Evidence: 作成後の `http.start` エラーはハンドルを返さず、`finish`・`abandon` の削除へ到達しない。
  - Fix target: Implementation
  - Recommendation: `http.start` の同期エラー分岐で作成済みの一時ファイルを削除する。
- **[W-4] `solve` を外すときの `write` 説明文が完全一致に依存（未解消）**
  - Location: `src/tools.almd:47`、`:85`
  - Evidence: 説明の一節と除去対象を別に持つ。一方だけを変えると `solve` を除外しても案内が残る。現状の文では単体テストは通った。
  - Fix target: Implementation
  - Recommendation: `write` の説明の生成元で、利用可能時だけ `solve` の案内を追加する。
- **[W-5] シェル引用と設定ディレクトリの定義が二重（未解消）**
  - Location: `src/solving.almd:134`、`src/toolkit.almd:71`、`src/registry.almd:402`、`src/confined.almd:151`
  - Evidence: 引用関数の本体は同じ。設定の参照先と隔離の読み取り拒否対象は同じパスを別に定義しており、片方だけ変更するとずれる。
  - Fix target: Implementation
  - Recommendation: 引用は既存関数を使い、設定ファイルの場所と読み取り拒否には同じディレクトリの定義を使う。
- **[W-7] 旧会話で保存したレベルを使う条件が README にない**
  - Location: `README.md:140`、`README.ja.md:140`
  - Evidence: 旧記録は「保存された既定に従う」と一律に説明しているが、今回修正された spec のシナリオ311では、保存した既定を使うのは定義モデルだけ。従来モデルは従来の既定。
  - Fix target: Documents only
  - Recommendation: 両 README の旧記録の説明に、定義モデルと従来モデルの違いを明記する（規則2）。

#### SPEC
- **[S-2] 同名の定義モデルと従来モデルは保存後に区別できない（未解消）**
  - Location: `openspec/changes/add-models-json/specs/model-selection/spec.md:201`、`:265`、`src/registry.almd:487`、`:496`
  - Evidence: 両者は同じ `defaultProvider` と `defaultModel` になり、読み取り時は定義モデルを優先する。前回の判断事項に、今回の成果物で回答や識別方法の追加は確認できない。
  - Fix target: spec
  - Question: 同名の従来モデルも Ctrl+S で正しく復元するため、pi 用のキーとは別に awamoride 専用の識別情報を追加してよいか。
  - Options: 1. **経路を保存する（推奨）**: 衝突時だけ識別情報を加え、pi 用3キーは維持する。両経路の既定を復元でき、衝突時だけ識別情報を併存させる。2. **Out of scope**: 衝突時の永続保存を次の変更に回し、当面は会話内だけ切り替わり保存されないことを画面と仕様に明記する。設定形式は増やさない。
  - Ruling: needs user decision
- **[S-5] 設定保存の排他境界に対応する Decision がない**
  - Location: `src/registry.almd:525`、`openspec/changes/add-models-json/design.md:197`
  - Evidence: 読み取りから置換までを外部 `mkdir`、ディレクトリの所有、期限付き待機で直列化する新しい境界ができた。Decision 12 の同一ディレクトリへの書き込みと rename だけでは、キー更新の競合を解決しない。今回、通常保存のロック取得と解放は単体テストを `strace` して確認した。
  - Fix target: spec
  - Recommendation: Decision 12 に排他を残す判断を追記し、排他なしの場合に更新を失うこと、待機と異常終了時の残留の代価、同等の排他を既存 API で満たせるようになった場合の撤回条件を記す（規則4）。
  - Ruling: decided

#### SUGGESTION
なし。

### Resolved Previous Findings
| 前回ID | 判定 | 根拠 |
|---|---|---|
| C-2 | 解消 | `src/solving.almd:158`。Almide 0.71.3 の同じ API で `O_EXCL`・`0600` を実測。書き込みは既存 inode を開き直し、失敗時は起動せず削除する。CI の不整合は C-17。 |
| C-3 | 解消 | `src/toolkit.almd:118`–`:129`。成功・失敗・タイムアウト・中止の回収後に stdout/stderr を削除する。`src/solving.almd:170` で外に返すテキストを伏せる。PTY 全体は未実行。 |
| C-6 | 解消 | `src/direct.almd:366` と `src/wire_responses.almd:118`。最後の上書きからモデル・出力上限・互換フィールドを除外し、Responses の `store: false` を保護する。 |
| C-8 | 解消 | `src/registry.almd:315`、`:354`、`src/direct.almd:327`、`src/wire_responses.almd:96`。疎なマップと `null` を区別し、通常レベルの省略は元の名前を両 API へ送る。試験データの不足は W-1。 |
| C-9 | 解消 | `src/registry.almd:541`。`mkdir_p` がロックと書き込みに先行し、読めない既存 JSON の保護は単体テストでも維持。 |
| C-15 | 解消 | `src/registry.almd:525`–`:562`。排他取得後に読んで rename まで保持する。逐次保存で `mkdir`・`rmdir` を実測し、`process.exec` は非ゼロを失敗とすることを別確認した。プロセス間の競走自体は実測していない。 |
| S-1 | 解消 | `openspec/changes/add-models-json/specs/model-selection/spec.md:311` に旧記録の定義モデル／従来モデルの違いが明記された。 |
| S-3 | 解消 | `src/talk.almd:32` の送信振り分けは `model.start_with` に統合され、完了・中止も共有する。従来設定の回帰は C-16。 |
| S-4 | 解消 | `src/editor.almd:374` が `Row` 専用に、`src/editor_test.almd:60` が `Row` を使うスクロール検査になり、単体は成功した。 |
| W-6 | 解消 | `openspec/changes/add-models-json/apply-summary.md:217`、`:232`、`:238` が途中段階と最終実測を区別している。 |

### Findings Not Counted
- **[X-1] 巡回選択・費用計算・推論内容の引き継ぎ**（reference: SUGGESTION / reason: Next candidates）
  - Location: `openspec/changes/add-models-json/proposal.md:34`、`openspec/changes/add-models-json/tasks.md:145`
  - Reason: 今回の範囲外。必要なら独立した変更で扱う。

### Unverified Items
- **[U-1] `almide test` 全体・MCP のプロセス結合1ケース**
  - Reason: `src/mcp.almd:230` が Python を子プロセスとして起動する。このセッションでは間接実行を含め禁止されている。残り197ケースは個別に実行して成功したが、全体スイートの実行ではない。
  - Needs: 実行可能な環境での全体実行、または指紋一致の `suite-run.log`。
- **[U-2] `ci/check.sh` 全体（HTTP・PTY 統合を含む）**
  - Reason: `ci/check.sh:37`、`:47`、`:1012`、`:1338` が Python を直接またはテスト経由で起動する。構文検査は成功。実行ログ `suite-run.log` はない。
  - Needs: 実行可能な環境での全体実行、または指紋一致の `suite-run.log`。
- **[U-3] `--confined` で対象ディレクトリの読み取りを拒否する実測**
  - Reason: `command -v nautra` と `printenv NAUTRA` はいずれも終了コード1。`src/confined.almd:221` の拒否リスト検査は成功したが、隔離の実挙動は未確認。タスク9.1は nautra がある場合の実測を条件にする。
  - Needs: nautra が使える環境と無害な設定ファイルで、対象ディレクトリへの読み取りが拒否されることを確認する。

### Intent Comparison
no intent.md。`proposal.md` の Why / What Changes を基準にした。定義・CLI・会話再開・solve・README・テストの差分はそこに対応する。errand の従来設定の変化は既存経路を保つ意図に反するため C-16 に計上した。

### Comparison with verify1
引数での指定がないため正式比較は省略。Phase C で既存 `verify1.md` を参考に読んだ。JSON 解釈結果の再利用は改善したが、エラーと旧来経路を分ける条件は C-7 のとおり。verify1 の全体テスト集計とアーカイブ可判定は、今回の証拠・判定へ転用していない。

### Failure Patterns
認証値の伏せ字が出力境界の一部にしかない | review, apply | 短縮・解析・途中表示・永続化それぞれの出口で元の認証値が残らないことを確認する。 | C-1
認証ファイルへの書き込みが権限制限より先に行われる | review, apply | 一時ファイルを最初から制限モードで排他的に作り、書き込み前から適切なモードか確認する。 | C-2
子プロセスの生ログが回収後も残る | review, apply | 一時出力は成功・失敗・中止の各経路で回収後に削除し、加工済み結果だけを返す。 | C-3
応答のストリームと表示用の答えを混同する | review, apply | 逐次表示は利用者に見せる本文だけで評価し、最終表示と重ねない。 | C-4
実送信より少ない入力で容量を判断する | review, apply | 次の入力とツール定義を含め、容量判定と送信が同じデータを見るようにする。 | C-5
任意設定がプロトコルの不変条件を上書きする | review, apply | 設定を重ねた後に、保存・送信形式・出力上限が変わらないことを検査する。 | C-6
設定の読込失敗を空一覧と混同する | review, apply | 読込失敗と正常な空設定を区別し、定義・従来の経路ごとに診断を引き継ぐ。 | C-7
省略と明示的な無効化を混同する | propose, review, apply | 疎な設定と null の両方を例に含め、選択と送信が同じ規則を見ることを確かめる。 | C-8
初回保存時に親ディレクトリの存在を仮定する | review, apply | 保存の検証を設定ディレクトリのない環境でも行う。 | C-9
設定の利用可否を読込前に決める | review, apply | 通常の起動だけでなく一覧など早期終了する入口も、既存の設定読込と照合する。 | C-10
表示・ツール定義・実行可否の決定元がずれる | review, apply | 同じ定義を基に1回の判定を使い回し、通知状態を次の依頼へ持ち越す。 | C-11
独立したフラグの優先順位が一方に巻き込まれる | propose, review, apply | それぞれのフラグだけ指定した組合せを全再開入口で比較する。 | C-12
保存値が実効値と一致しない | review, apply | ファイルに書く値を送信時に確定し、後から既定を再評価しない。 | C-13
未対応項目の診断に入力値を出す | review, apply | 診断は項目名と固定理由だけにし、別の起動診断も同じ契約で調べる。 | C-14
個々の原子的な置換だけで複数更新を守ろうとする | review, apply | 対象ファイルの読取から置換までを一体として扱い、別キーの更新が消えない条件を確認する。 | C-15

### Next Steps
- FAIL: 下記の対象だけを apply で修正し、本レポートを指定して再検証する。
- BLOCKED: S-2 の回答を修正指示の後に追記する。
- UNVERIFIED: 実行可能な環境で未検証項目を確認する。全体スイートの証跡を引き継ぐ場合は、作業ツリーの指紋が先頭にある `suite-run.log` を対象ディレクトリに置く。

### Fix Instructions
~~~text
/skill:openspec-apply-change add-models-json
深い検証のうち以下だけを修正する。一覧にない修正・リファクタリング・テスト追加を行わない。intent.md は変更しない。

## Decisions
- [S-5] `openspec/changes/add-models-json/design.md:197`: read-modify-rename の排他が必要な理由、残るコスト、撤回条件を Decision 12 に追記する（規則4）。

## Fix implementation
- [C-1] `src/direct.almd:177`: 成功応答を壊さず解析し、未確定の途中表示・ツール呼び出し ID を含む記録へ出るすべての値を出力境界で保護する。診断は短縮前に伏せる（規則1・3）。
- [C-4] `src/penned.almd:162`: 両ループで表示用の答えだけを未完の行も含めて増分表示し、最後に同じ部分を繰り返さない（規則1・3）。
- [C-5] `src/turn.almd:82`: 実際の次の入力とツールから圧縮を判断する。指定済みしきい値を維持し、圧縮後も API の下限が入らなければ送らない（規則1・2）。
- [C-7] `src/model.almd:59`: 選択したモデルの経路の区別に基づき、定義の読込エラーを伝播しながら旧来経路を維持する。solve も同じ判定を使う（規則1・2）。
- [C-10] `src/agent.almd:1106`: `.env` を一覧と会話起動の共通前処理で読み、一覧はモデルや認証コマンドを実行しない（規則1・3）。
- [C-11] `src/agent.almd:566`: 送信前に同じ定義から solve の可否・名前を決め、状態とプロンプトを次の依頼に引き継ぐ（規則2・3）。
- [C-12] `src/model.almd:104`: `/resume` と起動時で思考レベルの優先判定を共通化し、`--model` 単独で保存レベルを落とさない（規則2）。
- [C-13] `src/agent.almd:523`: 実送信時に確定したレベルを記録へ渡す（規則1・2）。
- [C-14] `src/registry.almd:161`: 反映できない項目を適用先 API に従って判定し、どの起動診断にも値を出さない（規則1・2）。
- [C-16] `src/talk.almd:33`: errand の legacy 経路に非永続セッションと空の effort を維持する（規則2・3）。
- [C-17] `ci/check.sh:1445`: 実際に渡した認証ファイルを特定し、モードと終了後の不存在を runner の有無それぞれで検査する（規則2・3）。

## Fix documents
- [W-2] `README.ja.md:115`: プロバイダとモデルの設定の優先順を実装どおり明記する。
- [W-7] `README.md:140`、`README.ja.md:140`: 思考レベルのない旧記録の扱いを定義モデル／従来モデルで書き分ける。

## Items needing a user decision
- [S-2] 同名の従来／定義モデルの区別を永続化するか。1. 衝突時だけ専用識別情報を保存し、pi 用の3キーは維持する（推奨）。2. Out of scope: 当面は会話内だけ切り替え、保存されないことを画面と仕様で明記する。
- このテキストの後に回答があれば従い、回答がない項目は修正しない。

## Not Fixing
- Next candidates: W-1、W-3、W-4、W-5、X-1

## When done
- `openspec validate add-models-json --strict`、`almide check`、`almide test`、`ci/check.sh` を実行可能な環境で実行し、指摘ごとの変更ファイルと結果を報告する。
- git 操作、`openspec archive`、`openspec sync` は実行しない。
~~~