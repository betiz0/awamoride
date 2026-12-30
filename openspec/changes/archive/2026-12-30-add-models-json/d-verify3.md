## Deep Verification Report: add-models-json

- Verification target: `269fef6fb7ce52d9a455eb339e35642164980080a47e37e24bd02a5c459384c1`..`269fef6fb7ce52d9a455eb339e35642164980080a47e37e24bd02a5c459384c1`（未コミット変更: あり。既定ブランチ `origin/main` との merge-base。追跡済み22ファイル、未追跡の実装3ファイル）
- Test command: `almide check`、`almide test`、`ci/check.sh`（`openspec/config.yaml:7`）
- strict validation: `openspec validate add-models-json --strict`（成功、終了コード0）
- Convention registry: None
- verify1 report: None
- Mode: reverification（previous report: `openspec/changes/add-models-json/d-verify2.md`）

### Verdict
FAIL + BLOCKED + UNVERIFIED

アーカイブ不可。前回の未解消19件のうち5件を解消、14件が残存（うち C-13 は悪化）。新規の停止条件は、モデル定義を使わない会話にも適用された圧縮・表示の変更2件。`almide check` と実行できた単体197件は成功したが、全体スイートは未検証。

### Totals
| Viewpoint | Result |
|---|---|
| strict validation | 成功1・失敗0 |
| test | 成功197・失敗0。`almide test --ci --locked <file>` と MCP の安全な4ケース中3ケースではなく、Python を使わない MCP **4ケース**の個別実行の合計（53呼び出し）。`almide check`: 62ファイル、エラー0。`bash -n ci/check.sh`、`git diff HEAD --check`: 成功 |
| convention check | skipped |
| unverified | 3件 |
| requirements | 全19件。前回の指摘がある経路・停止条件を再判定。全件の適合数は再集計していない |
| scenarios | 全46件。少なくともモデル指定・逐次表示・保存・再開・未反映項目診断に不適合あり。テストの実効性を含めた全件再集計はしていない |
| out-of-spec changes | 振る舞い変更2件（C-18、C-19）／非振る舞い変更0件 |
| seams | 9群（Decision あり9／なし0）。対価未実現1群（C-11） |
| duplication | 追加の重複2群を確認（圧縮判断の二重実行、written の表示用解析と確定解析の二重化）。以前の重複は W-4・W-5 を参照 |
| tasks | チェック済み36 / 36、未チェック0。未達の振る舞いは各指摘。10.1の全体スイートは今回未検証、10.2は成功。10.3は適用時の記録あり。今回、実サービスには再送していない |

集計: CRITICAL 11、WARNING 5、SPEC 1（needs user decision）、SUGGESTION 0。前回も同じ HEAD 上の未コミット変更を見ており、当時の作業ツリーを復元できない。`git diff <previous HEAD>` と未追跡ファイルで実装全体を読み、前回の指摘箇所と修正経路を再判定した。増分を確認できない箇所は前回の結論を引き継いだ。停止条件はその制限と別に数えた。

### Seams
| # | Seam | Kind | Location | Matching Decision | Related convention ID | Finding |
|---|---|---|---|---|---|---|
| N-1 | モデル定義・設定の読込と解決 | boundary | `src/registry.almd:29` | Decision 1・2・3・5・12 | None | C-7・C-14・S-2 |
| N-2 | 定義モデルの認証と HTTP/SSE | boundary | `src/direct.almd:435` | Decision 1・6・7・8 | None | C-1・C-5・W-3 |
| N-3 | Responses の入出力変換 | boundary | `src/wire_responses.almd:103` | Decision 1・4 | None | C-4 |
| N-4 | モデル経路切替と errand の共有入口 | extension point | `src/model.almd:134` | Decision 1・5 | None | C-7 |
| N-5 | golemide への認証引き渡し | boundary | `src/solving.almd:159` | Decision 8・9 | None | C-11・C-17 |
| N-6 | solve 可否とプロンプト・実行の接続 | boundary | `src/agent.almd:418` | Decision 10 | None | C-11・W-4 |
| N-7 | `/model` と `/thinking` 共用 picker | boundary | `src/editor.almd:343` | Decision 11 | None | None |
| N-8 | 会話記録の effort と再開判断 | boundary | `src/sessions.almd:19` | Decision 12・13 | None | C-12・C-13 |
| N-9 | 設定の読み取りから rename までの排他 | boundary | `src/registry.almd:540` | Decision 12 | None | W-8 |

