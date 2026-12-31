# Spec Delta

## MODIFIED Requirements

### Requirement: solve を使えるモデル

システムは、設定で `solve` を有効にしていて、golemide が呼べるモデルのときだけ、`solve` をモデルに示さなければならない。(SHALL)
`models.json` のモデルで golemide が呼べるのは、`api` が `openai-completions` で `headers` を持たない
ものとする。`COMIDE_SOLVE_MODEL` があれば、会話のモデルではなくその指定で判定しなければならない。(SHALL)
別のモデルへ自動で切り替えてはならない。(MUST NOT)

#### Scenario: Responses のモデル

- **WHEN** `solve` を有効にし、`COMIDE_SOLVE_MODEL` が無く、`openai-responses` のモデルで会話する
- **THEN** `solve` の説明も `solve` を勧める文もモデルに示されず、モデルは `edit` と `write` で編集できる

#### Scenario: solve のモデルが指定されている

- **WHEN** `solve` を有効にし、`COMIDE_SOLVE_MODEL=cf:glm-5.3` で、`openai-responses` のモデルで会話する
- **THEN** `solve` は示され、`cf:glm-5.3` で実行される

#### Scenario: 示していない solve を呼ぶ

- **WHEN** `solve` が示されていない会話で、モデルが `solve` を呼ぶ
- **THEN** golemide は起動されず、使えない理由と直接編集することがモデルに伝えられる

#### Scenario: 会話の途中で切り替える

- **WHEN** `solve` を有効にした会話で、`openai-completions` のモデルから `openai-responses` のモデルへ `/model` で切り替える
- **THEN** 次の依頼から `solve` は示されず、使えなくなったことが利用者に 1 回表示される

#### Scenario: solve を有効にしていない

- **WHEN** `solve` を有効にしていない会話で、golemide が呼べるモデルから呼べないモデルへ `/model` で切り替える
- **THEN** `solve` は切り替えの前も後も示されず、`solve` が使えなくなったという表示も出ない

#### Scenario: solve を有効にしていない会話の開始と再開

- **WHEN** `solve` を有効にしていない会話で、最初の依頼を送る、または `/resume` で別のモデルの会話に移る
- **THEN** `solve` の可否についての表示は出ない
