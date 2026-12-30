## Deep Verification Report: add-models-json

- Verification target: `269fef6fb7ce52d9a455eb339e35642164980080a47e37e24bd02a5c459384c1`..`269fef6fb7ce52d9a455eb339e35642164980080a47e37e24bd02a5c459384c1`（未コミット変更あり。`origin/main` との merge-base からの追跡済み22ファイルと未追跡の実装3ファイル）
- Test command: `almide check`、`almide test`、`ci/check.sh`（`openspec/config.yaml:7`）
- strict validation: `openspec validate add-models-json --strict`（成功、終了コード0）
- Convention registry: None（差分なし、規約検査なし）
- verify1 report: `openspec/changes/add-models-json/verify1.md`（Phase C で初めて参照）
- Mode: normal

### Verdict
FAIL + BLOCKED + UNVERIFIED

アーカイブ不可。認証情報の伏せ字、既定の保存、再開の実装に修正が必要。旧形式と定義モデルが同じ名前を持つ場合の既定の保存形式には利用者の判断が必要。全体テストと隔離の実測も未確認。

### Totals
| Viewpoint | Result |
|---|---|
| strict validation | 成功 |
| test | 成功77 / 失敗0（範囲を絞った14ファイルの実測。全体は未確認）。`almide check` は62ファイル・エラーなし、`bash -n ci/check.sh` と `git diff HEAD --check` は成功 |
| convention check | skipped |
| unverified | 3件 |
| requirements | 意図どおり4 / 19。該当は「プロジェクトの定義を読まない」「モデルの指定」「認証情報の解決」「定義したモデルでの solve」。後者の認証ファイルの安全性は別要件で評価 |
| scenarios | 振る舞いを静的に確認37 / 46、具体的な不一致または文言の矛盾8、隔離の実測未確認1。期待する結果まで検査するテスト28 / 46（ソースの照合であり、統合テストを実行した数ではない） |
| out-of-spec changes | 振る舞いを変える無関係な差分0 / 振る舞いを変えない無関係な差分0。新規パッケージなし |
| seams | 追加10群（Decision あり9 / なし1）、対価が未実現2群。明示的な新規 import は32本（型参照を含む） |
| duplication | 新規の重複7群（下記） |
| tasks | チェック済み36 / 36、未チェック0。チェック済みの機能でも見つかった不一致は下記に計上 |

シナリオ番号は `openspec/changes/add-models-json/specs/model-selection/spec.md` の見出し行。不一致は74・129・162・201・222・234・311・333、隔離の実測未確認は167。残り37件では条件から期待結果への経路を確認した。たとえば、2つの API の振り分け、ツールの `call_id` の往復、終端イベントなしの失敗、共通設定とレベル別設定の合成、Esc による選択の取消、消えたモデルからの再開時の通知と会話維持は、実装にそれぞれ対応する経路がある。

テストは `almide test --ci --locked src/<file>.almd` を `registry`、`direct`、`wire_responses`、`editor_test`、`handover`、`confined`、`sessions`、`model`、`agent`、`penned`、`tools`、`solving`、`watch`、`envfile` に個別実行した。既存のテストやアサーションの根拠のない削除・緩和はなかった。`suite-run.log` は存在せず、他の実行記録を今回の試験結果の代わりには使っていない。

