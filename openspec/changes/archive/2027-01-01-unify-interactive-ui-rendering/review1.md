## Collection Log

- 対象：`unify-interactive-ui-rendering`（Phase 1、前回レビュー指定なし）
- OpenSpec：`2.5.0`
- schemaName：`spec-driven`
- planningHome.root：`/home/betiz/projects/awamoride`
- changeRoot：`openspec/changes/unify-interactive-ui-rendering/`
- `skip_specs` / `retire_capabilities`：ともに未指定
- `openspec/config.yaml`：context あり、追加 rules なし
- convention registry：no convention registry
- `openspec status --change unify-interactive-ui-rendering --json`：全成果物が `done`。実装タスクは 0/9 完了。
- `openspec instructions`：proposal・specs・design・tasks の全4件を取得し、レビュー基準に適用。
- `openspec validate unify-interactive-ui-rendering --strict`：成功。
- `openspec list --json`：ほかの active change なし。
- A・B、C・D、F を並列レビューし、親レビューで根拠を再確認。

### 読み取ったファイル

| 区分 | ファイル |
|---|---|
| change 全文 | `.openspec.yaml`、`proposal.md`、`design.md`、`tasks.md`、`specs/interactive-ui-rendering/spec.md` |
| プロジェクト設定 | `openspec/config.yaml` |
| 関連既存仕様 | `openspec/specs/terminal-input-box/spec.md`、`openspec/specs/model-selection/spec.md` の関連要件 |
| 実装・テスト | `src/editor.almd`、`src/editor_test.almd`、`src/term.almd`、`src/ui.almd`、`src/textbox.almd` |
| 呼び出し側 | `src/agent.almd`、`src/asking.almd`、`src/openspec.almd` |
| 検証経路 | `ci/pty-drive.py`、`ci/input-box.py`、`ci/check.sh` の関連箇所 |

現行 `openspec/specs/interactive-ui-rendering/spec.md` は存在しない。新規 capability として整合している。

既存実装の探索範囲は `src/`、`ci/`。検索語は `frame`、`redrawn`、`wipe`、`paint`、`drawing`、`erase`、`window_start`、`window_of`、`menu`、`pick_lines`、`input_size`、`fit`、`single_line`、`paste`、`RESIZE`、`scrollback`、`editor.pick`、`editor.choose`、`editor.prompt`。

### 成果物の更新順

対象 change のコミット履歴がないため、`ls -l` で確認。

| 順番 | 成果物 | 更新時刻 |
|---|---|---|
| 1 | proposal.md | 12/31 08:24 |
| 2 | spec.md | 12/31 08:25 |
| 3 | design.md | 12/31 08:26 |
| 4 | tasks.md | 12/31 08:27 |

上流成果物の後発更新はない。

## validate Result

**no report**

```text
Change 'unify-interactive-ui-rendering' is valid
```

ERROR・WARNING・INFO はすべて0件。終了コード0。

## Intent Comparison

no intent.md

スコープ基準は `proposal.md` の Why / What Changes。

- 5画面の動的描画統一、行の増加防止、会話ログの保持、既存操作の維持は基準に含まれる。
- 会話ログ自体の描画統一、応答待ち表示の統一、操作体系の変更は対象外。
- intent.md の行数制限は適用対象外。

## Seams

| # | Seam | Kind | Source (place in an artifact) | Matching Decision | Related convention ID | Finding |
|---|---|---|---|---|---|---|
| N-1 | `prompt`・`choose`・`pick` と端末描画処理の間に置く共通動的レンダラー | boundary | design Decision 1、tasks 1.1・2.1・2.2 | Decision 1: 共通の静的 `Frame` と動的レンダラー | None | R-7 |
| N-2 | fork 元由来の `src/editor.almd` の描画経路変更 | fork-source change | proposal Impact、tasks 1.1～3.1 | Decision 1～5 | None | R-7 |

`menu_frame()`、`pick_frame()` は既存 `Frame` を生成する画面別実装であり、独立した拡張点には数えない。

