## Deep Verification Report: add-models-json

- Verification target: `269fef6fb7ce52d9a455eb339e35642164980080a47e37e24bd02a5c459384c1`..`269fef6fb7ce52d9a455eb339e35642164980080a47e37e24bd02a5c459384c1`（未コミット変更: あり。既定ブランチ `origin/main` との merge-base。追跡済み23ファイル、未追跡の実装3ファイル。）
- Test command: `almide check`、`almide test`、`ci/check.sh`（`openspec/config.yaml:7`）
- strict validation: `openspec validate add-models-json --strict`（成功、終了コード0）
- Convention registry: None
- verify1 report: None
- Mode: reverification（previous report: `openspec/changes/add-models-json/d-verify4.md`）

### Verdict
FAIL + BLOCKED + UNVERIFIED

アーカイブ不可。前回の未解消11件のうち、C-12 の経路をまたぐ思考レベル継承は解消した。残る10件は未解消。前回解消扱いの C-18 に再発があり、新規に停止条件2件を確認した。同名モデルの保存方針は利用者判断待ち。strict、型検査、実行可能な単体197件は通過したが、全体テストは未検証。

### Totals
| Viewpoint | Result |
|---|---|
| strict validation | 成功1 / 失敗0（`Change 'add-models-json' is valid`） |
| test | 単体 成功197 / 失敗0（`almide test --ci --locked <file>` 49ファイル、`src/mcp.almd` の4件は個別に名前で選択）。`almide check --locked` は62ファイル・エラー0。`bash -n ci/check.sh` と `git diff HEAD --check` は成功 |
| convention check | スキップ：規約レジストリなし |
| unverified | 3件（U-1〜U-3） |
| requirements | 全19件。今回の再判定経路のみ照合し、全件の適合数は再集計していない |
| scenarios | 全46件。前回指摘と変更候補に交差する挙動・テストを再判定し、全件の実効数は再集計していない |
| out-of-spec changes | 挙動変更2件（従来の written 圧縮、従来の tools 呼び出し ID）、非挙動変更の新規計上0件 |
| seams | 前回の9群（Decision あり9 / なし0）。新規計上0件、対価未実現の新規計上0件 |
| duplication | 前回との差分は確定不能。再確認した重複3件（W-4 の文言、W-5 の引用とパス）。C-4 の解析と C-5 の定義読み取りは各停止指摘に含めた |
| tasks | チェック済み36 / 36。関連する未達挙動は下記指摘に対応。10.1 の全体実行は U-1・U-2、10.2 は成功。10.3 の実サービス確認は `apply-summary.md:219`、`:238` の記録のみで、今回の再送はしていない |

集計: CRITICAL 8、WARNING 4、SPEC 1（needs user decision）、SUGGESTION 0。前回も同一 HEAD 上の未コミット変更であり、前回時点の作業ツリーは復元できない。`git diff 269fef6fb7ce52d9a455eb339e35642164980080a47e37e24bd02a5c459384c1` と未追跡の実装を対象に、前回の位置・根拠を候補として照合した。新規で数えたのは停止条件を満たす C-20・C-21 のみ。その他の範囲は前回の結論を引き継いだ。`ci/check.sh` は既存部分の削除なし。既存 fake の Chat 応答は API 分岐の Chat 側に移されており、検査条件を弱めた差分は確認しなかった。