### Seams
| # | Seam | Kind | Location | Matching Decision | Related convention ID | Finding |
|---|---|---|---|---|---|---|
| N-1 | モデル定義・設定のモジュールと JSON 契約 | boundary | `src/registry.almd:14` | Decision 1・2・3・5・12 | None | C-7・C-8・C-9・C-14・C-15・S-2 |
| N-2 | 定義モデルの HTTP/SSE と認証 | boundary | `src/direct.almd:15` | Decision 1・6・7・8 | None | C-1・C-5・C-6・W-3 |
| N-3 | Responses の変換・応答処理 | boundary | `src/wire_responses.almd:11` | Decision 1・4 | None | C-4・C-6 |
| N-4 | `model.Call` による legacy/defined の切替 | extension point | `src/model.almd:18`、`src/model.almd:29` | Decision 1 | None | C-7 |
| N-5 | errand にも独立した切替・待機・完了処理 | boundary | `src/talk.almd:23`、`src/errand.almd:26` | Decision 1（形状差）、Decision 5 | None | S-3 |
| N-6 | golemide への認証ファイルと runner 経由の引渡し | boundary | `src/solving.almd:8`、`src/solving.almd:136` | Decision 8・9 | None | C-2・C-3 |
| N-7 | `solve` の利用可否を `Options`・`Setup`・プロンプトとツールまで伝える経路 | boundary | `src/options.almd:19`、`src/toolkit.almd:45`、`src/agent.almd:410` | Decision 10 | None | C-10・C-11・W-4 |
| N-8 | `/model` と `/thinking` が共有する選択部品と状態型 | boundary | `src/editor.almd:343` | Decision 11 | None | None |
| N-9 | 選択ウィンドウの汎用型パラメータ | abstract type | `src/editor.almd:374` | None | None | S-4 |
| N-10 | 会話記録の `effort` と起動・対話再開の選択 | boundary | `src/sessions.almd:19`、`src/model.almd:89` | Decision 12・13 | None | C-12・C-13・S-1 |

新規依存の内訳: `agent → registry`（1）、`errand → process/model/registry`（3）、`handover → registry`（1、Decision 7）、`model → direct/registry`（2）、`solving → process/registry/direct`（3）、`talk → direct/registry`（2）、`direct → almai.answer/almai.core/almai.live/almai.wire/almai.wire_openai/bytes/env/fs/http/json/process/registry/wire_responses`（13）、`registry → env/fs/json`（3）、`wire_responses → almai.core/almai.wire/json/registry`（4）。テスト側では README の例を CI が読む依存も追加（タスク6.6）。外部パッケージ・サービス依存や fork 元の変更はない。予定された picker の2利用箇所は実現。対価が未実現なのは、切替・待機の重複が残る N-5 と、本番の型が `Row` だけの N-9。

重複7群: モデル送信・待機（S-3）、定義の再解釈（C-7）、`solve` の表示/実行判断（C-11）、起動と `/resume` の優先順位（C-12）、両エンコーダの設定重ね合わせ・思考値（C-6・C-8）、`write` の説明文（W-4）、シェル引用と設定ディレクトリの知識（W-5、同じく既存定義と新規定義の重複）。

### Findings

#### CRITICAL
- **[C-1] 認証情報の伏せ字が応答の出口を覆っていない**
  - Location: `src/direct.almd:418`、`src/direct.almd:449`、`src/direct.almd:464`
  - Evidence: 途中表示と成功応答の内容・推論・ツール呼び出しは伏せ字を通らず、`src/turn.almd:95`・`:152` で会話に記録される。非2xxの本文は先に SSE 用に整形され、改行なしの JSON は空になる。本文が残る経路も、almai v0.6.0 の `core.almd:149` が診断を切り詰めた後に完全一致で置換するので、境界で切れた認証情報は除けない。401 のテストは短い本文だけで、伏せ字と本文消失を区別しない。
  - Unmet condition: 「認証情報を漏らさない」は、画面・記録・書き出しに渡る前に解決値が除かれることを求める。
  - Fix target: Implementation
  - Recommendation: direct の出力境界で認証情報を除去する。エラーは元の診断を短縮前に、成功応答は構造を保ったまま表示・保存に渡す前に処理する。途中表示でも、分割受信した認証値の断片を確定出力に流さない（規則1・3）。
- **[C-2] golemide の認証ファイルが最初から `0600` だと保証されない**
  - Location: `src/solving.almd:155`、`ci/check.sh:1474`
  - Evidence: 認証値を書き込んでから `chmod` し、両方の結果を捨てて起動する。テスト名は `0600` を確認すると言うが、アサーションはファイル個数だけ。
  - Unmet condition: Decision 9 は、認証値を置く時点から `0600` のファイルだけを使うことを求める。
  - Fix target: Implementation
  - Recommendation: 初めから `0600` の一時ファイルにだけ書き、作成・書き込みに失敗したら起動せず片付ける（規則2・3）。
