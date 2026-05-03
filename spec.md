# AIOpsDesk 仕様書

## 0. AIコーディングエージェントへの依頼文

あなたはmacOSネイティブアプリ開発に強いシニアSwiftエンジニアです。以下の仕様に従って、macOS用のAIタスク管制アプリ **AIOpsDesk** を実装してください。

目的は、ChatGPT、Claude Code、Codex CLI、Cursor、Chrome、Terminalなどを並行して使うときに発生する以下のムダを減らすことです。

- AIがコマンド許可待ち・入力待ちになっていることに気づけない
- レポート生成や調査が終わっているのに気づけない
- どのWindow、どのTerminal、どのChromeタブ、どのAIセッションで作業していたか分からなくなる
- 複数AIタスクに対して指示・再開・完了確認を一元的に行えない

まずはローカルmacOSアプリとしてMVPを作成してください。サーバー、クラウド同期、ブラウザ拡張、外部DBは不要です。

---

## 1. アプリ概要

### アプリ名

AIOpsDesk

### 対象OS

- macOS 14 Sonoma以上を想定
- SwiftUIで実装
- Xcodeで開けるmacOS Appプロジェクトとして納品

### コアコンセプト

**AI作業用の管制塔**。

ユーザーはAIOpsDeskでAIタスクを作成し、アプリは自動でタスクIDを採番する。タスクからTerminalやChromeへ作業をdispatchし、AI側からの完了・失敗・許可待ち・入力待ちをAIOpsDeskに集約する。ユーザーはAIOpsDesk内の通知センターから各タスクに追加指示を出せる。

---

## 2. MVPの必須要件

### 2.1 AIタスク管理

以下を実装する。

- タスク作成
- タスクID自動採番
- タスク一覧表示
- タスク詳細表示
- ステータス管理
- イベントログ管理
- タスクへの追加指示管理
- ローカル永続化

### 2.2 自動ID採番

タスク種別ごとにprefixを持つ。

| 種別 | prefix | 例 |
|---|---:|---|
| AI Coding | `C` | `C-01`, `C-02` |
| Research | `R` | `R-01`, `R-02` |
| Report | `P` | `P-01`, `P-02` |
| Manual Work | `M` | `M-01`, `M-02` |
| Other | `T` | `T-01`, `T-02` |

採番ルール：

- 形式は `{PREFIX}-{2桁以上の連番}`
- 例: `C-01`, `C-02`, `R-01`
- 連番はprefixごとに管理する
- アプリ再起動後も連番は維持する
- 削除済みIDは再利用しない
- 将来的に `C-001` へ拡張できるよう、表示桁数は設定可能にする

### 2.3 ステータス

以下のステータスを持つ。

| ステータス | 意味 |
|---|---|
| `inbox` | 作成済み、未dispatch |
| `running` | AIまたは作業が進行中 |
| `awaitingInput` | AIがユーザー入力・許可・判断を待っている |
| `paused` | ユーザーが一時停止した |
| `done` | 完了 |
| `failed` | 失敗 |
| `cancelled` | キャンセル |

### 2.4 自動dispatch

タスクから以下のdispatchができること。

1. Terminalへdispatch
2. Google Chromeへdispatch
3. Terminal + Chromeへdispatch
4. 既存タスクに追加指示を送る

MVPではiTerm2対応は任意。まずはmacOS標準TerminalとGoogle Chromeを対象にする。

### 2.5 通知センター

アプリ内に通知センターを持つ。

表示内容：

- 入力待ちタスク
- 実行中タスク
- 直近イベント
- 完了タスク
- 失敗タスク

通知センターからできる操作：

- タスクを開く
- タスクを完了にする
- タスクを失敗にする
- タスクへ追加指示を送る
- dispatch先を再度開く

### 2.6 macOS通知

ローカル通知を実装する。

通知を出すイベント：

