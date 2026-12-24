# Web 版の公開先を Cloudflare Pages へ移行する

- 作成日：2026-12-24
- 担当（人間／エージェント）：aki／Codex
- ブランチ名：chore/cloudflare-pages-hosting

## 目的

main への統合前に PR ごとのプレビューで Web 版を確認できるようにする。

## 要件

1. main push と main 向け PR で既存の GitHub Actions の検証と App Check キーの扱いを維持し、ルート配信用の web-build を7日間保存する。
2. Wrangler 4.177.0 で rc-setting-manager に直接アップロードする。main は本番、PR は pr-<番号> に配信し、公開 URL をジョブ概要に記載する。Cloudflare のトークンかアカウント ID が欠ける場合は通知してデプロイを正常にスキップする。
3. 指定の _redirects と _headers を追加し、web/404.html を削除する。CSP は既存の meta で管理する。
4. OGP、成果物検証、設定画面、テスト、README、公開・セキュリティガイド、プライバシーポリシーを新しい配信先に合わせる。

## 完了条件

- [x] GitHub Pages 専用処理と権限がなく、既存ゲートと指定の成果物設定を確認できる。
- [x] 本番 https://rc-setting-manager.pages.dev/ と PR https://pr-<番号>.rc-setting-manager.pages.dev/ の分岐、認証情報不足時のスキップを確認できる。
- [x] ルート配信設定と指定のリンク・表記が一致し、旧 404 ページへの参照がない。
- [x] YAML 構文、Dart の整形、静的解析、About ダイアログテストを確認し、独立レビューを受ける。

## 範囲外

- 外部の公開設定、シークレット登録、Firebase Console、実デプロイ、push、手動リリース承認の追加。
- landing/、.github/workflows/404.html、テーマ、デザイン規則、依存関係、Functions、永続化形式の変更。

## 影響範囲

- [x] Flutter Web
- [x] Android APK（設定画面のリンク先のみ）
- [ ] Cloud Functions
- [ ] Firestore ルール

## 未確定事項

- なし。main push 時の本番自動公開は継続する。

## 検証計画

- PyYAML、git grep、git diff、git status で構文・参照・差分を確認し、認証情報の有無とイベント別の分岐をローカルで検証する。
- dart format、flutter analyze、flutter test test/about_dialog_test.dart --concurrency=1 を直列実行する。
- 外部設定後に担当者が CI で PR と本番の公開 URL、直接アクセス、レスポンスヘッダーを確認する。