### Seams
| # | Seam | Kind | Location | Matching Decision | Related convention ID | Finding |
|---|---|---|---|---|---|---|
| N-1 | モデル定義と設定の読み取り・解決 | boundary | `src/registry.almd:418` | Decision 1・2・3・5・12 | None | C-7、S-2 |
| N-2 | 定義モデルの認証と HTTP/SSE | boundary | `src/direct.almd:510` | Decision 1・6・7・8 | None | C-1、C-5、W-3 |
| N-3 | Responses の入出力変換 | boundary | `src/wire_responses.almd:103` | Decision 1・4 | None | C-4 |
| N-4 | モデルの振り分けと errand の共有入口 | extension point | `src/model.almd:156` | Decision 1・5 | None | C-5、C-20 |
| N-5 | golemide への認証引き渡し | boundary | `src/solving.almd:155` | Decision 8・9 | None | None |
| N-6 | solve 可否とプロンプト・実行の接続 | boundary | `src/agent.almd:437` | Decision 10 | None | C-7、W-4 |
| N-7 | `/model` と `/thinking` 共用 picker | boundary | `src/editor.almd:343` | Decision 11 | None | None |
| N-8 | 会話記録の effort と再開判断 | boundary | `src/sessions.almd:19` | Decision 12・13 | None | C-13、C-21 |
| N-9 | 設定の読み取りから rename までの排他 | boundary | `src/registry.almd:541` | Decision 12 | None | None |

依存定義の差分なし。`start_turn` の引数と `Call`・`Session` の状態追加は、既存の送信・記録境界の拡張として確認した。

### Findings

#### CRITICAL
- **[C-1] 伏せ字が書式付き応答の意味とツール ID の一意性を保たない（未解消）**
  - Location: `src/direct.almd:199`–`:274`、`:541`–`:547`、`src/said.almd:51`–`:86`、`:135`–`:148`、`src/convo.almd:16`–`:32`
  - Evidence: 外側の SSE は解析してから伏せるようになったが、written 本文は最初の `{` から最後の `}` を対象にする。本文ブロックに括弧があると平文置換に落ち、制御キーやマーカーも置換し得る。先に平文で有無を調べるため、JSON のエスケープ表現を後段が復号したときに伏せられない場合もある。途中表示は書式の解析より先に平文置換する。伏せた ID にステップ番号は付くが、保持する ID と会話履歴を照合していない。単体 `src/direct.almd:655` は平文置換のみを確かめる。
  - Unmet condition: 途中表示・確定表示・記録の値を伏せても、応答の制御構造と履歴内のツール対応が維持されること。
  - Fix target: Implementation
  - Recommendation: written の制御構造と本文を書式に沿って分け、デコード済みの公開データを一度だけ伏せる。書き換えが必要な呼び出し ID は履歴と同一応答の使用済み ID に対して一意に割り当て、結果にも同じ ID を使う（規則1・3）。
- **[C-4] Responses の written 途中表示と確定本文がなお一致しない（未解消）**
  - Location: `src/penned.almd:166`–`:243`、`:257`–`:286`、`:559`–`:562`、`:665`–`:725`、`:770`–`:779`、`src/said.almd:51`–`:74`、`:135`–`:148`
  - Evidence: 途中表示の入口は実際の `Call` を見るようになった。一方、部分解析は JSON の深さを追わず、ネスト内のフィールドを拾う。本文マーカーも部分一致で、閉じマーカーの未確定部分を表示し得る。確認用の再問い合わせ前に `first_said` だけを保存し、再利用時は表示済み範囲に空文字を渡すため、最初の回答が再掲される。確定時のノート抑制には別に読み取った API が残る。
  - Unmet condition: 実際の Responses 呼び出しに対し、確定時と同じ本文だけを段階表示し、その回答の既出部分を繰り返さないこと。
  - Fix target: Implementation
  - Recommendation: 確定解析と同じ最上位フィールド・本文ブロックの規則で確定済み範囲だけを表示する。実際の API と表示済み範囲を回答に付けて確定時・確認応答時も使う（規則1・3）。