- タスクが`awaitingInput`になった
- タスクが`done`になった
- タスクが`failed`になった
- 長時間`running`のまま変化がない

通知アクション：

- Open: アプリ内で該当タスクを開く
- Mark Done: 該当タスクを完了にする
- Reply / Send Instruction: テキスト入力付き通知から追加指示を送る

Swiftでは `UserNotifications` frameworkを使う。テキスト返信には `UNTextInputNotificationAction` を使う。

### 2.7 URL scheme hook

外部プロセスからAIOpsDeskへ状態更新できるよう、custom URL schemeを実装する。

Scheme名：

```text
aiopsdesk://
```

必須endpoint：

```text
aiopsdesk://task-awaiting?id=C-01&message=Permission%20needed
aiopsdesk://task-done?id=C-01&exitCode=0&message=Finished
aiopsdesk://task-failed?id=C-01&exitCode=1&message=Tests%20failed
aiopsdesk://task-log?id=C-01&level=info&message=Running%20tests
aiopsdesk://task-open?id=C-01
aiopsdesk://task-instruction?id=C-01&text=Please%20continue
```

任意endpoint：

```text
aiopsdesk://create?kind=Coding&title=Fix%20login&command=...
aiopsdesk://task-pause?id=C-01
aiopsdesk://task-cancel?id=C-01
```

URLはすべてpercent decodeする。存在しないタスクIDが渡された場合は、エラーイベントとして記録し、必要であれば通知する。

---

## 3. 非目標

MVPでは以下は実装しない。

- クラウド同期
- ユーザーアカウント
- 複数Mac間同期
- ブラウザ拡張
- Slack/Discord連携
- 外部DB
- AI APIの直接呼び出し
- AIエージェントそのものの実装
- 危険コマンドの完全自動承認
- OS全体のすべてのWindowを完璧にトラッキングする機能

---

## 4. 想定ユーザーフロー

### 4.1 AIコーディングタスク

1. ユーザーがAIOpsDeskで新規タスクを作成
2. 種別に `AI Coding` を選ぶ
3. タイトル、作業ディレクトリ、初期コマンドを入力
4. アプリが `C-01` を採番
5. ユーザーが `Dispatch to Terminal` を押す
6. Terminalが開き、タブタイトルに `[C-01]` が入る
7. 指定ディレクトリでAI CLIコマンドが実行される
8. wrapper scriptが開始・完了・失敗を `aiopsdesk://` callbackで通知
9. AIが許可待ちになった場合、AI側hookまたはユーザー操作で `task-awaiting` が呼ばれる
10. AIOpsDeskがステータスを `awaitingInput` に変更し、通知を出す
11. ユーザーがAIOpsDeskの通知センターから追加指示を入力
12. 指示がTerminalセッションへ送られる、またはクリップボードにコピーされる
13. タスク完了時に `done` になる

### 4.2 リサーチ・レポートタスク

1. ユーザーがAIOpsDeskで新規タスクを作成
2. 種別に `Research` または `Report` を選ぶ
3. Chromeで開くURL、またはChatGPT/Claude/CursorなどのWeb URLを設定
4. アプリが `R-01` または `P-01` を採番
5. `Dispatch to Chrome` でChromeを開く
6. タスク詳細にプロンプト、目的、完了条件を保存する
7. 作業完了後、ユーザーまたはhookが `done` に変更する

### 4.3 手動作業タスク

1. ユーザーが `Manual Work` タスクを作る
2. `M-01` が採番される
3. 作業メモ、関連URL、関連フォルダを登録する
4. AIOpsDesk上で進行・完了を管理する

---

## 5. 画面仕様

### 5.1 全体レイアウト

SwiftUIの3ペイン構成にする。

```text
+----------------+--------------------------+-----------------------+
| Sidebar        | Task List                | Detail / Notify       |
|                |                          |                       |
| Inbox          | C-01 Fix login           | C-01 Fix login        |
| Running        | R-01 Competitor research | Status: running       |
| Awaiting Input | P-01 Report A            | Events                |
| Done           |                          | Instructions          |
| Failed         |                          | Dispatch buttons      |
+----------------+--------------------------+-----------------------+
```

