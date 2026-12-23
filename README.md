# Workhorse

**iOS デバイス上で SLM（Small Language Model）をオンデバイス実行し、完全オフライン環境でも利用できるローカル生成AIチャットアプリ**

ChatGPT や Claude のような汎用チャット体験を、クラウドに依存せず端末内だけで完結させることを目指したネイティブ iOS アプリケーションです。会話データは端末の外に送信されず、モデルライブラリから用途やストレージ容量に合わせて GGUF 形式のモデルを自由に選択・切り替えられます。

---

## 主な機能

- **完全オフライン・オンデバイス推論**
  - `llama.cpp`（`llama.xcframework`）をアプリ内に組み込み、iOS 実機上で SLM を直接推論。
  - トークン単位のリアルタイムストリーミング出力、生成の途中停止、回答の再生成、クリップボードへのコピーに対応。
- **モデルライブラリと柔軟なモデル選択**
  - アプリ内から Hugging Face 上の GGUF モデルを進捗表示付きでダウンロード（キャンセル対応）・ワンタップで切り替え可能。
  - フィルタリング（すべて / 保存済み / 画像対応 / 軽量）やストレージ使用量の確認が可能。
  - **カスタムモデル対応**：アプリの `Documents/Models/` フォルダに任意の `.gguf` ファイルを配置すると自動で認識し、ライブラリからロード可能。
- **チャットスレッド管理**
  - サイドバーから日付セクション（今日 / 昨日 / 過去7日間）ごとに会話スレッドを管理し、新規チャットの作成や履歴の切り替えが可能。
- **推論モニター**
  - 生成速度（`tok/s`）や初回トークン出力時間（TTFT: Time to First Token）を推論ごとに計測。
  - メモリ使用量・CPU・内訳（モデル本体 / KV キャッシュ / アプリ）を確認できるモニターシートを搭載。
- **iOS Simulator 向けモックモード**
  - `#if !targetEnvironment(simulator)` により、実機では `llama.cpp` でオンデバイス推論を実行し、iOS Simulator ではストリーミング応答を再現するモックエンジンへ自動切り替え。

---

## 標準カタログモデル

`ModelCatalog.swift` に定義されている初期ダウンロード対象モデルは以下の通りです（GGUF 形式）。

| モデル名 | 提供元 | ファイル名 | サイズ（目安） |
| --- | --- | --- | --- |
| **Gemma 4 E2B IT** | Google | `gemma-4-E2B-it-BF16.gguf` | 約 9.31 GB |
| **Qwen3.5 0.8B** | Qwen | `Qwen3.5-0.8B-BF16.gguf` | 約 1.56 GB |
| **Granite 4.2 3B** | IBM | `granite-4.2-3b-Q8_0.gguf` | 約 3.89 GB |
| **DFlash Qwen3.8 Flash Next** | Qwen | `dflash-Qwen3.8-Flash-Next-BF16.gguf` | 約 1.22 GB |
| **DFlash Qwen3.8 27B** | Qwen | `dflash-Qwen3.8-27B-BF16.gguf` | 約 3.86 GB |

---

## 使用技術

### アプリケーション / UI
- **Swift**（Swift 5 言語モード / Approachable Concurrency / `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` / `MemberImportVisibility` 有効）
- **SwiftUI**
  - **Observation フレームワーク**（`@Observable` / `@Environment` / `@Bindable`）による状態管理
  - `ScrollViewReader`、`LazyVStack`、`LazyVGrid` によるチャットおよびギャラリー UI
  - カスタム `Shape` / `Path` によるマスコットアイコン・スパークライングラフ描画
- **UIKit / AppKit ブリッジ**
  - `UIViewController` ラッパー（`StatusBarViewController`）による画面遷移時のステータスバースタイル制御
  - キーボード表示状態の監視・格納、`UIPasteboard` / `NSPasteboard` によるコピー、アプリ終了通知（`willTerminateNotification`）時のエンジンシャットダウン処理

### 推論エンジン / AI バックエンド
- **llama.cpp（`Frameworks/llama.xcframework`）**
  - `org.ggml.llama` の XCFramework（`ios-arm64` / `ios-arm64_x86_64-simulator` / `macos-arm64_x86_64`）を埋め込み、Swift から C API を直接呼び出し（`LibLlama.swift`）。
  - GGML バックエンド（Metal / CPU / BLAS / GGUF）を利用し、GGUF モデルの読み込み・トークナイズ・デコードを実行。
  - モデル内蔵のチャットテンプレート（`llama_model_chat_template` / `llama_chat_apply_template`）を自動適用し、未定義時はフォールバック形式を使用。
  - マルチバイト UTF-8 トークンの分割出力をバイトバッファで結合し、文字化けを防ぎつつストリーミング出力。