依存定義に差分なし。`start_errand` は既存の振り分けに引数を渡す入口で、別の実装切替点を作っていない。

### Findings

#### CRITICAL
- **[C-1] 成功応答の伏せ字が途中表示・構造・呼び出し対応を保てない（未解消）**
  - Location: `src/direct.almd:178`、`:192`、`:201`、`:532`、`src/penned.almd:245`、`src/convo.almd:16`
  - Evidence: 成功 SSE の外側を解析してから処理するようになったが、末尾候補の比較に末尾を取る `take_end` ではなく末尾を落とす `drop_end` を使う。Almide 0.71.3 の REPL で `string.drop_end("prefix", 3)` は `pre`、`take_end` は `fix` と確認。一般の回答末尾にまたがる未確定部分は止められない。また written の本文は内側が制御 JSON なのに解析前に文字列置換され、認証値が制御キーなどと重なれば正常な応答が変わる。ツール ID の単純置換は、異なる ID が同じ伏せ字になるため複数呼び出しの対応を保てない。
  - Unmet condition: 生の認証値を公開せずに、途中表示と確定表示で同じ本文を扱い、制御構造とツール呼び出しの一意な対応を保つこと。
  - Fix target: Implementation
  - Recommendation: 途中表示では実際の末尾に対する未確定判定を行い、確定応答では内側の制御構造も解析した上で公開文字列を伏せる。伏せる ID は衝突しない置換にして結果との対応を保つ（規則1・3）。
- **[C-4] Responses の written 側では長文の逐次表示と重複防止が成立しない（未解消）**
  - Location: `src/penned.almd:110`、`:170`、`:202`、`:256`、`:497`、`:626`、`src/waiting.almd:143`
  - Evidence: tools 側は改行前の文字を出すようになった。written 側はプロンプト自身が長文・コードに使うよう指示する `@body:answer` を途中表示から切り捨て、対応する本文ブロックを最後まで表示しない。短文でも終了直前に出した増分は `shown` に入らないため、`answer` がその分を再表示する。`analysis` の探索は JSON の階層を追わず、ネストした同名キーを表示用として扱える。
  - Unmet condition: written の既定応答形式でも表示用本文だけが先に見え、確定表示は既出部分を繰り返さないこと。
  - Fix target: Implementation
  - Recommendation: `said` の応答形式に沿って最上位の表示フィールドと参照先本文だけを段階的に取り出し、終了直前を含む表示済み範囲を確定描画に渡す（規則1・3）。
- **[C-5] written の圧縮判定は作業中に追加された入力を見ない（未解消）**
  - Location: `src/penned.almd:558`、`:564`、`:583`、`src/direct.almd:435`、`src/turn.almd:91`、`:158`
  - Evidence: tools 側は送信直前にツール定義と追加の発言も見るようになったが、written 側は `with_told` の前に圧縮を判断する。長い会話がしきい値直前にあり、待機中に追加された発言で超えると圧縮されない。出力の下限分も残らなければ `direct.start` で送信拒否となる。tools 側にも実送信前とその前段の二重判定があり、同じ会話でメモ化を続けて試せる。
  - Unmet condition: 両ループとも、追加情報を反映した直後の送信内容で先にメモ化を判断すること。
  - Fix target: Implementation
  - Recommendation: 判定を各ループの送信直前に寄せ、追加済みメッセージと実際のツール定義に対して一度だけ行う（規則2・3）。
