import 'package:flutter/foundation.dart';
import 'package:flutter_contacts/flutter_contacts.dart';

/// Writes a Fumble peer into the device address book (user-confirmed).
class DeviceContactService {
  const DeviceContactService();

  /// Ensures Contacts read/write permission.
  Future<ContactPermissionResult> ensurePermission() async {
    final status = await FlutterContacts.permissions.request(
      PermissionType.readWrite,
    );
    return switch (status) {
      PermissionStatus.granted || PermissionStatus.limited =>
        ContactPermissionResult.granted,
      PermissionStatus.permanentlyDenied ||
      PermissionStatus.restricted =>
        ContactPermissionResult.permanentlyDenied,
      PermissionStatus.denied || PermissionStatus.notDetermined =>
        ContactPermissionResult.denied,
    };
  }

  /// Inserts a new contact. Phone/email are optional (only when shared).
  Future<void> saveFumbleContact({
    required String name,
    String? phone,
    String? email,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw StateError('Contact name is required.');
    }

    final parts = trimmedName.split(RegExp(r'\s+'));
    final first = parts.first;
    final last = parts.length > 1 ? parts.sublist(1).join(' ') : null;

    final phoneValue = phone?.trim() ?? '';
    final emailValue = email?.trim() ?? '';

    await FlutterContacts.create(
      Contact(
        name: Name(
          first: first,
          last: (last == null || last.isEmpty) ? null : last,
        ),
        phones: phoneValue.isEmpty
            ? const []
            : [Phone(number: phoneValue)],
        emails: emailValue.isEmpty
            ? const []
            : [Email(address: emailValue)],
      ),
    );
    debugPrint(
      '[DeviceContact] saved name=$trimmedName '
      'phone=${phoneValue.isNotEmpty} email=${emailValue.isNotEmpty}',
    );
  }
}

enum ContactPermissionResult {
  granted,
  denied,
  permanentlyDenied,
}