新規パッケージ、外部サービス、公開抽象型、登録 API の追加はない。

## Findings

### [R-1] Blocker | C5・E3・D3

- Target: `design.md` Decision 4 / Risks、`specs/interactive-ui-rendering/spec.md`「前の入力は置き換え、行を増やさない」「画面を閉じるときはその画面だけ消す」、`tasks.md` 1.3・2.3
- Problem: 幅縮小時にも既存 `wipe()` が前回画面だけを完全に消せるという前提が、実装と一致しない。
- Evidence: 「その画面が描画した行だけを消去」「既存 `wipe()` の規則が保たれること」
- Compared with: `src/editor.almd:257–264` は `cols < width` の場合、前回描画行数ではなく現在の端末高さを使用し、カーソルより上へ戻らず下方向へ消去する。`openspec/specs/terminal-input-box/spec.md:25` は縮小時のカーソルより上の残像と端末自身が履歴へ送った行を明示的に許容している。
- Confidence: confirmed
- Ruling: mechanical
- Fix direction: 現行入力欄の縮小時の保証を維持したうえで、一覧・確認画面では縮小後の再描画と即時終了でも会話を消さず、旧画面を追加で蓄積しないための消去位置・範囲を設計し、対応する検証を明記する。(rule 1)

通常の 80×24 → 35×20 のリサイズで到達するため、まれな構成として除外できない。

### [R-2] Blocker | B5・C5・D3

- Target: `design.md` Decision 3、`tasks.md` 1.2、`specs/interactive-ui-rendering/spec.md`「各再描画は現在の端末サイズに合わせ、折り返さない」
- Problem: 検索欄などの外部入力を `ui.fit()` で切るだけでは、貼り付けられた改行や端末制御文字による追加行・描画位置の破壊を防げない。
- Evidence: 「質問・選択肢・検索欄・操作ガイドを `ui.fit()` で端末幅に収める」
- Compared with: `src/term.almd:192–209` は貼り付け改行を保持し、`src/editor.almd:489–490` はそれを `p.written` に追加する。`src/ui.almd:59–74` の幅計算と切り詰めは制御文字を無害化しない。通常入力欄は `src/textbox.almd:99–105` の `single_line()` を利用している。
- Confidence: confirmed
- Ruling: mechanical
- Fix direction: 検索文字列や表示用の質問・選択肢・ラベルを、既存 `textbox.single_line()` で表示時に単一行化してから幅を制限し、装飾を適用する。改行・制御文字を含む貼り付けで描画行数と選択動作が崩れない検証を追加する。(rule 3)

単なる特殊文字の表示品質ではなく、通常の複数行貼り付けで行数管理が破綻し、端末制御にも影響する問題。

### [R-3] Major | C5・E3

- Target: `design.md` Context / Decision 1・2・3、`tasks.md` 1.1・1.3
- Problem: 折り返し抑制の担当と端末寸法を取得するタイミングが実装および成果物間で一致していない。
- Evidence: 「`paint()` は折り返し抑制」「画面ごとのループで毎回 `input_size()`」「共通動的レンダラーが毎回 `term.input_size()` を取り」
- Compared with: `src/editor.almd:88–93,271–279` では `paint()` ではなく `redrawn()` が `?7l` / `?7h` を出力する。また、設計図の `redraw_frame(position, frame, clear)` に渡す `Frame` は寸法取得済みでなければ組み立てられない。
- Confidence: confirmed
- Ruling: mechanical
- Fix direction: 共通描画経路で再描画ごとに寸法を一度取得し、同じ寸法で Frame 組み立てと消去を行い、共通出力処理が折り返し抑制・復元を担当する順序に統一する。(rule 2)

### [R-4] Major | B4・B5・E3

