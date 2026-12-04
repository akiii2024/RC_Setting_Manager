## 変更概要

<!-- 何を・なぜ変えたか -->

## 関連仕様

<!-- docs/specs/... へのリンクを書く。仕様がない場合は「なし（軽微な修正）」と書く。 -->

## 変更したファイル

-

## リスクTier

<!-- AGENTS.md の `Verification by risk` を参照し、該当する Tier を選ぶ。 -->

- [ ] Tier 1
- [ ] Tier 2
- [ ] Tier 3

## 影響範囲

- [ ] Web
- [ ] APK
- [ ] Functions
- [ ] Firestore ルール
- [ ] ドキュメントのみ

## 検証

- [ ] `flutter analyze`
- [ ] `flutter test`
- [ ] Firebase/FlutterFire系の依存を更新した場合: `flutter pub get` 後に `node tool/firebase_csp.mjs` を実行して `web/index.html` のCSPハッシュを再生成した
- [ ] リリース関係 (pubspec version / android/) を変更した場合: `vX.Y.Z` タグは pubspec の version と一致させる
- [ ] `npm test`（`functions/` を変更した場合は同ディレクトリで実行）
- [ ] `node tool/sync_third_party_licenses.mjs --check`
- [ ] `node tool/firebase_csp.mjs --check`（Web 関連の依存を変更した場合）

## ロールバック

<!-- データ移行やルール変更がある場合のみ、この PR を戻す手順を書く。 -->

## 注意点・未確認事項

-