### 5.2 Sidebar

表示項目：

- All Tasks
- Inbox
- Running
- Awaiting Input
- Done
- Failed
- By Kind
  - AI Coding
  - Research
  - Report
  - Manual Work
  - Other
- Settings

各項目には件数バッジを表示する。

### 5.3 Task List

表示項目：

- タスクID
- タイトル
- 種別
- ステータス
- 最終更新時刻
- dispatch先アイコン
- 未読イベント数

並び順：

1. `awaitingInput`
2. `failed`
3. `running`
4. `inbox`
5. `done`
6. `cancelled`

同一ステータス内では最終更新が新しい順。

### 5.4 Task Detail

表示項目：

- ID
- タイトル
- 種別
- ステータス
- 作成日時
- 最終更新日時
- 作業ディレクトリ
- Terminalコマンド
- Chrome URL
- 目的
- 完了条件
- メモ
- イベントログ
- 追加指示履歴

操作ボタン：

- Dispatch Terminal
- Dispatch Chrome
- Dispatch Both
- Send Instruction
- Mark Awaiting Input
- Mark Running
- Mark Done
- Mark Failed
- Reopen Target
- Copy Task Prompt
- Copy Hook URL

### 5.5 通知センターペイン

画面右側または独立タブに通知センターを表示する。

セクション：

- Needs Attention
- Running Now
- Recent Events
- Completed Recently

Needs Attentionには `awaitingInput` と `failed` を優先表示する。

各通知カード：

- タスクID
- タイトル
- メッセージ
- 発生時刻
- 操作ボタン
  - Open
  - Send Instruction
  - Done
  - Failed

---

## 6. データモデル

### 6.1 Task

```swift
struct AITask: Identifiable, Codable, Equatable {
    var id: String              // "C-01"
    var kind: TaskKind
    var title: String
    var status: TaskStatus
    var goal: String
    var doneCriteria: String
    var notes: String

    var workingDirectory: String?
    var terminalCommand: String?
    var chromeURL: String?

    var createdAt: Date
    var updatedAt: Date
    var startedAt: Date?
    var completedAt: Date?

    var events: [TaskEvent]
    var instructions: [TaskInstruction]
    var dispatches: [DispatchRecord]

    var unreadEventCount: Int
    var lastKnownWindowHint: String?
}
```

### 6.2 TaskKind

```swift
enum TaskKind: String, Codable, CaseIterable, Identifiable {
    case aiCoding
    case research
    case report
    case manualWork
    case other

    var id: String { rawValue }
}
```

### 6.3 TaskStatus

```swift
enum TaskStatus: String, Codable, CaseIterable, Identifiable {
    case inbox
    case running
    case awaitingInput
    case paused
    case done
    case failed
    case cancelled

    var id: String { rawValue }
}
```

### 6.4 TaskEvent

```swift
struct TaskEvent: Identifiable, Codable, Equatable {
    var id: UUID
    var taskID: String
    var level: EventLevel
    var type: EventType
    var message: String
    var createdAt: Date
    var source: EventSource
    var isRead: Bool
}
```

### 6.5 EventLevel

```swift
enum EventLevel: String, Codable {
    case debug
    case info
    case warning
    case error
    case success
}
```

### 6.6 EventType

```swift
enum EventType: String, Codable {
    case created
    case dispatched
    case running
    case awaitingInput
    case instructionSent
    case completed
    case failed
    case cancelled
    case externalCallback
    case system
}
```

### 6.7 EventSource

```swift
enum EventSource: String, Codable {
    case app
    case terminal
    case chrome
    case urlScheme
    case notificationAction
    case user
}
```

### 6.8 TaskInstruction