- **[C-3] 対話中の `solve` の生出力が scratch に残る**
  - Location: `src/toolkit.almd:101`、`src/solving.almd:181`
  - Evidence: TUI で `watched` は stdout・stderr をファイルに書き、回収後も削除しない。`solve` の伏せ字は返された文字列だけに適用される。golemide が解決値を診断に含めると、この作業ログには加工前の値が残る。
  - Unmet condition: 認証を渡した子プロセスの生ログが、通常の対話実行で永続的な書き出しにならないこと。
  - Fix target: Implementation
  - Recommendation: `watched` の一時出力を回収後に成功・失敗・中止の各経路で削除し、外に渡す内容は伏せ字済みの結果だけにする（規則1・3）。
- **[C-4] Responses の答えが既定の会話ループで逐次表示されない**
  - Location: `src/penned.almd:161`、`src/waiting.almd:136`
  - Evidence: 既定の written ループは処理中にスピナーだけを出し、`settle` 後に初めて結果を読む。tools ループでも改行が来るまで文を出さない。トークン集計と Esc の中止経路はあるが、逐次表示とは別の条件。
  - Unmet condition: シナリオ74は、既定で使う対話でも答えが届くそばから見えることを求める。
  - Fix target: Implementation
  - Recommendation: Responses の対話結果に限って、未完の行も含め、表示用の答えが増えた分を完了前に描画する。written の制御用 JSON をそのまま画面に出さない（規則1・3）。
- **[C-5] 次の入力が文脈に収まらなくても圧縮せず送信できる**
  - Location: `src/turn.almd:75`、`src/penned.almd:471`、`src/direct.almd:239`、`src/wire_responses.almd:112`
  - Evidence: 両ループが直前の成功応答の使用量だけを見ている。使用量なし、または次の依頼やツール出力で一気に増えた場合はしきい値を越えても圧縮しない。出力上限は空きがなくても Chat が1、Responses が16以上を送る。
  - Unmet condition: 次に送る入力と出力上限が `contextWindow` に収まり、小さいモデルでは上限に達する前にメモへの置き換えが試みられること。
  - Fix target: Implementation
  - Recommendation: `contextWindow` のある定義では次に送る入力の見積もりで圧縮を判断し、圧縮後も API の最小出力を確保できなければ送らず理由を返す。指定済みの圧縮しきい値は維持する（規則1・2）。
- **[C-6] サンプリング設定で送信先 API の保護項目を上書きできる**
  - Location: `src/direct.almd:327`、`src/wire_responses.almd:107`
  - Evidence: 両エンコーダは本文の完成後に任意のキーを重ねるため、Responses の `store: false`、実際のモデル名、両 API の出力上限や互換設定によるフィールドの省略も変更できる。`samplingParams` とレベル別設定の相互上書き自体は正しい。
  - Unmet condition: Decision 4 の保存禁止と、モデル選択・互換設定・文脈上限の結果が最終リクエストに残ること。
  - Fix target: Implementation
  - Recommendation: 各 API の構造・互換・上限を決めるフィールドを共通の合成処理で保護し、それ以外の上書き順は変えない（規則2・3）。
- **[C-7] 実行中に壊れた `models.json` が従来のモデル名扱いになる**
  - Location: `src/registry.almd:366`、`src/model.almd:117`、`src/talk.almd:69`
  - Evidence: `load()` は場所と理由を持つが、`definitions()` がテキストを再解釈して空の一覧に落とす。呼び出しは legacy 経路に入り、設定ファイルの問題は伝わらない。従来形式と同じプロバイダ名の環境設定があれば、異なる接続設定のまま送信できてしまう。
  - Unmet condition: Decision 2 が求める、定義のライブ再読込で壊れた場合の診断付き失敗と、起動時からの壊れたファイルでの旧経路維持を区別すること。
  - Fix target: Implementation
  - Recommendation: 解釈済みの定義と読み取り結果を一度に返し、定義モデルの呼び出しで失った読み取りエラーを伝播する。起動時に利用可能な従来形式のフォールバックは維持する（規則2）。
