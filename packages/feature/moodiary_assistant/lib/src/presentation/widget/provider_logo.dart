import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:mui/mui.dart';

class ProviderLogo extends StatelessWidget {
  final String? logoUrl;
  final double size;
  final IconData? icon;

  const ProviderLogo({super.key, required this.logoUrl, this.size = 40})
    : icon = null;

  ProviderLogo.of(LlmProvider provider, {super.key, this.size = 40})
    : logoUrl = urlOf(provider.presetId),
      icon = provider.id == localProviderId ? LucideIcons.laptop : null;

  static String? urlOf(String presetId) =>
      presetId.isEmpty ? null : 'https://models.dev/logos/$presetId.svg';

  @override
  Widget build(BuildContext context) {
    if (icon case final icon?) return Icon(icon, size: size);
    final scheme = context.theme.colors;
    final fallback = Center(
      child: Icon(
        LucideIcons.astroid,
        size: size * 0.6,
        color: scheme.textMuted,
      ),
    );
    final url = logoUrl;
    if (context.theme.density.mode == .pointer && size <= 20) {
      return SizedBox.square(
        dimension: size,
        child: url == null || url.isEmpty
            ? const Icon(LucideIcons.monitor, size: 16)
            : CachedImage(
                url: url,
                fit: .contain,
                svgColor: scheme.text,
                placeholder: fallback,
                errorWidget: fallback,
              ),
      );
    }
    return SizedBox(
      width: size,
      height: size,
      child: ClipOval(
        child: ColoredBox(
          color: scheme.fill,
          child: url == null || url.isEmpty
              ? fallback
              : Padding(
                  padding: .all(size * 0.18),
                  child: CachedImage(
                    url: url,
                    fit: .contain,
                    svgColor: scheme.text,
                    placeholder: fallback,
                    errorWidget: fallback,
                  ),
                ),
        ),
      ),
    );
  }
}