```swift
struct TaskInstruction: Identifiable, Codable, Equatable {
    var id: UUID
    var taskID: String
    var text: String
    var createdAt: Date
    var sentAt: Date?
    var channel: InstructionChannel
    var status: InstructionStatus
}
```

### 6.9 InstructionChannel

```swift
enum InstructionChannel: String, Codable {
    case terminal
    case chromeClipboard
    case clipboardOnly
    case internalNote
}
```

### 6.10 InstructionStatus

```swift
enum InstructionStatus: String, Codable {
    case draft
    case copied
    case sent
    case failed
}
```

### 6.11 DispatchRecord

```swift
struct DispatchRecord: Identifiable, Codable, Equatable {
    var id: UUID
    var taskID: String
    var target: DispatchTarget
    var createdAt: Date
    var commandOrURL: String
    var result: DispatchResult
    var windowHint: String?
}
```

### 6.12 DispatchTarget

```swift
enum DispatchTarget: String, Codable, CaseIterable, Identifiable {
    case terminal
    case chrome
    case terminalAndChrome

    var id: String { rawValue }
}
```

### 6.13 DispatchResult

```swift
enum DispatchResult: String, Codable {
    case pending
    case launched
    case failed
}
```

### 6.14 AppSettings

```swift
struct AppSettings: Codable, Equatable {
    var idDigits: Int
    var enableLocalNotifications: Bool
    var enableURLSchemeCallbacks: Bool
    var terminalApp: TerminalApp
    var browserApp: BrowserApp
    var requireConfirmationBeforeDispatch: Bool
    var copyInstructionToClipboardByDefault: Bool
    var staleRunningTaskMinutes: Int
}
```

---

## 7. 永続化

MVPではJSONファイル保存でよい。

保存先：

```text
~/Library/Application Support/AIOpsDesk/tasks.json
~/Library/Application Support/AIOpsDesk/settings.json
~/Library/Application Support/AIOpsDesk/counters.json
```

要件：

- アプリ起動時に読み込む
- 変更のたびに保存する
- 保存失敗時はアプリ内イベントに記録する
- JSON破損時に備え、`.bak` を残す
- 将来的にSQLiteへ移行できるよう、永続化層は `TaskStoreProtocol` で抽象化する

---

## 8. サービス設計

### 8.1 TaskStore

責務：

- タスク一覧の保持
- CRUD
- ステータス更新
- イベント追加
- 指示追加
- 永続化

主要メソッド例：

```swift
protocol TaskStoreProtocol {
    func createTask(input: CreateTaskInput) throws -> AITask
    func updateTask(_ task: AITask) throws
    func deleteTask(id: String) throws
    func task(id: String) -> AITask?
    func addEvent(taskID: String, event: TaskEvent) throws
    func addInstruction(taskID: String, text: String, channel: InstructionChannel) throws
    func updateStatus(taskID: String, status: TaskStatus, message: String?) throws
}
```

### 8.2 IDGenerator

責務：

- prefixごとの連番管理
- counters.jsonの読み書き
- ID採番

主要メソッド例：

```swift
protocol IDGeneratorProtocol {
    func nextID(for kind: TaskKind) throws -> String
}
```

### 8.3 DispatchService

責務：

- Terminal起動
- Chrome起動
- Terminal + Chrome起動
- 既存Terminalセッションへの指示送信
- 失敗時のイベント記録

主要メソッド例：

```swift
protocol DispatchServiceProtocol {
    func dispatchToTerminal(task: AITask) async throws
    func dispatchToChrome(task: AITask) async throws
    func dispatchBoth(task: AITask) async throws
    func sendInstruction(_ instruction: TaskInstruction, to task: AITask) async throws
    func reopenTarget(for task: AITask) async throws
}
```

### 8.4 NotificationService

責務：

- macOS通知許可の取得
- 通知カテゴリ登録
- 通知送信
- 通知アクション処理
- テキスト返信処理

主要メソッド例：