- Target: `specs/interactive-ui-rendering/spec.md`「収まらない高さは選択中やカーソルの行を含めて切り取る」、`design.md` Risks、`tasks.md` 1.2
- Problem: 低い端末の具体的な境界と、検索欄・選択行を同時に表示できない場合の優先順位、検索結果0件時の表示が定義されていない。
- Evidence: 「低い端末」「末尾に近づく」「最低でも現在行と選択行は残す」
- Compared with: `src/editor.almd:508–520` には検索欄と `nothing matches` の表示があり、`src/term.almd:100–103` は高さ1も有効な寸法として扱う。現行入力欄は候補を出せない高さで候補操作を無効にする。
- Confidence: confirmed
- Ruling: mechanical
- Fix direction: 高さ1行・2行と一覧が収まらない具体例を明記し、一覧では選択行、0件では該当なし表示、通常入力ではカーソル行を優先する。候補を表示できない入力欄は既存仕様を維持し、1.2 に対応する検証を加える。(rule 1)

### [R-5] Major | B4・D3・E2

- Target: `specs/interactive-ui-rendering/spec.md`「統一後も `/model` と入力欄を使う」、`tasks.md` 2.2
- Problem: `/model` の Tab と入力欄の Tab の役割が混同され、期待結果が検証可能になっていない。
- Evidence: 「`/model` で Tab・Enter・Esc を使い」「補完・確定・取消し・送信・履歴移動は統一前と同じ結果になる」
- Compared with: `src/editor.almd:486–505` の `pick_key()` は Tab を処理せず、状態を維持する。`openspec/specs/terminal-input-box/spec.md:149–167` の Tab 補完は入力欄の機能である。
- Confidence: confirmed
- Ruling: mechanical
- Fix direction: `/model` の Tab は状態不変、Enter は会話内の確定、Esc は取消しと明記し、入力欄の Tab 補完・履歴移動・送信とは別のシナリオと検証に分ける。(rule 1)

### [R-6] Major | D3・A5

- Target: `tasks.md` 2.3・3.2、`proposal.md` Impact
- Problem: PTY 出力の記録だけでは、画面とスクロール履歴の双方で旧画面の蓄積や会話順序の破壊がないことを判定できない。
- Evidence: 「`ci/pty-drive.py` を使い」「行が増えないこと」「既存行が消えないこと」
- Compared with: `ci/pty-drive.py:40–53` は生の端末出力を記録するだけである。`ci/input-box.py:104–111,183–209` には既に画面・履歴・リサイズ境界を再現して検証する仕組みがある。
- Confidence: confirmed
- Ruling: mechanical
- Fix direction: 既存の画面再現処理を再利用し、`/model` の上下10回、35桁への縮小、縮小直後の終了、許可確認と `/thinking` の描画について、画面・履歴・会話順序を検証することを明記し、変更する検証ファイルを Impact に含める。(rule 4)

### [R-7] Major | F2・C1

- Target: `design.md` Decision 1 / Migration Plan
- Problem: 共通レンダラーと fork 元の描画経路変更について、継ぎ目を追加しない代替案と撤去条件が記録されていない。
- Evidence: N-1、N-2。「既存の `redrawn()` を一般化」「消去規則の重複も消える」。absent (searched: Decisions、Risks、Migration Plan の代替案・撤去条件)
- Compared with: `src/editor.almd:271–279,389–412,525–548` に共通化対象の3経路が存在する。
- Confidence: confirmed
- Ruling: mechanical
- Fix direction: Decision 1 に既存関数を直接呼び出して共通レンダラーを置かない案との比較、間接化のコストと削減する重複箇所、fork 元の変更を含めた共通化の撤去条件を記録する。(rule 4)

Decision 自体は存在するため、未記録の継ぎ目による Blocker ではなく、記録不足の Major とする。

### [R-8] Major | F4・D4

