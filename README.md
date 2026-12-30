# Zenbukko Shelf

WindowsとMacで、ZEN大学の授業を学期・科目・授業回ごとに整理して復習できる非公式デスクトップアプリです。文字起こし・PDFのOCR・保存済み教材の閲覧に対応します。[Zenbukko](https://github.com/lkjsxc/zenbukko) をバックエンドとして利用します。大学の公式サービスではありません。

## ダウンロード

| OS | 提供状況 |
| --- | --- |
| Windows 10 / 11 (x64) | **[Windows版 v0.2.7 をダウンロード](https://raw.githubusercontent.com/Haru-Kunieda/zenbukko-shelf/main/downloads/Zenbukko-Shelf-Windows-v0.2.7.zip)**（ベータ） |
| macOS 14以降 / Apple Silicon | **[Mac版 v0.4.0 をダウンロード](https://raw.githubusercontent.com/Haru-Kunieda/zenbukko-shelf/main/downloads/Zenbukko-Shelf-Mac-v0.4.0.zip)**（ベータ） |

**Macでセキュリティ警告が出る場合：** [Mac版のソース導入ガイド](macos/README-Mac.md#macのセキュリティで開けない場合重要) を使って、通常のセキュリティ設定のまま各自のMacでビルドできます。

![Windows版の教科一覧（架空の科目）](docs/windows-shelf.png)

![Windows版のレトロモダン本棚（架空の科目）](docs/windows-bookshelf.png)

狭いウィンドウでも読みやすいよう、本棚は自動で列数を調整し、科目一覧は開閉可能です。

<img src="docs/windows-narrow.png" width="320" alt="狭いウィンドウの表示例（架空の科目）">

## Windows版：はじめて使う方へ

### 1. 準備するもの

- Windows 10 / 11の64ビットPC
- 最新のGoogle ChromeまたはMicrosoft Edge
- インターネット接続（初回は複数GBのダウンロード）
- 空き容量は目安として10GB以上。動画や教材を保存する場合はさらに必要です。
- ZEN Studyの自分のアカウント
- CPUで動作します。NVIDIA GPU対応環境ではCUDA版のセットアップも選べます。専用GPUや有料AIの契約は必須ではありません。

### 2. ZIPを展開

1. 上のダウンロードリンクからZIPを保存してください。
2. エクスプローラーでZIPを右クリックし「すべて展開」を選択します。
3. 展開先に、例えば自分のドキュメント内の Zenbukko Shelf フォルダを選びます。書き込み権限のある場所を使い、ZIPを開いたまま実行しないようにしてください。

ダウンロードしたZIPのSHA-256：
`38285FC100CA28BEDDD68723052147F9EC389C12A2D32E01FB730956FAF0A0BD`

### 3. 初回セットアップ

1. 展開したフォルダの **Setup.cmd** をダブルクリックします。NVIDIA GPUでCUDAを利用したい場合は **Setup-CUDA.cmd** を選びます。
2. セットアップ画面が開きます。Node.js、Zenbukko、Whisper、OCRをアプリ専用フォルダに準備するので、そのまま完了を待ちます。初回は回線やPCによって長くかかります。
3. 「Setup completed.」と表示されたら画面を閉じ、デスクトップまたはスタートメニューの「Zenbukko Shelf」を開きます。ショートカットがなければ **Launch.vbs** から起動できます。

ソフトウェアを取得する手順は `windows/Setup.ps1` で確認できます。Windowsのセキュリティ警告が出た場合は出所を確認し、学校・職場のPCの制限を無理に解除しないでください。管理者権限は通常不要です。

### 4. ZEN Studyに接続する

1. アプリの「ZEN Studyに接続」（または設定の「ZEN Studyにログイン」）を開きます。
2. 「ログイン画面を開く」を押し、専用ブラウザの**公式ZEN Studyページ**に自分のアカウントでログインします。認証が必要な場合は公式画面の指示に従ってください。
3. Shelfに戻って「ログインを確認」を押します。確認完了まで専用ブラウザを閉じないでください。

パスワードをShelfへ入力する必要はありません。ログイン状態はこのPC内に保存されます。

### 5. 本棚に科目を追加する

- 「科目を追加」で、ZEN Studyの科目詳細ページのURL（例：`https://www.nnn.ed.nico/courses/123456789`）を貼ります。
- 表示名、学期、教科の色を設定して「科目を取得」を押します。
- 「履修科目から選ぶ」で科目を選択すると、科目URLと正式な科目名が自動入力されます。一覧が取得できない場合、科目URLから追加してください。
- フォルダから教科を選ぶと授業回が並びます。「科目を編集」で名前・学期・色を変更できます。12色のパレットと任意の色を用意しました。指定色から調和する2色の淡いパステルを自動生成し、授業回の本棚に交互に反映します。

### 6. 許可された教材を復習する

1. 科目の本棚を開き、授業回を選択します。
2. 「この回を保存」または「まとめて保存」で対象の回と処理内容を選びます。
3. **大学・教材提供者から保存が認められているものだけ**に限定し、確認欄をチェックして開始してください。
4. 「保存状況」で処理状況を確認し、完了した授業回の「文字起こし」「資料の文字」「ファイル」を切り替えます。文字起こし・OCRは自動処理であり、誤認識があり得ます。

このアプリは補助的な復習ツールです。授業の視聴、履修状況、成績や課題の提出を代行するものではありません。

## よくある質問

**ログインが確認できない**
専用ブラウザで公式サイトにログインし直し、科目画面が開ける状態になってから確認ボタンを押してください。認証方式の変更によって接続できなくなる場合もあります。

**セットアップで止まった**
ネット接続・空き容量を確認し、表示されたエラーを控えます。途中まで正常に取得したファイルは再利用されるので、同じSetupを再実行できます。学校・組織の制限がある場合は管理者へ相談してください。

**CUDA版でエラーが出る / GPUがない**
CPU版のSetupを使う方法があります。CUDA対応は機種とドライバーに依存します。既にCUDA版を導入済みの場合は、問題の表示を添えてIssueで相談してください。

**科目を本棚から消すと教材も消える？**
本棚の登録だけが消えます。保存済みの教材は消えません。同じ科目URLから再登録できます。

**データはどこにある？**
アプリフォルダ内の `data`（ログイン状態、ブラウザプロファイル、処理結果、教材等）に保存されます。v0.2.7以降、科目・学期・色・ダウンロード設定はアプリの data/bookshelf.json に保存されます。ブラウザやウィンドウを閉じても共通の本棚を読み込みます。以前のブラウザに残る科目は初回に移行されます。利用規約の確認チェックは毎回必要です。data/bookshelf.json.bak は直前の本棚のバックアップです。フォルダ全体を他人に渡さず、配布用ZIPのみ共有してください。

**アップデートしたい**
v0.2.1以降は、アプリの設定にある「更新を確認」を押すだけで最新版を取得できます。アプリを開けないときは Update.cmd をダブルクリックしてください。保存処理中・ログイン操作中は更新できないため、完了してから実行してください。配布ファイルのSHA-256を照合し、旧版のアプリファイルをバックアップしてから更新します。教科の設定・教材・ログイン情報には触れません。バックエンドが変更される版は新しい移行手順が必要なため、自動更新を止めます。`data` や `backend` を削除しないでください。

## 動作確認状況

- Windows開発PC：アプリ起動、専用ブラウザのログイン確認、科目の登録
- 合成音声を使用したCPUおよびRTX 3070での文字起こし
- テスト用の日本語PDFでのOCR
- 架空の科目によるフォルダ操作、教科別カラー、再読み込み保持、狭い画面、JavaScriptエラーの自動確認

Windows版はまだベータです。別のPCでの初回セットアップ、すべてのGPU構成、実際の教材保存は未検証です。大学のサービス更新に伴い、動作しなくなる場合もあります。

## macOS版：簡単セットアップ

Apple Silicon搭載Mac（M1以降）・macOS 14以降が対象です。インストーラーには事前ビルド済みのSwiftUIアプリが含まれ、HomebrewやXcodeの準備は不要です。

1. 上のMac版ZIPをダウンロードして展開します。
2. フォルダ内の **Setup.command** を開き、ターミナルに「セットアップ完了」と表示されるまで待ちます。初回は複数GBのダウンロードが必要です（目安として空き容量10GB以上）。
3. ホーム内のアプリケーションフォルダ（~/Applications）から Zenbukko Shelf を開きます。
4. アプリの設定から「ZEN Studyにログイン」を選び、公式画面でログインしてからターミナルに戻りReturnを押します。
5. 科目を追加し、保存が許可された授業資料を復習に活用してください。

Mac版は未公証のベータ版です。Setup.commandを開けない場合は下の「Macのセキュリティで開けない場合」を参照してください。既存のZenbukko環境は維持されます。

SHA-256： `73beaa200cbc92ca68622ce2db52384b4f3a2391042a81b2e736bad6e2ff661c`

詳しい手順と注意事項：[Mac版ガイド](macos/README-Mac.md)

### AI学習用データの書き出し（Windows・Mac版）
保存済みの授業回の「AI用に書き出す」を押すと、文字起こし・OCRテキスト・PDFをZIPにまとめられます。WindowsではDownloadsに自動保存し、同名ファイルを上書きしません。Macでは保存場所を選べます。ZIP内の `study.md` はChatGPTやMuseの学習用ファイルとして利用できます。動画やログイン情報、確認テストのJSONは含まれません。AIへの送信は自分で行い、教材の利用条件を守ってください。

### Mac版をソースからビルドする場合
Apple Silicon・macOS 14以降・Xcode Command Line Toolsが必要です。

```sh
zsh build.sh
```

ビルドすると `build/Zenbukko Shelf.app` が作成されます。バックエンドの準備はMac版Setup.commandで行えます。

### Macのセキュリティで開けない場合（重要）

この配布版はAppleのDeveloper IDで署名・公証された製品ではないため、Safariなどで取得したZIPから展開した Setup.command やアプリを、macOSのGatekeeperが確認できない場合があります。ZIPが破損しているとは限りません。セキュリティ機能を無効化するコマンドは使いません。

#### 推奨：ソースからこのMacでビルドして導入（無料）

AppleのCommand Line Toolsが必要です。初回のみ、未導入の場合はターミナルで `xcode-select --install` を実行し、Appleの案内に従ってインストールしてください。完全なXcodeアプリやHomebrew、Apple Developer Programへの加入は不要です。

1. ターミナルを開きます。
2. 以下で公開ソースを取得します（同名のフォルダがある場合は別フォルダ名を使ってください）。

```sh
git clone https://github.com/Haru-Kunieda/zenbukko-shelf.git ~/Documents/zenbukko-shelf-source
cd ~/Documents/zenbukko-shelf-source
```

3. [Install-from-source.sh](macos/Install-from-source.sh) と [Setup.command](macos/Setup.command) の内容を確認し、問題なければ次を実行します。

```sh
zsh macos/Install-from-source.sh
```

SwiftUIアプリとWhisperを利用するMac上でビルドし、Node.jsやOCRなども準備します。最初のビルドには時間がかかります。すでにZenbukko Shelfを利用中の場合はアプリを閉じてから実行してください。教材やセッションは保持されます。

#### 配布ZIPについて

配布ファイルを使いたい場合は、READMEに掲載しているSHA-256と一致するか確認し、Appleの[Macでアプリを安全に開く](https://support.apple.com/ja-jp/102445)の説明を読んでください。「悪意のあるソフトウェアを検出」「破損」などの警告の場合は実行を中止してください。Gatekeeperを一括で無効にしたり、隔離属性を削除する必要はありません。

警告なしの一般配布にはDeveloper IDによる署名とAppleの公証が必要です。現在の配布版にはその資格情報がないため、公証済みとは表示しません。


### Mac版の検証状況
Apple Siliconの開発Macで、隔離した新規環境へのセットアップ、合成音声の文字起こし、日本語PDFのOCR、架空の教材による学習用ZIP書き出しを確認しました。別機種・macOSの古いバージョン・実際の授業取得は未検証です。

## プライバシー・利用上の注意

- このプロジェクトは大学と提携していません。規約や著作権に従い、閲覧・保存が認められた教材のみを個人の復習に使用してください。教材の第三者への再配布はしないでください。
- Windowsのローカルサーバーは127.0.0.1で待機します。外部公開やポート開放をしないでください。
- 文字起こし・OCRはPC上で処理します。外部AIへの送信、iPad遠隔操作、端末間同期はこの版にはありません。
- GitHubでエラーを報告するときは、パスワード、Cookie、セッショントークン、学籍番号、講義内容、個人情報を添付しないでください。

## 開発・クレジット

- macOS: [main.swift](main.swift)（SwiftUI / AppKit）、[build.sh](build.sh)
- Windows: [windows/](windows/)（Node.js / HTML / CSS / JavaScript）。配布ZIPには設定スクリプトと確認済みのバックエンドソースを収録しています。
- [Zenbukko](https://github.com/lkjsxc/zenbukko) — コミット `d18545548a78b8d2c2758b15fa97a2049d4d4c0a`、Apache-2.0。backend-source.zip 内に上流のLICENSEを同梱しています。
- [Whisper.cpp](https://github.com/ggml-org/whisper.cpp) / [NDLOCR-Lite](https://github.com/ndl-lab/ndlocr-lite) / [Poppler Windows](https://github.com/oschwartz10612/poppler-windows) / [Node.js](https://nodejs.org/) / [uv](https://github.com/astral-sh/uv)
- 各依存物のライセンス・利用条件に従ってください。外部のモデルや実行ファイルは配布ZIPに含めず、初回セットアップで取得します。
- 既存OSSを活用した個人制作です。企画、画面仕様、改善指示を担当し、実装の大部分に生成AIを使用しました。

不具合や改善案は [Issues](https://github.com/Haru-Kunieda/zenbukko-shelf/issues) からどうぞ。

### Windows版を更新して配布する開発者向け手順

1. `windows/` のアプリを修正し、ログイン、科目操作、データ保持、アップデートをテストします。
2. Node.jsが入ったWindows環境で、リポジトリのルートから次を実行します（バージョン番号は例）。

```powershell
powershell.exe -NoProfile -File .\scripts\Prepare-Windows-Release.ps1 -Version 0.2.3
```

3. スクリプトが新しいZIP、バージョン番号、SHA-256付きの更新マニフェスト、READMEを生成します。差分を確認し、配布ZIPの実ファイルをテストしてください。
4. 修正したアプリソース、`downloads/latest-windows.json`、新しいZIP、READMEを同じコミットで main にpushします。次回利用者が「更新を確認」を押すと新しいバージョンを取得します。GitHubのraw配信には反映まで時間がかかる場合があります。
5. バックエンドの変更は自動更新が適用されないため、互換性とデータ移行を別途検証してください。公開前にログイン情報、教材、実行ログ、ローカルプロファイルが含まれていないことを確認します。

### 確認テストの復習（Windows）

保存済みの授業回から確認テストを開き、選択問題・記述問題を復習できます。問題のコピーや解答のリセットに対応し、正解情報が保存されている場合だけ採点します。大学へ解答を送信する機能はありません。

![確認テストの復習（架空データ）](docs/windows-quiz.png)