```swift
protocol NotificationServiceProtocol {
    func requestAuthorization() async
    func configureCategories()
    func notifyAwaitingInput(task: AITask, message: String)
    func notifyDone(task: AITask, message: String)
    func notifyFailed(task: AITask, message: String)
}
```

### 8.5 URLRouter

責務：

- `aiopsdesk://` URL解析
- endpoint dispatch
- task状態更新
- event追加
- 通知送信

主要メソッド例：

```swift
protocol URLRouterProtocol {
    func handle(url: URL)
}
```

---

## 9. Dispatch詳細

### 9.1 Terminal dispatch

macOS標準TerminalをAppleScriptで操作する。

実行時に以下を行う。

1. Terminalを起動
2. 新規tab/windowを開く
3. tab titleにタスクIDを入れる
4. 作業ディレクトリへ移動
5. ユーザー指定コマンドを実行
6. 開始・完了・失敗をURL schemeでAIOpsDeskへ通知

実行コマンドはwrapperで包む。

例：

```bash
cd "/path/to/repo"
printf '\033]0;[C-01] Fix login\007'
open "aiopsdesk://task-log?id=C-01&level=info&message=Started"
set -o pipefail
{
  claude "Fix login bug and run tests"
} 2>&1 | tee "/tmp/aiopsdesk-C-01.log"
status=${PIPESTATUS[0]}
if [ "$status" -eq 0 ]; then
  open "aiopsdesk://task-done?id=C-01&exitCode=0&message=Completed"
else
  open "aiopsdesk://task-failed?id=C-01&exitCode=$status&message=Failed"
fi
```

Swiftからはコマンド文字列を適切にescapeすること。

### 9.2 AppleScript例

```applescript
tell application "Terminal"
    activate
    do script "cd '/path/to/repo'; printf '\\033]0;[C-01] Fix login\\007'; claude 'Fix login bug'"
end tell
```

実装では直接文字列結合を避け、shell escape関数を用意する。

### 9.3 Chrome dispatch

Google Chromeを開く。

方法はどちらでもよい。

```bash
open -a "Google Chrome" "https://chatgpt.com/"
```

またはAppleScript：

```applescript
tell application "Google Chrome"
    activate
    open location "https://chatgpt.com/"
end tell
```

タスクに `chromeURL` がない場合はエラーイベントを追加する。

### 9.4 Terminalへの追加指示送信

MVPの優先順位：

1. タスクID付きTerminal tabを探して、そこへ指示を送る
2. 失敗した場合は指示をクリップボードへコピーし、該当Terminalを前面に出す
3. それも失敗した場合は内部メモとして保存する

Terminal tabを識別するため、dispatch時にtab titleへ `[TASK_ID]` を入れる。

実装方針：

- `Terminal` のwindow/tabを走査する
- `custom title` または `name` に `[C-01]` が含まれるtabを探す
- 見つかったら `do script` で指示テキストを送る
- 送信前に危険な文字列はescapeする

注意：

- Terminalへの自動入力はAccessibility/Automation許可に依存する
- すべてのCLIが実行中stdinを受け取れるわけではない
- 失敗時にアプリがクラッシュしないこと

### 9.5 Chromeへの追加指示送信

MVPでは完全自動入力は必須にしない。

安全な実装：

1. 指示をクリップボードへコピー
2. 対象URLまたはChromeを前面に出す
3. アプリ内に「コピー済み。Chromeの入力欄へ貼り付けてください」と表示

任意実装：

- Accessibility許可がある場合のみ、Chromeへpasteを試す
- 自動pasteは設定でON/OFFできるようにする
- デフォルトはOFF

---

## 10. URL scheme詳細

### 10.1 Info.plist

`CFBundleURLTypes` に以下を登録する。

```xml
<key>CFBundleURLTypes</key>
<array>
  <dict>
    <key>CFBundleURLName</key>
    <string>com.example.AIOpsDesk</string>
    <key>CFBundleURLSchemes</key>
    <array>
      <string>aiopsdesk</string>
    </array>
  </dict>
</array>
```

