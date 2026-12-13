import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/presentation/admin_dashboard_page.dart';
import '../../features/assets/presentation/assets_page.dart';
import '../../features/authentication/domain/auth_models.dart';
import '../../features/authentication/presentation/auth_controller.dart';
import '../../features/authentication/presentation/login_page.dart';
import '../../features/categories/presentation/categories_page.dart';
import '../../features/dashboard/presentation/dashboard_page.dart';
import '../../features/email/presentation/email_ingestion_page.dart';
import '../../features/family/presentation/create_family_page.dart';
import '../../features/family/presentation/family_overview_page.dart';
import '../../features/ocr/presentation/receipt_ocr_page.dart';
import '../../features/transactions/presentation/add_transaction_page.dart';

class AppRoutes {
  static const String splash = '/splash';
  static const String login = '/login';
  static const String createFamily = '/family/create';
  static const String dashboard = '/dashboard';
  static const String categories = '/categories';
  static const String assets = '/assets';
  static const String ocr = '/ocr';
  static const String email = '/email';
  static const String admin = '/admin';
  static const String family = '/family';
  static const String addTransaction = '/transactions/new';
}

class _RouterRefreshNotifier extends ChangeNotifier {
  void trigger() => notifyListeners();
}

final appRouterProvider = Provider<GoRouter>((ref) {
  GoRouter.optionURLReflectsImperativeAPIs = true;

  final refreshNotifier = _RouterRefreshNotifier();
  ref.onDispose(refreshNotifier.dispose);

  ref.listen<AuthState>(authControllerProvider, (previous, next) {
    final statusChanged = previous?.status != next.status;
    final familyChanged =
        (previous?.user?.hasActiveFamily ?? false) !=
            (next.user?.hasActiveFamily ?? false);
    if (statusChanged || familyChanged) {
      refreshNotifier.trigger();
    }
  });

  final router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authState = ref.read(authControllerProvider);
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
        return AppRoutes.dashboard;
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
        path: AppRoutes.dashboard,
        builder: (context, state) => const DashboardPage(),
      ),
      GoRoute(
        path: AppRoutes.categories,
        builder: (context, state) => const CategoriesPage(),
      ),
      GoRoute(
        path: AppRoutes.assets,
        builder: (context, state) => const AssetsPage(),
      ),
      GoRoute(
        path: AppRoutes.ocr,
        builder: (context, state) => const ReceiptOcrPage(),
      ),
      GoRoute(
        path: AppRoutes.email,
        builder: (context, state) => const EmailIngestionPage(),
      ),
      GoRoute(
        path: AppRoutes.admin,
        builder: (context, state) => const AdminDashboardPage(),
      ),
      GoRoute(
        path: AppRoutes.family,
        builder: (context, state) => const FamilyOverviewPage(),
      ),
      GoRoute(
        path: AppRoutes.addTransaction,
        builder: (context, state) => const AddTransactionPage(),
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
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
