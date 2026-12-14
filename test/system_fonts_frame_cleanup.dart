import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

/// Flutter 3.50 では、テスト本体の終了直後にシステムフォント変更通知
/// (`flutter/system` チャネルの `fontsChange`) が届くことがある。
/// 通知を受けた `RelayoutWhenSystemFontsChangeMixin` はフレームコールバックを
/// 1つ登録するため、そのままテストを抜けると
/// 「An animation is still running even after the widget tree was disposed.」
/// で落ちる。
///
/// テスト本体の中で `addTearDown` を登録し、`inTest` が真のうちに
/// 残ったフレームコールバックを消化する(トップレベルの `tearDown` では
/// `inTest` が偽になっていて `pump` できない)。
void flushPendingSystemFontsFrame(WidgetTester tester) {
  addTearDown(() async {
    for (var i = 0; i < 3; i++) {
      if (SchedulerBinding.instance.transientCallbackCount == 0) {
        break;
      }
      await tester.pump();
    }
  });
}