- Target: `design.md` Decision 3 / Migration Plan、`tasks.md` 1.2・3.1
- Problem: 新しい行組み立てと既存 `menu()`・`pick_lines()`・`window_of()` の置換関係が未定義で、同責務の実装が残る可能性がある。
- Evidence: 「`menu_frame()` と `pick_frame()` の純粋な行組み立てを追加」「`drawing()` と `erase()` を削除」
- Compared with: `src/editor.almd:414–423,471–482,508–521` に既存の組み立て・一覧範囲計算がある。`src/editor_test.almd:63–67` は `window_of()` の動作を既に検証している。
- Confidence: estimated（新旧処理の併存は確定していないが、置換・再利用の指示がない）
- Ruling: mechanical
- Fix direction: 既存 `menu()` と `pick_lines()` を Frame 生成処理へ改修し、既存の範囲計算を再利用して同責務の旧実装を残さないことを明記する。既存テストの保証を維持する。(rule 4)

### [R-9] Major | C3

- Target: `design.md` Migration Plan
- Problem: ロールバック先が変更前の描画構成と矛盾している。
- Evidence: 「元に戻す」「5画面は常に同じ経路でロールバックする」
- Compared with: 同ファイル Context および `src/editor.almd` では、変更前は入力欄系と一覧系の2経路である。
- Confidence: confirmed
- Ruling: mechanical
- Fix direction: ロールバックは共通化変更を一括で戻し、変更前の2経路と既存テストを復元する手順に修正する。(rule 4)

### [R-10] Minor | B10

- Target: `specs/interactive-ui-rendering/spec.md`「対話入力画面は共通の動的描画規則を使う」
- Problem: シナリオの期待結果に、外部から観測できない内部処理の共用条件が混入している。
- Evidence: 「画面ごとの独自の消去処理は使われない」
- Compared with: `openspec instructions specs` は内部実装ではなく観測可能な振る舞いの記述を要求している。
- Confidence: confirmed
- Ruling: mechanical
- Fix direction: シナリオは5画面での置換位置・残像・終了後の表示結果を記述し、単一経路の実装制約は design と tasks で維持する。(rule 2)

### [R-11] Minor | C1

- Target: `design.md` Decision 5
- Problem: 既存の純粋キー処理を維持する判断に、比較した代替案の記載がない。
- Evidence: 「既存の純粋キー処理はそのまま使う」。absent (searched: Decision 5 の代替案)
- Confidence: confirmed
- Ruling: mechanical
- Fix direction: キー処理も描画処理と同時に再編する案を退けた理由を、既存操作仕様の維持と変更範囲の観点から短く記録する。(rule 2)

## Findings Not Counted

なし。

`tasks.md` のアーカイブはチェックボックス外の `Workflow follow-up` に記載されており、実装タスクや追加機能としては数えない。

## User Decisions

None

既存操作の維持、描画統一、会話ログの保護という proposal の基準により、すべて修正方向を決定できる。

## Viewpoint Check

| 区分 | no problem | 指摘あり |
|---|---|---|
| A | A1、A2、A3、A4、A6 | A5 |
| B | B1、B2、B3、B6、B7、B8、B9、B11、B12、B13 | B4、B5、B10 |
| C | C2、C4 | C1、C3、C5 |
| D | D1、D2、D5、D6、D7 | D3、D4 |
| E | E1 | E2、E3 |
| F | F1、F3 | F2、F4 |

- F5・F6：convention registry が存在しないためスキップ。
- 新規 capability の Purpose、Scenario 見出し、既存名称との衝突、他 change との競合について、アーカイブ時の仕様欠落につながる問題は見つからなかった。

## Summary

**Implementation start: NO**

| 判定項目 | 結果 |
|---|---|
| Blocker | 2件：R-1、R-2 |
| Major | 7件：R-3～R-9 |
| Minor | 2件：R-10、R-11 |
| Findings Not Counted | 0件 |
| needs decision | なし |
| Seams | 2件：N-1、N-2。ユーザー判断対象なし |
| validate | PASS |

共通レンダラーへ統一する方針自体は妥当。ただし、**既存 `wipe()` の縮小時の保証を過大評価していることと、検索欄への貼り付けによる追加行・制御文字を防げないこと**が着手を止める理由となる。

### Unconfirmed items

- convention registry が存在しないため、依存方向の規約適合性は未確認。
- 読み取り専用レビューのため、Almide テスト、PTY 再現、CI は未実行。実際の端末での描画結果は未測定。
- `openspec instructions` の取得失敗、archive merge conflicts の確認不能通知はない。