- **[C-7] 壊れたファイルは従来の slash 形式をまだ止める（未解消）**
  - Location: `src/registry.almd:265`、`src/model.almd:60`、`src/agent.almd:169`、`:425`
  - Evidence: コロン付き ID、`@cf/`、`cli/claude` の一部は救われたが、`openrouter/anthropic/claude-sonnet-4` は依存の `almai` v0.6.0 が明示的にテストしている従来名。`OPENROUTER_API_KEY` があっても、壊れた `models.json` があると `is_defined_spec` が真になり `model.endpoint_of` は `live.endpoint` に進まない。solve も同じ誤分類を使い、起動時・モデル切替時・送信前でエラーの扱いがまだ別々。
  - Unmet condition: 定義モデルの読込異常を知らせつつ、実際に使える従来名の会話・errand・solve はその異常だけを理由に止めないこと。
  - Fix target: Implementation
  - Recommendation: 読込失敗時は名前の文字面だけでなく既存経路での解決結果を使い、その経路判定を会話・errand・solve で共有する（規則1・2）。
- **[C-11] solve の状態は持ち越すが、認証取得は同じ定義を使わない（未解消）**
  - Location: `src/agent.almd:418`、`:431`、`:577`、`src/solving.almd:137`、`:187`
  - Evidence: `one_turn` は `Talk` を返すようになり、判定変更とプロンプトが次の依頼に残る。可否と専用名も `setup_now` 内では同じ読込。一方、実行に渡すのは定義名のみで `defined_env` が再読込する。応答待ちに定義が消えると、プロンプトでは使えるまま、専用名だけを渡して接続先と認証を渡さず起動する。API が Responses に変わってもここで再判定はしない。
  - Unmet condition: 依頼ごとの solve 提示・専用名・実行用接続設定が同じ定義で決まること。
  - Fix target: Implementation
  - Recommendation: `setup_now` で判定した定義を既存の `Setup` 経由で実行へ渡し、認証の解決は実行時のまま、設定だけは再読込しない（規則2・3）。
- **[C-12] `/resume` は `--model` だけで記録レベルを落とす（未解消）**
  - Location: `src/model.almd:105`、`:110`、`src/registry.almd:597`、`:634`
  - Evidence: 共通の `effort_for` に移したが、`for_resume` は `flag_model` が真なら `taken_usable` を必ず偽のまま渡す。利用可能な定義モデル A の `high` の会話を別の定義モデル B に `--model` 固定して開くと、起動時の再開は `high`、対話中の `/resume` は既定または現在値となる。
  - Unmet condition: `--model` だけを固定した場合も、思考の優先判定は再開入口で一致すること。
  - Fix target: Implementation
  - Recommendation: 元のモデルの利用可否と採用するモデル名を別に判定し、起動時と `/resume` が同じ前提を `effort_for` に渡す（規則2）。
- **[C-13] 送信前に再推定したレベルで保存し、利用者の指定も上書きする（悪化）**
  - Location: `src/agent.almd:585`、`:588`、`:535`、`:926`、`src/waiting.almd:159`、`src/model.almd:134`
  - Evidence: 保存直前の再読込はなくなったが、送信側が定義を再読込してさらに寄せ直すため、判定と送信の間や複数ステップの途中で定義が変われば保存値と送信値は一致しない。さらに `one_turn` は寄せた値を `opts.effort` に上書きする。`xhigh` から `max` に寄るモデルで一度送った後、両方を許すモデルへ移ると `xhigh` に戻らない。Decision 5 は指定を保持する。
  - Unmet condition: セッション内の希望レベルを保持し、記録の実効レベルは実際に成功したモデル呼び出しから受け取ること。
  - Fix target: Implementation
  - Recommendation: `opts.effort` は指定として残し、呼び出しで確定した実効レベルだけを既存の呼び出し・応答経路から保存側へ渡す（規則1・2）。
