import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'kv_keys.dart';
import 'storage_providers.dart';

part 'secret_controller.g.dart';

// No change notifications: ref.invalidate(secretKvProvider(key)) on write.
@riverpod
Future<String?> secretKv(Ref ref, MoodiarySecureKVs key) =>
    ref.watch(secureKvStorageProvider).get(key.name);
