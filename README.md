# Zenbukko Shelf

大学の講義を学期と科目で整理し、復習したい回の文字起こしや資料のテキストを切り替えて読めるmacOSアプリです。

[Zenbukko](https://github.com/lkjsxc/zenbukko) を利用する非公式のGUIです。講義の処理は既存のZenbukkoが担い、Shelfは科目の整理、処理状況の表示、保存済みファイルの閲覧を担当します。大学の公式アプリではありません。

## 実装

[main.swift](main.swift) にSwiftUIとAppKitを使った画面と状態管理をまとめています。TermFoldersは学期と科目の対応、JobMeterは進捗表示、CourseRefは講義URLの解析を担当します。

## ビルド

Apple Silicon搭載Mac、macOS 14以降、Xcode Command Line Toolsが必要です。

```sh
zsh build.sh
```

コンパイル、セルフテスト、ローカル署名を実行し、`build/Zenbukko Shelf.app` を作成します。同名の出力がある場合は事前に別の場所に移してください。

## 実際の講義と連携するには

- バックエンドは別途必要です。開発環境はZenbukkoのコミット d185455 にローカル変更を加えたもので、上流版だけでの動作は未検証です。
- 起動スクリプトは `~/.local/share/zenbukko` にビルド済みのZenbukkoとNode.jsの実行環境がある前提です。内容を確認し、必要に応じてパスを調整して `~/Documents/Zenbukko/Zenbukkoを開く.command` に配置します。既存の設定は上書きしないでください。
- ShelfはローカルAPI（127.0.0.1の8788番）と連携し、同ディレクトリ配下の `data/downloads` から資料を読みます。利用権限のある教材のみ、提供元の規約の範囲内で利用してください。

## 制作範囲

既存OSSを活用した個人制作です。企画、画面仕様の決定、改善指示を担当し、実装の大部分に生成AIを使用しました。バックエンド本体、講義資料、履修情報、ログイン情報は含みません。
