## Deep Verification Report: unify-interactive-ui-rendering

- Verification target: c9b2e87d607df07010d235e1232d098db11f47964e4ae59596bf7f85a225df3f..c9b2e87d607df07010d235e1232d098db11f47964e4ae59596bf7f85a225df3f (uncommitted changes: yes)
- Test command: `almide check`、`almide test`、`ci/check.sh`（最後の全体 CI は U-1）
- strict validation: `openspec validate unify-interactive-ui-rendering --strict`（成功）
- Convention registry: None（no convention registry、基準からの変更なし）
- verify1 report: `openspec/changes/unify-interactive-ui-rendering/verify1.md`
- Mode: normal

### Verdict
FAIL + UNVERIFIED

80桁で81桁分のガイドが折り返す原因は解消された。旧描画経路は削除され、通常の再描画は同じ寸法で消去と描画を行う。一方、3行時のカーソル、終了時の出力、選択表示に問題があり、画面再現テストの一部は求めた結果を検査していない。現状ではアーカイブ不可。

### Totals
| Viewpoint | Result |
|---|---|
| strict validation | 成功 |
| test | `almide check` 62ファイル・エラー0、`almide test` 成功237 / 失敗0（50ファイル、全てWASM）。全体CIは別記 |
| convention check | skipped |
| unverified | 1件（U-1） |
| requirements | 意図どおり 3 / 6（第3・5・6要件。第1・2・4要件に反例） |
| scenarios | 挙動確認 10 / 13、実質的なテスト 7 / 13。テスト内容と実行可否は別集計 |
| out-of-spec changes | 挙動変更あり 1 / なし 0 |
| seams | 追加1（Decisionあり1 / なし0）、対価未実現0 |
| duplication | 新たな重複4群（C-1、C-4、W-3の2群） |
| tasks | チェック済み9 / 9、未チェック0。3.2の検査実装に欠落、3.3の全体CIは今回未検証 |
| findings | CRITICAL 5 / WARNING 5 / SPEC 2（decided 2、needs user decision 0）/ SUGGESTION 0 |

`spec-driven` の4成果物は完備。既定ブランチ `main` との merge-base は HEAD と同じ。実装差分は `src/editor.almd`、`src/editor_test.almd`、`ci/input-box.py` の3ファイル。未追跡の対象変更内の計画・作業記録は実装差分に含めず、過去の実行記録を今回の成功には算入していない。`git diff --check` は成功。

シナリオ別照合（番号は `specs/interactive-ui-rendering/spec.md` の出現順。○は条件から期待結果までを確認、△は部分確認または反例あり）：