- **[C-5] 圧縮判定と送信の定義が別で、まだ収まらない入力まで送る（未解消）**
  - Location: `src/turn.almd:155`–`:171`、`src/penned.almd:594`–`:622`、`src/handover.almd:123`–`:128`、`src/model.almd:156`–`:166`、`src/direct.almd:339`–`:370`、`:510`–`:523`
  - Evidence: `contextWindow` があるモデルでは4件以下を一律に除く条件を外した。ただし、しきい値・見積もり・送信がそれぞれ定義を読み直す。`has_history` は現在の依頼を足した後に調べるので、最初の長い依頼も要約対象とする。さらに両ループは要約後も最小出力が収まらないと `oversize=true` を渡すが、`start_request` の拒否条件は `not oversize and too_big(...)`。定義変更がなくても、要約に失敗した場合や十分に短くならなかった場合は拒否を飛ばして送信する。しきい値・上限の単体はこの経路を通らない。
  - Unmet condition: 実際の定義・入力・ツールで、要約できる履歴があれば圧縮を一度判断し、最小出力も収まらない入力は送信しないこと。
  - Fix target: Implementation
  - Recommendation: 各送信の定義と入力・ツールを圧縮判定まで共有し、現在の依頼より前の要約可能な履歴がある場合にだけ一度圧縮する。結果が同じ定義の最小出力を収められないなら送信せず理由を返す（規則2・3）。
- **[C-7] 主 solve は提示されるが、読み込めなかった strong を渡してしまう（未解消）**
  - Location: `src/agent.almd:169`–`:193`、`:437`–`:450`、`src/registry.almd:300`–`:316`、`:424`–`:444`、`src/solving.almd:179`–`:186`
  - Evidence: 主側の読込失敗だけで `solve_ok` を決めるようになった。一方、壊れたファイルでは定義一覧が空になる。`solve_names` は `strong_defined` を空のまま strong の元の名前を残し、`solve_names_for` はその空値を理由にフォールバックしない。その名前が golemide の `--strong-model` に渡る。
  - Unmet condition: 主が使えて strong だけが読込失敗で使えない場合、主へフォールバックして理由を知らせること。
  - Fix target: Implementation
  - Recommendation: strong の読込エラー時は `strong_defined` の有無で抑止せず、既存の主モデルへのフォールバックと通知を使う。従来 strong が有効なら維持する（規則2・3）。
- **[C-13] 思考レベルは読み戻せるが、未送信の値や別モデルの値で上書きできる（未解消）**
  - Location: `src/sessions.almd:56`–`:72`、`src/turn.almd:112`–`:113`、`:180`–`:184`、`src/agent.almd:553`–`:555`、`:884`–`:899`、`:966`–`:968`
  - Evidence: 同じモデル・同じレベルを再開する場合、保存側の `Session` に読込済み値が残るようになった。tools では成功した応答の `effort_model` を `Turn` に設定するが `Session` に戻すときに捨てるため、新規会話の tools 呼び出し直後に `/model` を使うと、旧モデルのレベルを新しい名前で保存できる。また、同じモデルの記録を別の `--effort` で `/resume` すると、`carried` が読込済み値を次回の選択値で置換し、送信前に自動保存する。
  - Unmet condition: 再開やモデル変更だけで実効レベルを別の値と取り違えず、保存したモデルと対応するレベルを保つこと。
  - Fix target: Implementation
  - Recommendation: 両ループで成功応答のモデルとレベルを一組で `Session` に返し、`/resume` で次回に選んだレベルは `Options` にだけ置く。保存は記録済みの同一モデルの組か、新しく成功した組を使う（規則1・3）。
- **[C-18] written で従来モデルと `contextWindow` 未設定モデルの自動圧縮が消えた（再発）**
  - Location: `src/penned.almd:594`–`:622`、`src/turn.almd:163`–`:169`、`openspec/changes/add-models-json/design.md:135`–`:144`
  - Evidence: ベースの `src/penned.almd:471`–`:474` は `last_in > too_long` かつ4件超なら要約した。現コードの written では `eligible` が `contextWindow` のある定義だけ真になり、圧縮の入口がそれで閉じる。tools には従来条件の分岐が残る。従来の長い written 会話でも、しきい値を超えて圧縮しなくなる。
  - Unmet condition: `contextWindow` を指定しない経路では、従来の使用量と件数に基づく圧縮条件を変えないこと。
  - Fix target: Implementation
  - Recommendation: written に、ウィンドウのない経路だけ従来の使用量・件数条件を戻す（規則2・3）。
