# moodiary_editor

Moodiary’s Flutter diary editor and shared toolbar.

`MoodiaryEditor` uses `flutter_tiptap` for virtualised rendering, editing and selection. Documents are Tiptap JSON. `MoodiaryEditorController` exposes commands, focus, search and document swapping to the host.

The host supplies font and media resolvers, metadata and navigation callbacks. Audio and video use Flutter media controls. Native clipboard and image transfer APIs live in `moodiary_native` and use Pigeon.

`moodiary_migration` owns `EditorMigrationService`, which converts legacy Quill and Markdown entries to Tiptap JSON.