| # / シナリオ | 挙動 | テスト | 根拠 |
|---|---|---|---|
| 1 5画面を開く | ○ | ○ | `src/editor.almd:129–178,266–278,388–398,564–575` の全入口が `redraw_frame` を通る。`ci/input-box.py:192–241,309–324,342–361` が各画面の一意性を検査 |
| 2 5画面を閉じる | △ | △ | `src/editor.almd:166–173,403–405,578–583`。消去後の出力にC-2。通常終了後の全行の残存検査がない（W-2） |
| 3 80桁超のガイド | ○ | ○ | `src/editor.almd:557` は字下げ込み81桁を本文78桁までに省略。`src/editor_test.almd:298–304,328–344` の幅・折り返し抑制検査と画面のガイド数検査 |
| 4 縮小後の上下 | ○ | △ | `src/editor.almd:251–260,569–572` は縮小時に旧offsetを使わず、次回から新Position。`ci/input-box.py:244–268` は再描画回数と残存行全体を検査しない（C-5） |
| 5 貼り付け | ○ | △ | `src/term.almd:194–222` → `src/editor.almd:503–507,535–540`。生の検索値と表示値を分離。`src/textbox.almd:99–105` で制御文字を空白化。C-5、S-2参照 |
| 6 80桁で10回移動 | ○ | △ | `src/editor.almd:81–91,252–270` が旧行を消してから折り返しを止めた新画面を出す。`ci/input-box.py:192–203` は1回の描画だけでも通る（C-5） |
| 7 会話の上でEnter | △ | △ | `src/editor.almd:578–583` で通常ラベルなら会話は保たれるが、C-2の反例。`ci/check.sh:1725–1729` はモデル変更のみで画面・履歴は比較しない |
| 8 縮小直後の終了 | △ | ○ | `src/editor.almd:578–583` は終了時も再計測。Esc側は `ci/input-box.py:156–166` が会話順・取消結果・ガイド消去を比較。Enter側はC-2の反例 |
| 9 1行で末尾 | ○ | ○ | `src/editor.almd:488–498,541–546`、`src/editor_test.almd:82–100,328–345` で選択移動・末尾1行の保持 |
| 10 2行で0件 | ○ | ○ | `src/editor.almd:545–549` は質問と該当なしの2行。`src/editor_test.almd:346–352` は高さ上限と該当なしを検査 |
| 11 80×4で候補なし | ○ | △ | `src/editor.almd:61–76,156–165` で `listed=false`、通常キーに戻る。`ci/input-box.py:335–339` は履歴遷移を検査しない（W-2） |
| 12 モデルのキー | ○ | ○ | `src/editor.almd:503–523`、`src/agent.almd:995–1005`、`src/editor_test.almd:35–70,82–100` でTabの不変・Enter・取消・保存を区別 |
| 13 入力欄のキー | ○ | ○ | `src/editor.almd:308–379`、`src/editor_test.almd:8–22,102–113,146–174` で補完・履歴・送信を検査 |

タスク1.1〜1.3・2.1〜2.3・3.1は描画、キー処理、消去、旧関数削除の実体を確認。2.3の結果1行はC-2。3.2は `ci/check.sh:651` から既存の呼び出しで到達するが、検査の一部が未実装（C-5）。3.3は現環境での再実行制約をU-1にのみ算入。`tasks.md:21–23` はチェックボックス外の後続作業。既存テストの削除・期待値緩和・skip追加はなく、従来の `capture` の切り出し式は `replayable` にそのまま移動。テスト用の偽応答はモデルだけで、描画対象自体を差し替えていない。キー関数・待機行・応答完了処理・保存形式・外部依存に変更なし。同期的なキー処理で再描画ごとの寸法取得が1回であることを確認した。終了時の取得は別操作。動的出力の折り返し解除は `repaint` が同一文字列に含める。

### Seams
| # | Seam | Kind | Location | Matching Decision | Related convention ID | Finding |
|---|---|---|---|---|---|---|
| N-1 | fork元の入力欄と選択UIの間に共通描画処理を置き、既存テストを拡張 | fork-source change | `src/editor.almd:88–91,266–278,393–396,569–572`、`src/editor_test.almd:30,289–370` | Decision 1: 共通の静的 `Frame` と動的レンダラー（寸法・行・終了はDecision 2〜4） | None | W-1（記述のみ） |

既存の `Frame`、`Position` を再利用し、3入口の消去・折り返し制御・カーソル復元は一つになった。`import-comide` にあるエディタとそのテストの一体の変更として集計した。新しいパッケージ、公開抽象型、登録口、依存方向はない。専用重複検査は見当たらず、追加関数名と主要識別子の検索後に実装を比較した。

### Findings

#### CRITICAL
- **[C-1] 高さ3行の非空一覧でカーソルが検索欄に戻る**
  - Location: `src/editor.almd:488–497,551–558`、`src/editor_test.almd:333–344`
  - Evidence: 高さ3では `room=0`。`window_of` は1件に補正して選択行を添字2に描くが、別計算の `start` は `sel+1` となり `Frame.line=1`。`paint` が1行上がり、次の消去の基点にもこの値を使う。高さ3のテストは行番号が範囲内であることと末尾項目がどこかにあることしか見ない。Decision 3が避けたはずの範囲計算の重複が実際に違う結果を返している。
  - Unmet condition: 表示範囲と復元先が同じ選択行を指す必要がある。
  - Fix target: Implementation
  - Recommendation: `start` の再計算を削り、非空時は `visible` の先頭が返した絞り込み後の添字から選択行の相対位置を求める。既存の高さ3の検査で `f.lines[f.line]` が選択行であることを確認する（rule 2）。

