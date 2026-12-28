# Proposal

## Why

Awamoride が作業の途中で、何も言わずに頼みごとを終えることがある。モデル（確認したのは
`LongCat-2.6-Flash-Preview`）が決められた返答の形ではなく自分のツール呼び出しの構文で答え、ツールの
引数だけの JSON（`{"path": ..., "old": ..., "new": ...}`）が残ると、それを「中身が空の最終回答」と
読んで `(done)` と出すためである。

手元に残る会話の記録では、395 応答のうち 25 件がこの構文で、5 件が引数だけの JSON だった。その 5 件は
すべて停止になった。JSON として読めなかった 8 件は聞き直され、作業が続いている。`--max-steps` の上限
（既定 40）は 34e3d77 で無くなっており、この停止とは関係がない。

## What Changes

- 返答の形の項目（`analysis`、`plan`、`commands`、`task_complete`）を 1 つも持たない JSON を、
  読めなかった返答として扱い、聞き直す。
- 聞き直すときの文面で、引数だけが届いたことと、正しい書き方を具体的に伝える。
- 実行するものも答えも無く、完了とも言っていない返答を最終回答にせず、聞き直す。
- 聞き直しの回数は、今の上限（同じ理由で 3 回、合わせて 5 回）に従う。
- 会話の記録に、最後の頼みごとが終わった理由を残す。前の版の記録もそのまま読める。

対象外（この change では行わない）:

- モデル独自のツール呼び出しの構文を解釈して実行すること
- 終わった理由の画面表示（`/status` など）
- errand と nautra の中の実行について、終わった理由を記録すること

## Capabilities

### New Capabilities

- `request-completion`: 頼みごとをいつ終えるか。読めない返答と空の返答の扱い、聞き直しの上限、終わった
  理由の記録。

### Modified Capabilities

なし。

## Impact

- コード: `src/said.almd`（返答の読み取り）、`src/charge.almd`（聞き直しの文面）、`src/penned.almd` と
  `src/turn.almd`（終わり方）、`src/options.almd` と `src/sessions.almd`（理由の保存）。
- 返答の読み取りは errand（`src/errand.almd`）と nautra の中の実行（`src/enclosed.almd`）も共有して
  いるので、引数だけの JSON はそこでも聞き直しになる。
- 記録: `~/.comide/sessions/` の JSON に項目が 1 つ増える。
- 検査: `almide test` と `ci/check.sh`。
- 文書: `README.md` と `README.ja.md`。
- 進行中の change `add-models-json` も `src/sessions.almd`、`src/penned.almd`、`src/turn.almd` を変更する。
  仕様の重なりは無いが、後から入れる側で差分の突き合わせが要る。
