Zenbukko Shelf Windows 0.2.3 — beta
===================================

ZEN大学の非公式の個人復習ツールです。元のZenbukko本体と日本語の本棚を使えます。
大学の公式アプリではありません。各自のアカウントでログインし、保存が許可された教材のみ使用してください。

準備（Windows 10/11 x64）
1. ZIPを展開し、フォルダを自分のPCの専用フォルダに置いてください。
   初回セットアップはネット接続と数GB以上の空き容量が必要です。
2. Setup.cmd を実行します。Node.js、Poppler、Whisper、NDLOCR-Lite、モデルを専用フォルダ内に導入します。
   管理者権限は不要です。ダウンロードには時間がかかります。
   NVIDIA GPU対応PCでCUDAを使いたい場合は Setup-CUDA.cmd を選択できます。
3. 完了後、デスクトップ「Zenbukko Shelf」または Launch.vbs を開く。
4. 「ZEN Studyにログイン」を押して、自分で公式サイトにログインします。
   本棚に戻り「ログインを確認」を押してください。ターミナル操作は不要です。
5. 科目URLを貼って、保存したい授業回と処理を選んでください。
6. 設定の「Zenbukko本体を開く」から既存のWeb UIも利用できます。

PowerShellの組織ポリシー等でセットアップが拒否された場合は無理に解除しないでください。
許可された個人PCでは、ファイルの出所を確認し、通常のWindows実行手順に従ってください。
セットアップに失敗したら表示されたエラーを確認してください。途中までのダウンロードは再利用します。

本棚の科目名変更・学期分類・削除は表示登録だけに作用し、保存済み教材を消しません。
ログイン情報、講義、文字起こし、PDFは data 以下に保存されます。
そのフォルダを他人へ渡したり公開しないでください。再配布する場合は元のZIPだけを渡してください。
大学の規約、著作権、講師や学生のプライバシーを尊重してください。
外部AIへの送信、iPad遠隔操作、端末間同期はこの版には含まれません。

確認済み：Zenbukko本体のWindowsビルド、CPUおよびRTX 3070での合成音声文字起こし、
日本語テストPDFのOCR、ローカル接続。実際の大学アカウントでの教材取得は利用者が行ってください。

技術・出所：
Shelf Windowsは既存Mac版の設計をもとに作った別実装。Nodeと標準ブラウザを使用。
Zenbukko (https://github.com/lkjsxc/zenbukko)
コミット d18545548a78b8d2c2758b15fa97a2049d4d4c0a、Apache-2.0、backend-source.zip内にLICENSE同梱。
Zenbukko Shelf Mac版: https://github.com/Haru-Kunieda/zenbukko-shelf
Whisper.cpp: https://github.com/ggml-org/whisper.cpp
NDLOCR-Lite: https://github.com/ndl-lab/ndlocr-lite
Poppler Windows: https://github.com/oschwartz10612/poppler-windows
Node.js: https://nodejs.org/    uv: https://github.com/astral-sh/uv
各依存ソフトの利用条件に従ってください。第三者のモデルや実行ファイルはこのZIPに再配布せず、初回に検証付きで取得します。


0.2.0の変更
- 参考デザインに沿った本棚 / 新しいWindows用アイコン
- 専用ブラウザでのログイン確認と科目URLからの追加
- 学期フォルダから科目一覧へ、科目から授業回へ移動
- 科目ごとの12色プリセットと自由色（科目追加・編集で選択）
- ログインと科目の追加は開発PC上で確認済み。色設定とフォルダ操作は架空データで自動テスト済み。
- 別のPCでの新規インストールと、実際の授業教材の保存は利用者自身で確認してください。

0.2.1の変更
設定の「更新を確認」または Update.cmd で GitHub から更新できます。
保存処理やログイン操作が完了してから実行してください。教材・ログイン情報は変更しません。
バックエンドが変更される更新は自動適用せず、移行手順を案内します。

0.2.2: GitHubの更新ファイル取得方法を改善。

0.2.3: 科目の色から調和する淡い2色を自動生成し、本棚の各授業に交互に反映。