- **[C-20] 従来の tools で補完した呼び出し ID が使い回される（新規）**
  - Location: `src/turn.almd:170`–`:185`、`src/model.almd:40`–`:44`、`src/convo.almd:16`–`:24`
  - Evidence: ベースは `convo.with_ids` に会話の累積ステップを渡す。現コードは `model.call_step` を使い、`Legacy` では常に0になる。ID を空で返す接続先では、別の応答の同じ位置にあるツール呼び出しが同じ ID で履歴に記録される。既存 `almai` の Chat デコーダーは未指定 ID を空のまま返し、この従来の補完処理は到達可能。
  - Unmet condition: 従来の tools 呼び出しで、プロバイダが ID を省略しても履歴中の別の呼び出しと結果が混同されないこと。
  - Fix target: Implementation
  - Recommendation: 従来経路の ID 補完にはループが持つ累積ステップを渡し、応答間で同じ補完 ID を使わないようにする（規則2・3）。
- **[C-21] 古い従来モデルの記録を `/resume` すると定義モデルの保存既定を引き継ぐ（新規）**
  - Location: `src/model.almd:124`–`:138`、`src/registry.almd:598`–`:607`、`openspec/changes/add-models-json/specs/model-selection/spec.md:282`–`:287`、`:311`–`:314`
  - Evidence: 保存既定 `high` で始めた定義モデルから、思考レベルのない従来モデルの記録を `/resume` すると、記録レベルも定義用の既定分岐も使えず、`otherwise=current_effort` に落ちて `high` を返す。CLI からの再開は同じ関数に空の `otherwise` を渡すので、たとえば従来 `cf` は通常の `low` になる。C-12 の「記録レベルがある」条件とは別のシナリオ。
  - Unmet condition: 使用可能な古い従来モデルをレベル指定なしで再開したときは、どの入口でもそのモデルの従来既定を使うこと。
  - Fix target: Implementation
  - Recommendation: `/resume` で使用可能な記録モデルへ切り替える場合は、記録にないレベルを移動元から補わず、選んだモデルの既定に任せる。記録モデルが使えず現会話へフォールバックする枝は維持する（規則2）。

#### WARNING
- **[W-1] CI の比較対象が実際の応答・送信値と一致しない（未解消）**
  - Location: `ci/check.sh:1043`–`:1071`、`:1096`–`:1111`、`:1399`–`:1428`、`:1513`–`:1516`、`ci/fake-model.py:21`–`:42`、`:48`–`:67`
  - Evidence: 401 fixture は1つで、errand の次に会話へ返すのは fixture 不在の500。`cf` は `COMIDE_FAKE` の記録値だけを比較し、疎なレベルの切替は画面表示だけを比較する。solve の前後で URL とキーが同じ。Responses はチャンクに間がなく、CI は終了後の出力しか見ない。
  - Fix target: Implementation
  - Recommendation: 既存のケースで、双方が受ける401、実送信のレベル、異なる切替前後の認証・URL、および応答確定前の表示を直接比較する。
- **[W-3] HTTP 開始の同期エラーで一時ファイルが残る（未解消）**
  - Location: `src/direct.almd:525`–`:532`、`:550`–`:554`、`:590`–`:594`
  - Evidence: 一時ファイル作成後に `http.start` が同期エラーを返す枝では、まだ `Call` がないため後段の削除に届かない。同期エラーの実測はしていない。
  - Fix target: Implementation
  - Recommendation: `http.start` が同期エラーを返す枝で、作成したファイルを削除してからエラーを返す（規則4）。
- **[W-4] `write` から solve の案内を外す処理が文言の一致に依存する（未解消）**
  - Location: `src/tools.almd:47`–`:57`、`:85`–`:86`
  - Evidence: 説明本体と削除対象を別々に持つ。片方だけ編集すると solve 不可時に案内が残る。現状の単体は成功した。
  - Fix target: Implementation
  - Recommendation: `write` の説明を生成するときに、利用可能な場合だけ solve の案内を足す（規則4）。