- **[C-2] 画面を消した直後の結果が折り返し、ラベルの制御文字もそのまま端末に届く**
  - Location: `src/editor.almd:403–405,578–583`、`src/asking.almd:43`、`src/turn.almd:349`、`src/agent.almd:957–963`、`src/registry.almd:170`
  - Evidence: `wipe` の直後に元の質問・選択肢・ラベルを `println` する。35桁で許可の2番を選ぶと `  ⎿ Run this command? Yes, and stop asking this session` は55桁。さらにモデル定義の `name` はラベルに入り、一覧では無害化されるのにEnter確定後は生の改行や画面消去用ESC列が出る。`ui.dim` は装飾だけで無害化しない。縮小直後も同じ。出力式はbaseにもあるが、終了処理は今回の変更対象で、Decision 4・タスク2.3が結果1行を明示し、新規deltaの会話保持も破れる。
  - Unmet condition: 終了後の結果は選択値自体を変えず、現在幅の安全な1行として会話を保持しなければならない。
  - Fix target: Implementation
  - Recommendation: 両終了経路で、終了時に取得済みの幅を使い、結果の各表示文字列を `single_line` に通し、接頭辞・区切りも含めて結果が識別できる1行に収めてから装飾して出力する。選択値と会話本文は変更しない（rule 2）。

- **[C-3] 色付き端末で選択ラベルと注記の強調を仕様外で削除した**
  - Location: `src/editor.almd:528–532`、基準 `src/editor.almd:515–516`、`src/ui.almd:23–27`
  - Evidence: 旧 `pick_lines` は選択中の有効ラベルをシアン、注記を淡色にしていた。新 `pick_row` は矢印だけを色付けし、有効ラベルと `current` 等の注記は全て無装飾で返す。`/model` を色ありで開くだけで変わる。Decision 3は幅制限後に装飾する指示で、強調をなくす判断ではない。挙動を変える未計画差分に該当する。
  - Unmet condition: 幅計算から装飾を除いても、従来の選択と注記の視覚的区別は残る必要がある。
  - Fix target: Implementation
  - Recommendation: 単一行化・幅制限後に残るラベル部分と注記部分に、従来の選択色と淡色をそれぞれ適用する。ANSIを幅計算に戻さない（rule 1）。

- **[C-4] 一覧と確認メニューの固定部分が幅制限をすり抜ける**
  - Location: `src/editor.almd:418–434,528–545,557`、`src/term.almd:98–103`、`src/ui.almd:64–73`
  - Evidence: 正の幅に下限補正はない。16桁で該当なしになると固定の `  nothing matches` は17桁。8桁では許可選択行の接頭辞だけで8桁あり、`max(1, width - 8)` がさらに本文を1桁出す。番号が2桁になる場合も固定8桁の控除では足りない。低い画面用と通常用の両方に同じ計算がある。折り返し禁止は右端での文字の欠落を防がない。端末縮小後も描画行自体を現寸法に収める第2要件に反する。
  - Unmet condition: 空結果、接頭辞、選択番号を含めた行全体の表示幅が現在の正の端末幅以下でなければならない。
  - Fix target: Implementation
  - Recommendation: 高さにかかわらず同じ選択行整形を用い、固定部も含む装飾前の実表示幅で収める。余白が足りない時は字下げを削り、選択印・該当なしの内容を優先し、残り0桁に本文を足さない（rule 2）。

