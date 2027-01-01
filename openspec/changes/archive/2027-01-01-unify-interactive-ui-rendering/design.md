# Design

## Context

`src/editor.almd` には、現在2種類の動的描画がある。

```text
通常入力欄 / スラッシュ候補
  prompt -> redrawn -> term.input_size + wipe + paint

/model / /thinking / 許可確認
  pick / choose -> drawing -> erase
```

`redrawn()` は毎回 `term.input_size()` を一度だけ取り、同じ寸法を `frame()` と `wipe()` に渡してから `paint()` を呼ぶ。折り返し抑制 (`\u{1b}[?7l`) と解除 (`\u{1b}[?7h`) は `redrawn()` が出力し、`paint()` 自体は折り返し抑制を行わない。一方 `drawing()` は前の行数だけ `"A"` で戻るだけで、自動折り返し・縮小・高さ変更を追跡しない。`pick()` は起動時に一度だけ `term.size()` を取るため、以後のサイズ変更にも追従しない。

既存の `Frame`、`Position`、`wipe()`、`paint()` は入力欄側で既に検証済みであり、これを唯一の動的描画経路にできる。`menu()` と `pick_lines()` は行組み立ての既存実装なので、新しい同責務関数が増えるのではなく、既存処理を `Frame` を返す形へ改修する。

## Goals / Non-Goals

**Goals:**

- 5画面が同じ `Frame` / `Position` / `wipe()` / `paint()` の規則を使う。
- 画面ごとの純粋な行組み立てだけを分離する。
- 各再描画で現在寸法を一度取得し、同じ寸法で高さに応じた表示範囲と消去を作る。
- 終了時も `wipe()` と同じ規則で画面行だけを消す。
- 既存のキー処理・状態・外部 API は変えない。

**Non-Goals:**

- 会話ログ、ストリーミング出力、応答待ちスピナー、処理中入力の統一。
- 画面レイアウトや操作体系の再設計。
- 新しい端末制御プロトコルの導入。

## Decisions

### Decision 1: 共通の静的 `Frame` と動的レンダラー

画面ごとの純粋関数が `Frame` を返し、効果を持つ単一のレンダラーが `wipe()` と `paint()` を使う。既存の `frame()` はそのまま保ち、各入口が寸法を取って `redraw_frame` を呼ぶ。

```text
prompt   -> frame(u, height, ...) -> Frame
choose   -> menu_frame(u, question, options, sel, height, width) -> Frame
pick     -> pick_frame(u, title, p, height, width)              -> Frame
                         |
                         v
redraw_frame(position, frame, height, width, clear) -> (Position, Bool)
                         |
                         +-- wipe(position, height, width)
                         +-- paint(prefix, frame)
```

`Frame` は既に `lines`、`line`、`col`、`listed` を持つため、新しい型は必要ない。画面特有の状態は `Pick`、`Box`、メニューの `sel` のまま据え置く。

**検討した代替案:** 各入口が `wipe()` と `paint()` を直接呼び出す案は追加の間接層を作らないが、消去・折り返し抑制・カーソル復元の順序が3箇所に重複し、縮小時の分岐も増える。だから単一の共通レンダラーを置く。

**コスト:** fork 元である `src/editor.almd` の既存関数を変更する追加間接層。削減する重複は `prompt`、`choose()`、`pick()` の消去・折り返し抑制・カーソル復元であり、寸法取得は各入口に一度ずつ残す。

**撤去条件:** 5画面が同じ `Frame` / `Position` 契約を使えなくなり、画面固有の分岐が共通レンダラーより直接呼び出しの方が少なくなる場合は、共通化を撤去して既存の2経路へ戻す。fork 元コードなので、upstream sync のたびに競合や画面固有の分岐が増える場合も撤去を検討する。

### Decision 2: 寸法は毎回 `term.input_size()` から一度だけ取る

`pick()` のような起動時1回の `term.size()` は使わず、`prompt`、`choose()`、`pick()` の各入口で毎回 `input_size()` を一度だけ使う。取得した `(height, width)` を同じ再描画の `Frame` 組み立てと `redraw_frame(position, f, height, width, clear)` に渡す。これで縮小・拡張・高さ変更を次の再描画から追う。高さが0以下のときは `term.dimensions()` の既定値に従う。

理由: 既存の入力欄が既にこの規則でリサイズに対応しており、5画面で同じ前提にできる。寸法を2回取得すると、取得の間にサイズが変わったとき組み立てと消去の範囲がずれる。

### Decision 3: メニューと一覧も既存の行組み立てを `Frame` 化し、折り返し前に切る