- **[C-14] Responses の Chat 専用互換項目を使ったことにする（未解消）**
  - Location: `src/registry.almd:150`、`:172`、`:178`、`:278`、`src/wire_responses.almd:103`
  - Evidence: 未対応 API の理由が固定文になり、`golemide_reason` から API の生値が消えた。一方 `applied_compat` の Responses 分岐は `COMPAT_KEYS` 全体を選ぶ。Responses は `compat.supportsUsageInStreaming` や `compat.maxTokensField` を読まないが、これらは通知されない。Chat では Decision 6 が通知不要とした `supportsDeveloperRole` と `supportsStore` を逆に通知する。
  - Unmet condition: API ごとに反映できない項目だけを値なしで知らせ、Decision 6 の例外を守ること。
  - Fix target: Implementation
  - Recommendation: 適用される項目と通知不要の例外を分け、送信 API に応じて未反映項目の名前だけを列挙する（規則2）。
- **[C-17] 認証ファイルの CI は実ファイルを確実に特定できない（未解消）**
  - Location: `src/solving.almd:162`、`ci/check.sh:1441`、`:1452`、`:1481`、`:1496`
  - Evidence: プレフィックスは正しくなったが、固定した `/tmp` 全体を検索し、共通の作り物キーに最初に一致したファイルを採用する。別の一時ディレクトリを使う環境では実ファイルを拾わず、並列実行では別の呼び出しのファイルを拾える。`TMPDIR=/dev/shm` で既存の設定保存テストを `strace` し、Almide が一時領域を `/dev/shm` に切り替えることを確認した。CI を実行して失敗を採取したわけではない。
  - Unmet condition: runner の有無にかかわらず、その呼び出しが実際に使ったファイルの 0600 と終了後の不存在を検査すること。
  - Fix target: Implementation
  - Recommendation: 呼び出しごとの専用一時領域を用意してその中だけを検索し、観測した一件のモードと削除を照合する（規則2・3）。
- **[C-18] 定義を使わない会話にも新しい圧縮トリガーがかかる（新規・停止条件）**
  - Location: `src/turn.almd:75`、`:91`、`:158`、`src/penned.almd:564`、`openspec/changes/add-models-json/design.md:141`
  - Evidence: HEAD の両ループでは前回の使用量だけで判定していた。現在は legacy でも次の入力のバイト数見積もりでメモ化を追加で始める。`contextWindow` 未指定時は調整しないという Decision 7 に反し、長い入力を送る既存会話に別のモデル呼び出しと会話の置換を追加する。
  - Unmet condition: `contextWindow` のない経路に、新しい見積もり由来の自動メモ化を加えないこと。
  - Fix target: Implementation
  - Recommendation: 追加の見積もり判定は `contextWindow` を指定したモデルに限り、それ以外は前回使用量と既存のしきい値を使う（規則2）。
- **[C-19] legacy の tools 会話まで逐次表示の形式を変える（新規・停止条件）**
  - Location: `src/waiting.almd:36`、`:143`、`:151`、`src/convo.almd:43`
  - Evidence: HEAD は全行が届いてから `convo.answer_lines` で表示しており、Markdown の描画と行頭が揃う。現実装は呼び出し種別を区別せず `io.print` に生の差分を渡す。`models.json` の無い既存 tools 会話でも、回答本文の装飾と行の揃え方が変わる。逐次表示の追加対象は spec の Responses シナリオ。
  - Unmet condition: Responses の増分表示を追加しても、従来 tools 経路の行単位表示を変えないこと。
  - Fix target: Implementation
  - Recommendation: 新しい増分描画を Responses の呼び出しに限定し、他の呼び出しは従来の描画を維持する（規則1・2）。

#### WARNING
- **[W-1] CI の確認対象が実際の応答・送信値と一致しない（未解消）**
  - Location: `ci/check.sh:1096`、`:1105`、`:1407`、`:1425`、`ci/fake-model.py:25`
  - Evidence: 401 は `reply-1.json` だけを準備するが、同じサーバーで errand の次に会話を走らせる。後者には未設定の2件目として 500 が返り、会話側の 401 を確かめられない。`cf` の effort は `COMIDE_FAKE` で記録値を比べるだけで送信値ではない。solve の切替用モデルは同じ接続先・同じキーで、切替前の呼び出しも比較しない。疎な通常レベルの単体例はあるが、疎なマップを実送信経路では確かめない。今回直した部分についても途中表示の時系列・ライブ編集に対応するアサーションは見当たらない。
  - Fix target: Implementation
  - Recommendation: 既存のテストで、会話が受け取ったステータス、送信ペイロード、切替前後の実際の設定、確定前の表示を直接比較する。