- **[C-8] 疎な `thinkingLevelMap` で選択肢が欠け、選んだレベルも送られない**
  - Location: `src/registry.almd:297`、`src/registry.almd:336`、`src/direct.almd:309`、`src/wire_responses.almd:94`
  - Evidence: マップが1件でもあると文字列で明記されたレベルだけが残る。シナリオ234の3つの `null` と `max` だけを記した場合、実装は `max` しか出さない。マップなしでは選択肢は出ても、標準 Chat と Responses は未対応づけの値を送らない。設計参照のローカル pi-ai 1.12.0 の `dist/models.js:737` は未指定の通常レベルを許し、`dist/api/openai-responses.js:286` は元のレベルにフォールバックする。
  - Unmet condition: 明示的な `null` と単なる省略が区別され、画面で使うとしたレベルが互換設定の許す場合に送られること。
  - Fix target: Implementation
  - Recommendation: `registry` で省略時の通常レベルとその送信値を決め、両エンコーダで再利用する。`xhigh`・`max` の明示指定要件と `off` の API 別規則は維持する（規則2）。
- **[C-9] 初回の Ctrl+S が設定ディレクトリがないと保存できない**
  - Location: `src/registry.almd:468`、`src/agent.almd:899`、`scripts/install.sh:138`
  - Evidence: インストーラーは `versions` と `bin` だけを作る。一覧には現在の従来モデルも出るが、`save_defaults()` は存在しない `agent/` に一時ファイルを直接書く。
  - Unmet condition: シナリオ201のとおり、新規環境でも保存操作に成功し、次回起動に反映できること。
  - Fix target: Implementation
  - Recommendation: 既定の保存時に親ディレクトリを作ってから書く。エラーのある既存ファイルを上書きしない分岐は維持する（規則1・3）。
- **[C-10] `.env` の読込前に既定・再開・一覧・初期 `solve` を判定する**
  - Location: `src/agent.almd:215`、`src/agent.almd:1090`、`src/agent.almd:1105`、`src/agent.almd:1118`
  - Evidence: `.env` は `chat()` に入ってから読む。選択済みのモデルは後から再評価されないため、案内済みの `.env` 運用で、使える定義が一覧から漏れ、保存・再開時に落とされる。`.env` の `COMIDE_SOLVE_MODEL` は実行側には届くが最初のプロンプトには間に合わない。errand は逆に先に読み込む。
  - Unmet condition: 同じ起動環境で同じ設定を見て、一覧・既定・再開・初期 `solve` を判定すること。
  - Fix target: Implementation
  - Recommendation: 会話が利用する既存の `.env` 読み込みを会話 CLI の前処理に移し、モデル一覧と起動選択より前に済ませる（規則1・3）。
- **[C-11] モデル定義をライブ編集すると `solve` の表示と実行が食い違う**
  - Location: `src/agent.almd:410`、`src/agent.almd:490`、`src/waiting.almd:151`、`src/tools.almd:241`
  - Evidence: `setup_now` は定義を読み直して実行可否を作るが、システムプロンプトとスキーマは `/model`、`/resume`、起動時の `opts.solve_ok` のまま。定義の `api` や `headers` を変えると、次のターンで禁止された `solve` を案内し続ける。
  - Unmet condition: 「使えるモデルだけに solve を示す」の判定が、送信するプロンプト・スキーマ・実行判断で一致すること。
  - Fix target: Implementation
  - Recommendation: 既存の `solve_for` による同じ判定で、各ターンの送信前にプロンプトとツール可否を実行側と同期し、変化時だけ通知する（規則2）。
- **[C-12] `/resume` は `--model` 指定だけで思考レベルの復元も打ち切る**
  - Location: `src/model.almd:89`、`src/registry.almd:520`
  - Evidence: `for_resume()` は `flag_model` が真なら両値を即座に保持する。一方、起動時の再開ではモデルと effort を別々に判定し、同種のモデルなら `--model` 指定時も記録のレベルを使う。
  - Unmet condition: 指定されたフラグだけを優先し、モデルとレベルを独立に復元すること。
  - Fix target: Implementation
  - Recommendation: `/resume` でもモデルの採用判断と effort の優先順位を分離し、起動時の再開と同じ条件を使う（規則2）。