`choose()` と `pick()` の行組み立ては、既存の `menu()` と `pick_lines()` を `Frame` を返す処理へ改修し、既存の `window_of()` を再利用する。質問・選択肢・検索欄・操作ガイド・ラベルは、`textbox.single_line()` で単一行化したうえで `ui.fit()` で端末幅に収め、その後に装飾を適用する。検索欄では `p.written` の表示値だけに適用し、絞り込みの本文そのものは変えない。高さが足りない場合は `window_start()` または `window_of()` の既存規則で選択中の行を含む範囲を選び、はみ出す行は描画しない。

理由: 自動折り返しは行番号とカーソル位置を狂わせるため、`redrawn()` の折り返し抑制だけでなく、組み立て段階で端末幅を超える行を作らない。既存の範囲計算を再利用することで、同じ責務の新しい実装を増やさない。

### Decision 4: 終了時は `wipe()` で画面行だけを消す

`choose()` と `pick()` の終了時も、既存 `prompt` と同じく `wipe(position, height, width)` を使う。`erase()` のように `\u{1b}[J` で画面全体を消す経路は使わない。結果の1行はその後に表示する。

幅が縮んだときは `wipe()` の既存規則どおり現在カーソルから現在の高さ分だけ下を消去し、新しい `Frame` を現在カーソルの位置に描く。入力欄は現行の `terminal-input-box` の規則を維持する。一覧・確認メニューも同じ規則を使い、現在カーソルより下に古い行を積み重ねない。カーソルより上に残る既存行は現行入力欄と同じく端末自身のスクロール履歴として扱い、消去したり新たに複製したりしない。即時終了時も同じ消去を行い、`erase()` は使わない。

理由: 行単位消去は、縮小で再折り返ししても、会話ログをスクロール履歴へ押し戻さない。古い offset を信頼して上に移動すると、縮小で増えた旧行を取りこぼす。

### Decision 5: 既存の純粋キー処理はそのまま使う

`menu_key()`、`pick_key()`、`on_key()`、`on_list_key()` は変更しない。描画の統一は入出力の接続面だけに影響させ、状態遷移・履歴・補完・送信の意味は変えない。

**検討した代替案:** 描画の統一と同時にキー処理も再編する案は、共通の分岐を作れるが、既存操作仕様の維持という目的に対して変更範囲が増える。だからキー処理は変更しない。

理由: 既存仕様の回帰リスクを抑え、変更範囲を `editor.almd` とテストに閉じられる。

## Risks / Trade-offs

- [Risk] メニューや一覧の高さ不足時に、選択肢そのものを表示できなくなる → 一覧では選択行、検索結果0件では該当なし表示、確認メニューでは質問と選択行を優先し、必要なら操作ガイドを省略する。通常入力欄はカーソル行を優先し、候補を表示できないときは既存どおり本文の移動として扱う。
- [Risk] 幅の縮小直後は前回カーソル位置が古くなる → 既存 `wipe()` は幅が縮んだときにカーソルから下へ消去するため、一覧・確認メニューも現在カーソルから下を消して新しい行を描き、古い offset を信頼しない。
- [Risk] 貼り付けた改行や制御文字が表示行や端末状態を壊す → 表示前に `textbox.single_line()` で単一行化し、装飾や折り返し抑制の前に制御文字を除去する。
- [Risk] 色なし端末で選択が見えにくくなる → 既存の行頭 `❯`、`×`、番号を維持し、色以外に依存しない。
- [Trade-off] 共通関数は画面ごとの `Frame` を受け取るだけなので、待ち行列や会話ログのような逐流出力は対象外になる。

## Migration Plan

1. `src/editor.almd` の既存 `menu()` と `pick_lines()` を `menu_frame()` / `pick_frame()` の `Frame` 組み立てへ改修し、既存 `window_of()` を再利用する。既存 `frame()` は維持する。
2. `prompt`/`choose`/`pick` が同じ動的レンダラーを呼ぶようにし、`drawing()`/`erase()` への参照をなくす。
3. `src/editor_test.almd` と `ci/input-box.py` の既存画面再現を拡張し、純粋関数と画面・履歴の検証を追加する。
4. `almide check`、`almide test`、`ci/check.sh` を実行する。
5. 既存 `terminal-input-box`、`model-selection`、`request-completion`、`waiting-line` の既存要件を満たすことを確認する。

ロールバックは、共通化の変更を一括で取り消し、`prompt` 系と `pick`/`choose` 系の既存2経路および既存テストを復元する。消去規則を混ぜないため、片側だけのロールバックは行わない。

## Open Questions

なし。