- **[W-3] HTTP 開始の同期エラーでは空の一時ファイルを消さない（未解消）**
  - Location: `src/direct.almd:450`–`:457`
  - Evidence: 作成後に `http.start` が `err` を返す分岐は `Call` を作らず、`finish` と `abandon` のファイル削除に届かない。実際の同期エラーは今回誘発していない。
  - Fix target: Implementation
  - Recommendation: 同期エラーを返す前に作成済みのファイルを削除する。
- **[W-4] `solve` を外すときの `write` 説明が完全一致に依存する（未解消）**
  - Location: `src/tools.almd:47`、`:85`
  - Evidence: 説明本体と削除対象が同じ文言を別々に持ち、説明だけ変えると `solve` の案内が残る。現時点のテストは成功した。
  - Fix target: Implementation
  - Recommendation: `write` の説明を作る箇所で、利用可能時だけ `solve` の案内を加える。
- **[W-5] 引用処理と設定ディレクトリの知識が二重（未解消）**
  - Location: `src/solving.almd:133`、`src/toolkit.almd:71`、`src/registry.almd:416`、`:465`、`src/confined.almd:146`
  - Evidence: 引用関数は同じ処理。設定を読む場所と隔離側で保護する場所は別の文字列にあり、いずれも片方だけ変えると整合しなくなる。
  - Fix target: Implementation
  - Recommendation: 引用は既存の関数を参照し、設定の参照先と保護対象は同じパス定義を使う。
- **[W-8] 排他の Decision は実装と待機・解放の説明がずれる（新規）**
  - Location: `openspec/changes/add-models-json/design.md:210`、`src/registry.almd:531`、`:577`
  - Evidence: 新しい Decision 12 は外部 `rmdir` と「20 間隔」と書くが、実装は `fs.remove`、再試行間隔は20 ms。既存の単体を `strace` し、作成・rename・プロセス自身の rmdir システムコールを確認した。プロセス間競走は今回測っていない。
  - Fix target: Documents only
  - Recommendation: Decision 12 の対価を、外部 `mkdir` と `fs.remove`、20 ms 間隔で最大2秒の取得待ちという記述に揃える（規則2）。

#### SPEC
- **[S-2] 同名の定義／従来モデルを保存時に区別できない（未解消）**
  - Location: `openspec/changes/add-models-json/specs/model-selection/spec.md:201`、`:265`、`src/registry.almd:495`、`:511`
  - Evidence: 保存キーには区切りの種類が入らず、読み取りは常に定義モデルを優先する。同名の従来モデルを Ctrl+S すると、次の起動で別の接続先になる。どちらの方針を採るかの回答は確認できない。
  - Fix target: spec
  - Question: 同名の従来モデルを保存する場合、pi のキーを維持しながら awamoride 専用の識別情報を加えてよいか。
  - Options: 1. **経路を保存する（推奨）**: 衝突時だけ経路を記録し、両経路を正しく復元する。既存3キーとの併存が衝突時だけ残る。2. **Out of scope**: 衝突時は会話内の切り替えだけ行い、保存されないと画面と仕様に明記する。設定形式は増えず、衝突時の永続化は後続変更に残る。
  - Ruling: needs user decision

#### SUGGESTION
なし。