- **[C-13] 新しい会話でも実際に使った暗黙の思考レベルを記録しない**
  - Location: `src/agent.almd:301`、`src/agent.almd:521`、`src/sessions.almd:39`
  - Evidence: `Options.effort` の空文字が保存される一方、送信では定義モデルの既定レベルに解決される。後から既定を変更すると、記録が旧形式と同じ扱いになり、同じ会話・モデルでも別レベルで再開する。
  - Unmet condition: 新しい会話で実際に使ったレベルが再開時に戻り、欠落を許す旧記録と区別されること。
  - Fix target: Implementation
  - Recommendation: 会話内の選択状態を変えず、記録には保存時のモデルで実際に使うレベルを渡す。旧記録の読取は維持する（規則1・2）。
- **[C-14] 起動時の通知が未対応項目の値を表示し、ほかの未対応項目を黙って落とす**
  - Location: `src/registry.almd:147`、`src/registry.almd:160`、`ci/check.sh:1173`
  - Evidence: 通知に `api` と `thinkingFormat` の生の値を補間し、未反映項目の検出はモデル直下の3キーと `thinkingFormat` に限る。CI はキーが出ないことは見るが、未対応 `api` の生値が出ることを期待している。
  - Unmet condition: 通知には未反映項目の名前と理由だけを出し、設定値を出さないこと。
  - Fix target: Implementation
  - Recommendation: 判定した項目名と固定の理由だけで通知し、対象外と明記した項目を除いて未対応キーを取りこぼさない。通知のテストも値ではなく項目名を期待する（規則1・2）。
- **[C-15] 複数の対話から既定を保存すると別のキーの更新を失う**
  - Location: `src/registry.almd:468`
  - Evidence: 読取・変更・rename が一体ではない。二つの対話で片方がモデル、もう片方が思考レベルを保存する際に同じ内容を読んでいると、後から rename した方が相手の更新を消す。同一ミリ秒なら一時ファイル名も同じ。
  - Unmet condition: `settings.json` で保存対象でないキーの値を変えないこと。
  - Fix target: Implementation
  - Recommendation: 同じ settings ファイルへの保存について読取から置換までを排他し、相手の変更を含む最新の内容をもとに対象キーだけ変更する（規則1・3）。

#### WARNING
- **[W-1] 一致するテストがない、または結果の一部しか測っていないシナリオがある**
  - Location: `src/registry.almd:689`、`ci/check.sh:1050`、`:1096`、`:1345`、`:1399`、`:1498`、`:1604`
  - Evidence: シナリオ26・41・57は実際の利用経路の無警告・非実行・従来接続先を比較しない。74・129は逐次表示・中止・実際の圧縮を測らない。146・151は選択後の状態や無送信を測らない。162・167は会話側の401到達や対象ファイルの隔離を確実に検査しない。196・201・206は現在値と保存値の両方を見ない。244は送信の代わりに保存 effort を比較する。277・289・294・311は純粋関数や旧データ読込にとどまる。354は同一接続先で ID だけを変える。既に振る舞いが不適合なものは対応する CRITICAL / SPEC に計上した。
  - Fix target: Implementation
  - Recommendation: 既存の偽サーバー・PTY テストで、条件だけでなく送信・非送信、現在値と保存値、接続先の変化をそれぞれアサートする。
- **[W-2] `--help` と README の表記が実際の設定契約とずれる**
  - Location: `src/agent.almd:1022`、`README.md:116`、`README.ja.md:115`
  - Evidence: `--help` は定義モデルにも `PROVIDER:MODEL` と案内するが、実装は `PROVIDER/ID`。両 README はプロバイダからの上書きを全項目でキーごとと読めるが、`headers`・`compat` 以外の辞書は定義の値を選ぶ。レベル別 `samplingParams` が共通設定に重なる処理とは別。
  - Fix target: Documents only
  - Recommendation: `--help` の定義モデル例を `/` に直し、両 README でプロバイダ／モデル間とレベル別設定の合成範囲を分けて書く（規則2）。
