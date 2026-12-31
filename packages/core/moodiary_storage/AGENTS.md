# moodiary_storage: MMKV and SecureKV conventions

- **`moodiary_storage` stays at tier 0**: `moodiary_startup` passes `rootDir` and `secureKv` to `MmkvKVStorage.create`; storage does not resolve the file layout.
- `IKVStorage.set` / `remove` / `clear` return `void`; `init` and SecureKV stay async. Detect "no value" with `containsKey`.
- Keys may use only int / bool / double / String / List<String>; a test guards it.
- `KVStore.instance` / `SecureKVStore.instance` hold the installed stores. Widgets watch `kvValueProvider(key)` for keys with defaults or `kvValueOrProvider(key, fallback)` otherwise; these reactive providers live in `moodiary_storage`.
- Secrets (app-lock PIN, third-party API keys) live in `MoodiarySecureKVs`. In widgets use `secretKvProvider(key)` and `ref.invalidate` after every write.
- Never touch `password` directly; go through `AppLockPin` (Argon2id PHC string). `appStartupProvider` loads the credential; widgets watch `appLockEnabledProvider`.