- **[C-5] 完了済みの3.2に、操作後の行数・選択を判定する処理がない**
  - Location: `openspec/changes/unify-interactive-ui-rendering/tasks.md:18`、`ci/input-box.py:192–203,244–284`、`src/agent.almd:957–963`
  - Evidence: 一時HOMEにモデル定義を用意せず、現在モデルだけの一覧で下キーを送る。ガイドを含むフレームが1件あればよく、10回の再描画がなくても通る。縮小後も2回分の確認がない。貼り付け後の `local:stand-in` は初期候補にも検索欄にもあり、貼り付けが無視されても成立する。`Screen.feed` 後の文字列にESC列がないだけでは検索値・該当件数・移動結果や本文行数は判別できない。これは単なる追加カバレッジの希望ではなく、タスクが成果物として指定した画面再現の判定処理の欠落。実行環境を変えるだけでは満たせず、残確認の例外a・bに該当しない。
  - Unmet condition: 3.2の再現が、再描画しない実装、古い本文行の蓄積、貼り付け無視、誤選択を区別できなければならない。
  - Fix target: Implementation
  - Recommendation: 既存の再現に複数の識別可能なモデルを与え、通常10操作・縮小後の各操作で期待するフレーム数、選択行、会話順と旧画面を除いた全表示行を比較する。貼り付けは期待する検索表示と検索結果・移動後の選択を直接比較し、制御列は生出力でも確認する（rule 2）。

#### WARNING
- **[W-1] 描画関数の図と寸法取得の担当が実装と一致しない**
  - Location: `openspec/changes/unify-interactive-ui-rendering/design.md:42–57,63,99`、`openspec/changes/unify-interactive-ui-rendering/tasks.md:7`
  - Evidence: 図の `prompt_frame` はなく、実際は既存 `frame` を維持する。`redraw_frame` は高さ・幅を受け取り `(Position, Bool)` を返す。寸法取得はタスク1.3の「共通動的レンダラー」内部ではなく、Decision 2どおり各入口で1回。共通化されたのは取得後の出力手順である。
  - Fix target: Documents only
  - Recommendation: 図・コスト説明・1.3を、各入口が一度計測し、既存 `frame` 等と `redraw_frame(position, f, height, width, clear)` に渡して `(Position, Bool)` を得る記述に合わせる（rule 2）。

- **[W-2] 通常終了の残像と候補非表示時の履歴移動を直接検査していない**
  - Location: `ci/input-box.py:192–241,335–339`、`ci/check.sh:1725–1729`
  - Evidence: 終了後の検査は主に取消結果の存在で、上下移動してEnterで決定した前後の画面・履歴と全メニュー行の消去を比較していない。80×4のテストは上キー後の `fix it` を検査せず、下キーも送らない。純粋関数の履歴テストと `listed=false` の検査はあるが、この接続を通らない。
  - Fix target: Implementation
  - Recommendation: 既存の画面再現で通常決定後の会話順・残存行と、80×4での上キー後の履歴、下キー後の下書きを比較する（rule 2）。

- **[W-3] 画面再現の起動・再生手順と許可用データ・判定が重複している**
  - Location: `ci/input-box.py:99–153,169–189,192–241,249–260,287–296`
  - Evidence: ① `capture` と `drive` にHOME・環境・PTY起動、`feed_frames` と縮小後の処理にフレーム境界の扱いが重複。② 許可用の同じ2応答とガイドによる判定を複数ケースで再記述している。境界文字や応答形式を一方だけ直すと通常時と縮小時で観測対象が変わる。現在の不一致はC-5以外に確認していない。
  - Fix target: Implementation
  - Recommendation: 既存の起動・再生処理に共通部分を寄せ、許可用データと同じ判定は通常・縮小ケースで同じ定義を参照する（rule 4）。

- **[W-4] `drive` の履歴オプションに利用箇所がない**
  - Location: `ci/input-box.py:113–119,159,181,195,209,232,247,275`
  - Evidence: `entry` は全呼び出しで既定の空タプルで、追加した履歴作成分岐を一度も通らない。
  - Fix target: Implementation
  - Recommendation: `drive` の未使用の `entry` と専用分岐を削除する（rule 4）。