- **[W-3] HTTP 開始エラーに一時ファイルの後始末がない**
  - Location: `src/direct.almd:401`
  - Evidence: ストリーム用のファイルを作った後で `http.start()` が同期エラーを返すと、削除を行う `finish`・`abandon` に渡すハンドルが作られない。
  - Fix target: Implementation
  - Recommendation: そのエラー分岐で空のストリームファイルを削除する。
- **[W-4] `solve` を除外する処理が `write` の説明文の完全一致に依存する**
  - Location: `src/tools.almd:47`、`src/tools.almd:85`
  - Evidence: 説明文にある一節を別の場所に複製して置換する。片方だけを変更すると除外モードに案内が残る。現在の文言ではテストが通る。
  - Fix target: Implementation
  - Recommendation: `write` の基本説明に、利用可能時だけ同じ場所で `solve` の案内を足す。
- **[W-5] 引用関数と設定ディレクトリの知識が分散している**
  - Location: `src/solving.almd:134`、`src/toolkit.almd:71`、`src/registry.almd:360`、`src/confined.almd:151`
  - Evidence: 引用関数は同じ本体。設定パスと隔離の拒否対象は別リテラルで、片方だけを変える場合にずれる。現行の値との不一致は見つかっていない。
  - Fix target: Implementation
  - Recommendation: 引用には既存関数を使い、設定パスと読取拒否には同じディレクトリ定義を使う。
- **[W-6] 適用サマリーが実物送信を未実行とも実行済みとも記録している**
  - Location: `openspec/changes/add-models-json/apply-summary.md:217`、`:232`、`:238`
  - Evidence: 前の段階の「了承待ち」と、後から追記した2モデル実行済みの結果が同じ節にあり、最終状態が矛盾する。
  - Fix target: Documents only
  - Recommendation: 最後に記録した実測結果を残し、途中段階の了承待ち記述は履歴だと分かるようにする。

#### SPEC
- **[S-1] 旧記録の思考レベルの規定が従来モデルについて矛盾する**
  - Location: `openspec/changes/add-models-json/specs/model-selection/spec.md:287`、`:311`
  - Evidence: 起動規定は保存した思考レベルを定義モデルに限る。一方で旧記録のシナリオはモデルを限定しない。旧形式の従来モデルでは後者だけを満たすと互換性が崩れる。Decision 5 と現実装は従来モデルへの自動適用を明示的に除外している。
  - Fix target: spec
  - Recommendation: 旧記録のシナリオを、定義モデルには保存した既定、従来モデルには従来の既定と明記する（規則2）。
  - Ruling: decided
- **[S-2] 同じ provider/id の定義と従来モデルを区別して保存できない**
  - Location: `openspec/changes/add-models-json/specs/model-selection/spec.md:189`、`:265`、`src/registry.almd:437`、`:447`
  - Evidence: 選択時は `provider:model` と `provider/model` を区別するが、どちらも同じ `defaultProvider` と `defaultModel` に保存され、Decision 12 は `/` の定義を優先して読む。従来モデルを Ctrl+S で保存しても、次回は別の接続先になりうる。pi 互換の3キーだけで両者を区別する規定がない。
  - Fix target: spec
  - Question: 同名の両経路があるとき、従来モデルも選択どおりに永続保存するため、awamoride 専用の識別情報を追加してよいか。
  - Options: 1. **経路を保存する（推奨）**: 衝突時だけ私用の識別フィールドに経路を保存し、既存の pi 用キーは維持する。両経路の既定を復元でき、保存形式は互換キーと識別情報の併用になる。2. **Out of scope**: 両経路を区別する永続保存は次の変更に回し、衝突時は会話だけ切り替わり既定が保存されないことを仕様・画面で明示する。保存の重複は増えない。
  - Ruling: needs user decision
- **[S-3] errand の独立した送信振り分けが Decision 1 と一致しない**
  - Location: `src/talk.almd:49`、`src/model.almd:117`、`openspec/changes/add-models-json/design.md:45`
  - Evidence: Decision 1 は `model.start` の中に経路差を閉じるが、errand は別に定義の取得・振り分け・待機・中止・完了変換を持つ。タスク5.3は `talk` に変換をつなぐことを求めるが、判定とライフサイクルの二重実装は要求しない。
  - Fix target: Implementation
  - Recommendation: errand 側の独立した経路判定と待機処理を、既存のモデル呼び出し経路に寄せる。errand 固有の時間制限・legacy effort・`COMIDE_FAKE` は維持する（規則4）。
  - Ruling: decided
