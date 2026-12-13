import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/authentication/domain/auth_models.dart';
import '../../features/authentication/presentation/auth_controller.dart';
import '../../features/authentication/presentation/login_page.dart';
import '../../features/family/presentation/create_family_page.dart';
import '../../features/family/presentation/family_overview_page.dart';

class AppRoutes {
  static const String splash = '/splash';
  static const String login = '/login';
  static const String createFamily = '/family/create';
  static const String family = '/family';
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authControllerProvider);

  return GoRouter(
    initialLocation: AppRoutes.splash,
    redirect: (context, state) {
      final location = state.matchedLocation;

      if (authState.status == AuthStatus.unknown) {
        return location == AppRoutes.splash ? null : AppRoutes.splash;
      }

      if (authState.status == AuthStatus.unauthenticated) {
        return location == AppRoutes.login ? null : AppRoutes.login;
      }

      final hasFamily = authState.user?.hasActiveFamily ?? false;
      if (!hasFamily) {
        return location == AppRoutes.createFamily
            ? null
            : AppRoutes.createFamily;
      }

      if (location == AppRoutes.splash ||
          location == AppRoutes.login ||
          location == AppRoutes.createFamily) {
        return AppRoutes.family;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const _SplashPage(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: AppRoutes.createFamily,
        builder: (context, state) => const CreateFamilyPage(),
      ),
      GoRoute(
        path: AppRoutes.family,
        builder: (context, state) => const FamilyOverviewPage(),
      ),
    ],
  );
});

class _SplashPage extends StatelessWidget {
  const _SplashPage();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: CircularProgressIndicator(),
      ),
    );
  }
}