- **主な推論パラメータ設定（`LibLlama.swift` / `AppModel.swift`）**
  - コンテキスト長：最大 `8192`（モデルの学習時コンテキスト長との最小値を自動選択）
  - バッチサイズ：`n_batch` 最大 `2048`、`n_ubatch` 最大 `512`
  - CPU スレッド数：`processorCount - 2` を基準に 1〜8 の範囲で自動決定
  - サンプラーチェーン：`Top-K (40)` → `Top-P (0.9)` → `Temperature (0.7)` → `Dist`
  - 生成上限：1 ターンあたり最大 `512` トークン（直近 8 メッセージ・各最大 1,500 文字を履歴として投入）

### 並行処理・データ / ネットワーク管理
- **Swift Concurrency**
  - `actor`（`LlamaEngine`）によるモデルロード・アンロード・推論タスクのライフサイクルと排他制御
  - `AsyncThrowingStream` と `Task.detached` によるバックグラウンド推論およびトークン・統計情報の逐次配信
  - `Task.checkCancellation()` / `continuation.onTermination` による協調的キャンセル
- **Foundation**
  - `URLSessionDownloadTask` と `NSKeyValueObservation`（`progress.fractionCompleted`）によるモデルダウンロードと進捗監視
  - `FileManager` による `Documents/Models/` ディレクトリの管理およびカスタム `.gguf` ファイルのスキャン

---

## プロジェクト構成

```text
ios-local-llm-chat/
├── Frameworks/
│   └── llama.xcframework/                  # llama.cpp (GGML / Metal / CPU) バイナリフレームワーク
├── Workhorse/
│   ├── App/
│   │   ├── MyApp.swift                     # エントリポイント・アプリ終了時のエンジン解放処理
│   │   ├── ContentView.swift               # ルート画面レイアウト・サイドバー／シート遷移制御
│   │   └── AppModel.swift                  # @Observable なアプリ全体の状態管理・ダウンロード・推論連携
│   ├── Core/
│   │   ├── Engine/
│   │   │   ├── ModelCatalog.swift          # 標準 GGUF モデル定義・保存先ディレクトリ管理
│   │   │   └── LlamaCpp/
│   │   │       ├── LibLlama.swift          # llama.cpp C API ラッパー（コンテキスト・トークナイズ・サンプリング・生成）
│   │   │       └── LlamaEngine.swift       # actor ベースの非同期推論エンジン（実機用 & Simulator モック）
│   │   └── DesignSystem/
│   │       ├── Theme.swift                 # カラーパレット・カードスタイル・共通 UI 定義
│   │       ├── MascotView.swift            # マスコットキャラクターのベクター描画コンポーネント
│   │       └── StatusBar.swift             # iOS ステータスバーのライト/ダークスタイル制御
│   ├── Features/
│   │   ├── Chat/
│   │   │   ├── ChatView.swift              # チャットログ表示・ストリーミング描画・メッセージアクション
│   │   │   └── Chrome.swift                # トップバー・ホーム画面・入力コンポーザー・添付パネル・統計カプセル
│   │   ├── Sidebar/
│   │   │   └── SidebarView.swift           # 会話履歴サイドバー・オフライン切替 UI
│   │   ├── ModelLibrary/
│   │   │   └── ModelLibraryView.swift      # モデル一覧・フィルタ・ストレージ表示・ダウンロード進捗 UI
│   │   └── Monitor/
│   │       └── MonitorSheet.swift          # 推論モニターシート・スパークライングラフ
│   └── Resources/
│       └── Assets.xcassets/                # アプリアイコン・マスコット画像アセット
└── ios-local-llm-chat.xcodeproj/           # Xcode プロジェクト設定
```

---

## セットアップ・実行方法

### 動作環境
- macOS / Xcode
- **iOS 実機**（`llama.cpp` によるオンデバイス推論を行う場合）
  - ※ iOS Simulator でもビルド・起動でき、モック応答により UI や画面遷移の確認が可能です。

### ビルド手順
1. リポジトリをクローンします。
   ```bash
   git clone <repository-url>
   cd ios-local-llm-chat
   ```
2. `ios-local-llm-chat.xcodeproj` を Xcode で開きます。
3. ターゲット `Workhorse` の **Signing & Capabilities** で、自身の Development Team と Bundle Identifier を設定します。
4. 接続した iOS 実機（または Simulator）を選択し、ビルド＆実行します。

### モデルの導入とチャット開始
1. アプリ起動後、画面上部のモデル選択チップをタップして **モデルライブラリ** を開きます。
2. 利用したいモデル（例：`Qwen3.5 0.8B` や `Gemma 4 E2B IT`）の **入手** をタップしてダウンロードします。
3. ダウンロード完了後、保存済みモデルをタップして有効化（ロード）するとチャットを開始できます。
4. 独自の GGUF モデルを利用する場合は、アプリの `Documents/Models/` ディレクトリに `.gguf` ファイルを配置してアプリを再起動してください。