### Resolved Previous Findings
| 前回ID | 判定 | 根拠 |
|---|---|---|
| C-10 | 解消 | `src/agent.almd:1117`–`:1128` が `.env` を一覧と通常起動の分岐前に読み、一覧は `direct.check` の存在確認だけで終わる。環境変数を読む単体は成功。CLI 統合は未実行。 |
| C-16 | 解消 | `src/talk.almd:33` と `src/model.almd:143`、`:153`。共通の振り分け後の従来呼び出しに空の session と effort が渡る。旧経路と同じく `almai` は空の session を非永続に扱う。 |
| W-2 | 解消 | `README.ja.md:115`–`:119` にモデル側の値が優先と明記。 |
| W-7 | 解消 | `README.md:140` と `README.ja.md:140` に旧記録の定義モデル／従来モデルの違いを明記。 |
| S-5 | 解消 | `openspec/changes/add-models-json/design.md:197`–`:214` に競合で更新が消える理由、待機・異常終了の代価、撤回条件を追加。細部の表記は W-8。 |

残った前回指摘は同じ ID で掲載した。C-1・C-4・C-5・C-7・C-11・C-12・C-14・C-17 は一部改善、C-13 は指定の保持に回帰あり、W-1・W-3・W-4・W-5・S-2 は残存。前回解消済みの項目は原則引き継ぎ、今回の変更と直接交差する箇所のみ確認した。

### Findings Not Counted
- **[X-1] 巡回選択・費用計算・推論内容の引き継ぎ**（reference: SUGGESTION / reason: Next candidates）
  - Location: `openspec/changes/add-models-json/proposal.md:34`、`openspec/changes/add-models-json/tasks.md:145`
  - Reason: 今回の対象外。必要なら独立した変更として扱う。

### Unverified Items
- **[U-1] `almide test` 全体**
  - Reason: `src/mcp.almd:230` の1ケースが Python を子プロセスとして起動する。セッションの実行制約で全体を走らせず、そのケース以外を個別実行した。
  - Needs: Python 実行が許可された環境での全体実行、または指紋が一致する `suite-run.log`。
- **[U-2] `ci/check.sh` 全体（HTTP・PTY・認証ファイル）**
  - Reason: `ci/check.sh:37`、`:47`、`:1012`、`:1338` から Python が実行される。構文検査は通過、指紋付きログはない。
  - Needs: 実行可能な環境での全体実行、または指紋が一致する `suite-run.log`。
- **[U-3] `--confined` の読み取り拒否の実測**
  - Reason: `command -v nautra` と `printenv NAUTRA` は出力なし・終了コード1。`src/confined.almd:221` の拒否リスト検査は成功したが、実行時の拒否は測っていない。タスク9.1は nautra がある環境を条件にする。
  - Needs: nautra が使える環境で無害なファイルを用意し、対象ディレクトリの読み取りが拒否されることを確認する。

### Intent Comparison
no intent.md。`proposal.md` の Why / What Changes が基準。設定・CLI・送信・再開・solve・文書／テストは対応する。定義を使わない経路に広がった振る舞いは C-18・C-19 に計上した。

### Comparison with verify1
レポートの引数指定がないため省略した。

### Failure Patterns
認証値の伏せ字が出力境界の一部にしかない | review, apply | 解析の前後と途中表示の各境界で秘密を保持せず、それでも構造とツールの対応が壊れないことを確認する。 | C-1
応答のストリームと表示用の答えを混同する | review, apply | 短文と別ブロックの長文で、実際に出た表示の範囲が確定表示へ引き継がれることを確認する。 | C-4
実送信より少ない入力で容量を判断する | review, apply | 待機中の追加発言まで反映した送信直前の入力を、圧縮判定にも使う。 | C-5
設定の読込失敗を空一覧と混同する | review, apply | 壊れた定義の下で旧名の別名形式も実際の既存ルーターに照らして確認する。 | C-7
設定の利用可否を読込前に決める | review, apply | 一覧と通常起動の両方で既存の環境入力が選択判定前に読まれることを確認する。 | C-10
表示・ツール定義・実行可否の決定元がずれる | review, apply | 提示時に決めた設定を実行にも使い、応答待ちの再読込で別の経路にしない。 | C-11
独立したフラグの優先順位が一方に巻き込まれる | propose, review, apply | `--model` だけと `--effort` だけを指定する組合せを全再開入口で比べる。 | C-12
保存値が実効値と一致しない | review, apply | 希望値を上書きせず、成功した送信の実効値だけを記録へ渡す。 | C-13
未対応項目の診断に入力値を出す | review, apply | 診断を項目名と固定理由に限定し、送信分岐ごとの適用項目と照合する。 | C-14
共通化で従来経路の呼び出し条件が変わる | review, apply | dispatch を共用するときも旧経路の永続化・既定引数を元の呼び出しと照合する。 | C-16
検査が実際に使った一時ファイルを見ていない | review, apply | 呼び出しごとの一時領域で対象を一意にし、その同じファイルの権限と後始末を確かめる。 | C-17

