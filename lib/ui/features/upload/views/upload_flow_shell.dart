import 'package:flutter/material.dart';

import '../../../core/widgets/step_progress_header.dart';
import '../../auth/view_models/auth_view_model.dart';
import '../view_models/upload_flow_view_model.dart';
import 'characters_species_screen.dart';
import 'post_details_screen.dart';
import 'post_tags_screen.dart';
import 'review_upload_screen.dart';
import 'select_media_screen.dart';

/// Coordinates the 3-screen upload wizard UI.
class UploadFlowShell extends StatelessWidget {
  const UploadFlowShell({
    super.key,
    required this.viewModel,
    this.authViewModel,
  });

  final UploadFlowViewModel viewModel;
  final AuthViewModel? authViewModel;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Upload621'),
            actions: [
              if (authViewModel?.credentials != null) ...[
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Text(
                      authViewModel!.credentials!.username,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.8),
                          ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Sign out / change API key',
                  onPressed: authViewModel!.logout,
                  icon: const Icon(Icons.logout, size: 20),
                ),
              ],
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: viewModel.currentStep == UploadStep.selectMedia
                    ? 640
                    : 960,
              ),
              child: Column(
                children: [
                  StepProgressHeader(currentStep: viewModel.currentStep.index),
                  Expanded(
                    child: switch (viewModel.currentStep) {
                      UploadStep.selectMedia =>
                        SelectMediaScreen(viewModel: viewModel),
                      UploadStep.postDetails =>
                        PostDetailsScreen(viewModel: viewModel),
                      UploadStep.charactersAndSpecies =>
                        CharactersSpeciesScreen(viewModel: viewModel),
                      UploadStep.postTags =>
                        PostTagsScreen(viewModel: viewModel),
                      UploadStep.reviewAndUpload =>
                        ReviewUploadScreen(viewModel: viewModel),
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
