# Zenbukko Shelf for Mac 0.4.0（ベータ）

Apple Silicon（M1以降）、macOS 14以降向け。Windows版とは別のネイティブアプリです。大学の公式アプリではありません。

## 初回の導入

1. ZIPを展開し、このフォルダの **Setup.command** を開きます。
2. ターミナルでセットアップが進みます。初回はNode.js、Python、Whisperモデル（約1.6GB）などを取得します。インターネット接続と、目安として10GB以上の空き容量が必要です。アプリ専用のフォルダに保存され、管理者権限、Homebrew、Xcodeのインストールは不要です。
3. セットアップ完了後、ユーザーのホームの「アプリケーション」（~/Applications）から **Zenbukko Shelf** を開けます。
4. アプリの設定（または科目がない画面）の「ZEN Studyにログイン」から初回ログインを開始し、公式サイトで自分のアカウントにログイン。ターミナルへ戻ってReturnを押します。
5. 本棚で「科目を追加」を押し、ZEN Studyの科目URLを貼り付けます。

macOSが未公証のアプリを拒否する場合は、下記のソースからの導入方法を使ってください。この配布は開発者IDでの公証・署名を行っていないベータ版です。

既存のZenbukko環境がある場合は、既存データや設定を上書きせずアプリ本体だけ更新します。同じSetupを再実行して更新できます。旧アプリは ~/Applications 内にバックアップされます。

## AI学習用データの書き出し

保存済みの授業回を開き、「AI用に書き出す」を押します。文字起こし・OCRテキスト・PDFをZIPで保存します。ZIPの study.md にAIへの学習依頼例と取得したテキストをまとめ、materials に元の資料を収録します。
ChatGPTやMuseへ自動送信する機能ではありません。保存・AI提供が許可された教材のみ、必要なファイルを選んで添付してください。ZIPが利用できないサービスには展開した study.md や個別PDFを添付できます。動画・ログイン情報・確認テストのJSONは含まれません。

## 動作確認

Apple Siliconの開発Mac（macOS 27.2.1）で新規インストールを模した隔離ホームへのセットアップ、依存物とモデルの取得、合成音声の文字起こし、日本語PDFのOCR、架空の授業データの書き出しを確認しています。macOS 14はビルドの最低対象ですが、別機種・macOSバージョンでの動作や、実際の大学アカウントによる教材取得は未検証です。Intel Macは未対応です。

## プライバシー

データは ~/.local/share/zenbukko に保管されます。個人のログイン情報・教材・処理データを他人に渡さないでください。公開・配布は許可された素材に限ります。ポート開放や外部公開は行わないでください。

## クレジット

Zenbukko: https://github.com/lkjsxc/zenbukko — Apache-2.0、commit d18545548a78b8d2c2758b15fa97a2049d4d4c0a（Mac環境用の接続・安全性修正を加えたソースを同梱）
Whisper.cpp: https://github.com/ggml-org/whisper.cpp — MIT、commit 080bbbe85230f624f0b52127f1ae1218247989f9 からApple Silicon向けにビルド。WHISPER-LICENSEを同梱。
NDLOCR-Lite: https://github.com/ndl-lab/ndlocr-lite
その他: Node.js、uv、Python/PDFium、FFmpeg等は初回に取得します。各依存物の利用条件に従ってください。

## Macのセキュリティで開けない場合（重要）

この配布版はAppleのDeveloper IDで署名・公証された製品ではないため、Safariなどで取得したZIPから展開した Setup.command やアプリを、macOSのGatekeeperが確認できない場合があります。ZIPが破損しているとは限りません。セキュリティ機能を無効化するコマンドは使いません。

### 推奨：ソースからこのMacでビルドして導入（無料）

AppleのCommand Line Toolsが必要です。初回のみ、未導入の場合はターミナルで `xcode-select --install` を実行し、Appleの案内に従ってインストールしてください。完全なXcodeアプリやHomebrew、Apple Developer Programへの加入は不要です。

1. ターミナルを開きます。
2. 以下で公開ソースを取得します（同名のフォルダがある場合は別フォルダ名を使ってください）。

```sh
git clone https://github.com/Haru-Kunieda/zenbukko-shelf.git ~/Documents/zenbukko-shelf-source
cd ~/Documents/zenbukko-shelf-source
```

3. [Install-from-source.sh](Install-from-source.sh) と [Setup.command](Setup.command) の内容を確認し、問題なければ次を実行します。

```sh
zsh macos/Install-from-source.sh
```

SwiftUIアプリとWhisperを利用するMac上でビルドし、Node.jsやOCRなども準備します。最初のビルドには時間がかかります。すでにZenbukko Shelfを利用中の場合はアプリを閉じてから実行してください。教材やセッションは保持されます。

### 配布ZIPについて

配布ファイルを使いたい場合は、READMEに掲載しているSHA-256と一致するか確認し、Appleの[Macでアプリを安全に開く](https://support.apple.com/ja-jp/102445)の説明を読んでください。「悪意のあるソフトウェアを検出」「破損」などの警告の場合は実行を中止してください。Gatekeeperを一括で無効にしたり、隔離属性を削除する必要はありません。

警告なしの一般配布にはDeveloper IDによる署名とAppleの公証が必要です。現在の配布版にはその資格情報がないため、公証済みとは表示しません。