### 10.2 SwiftUIでの受信

```swift
WindowGroup {
    ContentView()
        .onOpenURL { url in
            urlRouter.handle(url: url)
        }
}
```

### 10.3 endpoint処理

#### task-awaiting

入力：

```text
aiopsdesk://task-awaiting?id=C-01&message=Permission%20needed
```

処理：

- 対象タスクを検索
- statusを `awaitingInput` に変更
- eventを追加
- macOS通知を出す
- アプリ内通知センターに表示

#### task-done

入力：

```text
aiopsdesk://task-done?id=C-01&exitCode=0&message=Completed
```

処理：

- statusを `done` に変更
- completedAtを設定
- eventを追加
- macOS通知を出す

#### task-failed

入力：

```text
aiopsdesk://task-failed?id=C-01&exitCode=1&message=Tests%20failed
```

処理：

- statusを `failed` に変更
- eventを追加
- macOS通知を出す

#### task-log

入力：

```text
aiopsdesk://task-log?id=C-01&level=info&message=Running%20tests
```

処理：

- eventを追加
- statusは原則変更しない
- levelがerrorの場合は必要に応じて通知

#### task-instruction

入力：

```text
aiopsdesk://task-instruction?id=C-01&text=Please%20continue
```

処理：

- instructionを追加
- 可能ならdispatch先に送信
- 送信結果をeventへ記録

---

## 11. 通知詳細

### 11.1 通知カテゴリ

カテゴリ名：

```text
TASK_ATTENTION
TASK_DONE
TASK_FAILED
```

### 11.2 アクション

```swift
let openAction = UNNotificationAction(
    identifier: "OPEN_TASK",
    title: "Open",
    options: [.foreground]
)

let doneAction = UNNotificationAction(
    identifier: "MARK_DONE",
    title: "Done",
    options: []
)

let replyAction = UNTextInputNotificationAction(
    identifier: "SEND_INSTRUCTION",
    title: "Send Instruction",
    options: [.foreground],
    textInputButtonTitle: "Send",
    textInputPlaceholder: "Instruction to AI task"
)
```

### 11.3 通知payload

`userInfo` に最低限以下を入れる。

```swift
[
    "taskID": "C-01",
    "eventType": "awaitingInput"
]
```

### 11.4 通知受信処理

- `OPEN_TASK`: アプリを前面に出し、該当タスクを選択
- `MARK_DONE`: タスクをdoneへ変更
- `SEND_INSTRUCTION`: テキストをinstructionとして保存し、可能ならdispatch先へ送信

---

## 12. セキュリティ・安全性

### 12.1 原則

AIOpsDeskはAI作業を便利にするが、危険操作を無制限に自動化しない。

### 12.2 必須対策

- 初期状態ではdispatch前に確認を出す設定にする
- Shell commandを実行するときはescapeを徹底する
- URL scheme経由で任意shell commandを即実行しない
- `aiopsdesk://create?...&command=...` は任意実装だが、実装する場合も自動実行はしない
- Chromeへの自動pasteはデフォルトOFF
- APIキーや秘密情報をログに保存しないよう注意喚起する
- task event logには機密情報を入れない設計にする
- 外部URL callbackは設定で無効化できるようにする

### 12.3 危険コマンド警告

Terminal dispatch前に以下のような文字列が含まれる場合は警告する。

- `rm -rf`
- `sudo`
- `chmod -R`
- `chown -R`
- `curl ... | sh`
- `wget ... | sh`
- `git push --force`
- `drop database`
- `DELETE FROM`
- `TRUNCATE`

完全な安全判定は不要。MVPでは簡易警告でよい。

---

## 13. 設定画面

設定項目：

