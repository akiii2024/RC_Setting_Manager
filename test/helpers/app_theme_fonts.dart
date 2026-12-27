import 'package:google_fonts/google_fonts.dart';
import 'package:rc_setting_manager/app/app_theme.dart';

// テスト中にフォントの読み込みが完了すると、終了時に再描画が残ることがある。
Future<void> preloadAppThemeFonts() async {
  AppTheme.light();
  AppTheme.dark();
  await GoogleFonts.pendingFonts();
}