- **[W-5] 引用処理と設定ディレクトリの定義が重複する（未解消）**
  - Location: `src/solving.almd:133`–`:147`、`src/toolkit.almd:73`、`src/registry.almd:418`、`:467`、`src/confined.almd:146`–`:154`
  - Evidence: `shell_quote` は同じ処理が2か所。設定を読むパスと隔離側が保護するディレクトリも独立した文字列で、片方の変更にもう片方が追従しない。
  - Fix target: Implementation
  - Recommendation: 引用には既存関数を使い、定義と設定の読み取り先および拒否対象には一つのディレクトリ定義を使う（規則4）。

#### SPEC
- **[S-2] 同名の定義モデルと従来モデルを保存時に区別できない（未解消）**
  - Location: `openspec/changes/add-models-json/specs/model-selection/spec.md:201`–`:204`、`:265`–`:270`、`openspec/changes/add-models-json/design.md:197`–`:203`、`src/agent.almd:948`–`:959`、`src/registry.almd:497`–`:519`
  - Evidence: `provider:id` と `provider/id` を同じキー・値に変換し、読み取りは定義側を優先する。同じ既定キーで共存と Ctrl+S 後の同一モデルを約束する一方、衝突時に従来モデルを区別する表現がない。方針の回答は確認できない。
  - Fix target: spec
  - Question: pi の既定キーを維持しながら、衝突時の動作をどちらにするか。
  - Options: 1. **経路を保存する（推奨）**: 衝突時だけ専用の経路識別情報を残して両経路を復元する。永続化の範囲は維持し、衝突時のみ pi のキーと専用情報が併存する。2. **Out of scope**: 衝突時は会話内切替だけとし、保存されない旨を画面と仕様に示す。表現の重複は増えず、衝突時の永続化は後続変更に残る。
  - Ruling: needs user decision

#### SUGGESTION
なし。

### Resolved Previous Findings
| 前回ID | 判定 | 根拠 |
|---|---|---|
| C-12 | 解消 | `src/model.almd:124`–`:138`、`src/registry.almd:598`–`:608`、`:636`–`:640`。利用可能な記録元の判定を `--model` と分離し、経路が違っても記録レベルを先に選ぶ。定義への切替は使えるレベルに寄せ、従来への切替は記録値を使う。明示した `--effort` は優先。古いレベルなし記録の別条件は C-21。 |
| C-11 | 解消を維持 | `src/agent.almd:437`–`:450`、`:597`–`:611`、`src/solving.almd:137`–`:150`、`:187`–`:190`。ターンの `Setup` が保持した定義から認証を解決し、そこでファイルを読み直さない。strong の失敗処理は C-7。 |
| C-14 | 解消を維持 | `src/registry.almd:150`–`:187`。Responses で未適用の Chat 用項目を通知し、例外2項目と固定の非対応 API 理由を保持。 |
| C-17 | 検査コード上の解消を維持 | `ci/check.sh:1417`–`:1418`、`:1440`–`:1454`、`:1469`–`:1499`。専用一時領域から実ファイルを特定し、runner の有無ごとに権限と後始末を比較。実行は U-2。 |
| C-18 | 再発 | ベースにあった written の従来圧縮が消失。現指摘 C-18。 |
| C-19 | 解消を維持 | `src/model.almd:34`–`:38`、`src/waiting.almd:143`–`:153`。従来 tools の途中表示は引き続き行単位。 |
| W-8・S-5 | 解消を維持 | `openspec/changes/add-models-json/design.md:197`–`:214`、`src/registry.almd:532`–`:580`。外部 `mkdir`、2秒と20 ms間隔、`fs.remove` が一致し、撤回条件も記載されている。 |
| C-10・C-16 | 解消を維持 | `src/agent.almd:1145`–`:1156` で一覧分岐前に `.env` を読む。`src/talk.almd:30`–`:44`、`src/model.almd:156`–`:180` で errand の従来経路は空 effort・非永続を保つ。 |
| W-2・W-7 | 文書上の解消を維持 | `README.ja.md:113`–`:120`、`README.md:134`–`:143`、`README.ja.md:133`–`:142`。設定の合成と再開の既定が明記されている。古い記録の実装不一致は C-21。 |

