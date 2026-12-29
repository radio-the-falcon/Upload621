import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:upload621/data/repositories/upload_repository.dart';
import 'package:upload621/data/services/credentials_storage.dart';
import 'package:upload621/data/services/draft_storage.dart';
import 'package:upload621/domain/models/e621_credentials.dart';
import 'package:upload621/domain/models/e621_user_profile.dart';
import 'package:upload621/domain/models/post_rating.dart';
import 'package:upload621/domain/models/tag_search_result.dart';
import 'package:upload621/main.dart';
import 'package:upload621/ui/core/theme/app_theme.dart';
import 'package:upload621/ui/core/widgets/space_separated_tag_list_box.dart';
import 'package:upload621/ui/features/auth/view_models/auth_view_model.dart';
import 'package:upload621/ui/features/upload/view_models/upload_flow_view_model.dart';
import 'package:upload621/ui/features/upload/views/characters_species_screen.dart';
import 'package:upload621/ui/features/upload/views/post_tags_screen.dart';

void main() {
  testWidgets('completes 5-step dummy upload flow from URL to post link', (
    WidgetTester tester,
  ) async {
    final viewModel = UploadFlowViewModel(
      uploadRepository: DummyUploadRepository(simulatedDelay: Duration.zero),
    );
    final authViewModel = AuthViewModel(
      storage: CredentialsStorage(),
      initialCredentials: const E621Credentials(
        username: 'tester',
        apiKey: 'dummy_key',
      ),
    );

    await tester.pumpWidget(
      Upload621App(viewModel: viewModel, authViewModel: authViewModel),
    );

    // Step 1: Select Media
    expect(find.text('Select Media'), findsOneWidget);
    final nextButtonFinder = find.widgetWithText(FilledButton, 'Next');
    expect(tester.widget<FilledButton>(nextButtonFinder).onPressed, isNull);

    await tester.enterText(
      find.byType(TextField).first,
      'https://d.furaffinity.net/art/test_image.png',
    );
    await tester.pump();

    expect(tester.widget<FilledButton>(nextButtonFinder).onPressed, isNotNull);
    await tester.tap(nextButtonFinder);
    await tester.pumpAndSettle();

    // Step 2: Post Info (Source + Artist + Description)
    expect(find.text('Post Info'), findsWidgets);
    expect(tester.widget<FilledButton>(nextButtonFinder).onPressed, isNull);

    await tester.enterText(
      find.byType(TextField).at(0),
      'https://artist.example/post/42 ',
    );
    await tester.pump();

    await tester.enterText(find.byType(TextField).at(1), 'cool_artist ');
    await tester.pump();
    expect(find.text('cool_artist'), findsOneWidget);

    expect(tester.widget<FilledButton>(nextButtonFinder).onPressed, isNotNull);
    await tester.tap(nextButtonFinder);
    await tester.pumpAndSettle();

    // Step 3: Characters & Species
    expect(find.text('Characters & Species'), findsOneWidget);
    await tester.tap(nextButtonFinder);
    await tester.pumpAndSettle();

    // Step 4: Tags (General Tags + Contentious Content)
    expect(find.text('Tags'), findsWidgets);
    expect(tester.widget<FilledButton>(nextButtonFinder).onPressed, isNull);

    await tester.enterText(
      find.byType(TextField).at(0),
      'solo canine wolf fur blue_eyes standing outdoors forest day ',
    );
    await tester.pump();
    expect(tester.widget<FilledButton>(nextButtonFinder).onPressed, isNotNull);

    // Contentious tag does not add to countedTagCount
    expect(viewModel.draft.countedTagCount, 10);
    await tester.enterText(find.byType(TextField).at(1), 'gore ');
    await tester.pump();
    expect(find.text('gore'), findsOneWidget);
    expect(viewModel.draft.countedTagCount, 10);

    await tester.tap(nextButtonFinder);
    await tester.pumpAndSettle();

    // Step 5: Pool (Optional)
    expect(find.text('Pool (Optional)'), findsOneWidget);
    expect(find.text('Create Pool'), findsOneWidget);
    expect(find.text('Use Existing Pool'), findsOneWidget);
    expect(find.text("Don't Use Pool"), findsOneWidget);
    await tester.tap(nextButtonFinder);
    await tester.pumpAndSettle();

    // Step 6: Review & Upload
    expect(find.text('Ready to Upload'), findsOneWidget);
    expect(
      find.text(
        'cool_artist solo canine wolf fur blue_eyes standing outdoors forest day gore',
      ),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Upload'));
    await tester.pumpAndSettle();

    // Result state with dummy post link
    expect(find.text('Upload Complete'), findsOneWidget);
    expect(find.text('Post #4829103'), findsOneWidget);
    expect(find.text('https://e621.net/posts/4829103'), findsOneWidget);
    expect(find.text('View Post in Browser'), findsOneWidget);
  });

  testWidgets('tag progress bar changes colour at <15, 15-24, and 25+ tags', (
    WidgetTester tester,
  ) async {
    final viewModel = UploadFlowViewModel(
      uploadRepository: DummyUploadRepository(simulatedDelay: Duration.zero),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: viewModel,
            builder: (context, _) => PostTagsScreen(viewModel: viewModel),
          ),
        ),
      ),
    );

    LinearProgressIndicator bar() => tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );

    Color barColor() =>
        (bar().valueColor as AlwaysStoppedAnimation<Color>).value;

    // 0 tags -> Red, sad face, Next disabled
    expect(barColor(), Colors.redAccent);
    expect(find.textContaining('😞'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Next'))
          .onPressed,
      isNull,
    );

    // 12 tags -> Bar full (0-10 scale), still Red (<15), neutral face, Next enabled (>=10)
    for (var i = 1; i <= 12; i++) {
      viewModel.addGeneralTag('tag_$i');
    }
    await tester.pump();
    expect(bar().value, 1.0);
    expect(barColor(), Colors.redAccent);
    expect(find.textContaining('😐'), findsOneWidget);
    expect(find.textContaining('more tags is better'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Next'))
          .onPressed,
      isNotNull,
    );

    // 15 tags -> Amber (15-24), slight smile
    for (var i = 13; i <= 15; i++) {
      viewModel.addGeneralTag('tag_$i');
    }
    await tester.pump();
    expect(barColor(), Colors.amber);
    expect(find.textContaining('🙂'), findsOneWidget);

    // 25 tags -> Green (25+), grinning
    for (var i = 16; i <= 25; i++) {
      viewModel.addGeneralTag('tag_$i');
    }
    await tester.pump();
    expect(barColor(), Colors.green);
    expect(find.textContaining('😁'), findsOneWidget);
  });

  testWidgets('tapping an existing tag lets the user edit it inline', (
    WidgetTester tester,
  ) async {
    final viewModel = UploadFlowViewModel(
      uploadRepository: DummyUploadRepository(simulatedDelay: Duration.zero),
    )..addGeneralTag('original_tag');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: viewModel,
            builder: (context, _) => PostTagsScreen(viewModel: viewModel),
          ),
        ),
      ),
    );

    await tester.ensureVisible(find.text('original_tag'));
    await tester.tap(find.text('original_tag'));
    await tester.pump();

    await tester.enterText(find.byType(TextField).first, 'edited_tag');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(find.text('edited_tag'), findsOneWidget);
    expect(find.text('original_tag'), findsNothing);
    expect(viewModel.draft.generalTags, ['edited_tag']);
  });

  testWidgets(
    'selecting character sexes generates dynamic combination options',
    (WidgetTester tester) async {
      final viewModel = UploadFlowViewModel(
        uploadRepository: DummyUploadRepository(simulatedDelay: Duration.zero),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListenableBuilder(
              listenable: viewModel,
              builder: (context, _) =>
                  CharactersSpeciesScreen(viewModel: viewModel),
            ),
          ),
        ),
      );

      expect(find.text('Male/Female'), findsNothing);

      await tester.ensureVisible(find.text('Male'));
      await tester.tap(find.text('Male'));
      await tester.tap(find.text('Female'));
      await tester.tap(find.text('Ambiguous'));
      await tester.pump();

      expect(find.text('Male/Male'), findsOneWidget);
      expect(find.text('Male/Female'), findsOneWidget);
      expect(find.text('Male/Ambiguous'), findsOneWidget);
      expect(find.text('Female/Female'), findsOneWidget);
      expect(find.text('Female/Ambiguous'), findsOneWidget);
      expect(find.text('Ambiguous/Ambiguous'), findsOneWidget);

      await tester.tap(find.text('Ambiguous'));
      await tester.pump();

      expect(find.text('Male/Ambiguous'), findsNothing);
      expect(find.text('Female/Ambiguous'), findsNothing);
      expect(find.text('Ambiguous/Ambiguous'), findsNothing);
      expect(find.text('Male/Female'), findsOneWidget);
    },
  );

  testWidgets('pressing Enter adds tag and keeps input focused for next line', (
    WidgetTester tester,
  ) async {
    final viewModel = UploadFlowViewModel(
      uploadRepository: DummyUploadRepository(simulatedDelay: Duration.zero),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: viewModel,
            builder: (context, _) => PostTagsScreen(viewModel: viewModel),
          ),
        ),
      ),
    );

    final generalTagsField = find.byType(TextField).first;
    await tester.ensureVisible(generalTagsField);
    await tester.enterText(generalTagsField, 'first_tag');
    await tester.testTextInput.receiveAction(TextInputAction.newline);
    await tester.pump();

    expect(viewModel.draft.generalTags, ['first_tag']);
    final textFieldWidget = tester.widget<TextField>(generalTagsField);
    expect(textFieldWidget.focusNode?.hasFocus, isTrue);
  });

  testWidgets('shows login screen when no API key is saved and persists key', (
    WidgetTester tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('upload621_login_');
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    final storage = CredentialsStorage(homeDirectoryPath: tempDir.path);
    final authViewModel = AuthViewModel(storage: storage);
    final uploadViewModel = UploadFlowViewModel(
      uploadRepository: DummyUploadRepository(simulatedDelay: Duration.zero),
    );

    await tester.pumpWidget(
      Upload621App(viewModel: uploadViewModel, authViewModel: authViewModel),
    );

    await tester.runAsync(() => authViewModel.loadCredentials());
    await tester.pumpAndSettle();

    expect(find.text('Sign in with e621 API Key'), findsOneWidget);
    expect(find.text('Open e621.net'), findsOneWidget);
    expect(find.text('Open e621.net/api_keys'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'test_user');
    await tester.enterText(find.byType(TextField).at(1), 'test_api_key');
    await tester.pump();

    final saveButton = find.widgetWithText(FilledButton, 'Save & Continue');
    await tester.ensureVisible(saveButton);
    expect(tester.widget<FilledButton>(saveButton).onPressed, isNotNull);

    await tester.runAsync(
      () => authViewModel.saveCredentials(
        username: 'test_user',
        apiKey: 'test_api_key',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Select Media'), findsOneWidget);
    expect(
      File(
        '${tempDir.path}${Platform.pathSeparator}.upload621'
        '${Platform.pathSeparator}credentials.json',
      ).existsSync(),
      isTrue,
    );
  });

  testWidgets('typing in tag field shows API suggestions with post counts', (
    WidgetTester tester,
  ) async {
    final viewModel = UploadFlowViewModel(
      uploadRepository: DummyUploadRepository(simulatedDelay: Duration.zero),
      tagSearcher: (query, {categories}) async => const [
        TagSearchResult(name: 'canine', postCount: 125400, category: 0),
        TagSearchResult(name: 'canine_penis', postCount: 950, category: 0),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: viewModel,
            builder: (context, _) => PostTagsScreen(viewModel: viewModel),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField).first, 'can');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    final editableStateBefore = tester.state(find.byType(EditableText).first);

    expect(find.text('canine'), findsOneWidget);
    expect(find.text('125.4k'), findsOneWidget);
    expect(find.text('general'), findsNWidgets(2));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();

    expect(viewModel.draft.generalTags, ['canine_penis']);
    expect(
      tester.state(find.byType(EditableText).first),
      same(editableStateBefore),
    );
    expect(
      tester
          .widget<TextField>(find.byType(TextField).first)
          .focusNode
          ?.hasFocus,
      isTrue,
    );

    tester.testTextInput.enterText('solo ');
    await tester.pump();
    expect(viewModel.draft.generalTags, ['canine_penis', 'solo']);
  });

  testWidgets(
    'arrowUp and arrowDown scroll suggestions list in both directions',
    (WidgetTester tester) async {
      final manyTags = List.generate(
        15,
        (i) => TagSearchResult(name: 'tag_$i', postCount: 100 - i, category: 0),
      );
      final viewModel = UploadFlowViewModel(
        uploadRepository: DummyUploadRepository(simulatedDelay: Duration.zero),
        tagSearcher: (query, {categories}) async => manyTags,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListenableBuilder(
              listenable: viewModel,
              builder: (context, _) => PostTagsScreen(viewModel: viewModel),
            ),
          ),
        ),
      );

      await tester.enterText(find.byType(TextField).first, 'tag');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      final suggestionsScrollView = find.descendant(
        of: find.byType(SpaceSeparatedTagListBox).first,
        matching: find.byType(SingleChildScrollView),
      );
      final innerScrollable = tester.state<ScrollableState>(
        find.descendant(
          of: suggestionsScrollView,
          matching: find.byType(Scrollable),
        ),
      );
      expect(innerScrollable.position.pixels, 0);

      // Pressing Up from no selection wraps to the last item and scrolls down.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(innerScrollable.position.pixels, greaterThan(0));

      // Pressing Down from the last item wraps to the first item and scrolls up.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(innerScrollable.position.pixels, 0);
    },
  );

  testWidgets('save as draft, resume on post info, and remove after upload', (
    WidgetTester tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('upload621_drafts_');
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    final draftStorage = DraftStorage(homeDirectoryPath: tempDir.path);
    final viewModel =
        UploadFlowViewModel(
            uploadRepository: DummyUploadRepository(
              simulatedDelay: Duration.zero,
            ),
            draftStorage: draftStorage,
          )
          ..setMediaUrl('https://cdn.donmai.us/original/draft_image.png')
          ..nextStep()
          ..setRating(PostRating.questionable)
          ..setNoAvailableSource(true)
          ..addArtistTag('draft_artist')
          ..setParentId('4242')
          ..setDescription('Draft description')
          ..addGeneralTag('solo')
          ..addGeneralTag('canine')
          ..addGeneralTag('fur')
          ..addGeneralTag('blue_eyes')
          ..addGeneralTag('standing')
          ..addGeneralTag('outdoors')
          ..addGeneralTag('forest')
          ..addGeneralTag('day')
          ..addGeneralTag('smile');

    await tester.pumpWidget(
      Upload621App(
        viewModel: viewModel,
        authViewModel: AuthViewModel(
          storage: CredentialsStorage(homeDirectoryPath: tempDir.path),
          initialCredentials: const E621Credentials(
            username: 'tester',
            apiKey: 'key',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final draftsDir = Directory(
      '${tempDir.path}${Platform.pathSeparator}.upload621'
      '${Platform.pathSeparator}drafts',
    );

    // Save from top bar (only visible past Step 1), which exits to Step 1
    await tester.tap(find.text('Save as draft'));
    for (var i = 0; i < 20; i++) {
      await tester.pump();
      if (draftsDir.existsSync() &&
          draftsDir.listSync().whereType<File>().isNotEmpty &&
          viewModel.currentStep == UploadStep.selectMedia) {
        break;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    await tester.pumpAndSettle();

    expect(draftsDir.existsSync(), isTrue);
    expect(draftsDir.listSync().whereType<File>().length, 1);
    expect(find.text('Select Media'), findsOneWidget);
    expect(find.text('Save as draft'), findsNothing);

    await tester.tap(find.text('Resume draft post'));
    for (var i = 0; i < 20; i++) {
      await tester.pump();
      if (find.text('Saved Drafts').evaluate().isNotEmpty) {
        break;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    await tester.pumpAndSettle();

    expect(find.text('Saved Drafts'), findsOneWidget);
    expect(
      find.text('https://cdn.donmai.us/original/draft_image.png'),
      findsOneWidget,
    );

    await tester.tap(
      find.text('https://cdn.donmai.us/original/draft_image.png'),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump();
      if (find.text('Post Info').evaluate().isNotEmpty) {
        break;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    await tester.pumpAndSettle();

    // Resumes on Post Info screen with saved fields repopulated
    expect(viewModel.currentStep, UploadStep.postDetails);
    expect(find.text('Post Info'), findsWidgets);
    expect(find.text('4242'), findsOneWidget);
    expect(find.text('Draft description'), findsOneWidget);
    expect(viewModel.draft.rating, PostRating.questionable);
    expect(viewModel.draft.artistTags, ['draft_artist']);

    // Proceed to Review & Upload and post -> draft is removed
    viewModel.goToStep(UploadStep.reviewAndUpload);
    await tester.pumpAndSettle();
    await tester.runAsync(() => viewModel.submitUpload());
    await tester.pumpAndSettle();

    expect(find.text('Upload Complete'), findsOneWidget);
    expect(draftsDir.listSync().whereType<File>().length, 0);
  });

  testWidgets(
    'tapping New post button prompts save or discard and returns home',
    (WidgetTester tester) async {
      final tempDir = Directory.systemTemp.createTempSync(
        'upload621_home_test_',
      );
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final viewModel = UploadFlowViewModel(
        uploadRepository: DummyUploadRepository(simulatedDelay: Duration.zero),
        draftStorage: DraftStorage(homeDirectoryPath: tempDir.path),
      );
      final authViewModel = AuthViewModel(
        storage: CredentialsStorage(homeDirectoryPath: tempDir.path),
        initialCredentials: const E621Credentials(
          username: 'tester',
          apiKey: 'dummy_key',
        ),
      );

      await tester.pumpWidget(
        Upload621App(viewModel: viewModel, authViewModel: authViewModel),
      );

      viewModel.setMediaUrl('https://cdn.donmai.us/original/home_test.png');
      viewModel.goToStep(UploadStep.postDetails);
      await tester.pumpAndSettle();

      // Tapping Upload621 logo no longer navigates home
      await tester.tap(find.text('Upload621'));
      await tester.pumpAndSettle();
      expect(find.text('Return to Home?'), findsNothing);

      // Tap New post button -> prompts Save / Discard / Cancel
      await tester.tap(find.text('New post'));
      await tester.pumpAndSettle();

      expect(find.text('Return to Home?'), findsOneWidget);
      expect(find.text('Save draft'), findsOneWidget);
      expect(find.text('Discard changes'), findsOneWidget);

      await tester.tap(find.text('Discard changes'));
      await tester.pumpAndSettle();

      expect(viewModel.currentStep, UploadStep.selectMedia);
      expect(viewModel.draft.hasMedia, isFalse);
    },
  );

  testWidgets(
    'adding multiple URLs in SpaceSeparatedTagListBox keeps earlier URLs',
    (WidgetTester tester) async {
      final viewModel = UploadFlowViewModel(
        uploadRepository: DummyUploadRepository(simulatedDelay: Duration.zero),
      );
      final authViewModel = AuthViewModel(
        storage: CredentialsStorage(),
        initialCredentials: const E621Credentials(
          username: 'tester',
          apiKey: 'dummy_key',
        ),
      );

      await tester.pumpWidget(
        Upload621App(viewModel: viewModel, authViewModel: authViewModel),
      );

      await tester.enterText(
        find.byType(TextField).first,
        'https://d.furaffinity.net/art/one.png ',
      );
      await tester.pump();
      expect(viewModel.remoteUrls, ['https://d.furaffinity.net/art/one.png']);

      await tester.enterText(
        find.byType(TextField).last,
        'https://d.furaffinity.net/art/two.png ',
      );
      await tester.pump();
      expect(viewModel.remoteUrls, [
        'https://d.furaffinity.net/art/one.png',
        'https://d.furaffinity.net/art/two.png',
      ]);
      expect(viewModel.draft.isBulk, isTrue);
    },
  );

  testWidgets('accepting suggested URLs preserves previously added URLs', (
    WidgetTester tester,
  ) async {
    final viewModel = UploadFlowViewModel(
      uploadRepository: DummyUploadRepository(simulatedDelay: Duration.zero),
    );
    final authViewModel = AuthViewModel(
      storage: CredentialsStorage(),
      initialCredentials: const E621Credentials(
        username: 'tester',
        apiKey: 'dummy_key',
      ),
    );

    await tester.pumpWidget(
      Upload621App(viewModel: viewModel, authViewModel: authViewModel),
    );

    // Paste first non-whitelisted bsky URL and accept suggestion
    await tester.enterText(
      find.byType(TextField).first,
      'https://cdn.bsky.app/img/feed_thumbnail/plain/did:plc:abc/bafkrei1@jpeg',
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Use suggested URL'));
    await tester.tap(find.text('Use suggested URL'));
    await tester.pump();

    expect(viewModel.remoteUrls, [
      'https://bsky.social/xrpc/com.atproto.sync.getBlob?cid=bafkrei1&did=did:plc:abc',
    ]);

    // Paste second non-whitelisted bsky URL and accept suggestion -> both kept!
    await tester.enterText(
      find.byType(TextField).last,
      'https://cdn.bsky.app/img/feed_thumbnail/plain/did:plc:abc/bafkrei2@jpeg',
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Use suggested URL'));
    await tester.tap(find.text('Use suggested URL'));
    await tester.pump();

    expect(viewModel.remoteUrls, [
      'https://bsky.social/xrpc/com.atproto.sync.getBlob?cid=bafkrei1&did=did:plc:abc',
      'https://bsky.social/xrpc/com.atproto.sync.getBlob?cid=bafkrei2&did=did:plc:abc',
    ]);
    expect(viewModel.draft.isBulk, isTrue);
  });

  test('AppTheme uses InstrumentSans across text styles', () {
    final theme = AppTheme.darkTheme;
    final textTheme = theme.textTheme;

    expect(textTheme.displayLarge?.fontFamily, 'InstrumentSans');
    expect(textTheme.displayMedium?.fontFamily, 'InstrumentSans');
    expect(textTheme.displaySmall?.fontFamily, 'InstrumentSans');
    expect(textTheme.headlineLarge?.fontFamily, 'InstrumentSans');
    expect(textTheme.headlineMedium?.fontFamily, 'InstrumentSans');
    expect(textTheme.headlineSmall?.fontFamily, 'InstrumentSans');
    expect(textTheme.titleLarge?.fontFamily, 'InstrumentSans');
    expect(textTheme.titleMedium?.fontFamily, 'InstrumentSans');
    expect(textTheme.titleSmall?.fontFamily, 'InstrumentSans');
    expect(textTheme.bodyLarge?.fontFamily, 'InstrumentSans');
    expect(textTheme.bodyMedium?.fontFamily, 'InstrumentSans');
    expect(textTheme.bodySmall?.fontFamily, 'InstrumentSans');
    expect(textTheme.labelLarge?.fontFamily, 'InstrumentSans');
    expect(textTheme.labelMedium?.fontFamily, 'InstrumentSans');
    expect(textTheme.labelSmall?.fontFamily, 'InstrumentSans');
  });

  testWidgets(
    'AppBar displays upload limit, upload count, and clickable username link',
    (WidgetTester tester) async {
      final launchedUrls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/url_launcher'),
            (MethodCall call) async {
              if (call.method == 'launch' || call.method == 'launchUrl') {
                final args = call.arguments as Map<dynamic, dynamic>;
                launchedUrls.add(args['url'] as String);
                return true;
              }
              if (call.method == 'canLaunch' || call.method == 'canLaunchUrl') {
                return true;
              }
              return null;
            },
          );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              const MethodChannel('plugins.flutter.io/url_launcher'),
              null,
            ),
      );

      final viewModel = UploadFlowViewModel(
        uploadRepository: DummyUploadRepository(simulatedDelay: Duration.zero),
      );
      final authViewModel = AuthViewModel(
        storage: CredentialsStorage(),
        initialCredentials: const E621Credentials(
          username: 'tester',
          apiKey: 'dummy_key',
        ),
        initialUserProfile: const E621UserProfile(
          id: 98765,
          name: 'tester',
          baseUploadLimit: 10,
          uploadSlots: 8,
          uploadKarma: 20,
          pendingUploadCount: 4,
          postUploadCount: 84,
        ),
      );

      await tester.pumpWidget(
        Upload621App(viewModel: viewModel, authViewModel: authViewModel),
      );

      expect(find.text('8 slots left'), findsOneWidget);
      expect(find.text('tester'), findsOneWidget);
      expect(find.text('🌟'), findsOneWidget);
      expect(find.text('20'), findsOneWidget);

      await tester.tap(find.text('8 slots left'));
      await tester.pump();
      await tester.tap(find.text('tester'));
      await tester.pump();

      expect(launchedUrls, [
        'https://e621.net/users/98765/upload_limit',
        'https://e621.net/users/98765',
      ]);
    },
  );

  testWidgets(
    'AppBar shows red 0 upload slots remaining pill at limit and hides limit when canUploadFree',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final viewModel = UploadFlowViewModel(
        uploadRepository: DummyUploadRepository(simulatedDelay: Duration.zero),
      );
      final atLimitAuth = AuthViewModel(
        storage: CredentialsStorage(),
        initialCredentials: const E621Credentials(
          username: 'tester',
          apiKey: 'dummy_key',
        ),
        initialUserProfile: const E621UserProfile(
          id: 98765,
          name: 'tester',
          baseUploadLimit: 10,
          uploadSlots: 0,
          postUploadCount: 84,
        ),
      );

      await tester.pumpWidget(
        Upload621App(viewModel: viewModel, authViewModel: atLimitAuth),
      );

      expect(find.text('0 slots left'), findsOneWidget);
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);

      final freeAuth = AuthViewModel(
        storage: CredentialsStorage(),
        initialCredentials: const E621Credentials(
          username: 'tester',
          apiKey: 'dummy_key',
        ),
        initialUserProfile: const E621UserProfile(
          id: 98765,
          name: 'tester',
          baseUploadLimit: 10,
          uploadSlots: 0,
          postUploadCount: 84,
          canUploadFree: true,
        ),
      );

      await tester.pumpWidget(
        Upload621App(viewModel: viewModel, authViewModel: freeAuth),
      );

      expect(find.text('0 slots left'), findsNothing);
      expect(find.text('Unlimited uploads'), findsOneWidget);
    },
  );

  testWidgets('Error logs button is hidden unless Alt key is held down', (
    WidgetTester tester,
  ) async {
    final viewModel = UploadFlowViewModel(
      uploadRepository: DummyUploadRepository(simulatedDelay: Duration.zero),
    );
    final authViewModel = AuthViewModel(
      storage: CredentialsStorage(),
      initialCredentials: const E621Credentials(
        username: 'tester',
        apiKey: 'dummy_key',
      ),
    );

    await tester.pumpWidget(
      Upload621App(viewModel: viewModel, authViewModel: authViewModel),
    );

    expect(find.byIcon(Icons.receipt_long_outlined), findsNothing);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.pump();
    expect(find.byIcon(Icons.receipt_long_outlined), findsOneWidget);

    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pump();
    expect(find.byIcon(Icons.receipt_long_outlined), findsNothing);
  });

  testWidgets(
    'Clicking Upload with 0 slots left shows popup and lets user save draft',
    (WidgetTester tester) async {
      final tempDir = Directory.systemTemp.createTempSync(
        'upload621_zero_slots_',
      );
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final draftStorage = DraftStorage(homeDirectoryPath: tempDir.path);
      final viewModel = UploadFlowViewModel(
        uploadRepository: DummyUploadRepository(simulatedDelay: Duration.zero),
        draftStorage: draftStorage,
      );
      final authViewModel = AuthViewModel(
        storage: CredentialsStorage(homeDirectoryPath: tempDir.path),
        initialCredentials: const E621Credentials(
          username: 'tester',
          apiKey: 'dummy_key',
        ),
        initialUserProfile: const E621UserProfile(
          id: 98765,
          name: 'tester',
          baseUploadLimit: 10,
          uploadSlots: 0,
          postUploadCount: 84,
        ),
      );

      viewModel.setMediaUrl('https://d.furaffinity.net/art/zero_slots.png');
      viewModel.addSourceUrl('https://artist.example/post/1');
      viewModel.addArtistTag('cool_artist');
      for (var i = 0; i < 10; i++) {
        viewModel.addGeneralTag('tag_$i');
      }
      viewModel.goToStep(UploadStep.reviewAndUpload);

      await tester.pumpWidget(
        Upload621App(viewModel: viewModel, authViewModel: authViewModel),
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Upload'));
      await tester.pumpAndSettle();

      expect(find.text('No Upload Slots Left'), findsOneWidget);
      expect(viewModel.uploadResult, isNull);

      await tester.tap(find.widgetWithText(FilledButton, 'Save as draft'));
      for (var i = 0; i < 20; i++) {
        await tester.pump();
        if (viewModel.currentStep == UploadStep.selectMedia) {
          break;
        }
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
      }
      await tester.pumpAndSettle();

      expect(viewModel.currentStep, UploadStep.selectMedia);
      final drafts = await tester.runAsync(() => draftStorage.loadDrafts());
      expect(drafts, hasLength(1));
    },
  );

  test('AuthViewModel refreshes user profile on load and periodically in background', () async {
    final tempDir = Directory.systemTemp.createTempSync(
      'upload621_profile_poll_',
    );
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    final storage = CredentialsStorage(homeDirectoryPath: tempDir.path);
    await storage.save(
      const E621Credentials(username: 'tester', apiKey: 'key'),
    );

    var fetchCount = 0;
    final authViewModel = AuthViewModel(
      storage: storage,
      profileRefreshInterval: const Duration(milliseconds: 30),
      fetchUserProfile: (creds) async {
        fetchCount++;
        return E621UserProfile(
          id: 98765,
          name: creds.username,
          baseUploadLimit: 10,
          uploadSlots: 10 - fetchCount,
          postUploadCount: 20,
        );
      },
    );
    addTearDown(authViewModel.dispose);

    await authViewModel.loadCredentials();
    await Future<void>.delayed(const Duration(milliseconds: 110));

    expect(fetchCount, greaterThanOrEqualTo(2));
    expect(authViewModel.userProfile?.remainingUploadSlots, lessThan(10));
  });

  testWidgets(
    'Clicking remote URL bulk thumbnail on Tags screen shows Image.network in dialog',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final viewModel = UploadFlowViewModel(
        uploadRepository: DummyUploadRepository(simulatedDelay: Duration.zero),
      );
      final authViewModel = AuthViewModel(
        storage: CredentialsStorage(),
        initialCredentials: const E621Credentials(
          username: 'tester',
          apiKey: 'dummy_key',
        ),
      );

      viewModel.addRemoteUrls([
        'https://d.furaffinity.net/art/item1.png',
        'https://d.furaffinity.net/art/item2.png',
      ]);
      viewModel.goToStep(UploadStep.postTags);

      await tester.pumpWidget(
        Upload621App(viewModel: viewModel, authViewModel: authViewModel),
      );

      await tester.tap(find.byType(Image).at(1));
      await tester.pump();

      expect(find.text('Additional Item-Specific Tags (0)'), findsOneWidget);
      final dialogImages = tester
          .widgetList<Image>(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(Image),
            ),
          )
          .toList();
      expect(dialogImages, hasLength(1));
      expect(
        (dialogImages.single.image as NetworkImage).url,
        anyOf(
          'https://d.furaffinity.net/art/item1.png',
          'https://d.furaffinity.net/art/item2.png',
        ),
      );
    },
  );
}