## Fix Instructions

```text
/opsx-update unify-interactive-ui-rendering

レビュー指摘のうち以下の項目だけを change の成果物に反映してください。
記載のない変更は行わず、intent.md は作成・変更しないでください。

## Fix artifacts

- [R-1] design.md Decision 4 / Risks、specs/interactive-ui-rendering/spec.md、tasks.md 1.3・2.3：既存 wipe() は幅縮小時に前回描画範囲だけを完全消去する保証がない。現行入力欄の縮小時の保証を維持し、一覧・確認画面では縮小後の再描画と即時終了で会話を消さず旧画面を追加蓄積しない消去位置・範囲と検証を明記する。(rule 1)

- [R-2] design.md Decision 3、specs/interactive-ui-rendering/spec.md、tasks.md 1.2：ui.fit() だけでは貼り付け改行と端末制御文字を防げない。検索文字列・質問・選択肢・ラベルを表示時に既存 textbox.single_line() で単一行化し、幅制限後に装飾する。改行と制御文字を含む貼り付けで描画行数と選択動作が崩れない検証を追加する。(rule 3)

- [R-3] design.md Context / Decision 1・2・3、tasks.md 1.1・1.3：折り返し抑制の担当と寸法取得順序を訂正する。共通描画経路で寸法を一度取得し、同じ寸法で Frame 組み立てと消去を行い、共通出力処理が折り返し抑制と復元を担当する。(rule 2)

- [R-4] specs/interactive-ui-rendering/spec.md、design.md Risks、tasks.md 1.2：高さ1行・2行、一覧が収まらない場合、検索結果0件の具体的な表示と検証を記載する。一覧では選択行、0件では該当なし表示、通常入力ではカーソル行を優先し、候補を表示できない入力欄は既存仕様を維持する。(rule 1)

- [R-5] specs/interactive-ui-rendering/spec.md、tasks.md 2.2：/model の Tab は状態不変、Enter は会話内の確定、Esc は取消しと明記する。入力欄の Tab 補完・履歴移動・送信とは別のシナリオと検証に分ける。(rule 1)

- [R-6] tasks.md 2.3・3.2、proposal.md Impact：PTY の生出力だけではなく既存の画面再現処理を再利用し、/model の上下10回、35桁への縮小、縮小直後の終了、許可確認と /thinking の描画について、画面・履歴・会話順序を検証する。変更する検証ファイルを Impact に含める。(rule 4)

- [R-7] design.md Decision 1：共通レンダラーを置かず既存関数を直接呼ぶ代替案との比較、間接化のコスト、削減する重複箇所、fork 元の変更を含めた撤去条件を記録する。(rule 4)

- [R-8] design.md Decision 3 / Migration Plan、tasks.md 1.2・3.1：既存 menu() と pick_lines() を Frame 生成処理へ改修し、既存の範囲計算を再利用して同責務の旧実装を残さないことを明記する。既存テストの保証を維持する。(rule 4)

- [R-9] design.md Migration Plan：ロールバックは共通化変更を一括で戻し、変更前の2経路と既存テストを復元する手順に修正する。(rule 4)

- [R-10] specs/interactive-ui-rendering/spec.md：共通描画シナリオは5画面の置換位置・残像・終了後の表示結果で記述し、単一経路の実装制約は design と tasks で維持する。(rule 2)

- [R-11] design.md Decision 5：キー処理も同時に再編する案を退けた理由を、既存操作仕様の維持と変更範囲の観点から記録する。(rule 2)

## When done

- スコープ基準は proposal.md の Why / What Changes とする。基準から到達できない変更は追加せず、次候補として報告する。
- openspec validate unify-interactive-ui-rendering --strict を実行し、項目ごとの変更ファイルと結果を報告する。
- git 操作、openspec archive、openspec sync は実行しない。
```

読み取り専用レビューを完了しました。成果物・実装コードは変更していません。