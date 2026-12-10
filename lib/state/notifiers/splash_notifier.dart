import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fumble/core/config/app_config.dart';
import 'package:fumble/core/navigation/app_routes.dart';
import 'package:fumble/core/navigation/router_navigator.dart';
import 'package:fumble/data/repositories/repo_utils.dart';
import 'package:fumble/services/network/connection_manager.dart';
import 'package:fumble/state/notifiers/onboarding_notifier.dart';
import 'package:fumble/state/providers/service_providers.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/view/widgets/feedback/custom_snackbar.dart';

class SplashState {
  const SplashState({this.navigated = false});

  final bool navigated;

  SplashState copyWith({bool? navigated}) =>
      SplashState(navigated: navigated ?? this.navigated);
}

class SplashNotifier extends Notifier<SplashState> {
  @override
  SplashState build() => const SplashState();

  void onAuth(AsyncValue<User?>? previous, AsyncValue<User?> next) {
    next.when(
      data: (user) => unawaited(continueToApp(authenticated: user != null)),
      loading: () {},
      error: (error, stackTrace) =>
          unawaited(continueToApp(authenticated: false)),
    );
  }

  void scheduleContinue(User? user) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(continueToApp(authenticated: user != null));
    });
  }

  Future<void> continueToApp({required bool authenticated}) async {
    if (state.navigated) return;
    state = const SplashState(navigated: true);
    await Future<void>.delayed(AppConfig.splashMinDuration);

    var offline = false;
    try {
      await ConnectionManager().ready();
      offline = !ConnectionManager().isConnected;
    } catch (_) {
      // Connectivity probe failed — treat as unknown; still try auth reload.
    }

    try {
      if (!authenticated) {
        pushAndClearAll(AppRoutes.login);
        _toastAfterNav(offline);
        return;
      }

      final auth = ref.read(authServiceProvider);

      // Refresh emailVerified when online. Offline: use cached Auth user.
      if (!offline) {
        try {
          await auth.reloadUser();
        } catch (e) {
          if (_isNetworkFailure(e)) {
            offline = true;
          } else {
            debugPrint('[Splash] reloadUser failed: $e');
          }
        }
      }

      if (!auth.isEmailVerified) {
        try {
          await auth.logout();
        } catch (_) {/* ignore */}
        pushAndClearAll(AppRoutes.login);
        _toastAfterNav(offline);
        return;
      }

      await ref.read(onboardingNotifierProvider.notifier).navigateAfterAuth();
      _toastAfterNav(offline);
    } catch (e, st) {
      // Never leave the user on splash — fail open to login/home.
      debugPrint('[Splash] continueToApp failed: $e\n$st');
      try {
        if (authenticated &&
            ref.read(authServiceProvider).isEmailVerified) {
          await ref
              .read(onboardingNotifierProvider.notifier)
              .navigateAfterAuth();
        } else {
          pushAndClearAll(AppRoutes.login);
        }
      } catch (_) {
        pushAndClearAll(
          authenticated ? AppRoutes.main : AppRoutes.login,
        );
      }
      _toastAfterNav(offline || _isNetworkFailure(e));
    }
  }

  static bool _isNetworkFailure(Object error) {
    if (error is FirebaseAuthException &&
        error.code == 'network-request-failed') {
      return true;
    }
    return RepoUtils.isOfflineError(error);
  }

  static void _toastAfterNav(bool offline) {
    if (!offline) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      showAppToast(AppConstant.offlineContinue, isError: true);
    });
  }
}

final splashNotifierProvider = NotifierProvider<SplashNotifier, SplashState>(
  SplashNotifier.new,
);