### Findings Not Counted
- **[X-1] 巡回選択・費用計算・推論内容の引き継ぎ**（reference: SUGGESTION / reason: Next candidates）
  - Location: `openspec/changes/add-models-json/proposal.md:34`–`:40`、`openspec/changes/add-models-json/tasks.md:145`–`:146`
  - Reason: 対象外または後続候補として記載済み。必要なら別の変更として扱う。
- **[X-2] Responses の SSE 失敗理由が共通の読み取りエラーに丸められる**（reference: WARNING / reason: Out of reverification scope）
  - Location: `src/direct.almd:256`–`:268`、`:561`–`:576`、`src/wire_responses.almd:280`–`:287`
  - Reason: 異常終了は失敗として伝わるが、分類用の条件に一致せず個別の理由が失われる。前回からの変更を確定できず、失敗と伝えるシナリオ自体は満たす。次回扱うなら、伏せ字の適用を保ったまま解析結果の理由で分類する。
- **[X-3] tools の Responses で部分行と残りの描画が分かれる**（reference: WARNING / reason: Out of reverification scope）
  - Location: `src/waiting.almd:43`–`:48`、`:143`–`:153`、`src/turn.almd:244`–`:250`、`:398`–`:404`
  - Reason: 確定時に改行を判断するのは最後に取得した全文で、実際に表示した接頭辞ではない。残りを行として描くので改行やインデントが入ることがある。今回差分への帰属は確認不能。次回扱うなら、実際の表示済み位置に続けて残りを描く。
- **[X-4] 閉じ込めた端末でモデル定義のパスを直接検査する CI ケースが見つからない**（reference: WARNING / reason: Out of reverification scope）
  - Location: `ci/check.sh:1667`–`:1688`、`src/confined.almd:221`–`:228`
  - Reason: 拒否リストの単体はパスを検査するが、現 CI は一般のホーム等の拒否まで。前回との差分を確定できない。次回扱うなら、隔離の実測では実認証を使わず対象ディレクトリの無害なフィクスチャを検査する。

### Unverified Items
- **[U-1] `almide test` 全体**
  - Reason: `src/mcp.almd:230`–`:235` の1件が Python を子プロセスで起動するため、このセッションの実行制約で全体を起動していない。実行可能な197件は成功。対象ディレクトリに `suite-run.log` はない。
  - Needs: Python を許可する環境で `almide test` 全体を実行し、対象ツリーの指紋付きログを残す。
- **[U-2] `ci/check.sh` 全体（HTTP・PTY・認証ファイルを含む）**
  - Reason: `ci/check.sh:37`、`:47`、`:1012`、`:1338` などで Python を呼ぶため、このセッションでは起動していない。シェルの構文検査のみ成功。
  - Needs: 実行可能な環境で `ci/check.sh` 全体を実行し、対象ツリーの指紋付きログを残す。
- **[U-3] `--confined` におけるモデル定義の読み取り拒否の実測**
  - Reason: `command -v nautra` は終了コード1、`NAUTRA` も未設定。`src/confined.almd:221` の拒否リスト単体は成功したが実行時の拒否は未測定。
  - Needs: nautra が利用できる環境で、無害なファイルを使って読み取り拒否を確認する。

### Intent Comparison
no intent.md。`proposal.md:3`–`:32` を範囲基準にした。追跡済みコード・文書23ファイルと未追跡の実装3ファイルの変更群を定義、送信・認証、選択・再開、solve、検査に照合した。従来挙動の回帰は C-18・C-20 に、旧記録の仕様不一致は C-21 に計上した。新規依存や対象外機能の追加は確認しなかった。

### Comparison with verify1
引数指定がないため省略した。