- **[W-5] 折り返した本文をスラッシュ候補と誤認する境界が残る**
  - Location: `src/editor.almd:61–76,156–165`、`src/textbox.almd:128–136`、`src/agent.almd:105–106,121`
  - Evidence: 8桁×5行で `/m` を行末まで入れると本文幅2でカーソル用の空行が増える。枠2・本文2・状態1で候補0なのに `list.len(lines)>4` となり、上下が見えない候補へ渡る。明示の80×4では起きない。baseにも同じ判定があるが、今回の新規deltaと同文の主仕様はなく、Pre-existing mismatchの3条件は満たさない。極端な寸法に限らず、候補を閉じた折り返し本文でも同じ判定になる。描画統一による新しいキー変更とは区別した。
  - Fix target: Implementation
  - Recommendation: `Frame.listed` を総行数ではなく実際に追加した候補行の有無から決める。純粋キー関数は変更しない（rule 2）。

#### SPEC
- **[S-1] 幅縮小直後の終了と再描画の結果が一つの義務になっている**
  - Location: `openspec/changes/unify-interactive-ui-rendering/specs/interactive-ui-rendering/spec.md:18–21,42–44,51–53,61–64`
  - Evidence: 終了要件で「新しい行を描かなければならない」とし、通常終了では結果だけを要求する一方、縮小直後のシナリオはカーソルより下を対象にする。Decision 4と `wipe` は縮小時に上の既存行を残し、終了なら旧Frameを描き直さない。現在の文面では既存行の残存と新たな複製も区別しにくい。
  - Fix target: spec
  - Recommendation: 縮小時はカーソル行を含め下を消し、継続時だけ新Frameを描き、終了時は結果または次の入力に戻ると明記する。上の既存行は残存可、新規複製は禁止とし、通常終了の記述から縮小例外を参照する（rule 1）。
  - Ruling: decided

- **[S-2] 貼り付けとEnterの期待値が、既存操作の何を保つか特定できない**
  - Location: `openspec/changes/unify-interactive-ui-rendering/specs/interactive-ui-rendering/spec.md:37–40,89–92`
  - Evidence: 「絞り込みと上下キーの選択は変わらない」は貼り付け前の結果を保つとも読める。`pick_key` は貼り付けで検索本文を増やし選択を先頭にする。Decision 3は表示だけの整形を意図する。「Enter は現在会話し」は変更対象と既定への影響が欠ける。主仕様 `openspec/specs/model-selection/spec.md:189–209` はこの会話のみと明確。
  - Fix target: spec
  - Recommendation: 表示整形前の貼り付け本文で従来どおり絞り込み、選択を先頭に戻し、上下は絞り込み後の候補に作用すると明記する。Enterは現在の会話のモデルだけを切り替え、保存済み既定を変えないと記す（rule 2）。
  - Ruling: decided

#### SUGGESTION
なし。

### Findings Not Counted
なし（0件）。

### Unverified Items
- **[U-1] `ci/check.sh` 全体（`ci/input-box.py` のPTY画面再現を含む）**
  - Reason: `ci/check.sh:37,46,78,651,1718` 等でPythonを必ず実行する。今回の環境では対象プロジェクトを含めPython実行禁止のため起動していない。`suite-run.log` はなく、過去のapply記録・verify1の成功記述は代用不可。Phase A直後と判定前の指紋はともに `58bef2e7e03526193e0897ffb16c6c193226483f68e7477805493aa616f65534`。
  - Needs: Python利用可能な環境で修正後の同一ツリーの全体CIを実行し、その時点の指紋を先頭行、コマンドと終了コードを以降に記載した `openspec/changes/unify-interactive-ui-rendering/suite-run.log`。修正後は指紋を再計算する。

### Intent Comparison
no intent.md。`proposal.md` の Why / What Changes を基準とした。5画面の描画・消去と旧経路削除はDecision 1〜4、キー不変の検査はDecision 5、PTY拡張はタスク2.3・3.2に対応する。色付き選択ラベル・注記の強調削除のみ対応がなく、C-3に集約した。