- 通知ON/OFF
- URL scheme callback ON/OFF
- dispatch前確認 ON/OFF
- Terminal app選択
  - Terminal
  - iTerm2（将来）
- Browser app選択
  - Google Chrome
  - Safari（将来）
- ID表示桁数
- running stale判定時間
- Chrome自動paste ON/OFF
- clipboard fallback ON/OFF
- データ保存場所表示
- データexport/import

---

## 14. 実装構成

推奨ディレクトリ：

```text
AIOpsDesk/
  AIOpsDesk.xcodeproj
  AIOpsDesk/
    AIOpsDeskApp.swift
    ContentView.swift
    Models/
      AITask.swift
      TaskKind.swift
      TaskStatus.swift
      TaskEvent.swift
      TaskInstruction.swift
      DispatchRecord.swift
      AppSettings.swift
    Stores/
      TaskStore.swift
      JSONTaskPersistence.swift
      IDGenerator.swift
    Services/
      DispatchService.swift
      TerminalDispatchService.swift
      ChromeDispatchService.swift
      NotificationService.swift
      URLRouter.swift
      ShellEscaper.swift
      ClipboardService.swift
    Views/
      SidebarView.swift
      TaskListView.swift
      TaskDetailView.swift
      NotificationCenterView.swift
      NewTaskView.swift
      SettingsView.swift
      EventLogView.swift
      InstructionComposerView.swift
    Resources/
      Assets.xcassets
      Info.plist
  README.md
```

---

## 15. MVP受け入れ条件

以下を満たしたらMVP完了とする。

### タスク管理

- 新規タスクを作成できる
- 種別ごとに `C-01`, `R-01`, `P-01`, `M-01` が自動採番される
- アプリ再起動後もタスクと連番が維持される
- タスク一覧・詳細を表示できる
- ステータスを変更できる
- イベントログが記録される

### Terminal dispatch

- タスクからTerminalを起動できる
- タブまたはwindowにタスクIDが表示される
- 指定ディレクトリで指定コマンドが実行される
- コマンド成功時に `task-done` callbackで状態がdoneになる
- コマンド失敗時に `task-failed` callbackで状態がfailedになる

### Chrome dispatch

- タスクからChromeでURLを開ける
- URL未設定時はエラーイベントが記録される

### URL scheme

- `aiopsdesk://task-awaiting?id=C-01&message=...` で対象タスクがawaitingInputになる
- `aiopsdesk://task-done?id=C-01` でdoneになる
- `aiopsdesk://task-failed?id=C-01` でfailedになる
- `aiopsdesk://task-log?id=C-01&message=...` でeventが追加される

### 通知

- awaitingInput時にmacOS通知が出る
- done時にmacOS通知が出る
- failed時にmacOS通知が出る
- 通知アクションからタスクを開ける
- 通知のテキスト返信がinstructionとして保存される

### 通知センター

- awaitingInputタスクが優先表示される
- runningタスクが表示される
- recent eventsが表示される
- 通知センターから追加指示を送れる

---

## 16. テスト計画

### 16.1 手動テスト

#### ID採番

1. AI Codingタスクを3件作る
2. `C-01`, `C-02`, `C-03` になること
3. Researchタスクを1件作る
4. `R-01` になること
5. アプリ再起動後、AI Codingタスクを追加
6. `C-04` になること

#### URL scheme

Terminalで以下を実行する。

```bash
open "aiopsdesk://task-awaiting?id=C-01&message=Permission%20needed"
open "aiopsdesk://task-log?id=C-01&level=info&message=Running%20tests"
open "aiopsdesk://task-done?id=C-01&exitCode=0&message=Completed"
```

期待結果：

- C-01のstatusが変わる
- eventが追加される
- 通知が出る

#### Terminal dispatch

タスクに以下のコマンドを設定する。

```bash
echo hello
```

期待結果：

- Terminalが開く
- コマンドが実行される
- 完了後、タスクがdoneになる

失敗ケース：

```bash
exit 1
```

