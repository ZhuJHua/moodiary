# flutter_tiptap: editor conventions

- `flutter_tiptap` keeps Cupertino's selection controls and is a zero-codegen foundation package (keep state classes handwritten / non-Freezed).
- `flutter_tiptap` targets every platform (mobile and desktop, touch and keyboard/mouse). Never treat macOS, Windows or Linux code paths in the editor as dead code. Judge editor code against the all-platform design, not a single shipping target.
- For `flutter_tiptap` / editor performance work, prefer spending memory to gain speed (larger caches, retained pictures/layers, wider prepaint areas) — "用空间换时间". When a design choice trades RAM for frame time, take the faster option and size the cache generously, but keep a bound (never unbounded growth, e.g. `ui.Paragraph` layout caches) and dispose evicted native objects.