### Next Steps
- FAIL: 指定箇所のみ apply で修正し、再検証する。
- BLOCKED: S-2 の方針を修正指示の後に追記する。
- UNVERIFIED: 実行可能な環境で残りの検査を実行し、指紋付き `suite-run.log` を対象変更に置いて再検証する。

### Fix Instructions
~~~text
/skill:openspec-apply-change add-models-json
深い検証のうち以下だけを修正する。一覧にない修正・リファクタリング・テスト追加は行わない。intent.md は変更しない。

## Fix implementation
- [C-1] `src/direct.almd:178`: 実際の末尾を用いて途中表示の未確定部分を保留する。確定側では制御構造を解析した上で公開文字列を伏せ、置換する呼び出し ID は一意に保つ（規則1・3）。
- [C-4] `src/penned.almd:202`: 最上位の表示用フィールドと参照本文だけを段階的に表示し、終了直前を含む表示済み範囲を確定描画に渡す（規則1・3）。
- [C-5] `src/penned.almd:564`、`src/turn.almd:158`: 送信の直前に、追加発言とツール定義を含む実入力を使って一度だけ圧縮を判断する（規則2・3）。
- [C-7] `src/model.almd:60`: 定義の読込失敗時に利用可能な従来モデルを維持する。会話・errand・solve で同じ経路判定を使う（規則1・2）。
- [C-11] `src/solving.almd:137`: `Setup` の判定に使った定義を実行へ渡し、実行側では設定を再読込せず認証だけ解決する（規則2・3）。
- [C-12] `src/model.almd:105`: 元のモデルの可否と使用するモデル名を分け、思考優先判定に同じ条件を渡す（規則2）。
- [C-13] `src/agent.almd:585`: 希望レベルは保持し、実際の呼び出しで確定したレベルを既存の応答経路から保存側へ渡す（規則1・2）。
- [C-14] `src/registry.almd:178`: API ごとの適用項目と通知不要項目を区別し、未反映項目は名前だけ知らせる（規則2）。
- [C-17] `ci/check.sh:1441`: 呼び出しごとの専用一時領域で実ファイルを特定し、runner 有無で 0600 と後始末を照合する（規則2・3）。
- [C-18] `src/turn.almd:75`、`src/penned.almd:564`: `contextWindow` があるモデルだけ新しい入力見積もりでメモ化し、他の経路は既存の使用量判定を保つ（規則2）。
- [C-19] `src/waiting.almd:143`: 増分描画を Responses 呼び出しに限定し、他は従来の行単位描画を保つ（規則1・2）。

## Fix documents
- [W-8] `openspec/changes/add-models-json/design.md:210`: 外部 `mkdir` と `fs.remove`、最大2秒・20 ms間隔の待ちに説明を揃える。

## Items needing a user decision
- [S-2] 同名の定義／従来モデルがある場合、1. 衝突時だけ専用識別情報を保存する（推奨）、2. Out of scope: 会話内だけ切り替え、保存されない旨を画面・仕様で示す、のどちらにするか。
- このテキストの後に回答があれば従い、回答がない項目は修正しない。

## Not Fixing
- Next candidates: W-1、W-3、W-4、W-5、X-1

## When done
- `openspec validate add-models-json --strict`、`almide check`、`almide test`、`ci/check.sh` を実行可能な環境で実行し、項目ごとの変更ファイルと検証結果を報告する。
- git 操作、`openspec archive`、`openspec sync` は実行しない。
~~~