期待結果：

- タスクがfailedになる

#### Chrome dispatch

Chrome URLに以下を設定する。

```text
https://chatgpt.com/
```

期待結果：

- ChromeでURLが開く
- dispatch eventが追加される

### 16.2 Unit Test候補

- IDGenerator
- URLRouter
- TaskStore status update
- JSON persistence
- ShellEscaper
- dangerous command detector

---

## 17. 将来拡張

### v0.2

- Menu bar常駐
- iTerm2対応
- tmux session対応
- `aiopsdeskctl` CLI
- Raycast extension
- タスクテンプレート
- Markdown export
- タスクごとのログファイルビューア

### v0.3

- Chrome extension
- ChatGPT/Claude/CursorのWeb画面との連携
- Slack/Discord/ntfy通知
- GitHub issue / PR連携
- Linear / Notion連携
- タスク実行時間の可視化
- 自動stale検知

### v0.4

- 複数AIエージェントのキュー管理
- ローカルLLMによるタスク要約
- 作業ログから日報生成
- チーム共有
- クラウド同期

---

## 18. 実装時の注意

- まず動くMVPを優先する
- UIはシンプルでよい
- 外部依存は極力入れない
- CombineまたはObservableObject/Observable macroを使い、状態更新をSwiftUIへ反映する
- エラーで落ちず、必ずevent logに残す
- AppleScript/Automation許可が必要な場合は、ユーザーに分かるエラーメッセージを出す
- URL encode/decodeを正しく扱う
- shell escapeを必ず行う
- 直接的な危険コマンド自動実行は避ける
- すべての主要操作はevent logに残す

---

## 19. 最初に実装する順番

1. Models
2. JSON persistence
3. IDGenerator
4. TaskStore
5. 3ペインUI
6. Task作成画面
7. URLRouter
8. NotificationService
9. Terminal dispatch
10. Chrome dispatch
11. Instruction composer
12. Notification actions
13. Settings
14. README

---

## 20. READMEに含める内容

実装完了時、READMEには以下を含める。

- アプリ概要
- 必要環境
- Xcodeでの開き方
- 初回起動時の権限設定
- タスク作成方法
- Terminal dispatch方法
- Chrome dispatch方法
- URL scheme hook例
- 通知アクションの使い方
- 既知の制限
- セキュリティ注意事項

---

## 21. サンプルタスクテンプレート

### Claude Code用

```text
Title: Fix login bug
Kind: AI Coding
Working Directory: /path/to/repo
Terminal Command:
claude "Fix the login bug. Run tests. Summarize changed files."
Goal:
ログイン不具合を修正する
Done Criteria:
- 関連テストが通る
- 変更ファイル一覧が出る
- リスクが説明される
```

### Codex CLI用

```text
Title: Refactor API client
Kind: AI Coding
Working Directory: /path/to/repo
Terminal Command:
codex "Refactor the API client to improve error handling. Run tests."
Goal:
API clientのエラーハンドリングを改善する
Done Criteria:
- 型チェックが通る
- テストが通る
- 破壊的変更がない
```

### ChatGPT Research用

```text
Title: Competitor research
Kind: Research
Chrome URL: https://chatgpt.com/
Goal:
競合3社の価格、機能、ポジショニングを調査する
Done Criteria:
- 比較表がある
- 根拠URLがある
- 未確認事項が明記されている
```

---

## 22. 完了条件

AIコーディングエージェントは、以下を納品すること。

- Xcodeで開けるmacOS Appプロジェクト
- SwiftUI実装一式
- URL scheme登録済みInfo.plist
- ローカル通知実装
- Terminal/Chrome dispatch実装
- JSON永続化実装
- README.md
- 主要ロジックの簡単なテスト、または手動テスト手順

最重要の体験は、**複数のAI作業が今どうなっているかをAIOpsDeskだけ見れば分かり、必要な指示をAIOpsDeskから出せること**である。
