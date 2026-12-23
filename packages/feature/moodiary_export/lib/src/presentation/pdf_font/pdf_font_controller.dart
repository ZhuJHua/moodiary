import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_theme/moodiary_theme.dart';
import 'package:path/path.dart' as p;

class PdfFontController extends ChangeNotifier {
  PdfFontController(this.loadFonts, {this.preview = false});
  final Future<List<Font>> Function() loadFonts;
  final bool preview;
  int _revision = 0;

  @override
  void dispose() {
    _revision++;
    super.dispose();
  }

  List<Font> fonts = const [];
  bool loading = true;

  Future<void> load() async {
    final revision = ++_revision;
    final fonts = await loadFonts();
    if (preview) {
      for (final font in fonts) {
        if (revision != _revision) return;
        if (font.fontFileName.toLowerCase().endsWith('.ttf')) {
          await FontManager.loadFont(
            fontName: font.fontFamily,
            fontPath: AppFiles.getRealPath('font', font.fontFileName),
          );
        }
      }
    }
    if (revision != _revision) return;

    this.fonts = fonts;
    loading = false;
    notifyListeners();
  }

  Future<String?> importFont(XFile picked) async {
    final name = await FontManager.getFontName(filePath: picked.path);
    if (name != null) {
      final fileName = '$name${p.extension(picked.path)}';
      await picked.saveTo(AppFiles.getRealPath('font', fileName));
      return fileName;
    }
    return null;
  }
}
