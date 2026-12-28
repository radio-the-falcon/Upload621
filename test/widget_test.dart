import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:upload621/data/repositories/upload_repository.dart';
import 'package:upload621/data/services/credentials_storage.dart';
import 'package:upload621/data/services/draft_storage.dart';
import 'package:upload621/domain/models/e621_credentials.dart';
import 'package:upload621/domain/models/post_rating.dart';
import 'package:upload621/domain/models/tag_search_result.dart';
import 'package:upload621/main.dart';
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
    'tapping Upload621 logo prompts save or discard and returns home',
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

      // Tap Upload621 brand title -> prompts Save / Discard / Cancel
      await tester.tap(find.text('Upload621'));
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
}