- **[S-4] picker の本番利用が1型だけなのに汎用型を公開している**
  - Location: `src/editor.almd:374`、`src/editor_test.almd:60`
  - Evidence: `window_of[A]` の本番呼出側は `Row` だけ。もう一つの `Int` はテストデータで、Decision 11 に汎用化の判断はない。
  - Fix target: Implementation
  - Recommendation: `window_of` を picker の `Row` 用に限定し、既存のスクロールの検査は `Row` を使って維持する（規則4）。
  - Ruling: decided

#### SUGGESTION
なし。

### Findings Not Counted
- **[X-1] Ctrl+P、費用計算、推論内容の引継ぎ**（reference: SUGGESTION / reason: Next candidates）
  - Location: `openspec/changes/add-models-json/proposal.md:36`、`openspec/changes/add-models-json/tasks.md:145`
  - Reason: 提案とフォローアップがこの変更の対象外と明記する。実装不足として数えず、必要なら独立した変更で扱う。

### Unverified Items
- **[U-1] `almide test` 全体**
  - Reason: `src/mcp.almd:230` のテストが Python の子プロセスを実行する。このセッションでは間接実行も禁止されており、全体は起動していない。個別77件は成功したが全体の代替ではない。
  - Needs: Python 実行が許可された環境の全体実行、または指紋一致の `suite-run.log`。
- **[U-2] `ci/check.sh` 全体（HTTP・PTY 統合を含む）**
  - Reason: `ci/check.sh:47`、`:1012`、`:1338` などが Python と Python 製 HTTP/PTY 補助を実行する。同じ制約で全体を起動していない。シェル構文検査は成功した。
  - Needs: Python 実行が許可された環境の全体実行、または指紋一致の `suite-run.log`。
- **[U-3] `--confined` からのモデル設定読取拒否の実測**
  - Reason: `command -v nautra` と `printenv NAUTRA` は該当なし。`src/confined.almd:221` の拒否リスト単体テストは成功したが、実際に対象ファイルを拒否する検査は現行の CI にない。タスク9.1の環境条件付き検査なので未完了タスクには数えない。
  - Needs: nautra と試験用の無害な設定を備えた環境で、対象ディレクトリに対する拒否を確認する。

### Intent Comparison
no intent.md。`proposal.md` の Why / What Changes を基準とした。3新規モジュール、CLI・表示、セッション、`solve` と認証、README と CI は各計画項目に対応する。`openspec/` の成果物は逆引き差分に含めていない。

### Comparison with verify1
- 二重解釈の指摘は採用する。ただし単なる効率の提案ではなく、読み取りエラーの握りつぶしと誤った経路選択を確認したため C-7 とした。
- `19/19`・`46/46` は実装箇所の存在と振る舞いの一致を分けていなかった。例えば、`store: false` の初期値は存在するが最後の上書きで変わり、401 の出力にキーがないという確認は本文を読まずに捨てた場合にも通る。
- 36件にチェックがあること、strict の成功、nautra の実測がないことは一致。タスク10.3については適用時の記録があるため、利用者の新たな了承を取らず実物送信を再実施していない。verify1 の過去の全体テスト実績は今回の実行結果に加えていない。
- 以上により verify1 のアーカイブ可判定は採らない。

### Next Steps
- FAIL: 下の項目だけを apply で修正し、このレポートを指定して再検証する。
- BLOCKED: S-2 の回答を下の指示の後に追記する。
- UNVERIFIED: 実行可能な環境で未検証項目を確認し、全体スイートの結果を引き継ぐなら指紋を先頭に置いた `suite-run.log` を対象ディレクトリに用意する。

### Fix Instructions
~~~text
/skill:openspec-apply-change add-models-json
深い検証のうち以下だけを修正する。この一覧にない修正・リファクタリング・テスト追加を行わない。intent.md は変更しない。