### Failure Patterns
認証値の伏せ字が出力境界の一部にしかない | review, apply | 解析済みの値を各公開境界で伏せ、元の制御構造と履歴のツール対応が残ることを確認する。 | C-1
応答のストリームと表示用の答えを混同する | review, apply | 途中と確定で同じ本文を選び、確認のための別応答にも元の本文の表示済み位置を取り違えて渡さない。 | C-4
実送信より少ない入力で容量を判断する | review, apply | 圧縮と送信が同じ定義・入力・ツールを見ることと、圧縮後も収まらない場合の拒否を確認する。 | C-5
設定の読込失敗を空一覧と混同する | review, apply | 主と補助を別々に判定し、空一覧から作った名前で読込失敗を隠さない。 | C-7
独立したフラグの優先順位が一方に巻き込まれる | propose, review, apply | 片方のフラグだけを指定した場合を、モデル経路をまたぐ再開でも比較する。 | C-12
保存値が実効値と一致しない | review, apply | 送信で確定したモデルとレベルを一組で保存し、次の選択だけでは書き換えないことを確認する。 | C-13

### Next Steps
- FAIL: 下記の停止指摘だけを apply で修正し、このレポートを渡して再検証する。
- BLOCKED: S-2 の回答を修正指示の後に追記する。
- UNVERIFIED: 実行できる環境で未検証項目を実施し、対象ディレクトリに指紋付き `suite-run.log` を置いて再検証する。

### Fix Instructions
~~~text
/skill:openspec-apply-change add-models-json
深い検証の指摘のうち以下だけを修正する。一覧にない修正・リファクタリング・テスト追加は行わない。intent.md は変更しない。

## Fix implementation
- [C-1] `src/direct.almd:220`: 制御構造と本文を先に書式に沿って分け、デコード済みの公開データを一度だけ伏せる。書き換える ID は履歴と同じ応答の ID に対して一意に割り当て、結果にも同じ ID を使う（規則1・3）。
- [C-4] `src/penned.almd:166`: 確定解析と同じ最上位フィールド・本文ブロックから確定済みの範囲だけを表示する。実際の API と既出範囲を回答に結び付け、確認応答の後も同じ回答の既出分を再掲しない（規則1・3）。
- [C-5] `src/turn.almd:155`、`src/penned.almd:594`、`src/direct.almd:510`: 送信ごとに同じモデル定義・入力・ツールで圧縮を判定し、現在の依頼より前に要約可能な履歴がある場合に限って一度圧縮する。結果が最小出力を収められなければ送信せず理由を返す（規則2・3）。
- [C-7] `src/agent.almd:176`: strong 側だけ定義を読めない場合は、`strong_defined` が空でも主へフォールバックし、理由を知らせる。有効な従来 strong は維持する（規則2・3）。
- [C-13] `src/turn.almd:112`、`src/agent.almd:898`: 保存する実効レベルをモデルと一組にし、両ループの成功応答から引き継ぐ。`/resume` が次回選んだレベルは送信に使う状態にだけ置き、記録に未送信の値を書かない（規則1・3）。
- [C-18] `src/penned.almd:594`: written のウィンドウなし経路に、従来の使用量・件数による自動圧縮条件を戻す（規則2・3）。
- [C-20] `src/turn.almd:181`: 従来 tools の ID 補完を会話の累積ステップに結び付け、別の応答で補完 ID を使い回さない（規則2・3）。
- [C-21] `src/model.almd:137`: `/resume` で使用可能な記録モデルを選んだ場合にレベルがなければ、移動元から補わず選択モデルの既定に従う。記録モデルが使えない場合の現会話へのフォールバックは維持する（規則2）。

## Items needing a user decision
- [S-2] 同名の定義／従来モデルを Ctrl+S した場合、1. 衝突時だけ専用の経路情報を保存して正しく復元する（推奨）、2. Out of scope: 衝突時は会話内切替だけとし、保存されない旨を画面・仕様に示して永続化を後続へ送る、のどちらにするか。
- このテキストの後に回答があれば従い、回答のない項目は修正しない。

## Not Fixing
- W-1、W-3、W-4、W-5、X-1、X-2、X-3、X-4

## When done
- `openspec validate add-models-json --strict`、`almide check`、`almide test`、`ci/check.sh` を実行し、項目ごとの変更ファイルと結果を報告する。実行制約で動かせない項目は結果を推測せず未検証とする。
- git 操作、`openspec archive`、`openspec sync` は実行しない。
~~~