### Comparison with verify1
- `verify1.md:7–12,31–44` の7要件は、実際の `### Requirement:` が6件で、同報告の列挙も6件。シナリオは13件で一致する。
- `verify1.md:95–97` の図への指摘は採用。実在しない名前だけでなく、寸法引数・返り値・取得担当の相違を確認したため、SUGGESTIONではなくW-1とした。
- `verify1.md:54–69` の全件カバーは採用しない。Escの再現をEnterの根拠にし、本文の4行表示テストを候補非表示時の履歴遷移の根拠にしている。キー送信と結果の検査の区別がC-5・W-2の差になった。
- C-1・C-4・W-5は行番号の範囲内検査や代表寸法だけでは見えず、C-2は消去の次の出力、C-3は色ありでのbase比較が必要だった。W-3・W-4は既存・新規の再生処理と実引数の比較、S-1・S-2は要件同士・主仕様との照合で検出した。
- `verify1.md:12` の全体CI成功は今回の実行結果にはできない。独立検証の判定を優先し、Ready for archiveは採用しない。

### Next Steps
- FAIL: 下記の対象だけをapplyで修正し、このレポートを前回の深い検証として再検証する。
- UNVERIFIED: U-1を実行可能な環境で確認し、指紋付き `suite-run.log` を対象変更に置いて再検証する。未検証のままアーカイブしない。

### Fix Instructions
~~~text
/skill:openspec-apply-change unify-interactive-ui-rendering
深い検証のうち以下だけを修正する。記載のない修正・リファクタリング・テスト追加は行わない。intent.md は変更しない。

## Decisions
- [S-1] openspec/changes/unify-interactive-ui-rendering/specs/interactive-ui-rendering/spec.md:18–21,42–53,61–64: 幅縮小時はカーソル行から下を消し、継続時のみ新Frame、終了時は結果または次の入力と明記する。上の既存行の残存と新規複製禁止を区別し、通常終了から例外を参照する（rule 1）。
- [S-2] openspec/changes/unify-interactive-ui-rendering/specs/interactive-ui-rendering/spec.md:37–40,89–92: 貼り付けは表示整形前の本文で絞り込み、先頭に戻して上下移動する。Enterは現在の会話だけに反映し保存済み既定を変えないと記す（rule 2）。

## Fix implementation
- [C-1] src/editor.almd:551–558: 表示と復元先の不一致を解消する。開始位置の再計算をやめ、visibleの先頭添字から選択位置を求める。src/editor_test.almd:333–344 の高さ3の既存検査で復元行が選択行であることを確認する（rule 2）。
- [C-2] src/editor.almd:403–405,578–583: 両終了経路の結果表示をsingle_lineに通し、取得済み幅に接頭辞・区切り込みで結果を識別できる1行に収めてから装飾する。選択値・会話本文は変えない（rule 2）。
- [C-3] src/editor.almd:528–532: 幅制限後の有効な選択ラベルにシアン、注記に淡色を戻す。装飾は幅計算から除外する（rule 1）。
- [C-4] src/editor.almd:418–434,528–545,557: 高さ別の選択行整形を一本化し、該当なし・番号・接頭辞込みの全行を正の現在幅に収める。狭い場合は字下げより選択印と内容を優先し、残り0桁に本文を加えない（rule 2）。
- [C-5] ci/input-box.py:192–203,244–284: タスク3.2の検査を完成する。複数モデルで10操作・縮小後の各フレーム数、選択行、会話順と旧画面を除いた全表示行を比較する。貼り付け後の検索表示・結果と移動後の選択を直接比較し、制御列の非出力を生出力でも確認する（rule 2）。

## Fix documents
- [W-1] openspec/changes/unify-interactive-ui-rendering/design.md:42–57,63 および tasks.md:7: 各入口で寸法を一度取得し、既存frame等とredraw_frame(position, f, height, width, clear)に渡し、(Position, Bool)を得る形に図・コスト説明・タスク1.3を合わせる（rule 2）。

## Not Fixing
- Next candidates: W-2, W-3, W-4, W-5

## When done
- openspec validate unify-interactive-ui-rendering --strict、almide check、almide test、ci/check.sh を実行し、各項目の変更ファイルと結果を報告する。Python実行禁止環境ではci/check.shを実行せず、実行可能な環境の指紋付きsuite-run.logで補う。
- git操作、openspec archive、openspec sync は行わない。
~~~