import 'package:fumble/services/network/connection_manager.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/view/widgets/feedback/custom_snackbar.dart';

/// Shared online check for AI / Firebase button actions.
abstract final class NetworkGuard {
  NetworkGuard._();

  /// Returns true when online. When offline, shows a toast and returns false.
  static Future<bool> ensureOnline({String? message}) async {
    final online = await ConnectionManager().refresh();
    if (online) return true;
    showAppToast(message ?? AppConstant.offlineTryAgain, isError: true);
    return false;
  }
}