## Decisions
- [S-1] `openspec/changes/add-models-json/specs/model-selection/spec.md:311`: 旧記録への保存済みレベル適用を定義モデルに限定し、従来モデルは従来の既定と明記する（規則2）。
- [S-3] `src/talk.almd:49`: 定義の切替・待機・完了を既存のモデル呼び出し経路に寄せ、errand の時間制限・legacy effort・`COMIDE_FAKE` を維持する（規則4）。
- [S-4] `src/editor.almd:374`: 選択ウィンドウを `Row` に限定し、スクロールの検査に `Row` を使う（規則4）。

## Fix implementation
- [C-1] `src/direct.almd:418`: エラーは短縮前、成功応答は表示・記録前に伏せ字を適用し、途中表示にも分割された認証値を流さない（規則1・3）。
- [C-2] `src/solving.almd:155`: 初めから `0600` のファイルにだけ認証情報を書き、失敗時は起動せず片付ける（規則2・3）。
- [C-3] `src/toolkit.almd:101`: `watched` の一時出力を回収後に削除し、solve から外に渡る出力は伏せ字済みのものだけにする（規則1・3）。
- [C-4] `src/penned.almd:161`: Responses の対話で答えを逐次描画し、written の制御用 JSON は表示しない（規則1・3）。
- [C-5] `src/direct.almd:239`: 定義モデルでは次の入力見積もりで圧縮を判断し、圧縮後も API の最小出力が入らなければ送らない（規則1・2）。
- [C-6] `src/wire_responses.almd:107`: 各 API の構造・互換・上限のフィールドをサンプリング設定の上書きから保護する（規則2・3）。
- [C-7] `src/registry.almd:366`: 解釈結果と診断を一度に返し、定義モデルの呼出時に読み取りエラーを伝播する。起動時の旧経路は維持する（規則2）。
- [C-8] `src/registry.almd:297`: マップの省略と `null` を区別し、通常レベルの既定送信値を両 API で共有する（規則2）。
- [C-9] `src/registry.almd:468`: 初回保存で親ディレクトリを作成し、読めないファイルの保護は維持する（規則1・3）。
- [C-10] `src/agent.almd:1090`: 既存の `.env` 読込をモデル一覧と起動選択の前にする（規則1・3）。
- [C-11] `src/agent.almd:410`: リクエスト前に `solve` の表示・スキーマを実行可否と同じ判定に合わせ、変化時だけ知らせる（規則2）。
- [C-12] `src/model.almd:89`: `/resume` のモデルと effort の優先順位を分離し、起動時の再開と同じ条件にする（規則2）。
- [C-13] `src/agent.almd:301`: 会話に実際に使うレベルを記録し、旧記録の読取は維持する（規則1・2）。
- [C-14] `src/registry.almd:147`: 未反映項目の名前を漏れなく示し、通知に生値を出さない。通知の期待値もこれに合わせる（規則1・2）。
- [C-15] `src/registry.almd:468`: 設定の読取から置換までを排他し、最新の内容の対象キーだけ保存する（規則1・3）。

## Fix documents
- [W-2] `src/agent.almd:1022`、`README.md:116`、`README.ja.md:115`: 定義モデルの区切りを `/` と案内し、どの項目をどの段階でキーごとに合成するか明示する。
- [W-6] `openspec/changes/add-models-json/apply-summary.md:232`: タスク10.3の途中段階と最終実測を区別する。

## Items needing a user decision
- [S-2] 同名モデルの経路を区別する専用の識別情報を追加してよいか。1. 経路を保存する: 衝突時だけ識別情報を足し、pi のキーは維持する（推奨）。2. Out of scope: 識別の永続化は次の変更に回し、衝突時は会話内だけ切り替えたことを明示する。
- このテキストの後に回答がある場合はそれに従い、回答のない項目は修正しない。

## Not Fixing
- Next candidates: W-1、W-3、W-4、W-5、X-1

## When done
- `openspec validate add-models-json --strict`、`almide check`、`almide test`、`ci/check.sh` を実行可能な環境で実行し、指摘ごとに修正ファイルと結果を報告する。
- git 操作、`openspec archive`、`openspec sync` は実行しない。
~~~