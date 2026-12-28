import 'package:flutter/material.dart';

import 'data/repositories/upload_repository.dart';
import 'data/services/credentials_storage.dart';
import 'ui/core/theme/app_theme.dart';
import 'ui/features/auth/view_models/auth_view_model.dart';
import 'ui/features/auth/views/login_screen.dart';
import 'ui/features/upload/view_models/upload_flow_view_model.dart';
import 'ui/features/upload/views/upload_flow_shell.dart';

void main() {
  final credentialsStorage = CredentialsStorage();
  final authViewModel = AuthViewModel(storage: credentialsStorage)
    ..loadCredentials();

  final uploadRepository = DummyUploadRepository();
  final uploadFlowViewModel = UploadFlowViewModel(
    uploadRepository: uploadRepository,
  );

  runApp(
    Upload621App(
      viewModel: uploadFlowViewModel,
      authViewModel: authViewModel,
    ),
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
