import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/moodiary_assistant.dart';
import 'package:moodiary_assistant/src/application/attached_file.dart';
import 'package:moodiary_assistant/src/application/context_window_usage.dart';
import 'package:moodiary_assistant/src/data/assistant.dart';
import 'package:moodiary_assistant/src/data/chat_repository.dart';
import 'package:moodiary_assistant/src/data/llm_provider_repository.dart';
import 'package:moodiary_assistant/src/presentation/chat/context_window_button.dart';
import 'package:moodiary_assistant/src/presentation/chat/conversation_messages.dart';
import 'package:moodiary_assistant/src/presentation/chat/mobile_assistant_page.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';

import '../support.dart';

class _FakeHeifDecoder extends Fake implements IHeifDecoder {}

class _FakeFilePicker extends Fake implements IFilePicker {
  List<String>? lastAllowedExtensions;
  List<XFile> nextFiles = const [];
  int pickImagesCalls = 0;

  @override
  Future<List<XFile>> pickFiles({List<String>? allowedExtensions}) async {
    lastAllowedExtensions = allowedExtensions;
    return nextFiles;
  }

  @override
  Future<List<XFile>> pickImages(
    BuildContext context, {
    int maxAssets = 9,
  }) async {
    pickImagesCalls++;
    return const [];
  }
}

const _presets = [
  LlmProviderPreset(
    id: 'preset-cloud',
    name: 'Cloud',
    models: [
      LlmModelPreset(
        id: 'vision-cloud',
        name: 'Vision Cloud',
        protocol: .openaiCompletions,
        baseUrl: 'https://example.com/v1',
        contextLimit: 128000,
        outputLimit: 8192,
        toolCall: true,
        reasoning: false,
        inputModalities: ['text', 'image'],
      ),
      LlmModelPreset(
        id: 'text-cloud',
        name: 'Text Cloud',
        protocol: .openaiCompletions,
        baseUrl: 'https://example.com/v1',
        contextLimit: 128000,
        outputLimit: 8192,
        toolCall: true,
        reasoning: false,
        inputModalities: ['text'],
      ),
    ],
  ),
];

class _CloudService implements AssistantService {
  final calls = <AssistantChatRequest>[];

  @override
  Stream<AssistantStreamEvent> chat(AssistantChatRequest request) async* {
    calls.add(request);
    yield const AssistantStreamEvent.text('Cloud summary ready');
  }
}

