import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mui/mui.dart';

import '../models/local_models.dart';
import '../models/model_store.dart';
import 'desktop_local_models_page.dart';

class LocalModelStarter extends ConsumerWidget {
  const LocalModelStarter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final models = ref.watch(localModelsProvider);
    if (models == null) return const SizedBox.shrink();
    final hardware = ref.watch(localHardwareProvider).value;
    return DesktopChatModelRow(
      models,
      ModelRole.recommendedFor(hardware),
      start: true,
    );
  }
}
