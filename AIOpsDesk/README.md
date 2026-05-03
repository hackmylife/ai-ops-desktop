# AIOpsDesk

AI作業用の管制塔 — macOS ネイティブタスク管理アプリ

ChatGPT、Claude Code、Codex CLI、Cursor など複数のAIツールを並行して使うときに発生するムダを減らします。

---

## アプリ概要

AIOpsDesk はローカルの macOS アプリです。AI タスクを作成・管理し、Terminal や Chrome へ自動 dispatch し、URL scheme 経由でAI側から状態を受け取れます。

### 主な機能

- **タスク作成・管理**: 種別ごとの自動ID採番（C-01, R-01, P-01, M-01, T-01）
- **Terminal dispatch**: AppleScript で Terminal を起動しラッパースクリプトを実行
- **Chrome dispatch**: URL を Chrome で開く
- **URL scheme hook**: `aiopsdesk://` scheme で外部プロセスから状態更新
- **macOS 通知**: awaitingInput / done / failed / stale running 時に通知
- **通知センター**: 要対応タスク・実行中タスク・最新イベントを一覧表示
- **追加指示送信**: タスクへ指示を送信（Terminal/クリップボード）
- **ローカル永続化**: `~/Library/Application Support/AIOpsDesk/` に JSON で保存

---

## 必要環境

- macOS 14 Sonoma 以上
- Xcode 15 以上
- (dispatch 機能を使う場合) macOS の Terminal または Google Chrome

---

## Xcodeでの開き方

```bash
open AIOpsDesk.xcodeproj
```

または Finder で `AIOpsDesk.xcodeproj` をダブルクリックします。

初回ビルド時は `⌘R` で実行できます。Bundle Identifier は `com.aiopsdesk.AIOpsDesk` に設定されています。署名が必要な場合は Target > Signing & Capabilities から開発チームを設定してください。

---

## 初回起動時の権限設定

### Automation 権限（Terminal / Chrome dispatch に必要）

Terminal dispatch および Chrome dispatch は AppleScript を使用します。初回 dispatch 実行時に macOS から確認ダイアログが表示されます。

「システム設定」→「プライバシーとセキュリティ」→「オートメーション」で AIOpsDesk に Terminal / Google Chrome への権限を許可してください。

### 通知権限

初回起動時に通知の許可を求めるダイアログが表示されます。許可すると awaitingInput / done / failed / stale 時に macOS 通知が届きます。

---

## タスク作成方法

1. ツールバーの `+` ボタンをクリック（または `⌘N`）
2. 種別を選択（AI Coding / Research / Report / Manual Work / Other）
3. タイトルを入力（必須）
4. 必要に応じてゴール・完了条件・作業ディレクトリ・コマンド・URL を設定
5. `⌘Return` または「Create」ボタンをクリック

種別ごとに ID が自動採番されます。

| 種別 | ID例 |
|------|------|
| AI Coding | C-01, C-02 |
| Research | R-01, R-02 |
| Report | P-01, P-02 |
| Manual Work | M-01, M-02 |
| Other | T-01, T-02 |

---

## Terminal dispatch 方法

1. タスクに「Working Directory」と「Terminal Command」を設定
2. タスク詳細の「Terminal」ボタンをクリック
3. Terminal が開き、ラッパースクリプトが実行される
4. タブタイトルに `[C-01]` などのタスクIDが表示される
5. コマンド完了時に自動で `aiopsdesk://task-done` が呼ばれてステータスが更新される

**危険コマンドの警告**: `rm -rf` / `sudo` / `git push --force` 等が含まれる場合は警告ダイアログが表示されます。

---

## Chrome dispatch 方法

1. タスクに「Chrome URL」を設定（Research / Report タスクで推奨）
2. タスク詳細の「Chrome」ボタンをクリック
3. Google Chrome で指定 URL が開く
4. dispatch イベントがタスクのイベントログに記録される

---

## URL scheme hook 例

外部プロセス（ターミナルスクリプトなど）から AIOpsDesk にコールバックできます。

```bash
# タスクが入力待ちになったとき
open "aiopsdesk://task-awaiting?id=C-01&message=Permission%20needed"

# ログを追加する
open "aiopsdesk://task-log?id=C-01&level=info&message=Running%20tests"

# タスクを完了にする
open "aiopsdesk://task-done?id=C-01&exitCode=0&message=Completed"

# タスクを失敗にする
open "aiopsdesk://task-failed?id=C-01&exitCode=1&message=Tests%20failed"

# タスクを開く
open "aiopsdesk://task-open?id=C-01"

# タスクに追加指示を送る
open "aiopsdesk://task-instruction?id=C-01&text=Please%20continue"
```