void main() {
  late MoodiaryDatabase db;
  late ChatRepository chats;
  late LlmProviderRepository providers;
  late _CloudService service;
  late _FakeFilePicker picker;
  late LlmProvider cloudProvider;

  setUpAll(() async {
    await setupPluralResolvers();
    await LocaleSettings.setLocale(AppLocale.zh);
  });

  setUp(() async {
    LocaleSettings.setLocaleSync(AppLocale.zh);
    final secure = MemorySecureKVStorage();
    KVStore.installForTesting(MemoryKVStorage());
    SecureKVStore.installForTesting(secure);
    addTearDown(KVStore.resetForTesting);
    addTearDown(SecureKVStore.resetForTesting);
    db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    chats = ChatRepository(db);
    addTearDown(chats.dispose);
    providers = LlmProviderRepository(db, secure);
    addTearDown(providers.dispose);
    service = _CloudService();
    picker = _FakeFilePicker();
    cloudProvider = LlmProvider.create(
      name: 'Cloud',
      type: .openaiCompletions,
      baseUrl: 'https://example.com/v1',
      defaultModel: 'vision-cloud',
      models: const ['text-cloud'],
      presetId: 'preset-cloud',
      sortOrder: 0,
      toolCall: true,
      attachment: true,
    );
    await providers.upsertProvider(cloudProvider);
    await providers.setKey(cloudProvider.id, 'key');
    MoodiaryKVs.assistantDisclaimerAccepted.set(true);
    MoodiaryKVs.assistantLocalDisclaimerAccepted.set(true);
  });

  Future<void> mountDesktop(
    WidgetTester tester, {
    FakeLocalBackend? device,
    bool withToast = false,
  }) => mountAssistantApp(
    tester,
    db: db,
    chats: chats,
    providers: providers,
    presets: FakePresets(_presets),
    service: service,
    device: device,
    withToast: withToast,
    extraOverrides: [
      filePickerProvider.overrideWithValue(picker),
      heifDecoderProvider.overrideWithValue(_FakeHeifDecoder()),
    ],
    home: DesktopAssistantPage(
      openSettings: (_, {providerId}) {},
      openDiary: (_) {},
    ),
  );

  Future<void> mountMobile(WidgetTester tester) => mountAssistantApp(
    tester,
    db: db,
    chats: chats,
    providers: providers,
    presets: FakePresets(_presets),
    service: service,
    mobile: true,
    extraOverrides: [
      filePickerProvider.overrideWithValue(picker),
      heifDecoderProvider.overrideWithValue(_FakeHeifDecoder()),
    ],
    home: const MobileAssistantPage(),
  );

  testWidgets(
    'desktop local model allows text documents only, updates context usage live, sends with empty prompt, and renders file chip',
    (tester) async {
      final local = FakeLocalBackend(
        onReply: (_) =>
            Stream.value(const AssistantStreamEvent.text('Local summary')),
        onComplete: (_) =>
            Stream.value(const AssistantStreamEvent.text('Weekly Notes')),
      );
      setAssistantDefault(localProviderId);
      await mountDesktop(tester, device: local);

      final dropRegion = tester.widget<FileDropRegion>(
        find.byType(FileDropRegion),
      );
      expect(dropRegion.accepts!(['/tmp/notes.md']), isTrue);
      expect(dropRegion.accepts!(['/tmp/photo.png']), isFalse);

      final conversation = tester
          .widget<ContextWindowButton>(find.byType(ContextWindowButton))
          .conversation;
      final usageBefore = conversation.contextWindowUsage().used;

      final mdBody = '# Project Plan\n${'Detail line. ' * 200}';
      picker.nextFiles = [
        XFile.fromData(
          Uint8List.fromList(utf8.encode(mdBody)),
          path: '/tmp/plan.md',
        ),
      ];

      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();
      expect(find.text('添加上下文'), findsOneWidget);
      expect(find.text('文件'), findsOneWidget);
      expect(find.text('图片'), findsNothing);

      await tester.tap(find.text('文件'));
      await tester.pumpAndSettle();

      expect(picker.lastAllowedExtensions, FileExtensions.textDocuments);
      expect(find.byType(ComposerFileAttachments), findsOneWidget);
      expect(find.text('plan.md'), findsOneWidget);
      expect(find.byType(FileTypeIcon), findsOneWidget);
      expect(conversation.contextWindowUsage().used, greaterThan(usageBefore));

      await tester.tap(find.byIcon(LucideIcons.arrowUp));
      await tester.pumpAndSettle();

      expect(find.byType(ComposerFileAttachments), findsNothing);
      expect(find.text('plan.md'), findsOneWidget);
      expect(find.byType(FileTypeIcon), findsOneWidget);
      expect(find.textContaining('Detail line.'), findsNothing);

      expect(local.requests, hasLength(1));
      final sentTurn = local.requests.single.history.first;
      expect(sentTurn.text, contains('Attached file "plan.md":\n````md\n'));
      expect(sentTurn.text, contains('# Project Plan'));
      expect(local.tasks, isNotEmpty);
      expect(local.tasks.first.history.single.content, contains('plan.md'));
    },
  );

  testWidgets(
    'desktop vision cloud model includes images, sends file + prompt, and toasts when exceeding 5-file cap',
    (tester) async {
      await mountDesktop(tester, withToast: true);

      final dropRegion = tester.widget<FileDropRegion>(
        find.byType(FileDropRegion),
      );
      expect(dropRegion.accepts!(['/tmp/notes.md']), isTrue);
      expect(dropRegion.accepts!(['/tmp/photo.png']), isTrue);

      picker.nextFiles = [
        for (var i = 1; i <= 6; i++)
          XFile.fromData(
            Uint8List.fromList(utf8.encode('Body $i')),
            path: '/tmp/file$i.txt',
          ),
      ];
      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();
      await tester.tap(find.text('文件'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(picker.lastAllowedExtensions, [
        ...FileExtensions.textDocuments,
        ...FileExtensions.images,
      ]);
      expect(find.text('file5.txt'), findsOneWidget);
      expect(find.text('file6.txt'), findsNothing);
      expect(
        find.text(
          l10n.assistant.fileLimitReached(max: kMaxPendingAttachedFiles),
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // Remove 4 files so only file1.txt stays, then send with a prompt.
      final conversation = tester
          .widget<ContextWindowButton>(find.byType(ContextWindowButton))
          .conversation;
      for (var i = 0; i < 4; i++) {
        conversation.removePendingFileAt(1);
      }
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(EditableText), '请提炼三条要点');
      await tester.pump();
      await tester.tap(find.byIcon(LucideIcons.arrowUp));
      await tester.pumpAndSettle();

      expect(find.text('file1.txt'), findsOneWidget);
      expect(find.text('请提炼三条要点'), findsOneWidget);
      expect(find.textContaining('Body 1'), findsNothing);

      final chatCalls = service.calls.where((c) => c.tools).toList();
      expect(chatCalls, hasLength(1));
      expect(
        chatCalls.single.history.single.content,
        'Attached file "file1.txt":\n````txt\nBody 1\n````\n\n请提炼三条要点',
      );
    },
  );

  testWidgets(
    'mobile + menu offers File + Image on vision models and File only on text-only models',
    (tester) async {
      await mountMobile(tester);

      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();
      expect(find.text('添加上下文'), findsOneWidget);
      expect(find.text('文件'), findsOneWidget);
      expect(find.text('图片'), findsOneWidget);

      await tester.tap(find.text('图片'));
      await tester.pumpAndSettle();
      expect(picker.pickImagesCalls, 1);

      picker.nextFiles = [
        XFile.fromData(
          Uint8List.fromList(utf8.encode('hello mobile')),
          path: '/tmp/memo.md',
        ),
      ];
      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();
      await tester.tap(find.text('文件'));
      await tester.pumpAndSettle();
      expect(picker.lastAllowedExtensions, FileExtensions.textDocuments);
      expect(find.text('memo.md'), findsOneWidget);

      final conversation = tester
          .widget<ContextWindowButton>(find.byType(ContextWindowButton))
          .conversation;
      await conversation.applyModel((
        providerId: cloudProvider.id,
        modelId: 'text-cloud',
        level: null,
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();
      expect(find.text('文件'), findsOneWidget);
      expect(find.text('图片'), findsNothing);
    },
  );
}
