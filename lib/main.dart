import 'package:flutter/material.dart';
import 'package:fvp/fvp.dart' as fvp;

import 'data/repositories/upload_repository.dart';
import 'data/services/credentials_storage.dart';
import 'data/services/draft_storage.dart';
import 'data/services/e621_api_service.dart';
import 'ui/core/theme/app_theme.dart';
import 'ui/features/auth/view_models/auth_view_model.dart';
import 'ui/features/auth/views/login_screen.dart';
import 'ui/features/upload/view_models/upload_flow_view_model.dart';
import 'ui/features/upload/views/upload_flow_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  fvp.registerWith();

  final credentialsStorage = CredentialsStorage();
  final apiService = E621ApiService(credentialsStorage: credentialsStorage);
  final authViewModel = AuthViewModel(
    storage: credentialsStorage,
    verifyCredentials: apiService.verifyCredentials,
    fetchUserProfile: apiService.fetchCurrentUserProfile,
  )..loadCredentials();
  final uploadRepository = RemoteUploadRepository(
    apiService: apiService,
    credentialsStorage: credentialsStorage,
    isUploadFree: () => authViewModel.userProfile?.canUploadFree ?? false,
  );
  final uploadFlowViewModel = UploadFlowViewModel(
    uploadRepository: uploadRepository,
    draftStorage: DraftStorage(),
    tagSearcher: (query, {categories}) => apiService.searchTags(
      query,
      categories: categories,
      credentials: authViewModel.credentials,
    ),
  );

  runApp(
    Upload621App(viewModel: uploadFlowViewModel, authViewModel: authViewModel),
  );
}

/// Root widget for the Upload621 application.
class Upload621App extends StatelessWidget {
  const Upload621App({
    super.key,
    required this.viewModel,
    required this.authViewModel,
  });

  final UploadFlowViewModel viewModel;
  final AuthViewModel authViewModel;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Upload621',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: ListenableBuilder(
        listenable: authViewModel,
        builder: (context, _) {
          if (authViewModel.isLoading) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }

          if (!authViewModel.isAuthenticated) {
            return LoginScreen(viewModel: authViewModel);
          }

          return UploadFlowShell(
            viewModel: viewModel,
            authViewModel: authViewModel,
          );
        },
      ),
    );
  }
}