Terminal dispatch で自動生成されるラッパースクリプトにはこれらの呼び出しが含まれています。

### ラッパースクリプトの例

```bash
cd '/path/to/repo'
printf '\033]0;[C-01] Fix login\007'
open "aiopsdesk://task-log?id=C-01&level=info&message=Started"
set -o pipefail
{
  claude "Fix the login bug and run tests"
} 2>&1 | tee "/tmp/aiopsdesk-C-01.log"
_aiopsdesk_status=${PIPESTATUS[0]:-$?}
if [ "$_aiopsdesk_status" -eq 0 ]; then
  open "aiopsdesk://task-done?id=C-01&exitCode=0&message=Completed"
else
  open "aiopsdesk://task-failed?id=C-01&exitCode=$_aiopsdesk_status&message=Failed"
fi
```

---

## 通知アクションの使い方

AIOpsDesk は 3 種類の通知カテゴリを持ちます。

| カテゴリ | 説明 | アクション |
|----------|------|-----------|
| TASK_ATTENTION | awaitingInput / stale running | Open / Send Instruction / Done |
| TASK_DONE | 完了通知 | Open |
| TASK_FAILED | 失敗通知 | Open / Done |

**Send Instruction アクション**: 通知から直接テキストを入力して追加指示を送れます（`UNTextInputNotificationAction`）。入力したテキストは TaskInstruction として保存され、Terminal セッションへの送信を試みます。

---

## データ保存場所

```
~/Library/Application Support/AIOpsDesk/
  tasks.json       # タスクデータ
  tasks.json.bak   # バックアップ（更新前に自動作成）
  settings.json    # 設定
  counters.json    # ID採番カウンター
```

設定画面の「Open in Finder」ボタンからアクセスできます。

---

## 既知の制限

1. **Terminal タブ識別**: Terminal タブのタイトルマッチングは AppleScript の `name` / `custom title` 属性に依存します。Terminal の設定によっては正確にマッチしない場合があります。
2. **Automation 権限**: macOS の Automation 許可がない場合、dispatch が失敗します。失敗時はエラーイベントが記録されます。
3. **iTerm2 非対応**: 現バージョンは macOS 標準 Terminal のみ対応。iTerm2 は将来バージョン予定。
4. **Chrome への自動入力**: デフォルトでは指示はクリップボードにコピーされます。Chrome への自動 paste は設定で ON にできますが実験的機能です。
5. **Xcode が必要**: コマンドラインツールのみの環境ではビルドできません。

---

## セキュリティ注意事項

- URL scheme (`aiopsdesk://create?...&command=...`) 経由でコマンドを渡しても**自動実行はしません**
- Terminal dispatch 前に確認ダイアログが表示されます（設定で無効化可能）
- 危険なパターン (`rm -rf`, `sudo`, `git push --force` など) を含むコマンドは追加警告を表示します
- タスクイベントログには機密情報（APIキー等）を保存しないようにしてください
- URL scheme callbacks は設定で無効化できます

---

## 手動テスト手順

### ID採番テスト

1. AI Coding タスクを 3 件作成 → `C-01`, `C-02`, `C-03` になること
2. Research タスクを 1 件作成 → `R-01` になること
3. アプリを再起動して AI Coding タスクを追加 → `C-04` になること

### URL scheme テスト

まず `C-01` タスクを作成してから:

```bash
open "aiopsdesk://task-awaiting?id=C-01&message=Permission%20needed"
# → C-01 のステータスが awaitingInput になり通知が出る

open "aiopsdesk://task-log?id=C-01&level=info&message=Running%20tests"
# → C-01 にイベントが追加される

open "aiopsdesk://task-done?id=C-01&exitCode=0&message=Completed"
# → C-01 のステータスが done になり通知が出る
```

### Terminal dispatch テスト

コマンド `echo hello` を設定して dispatch:
- Terminal が開き `[C-01]` というタイトルのタブが作成される
- `echo hello` が実行される
- 完了後 `done` になる

コマンド `exit 1` を設定して dispatch:
- 完了後 `failed` になる

### Chrome dispatch テスト

Chrome URL に `https://chatgpt.com/` を設定して dispatch:
- Chrome で URL が開く
- dispatch イベントがイベントログに追加される
