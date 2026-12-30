# moodiary_editor

Moodiary’s Flutter diary editor, with separate mobile and desktop toolbars.

`MoodiaryEditor` uses `flutter_tiptap` for virtualised rendering, editing and selection. Documents are Tiptap JSON. `MoodiaryEditorController` exposes commands, focus, search and document swapping to the host. `RecordingController` owns audio capture and `PhotoImports` queues library photos; both keep running while the user writes.

The host supplies font and media resolvers, metadata and navigation callbacks. Audio and video use Flutter media controls. Native clipboard and image transfer APIs live in `moodiary_native` and use Pigeon.

`moodiary_migration` owns `EditorMigrationService`, which converts legacy Quill and Markdown entries to Tiptap JSON.
