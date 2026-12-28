import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:upload621/data/repositories/upload_repository.dart';
import 'package:upload621/data/services/credentials_storage.dart';
import 'package:upload621/domain/models/e621_credentials.dart';
import 'package:upload621/main.dart';
import 'package:upload621/ui/features/auth/view_models/auth_view_model.dart';
import 'package:upload621/ui/features/upload/view_models/upload_flow_view_model.dart';
import 'package:upload621/ui/features/upload/views/characters_species_screen.dart';
import 'package:upload621/ui/features/upload/views/post_tags_screen.dart';

void main() {
  testWidgets('completes 5-step dummy upload flow from URL to post link',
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
      Upload621App(
        viewModel: viewModel,
        authViewModel: authViewModel,
      ),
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

    await tester.enterText(
      find.byType(TextField).at(1),
      'cool_artist ',
    );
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
    await tester.enterText(
      find.byType(TextField).at(1),
      'gore ',
    );
    await tester.pump();
    expect(find.text('gore'), findsOneWidget);
    expect(viewModel.draft.countedTagCount, 10);

    await tester.tap(nextButtonFinder);
    await tester.pumpAndSettle();

    // Step 5: Review & Upload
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

  testWidgets('tag progress bar changes colour at <15, 15-24, and 25+ tags',
      (WidgetTester tester) async {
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

    LinearProgressIndicator bar() => tester
        .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator));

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

  testWidgets('tapping an existing tag lets the user edit it inline',
      (WidgetTester tester) async {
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
  });

  testWidgets('pressing Enter adds tag and keeps input focused for next line',
      (WidgetTester tester) async {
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

  testWidgets('shows login screen when no API key is saved and persists key',
      (WidgetTester tester) async {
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
      Upload621App(
        viewModel: uploadViewModel,
        authViewModel: authViewModel,
      ),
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
      File('${tempDir.path}${Platform.pathSeparator}.upload621').existsSync(),
      isTrue,
    );
  });
}
