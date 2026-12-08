import 'package:flutter/foundation.dart';
import 'package:flutter_contacts/flutter_contacts.dart';

/// Contact fields picked from the device address book for Half Fumble.
class ImportedDeviceContact {
  const ImportedDeviceContact({
    required this.name,
    this.email,
    this.phone,
  });

  final String name;
  final String? email;
  final String? phone;
}

/// Writes a Fumble peer into the device address book (user-confirmed).
class DeviceContactService {
  const DeviceContactService();

  /// Ensures Contacts read/write permission.
  Future<ContactPermissionResult> ensurePermission({
    PermissionType type = PermissionType.readWrite,
  }) async {
    final status = await FlutterContacts.permissions.request(type);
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

  /// Opens the system contact picker and returns name / email / phone.
  ///
  /// Returns `null` when the user cancels. Caller should request read
  /// permission first on Android when fetching phone/email properties.
  Future<ImportedDeviceContact?> pickContact() async {
    final contact = await FlutterContacts.native.showPicker(
      properties: {
        ContactProperty.name,
        ContactProperty.phone,
        ContactProperty.email,
      },
    );
    if (contact == null) return null;

    final name = _displayName(contact).trim();
    final email = contact.emails
        .map((e) => e.address.trim())
        .firstWhere((e) => e.isNotEmpty, orElse: () => '');
    final phone = contact.phones
        .map((p) {
          final normalized = p.normalizedNumber?.trim() ?? '';
          if (normalized.isNotEmpty) return normalized;
          return p.number.trim();
        })
        .firstWhere((p) => p.isNotEmpty, orElse: () => '');

    if (name.isEmpty && email.isEmpty && phone.isEmpty) return null;

    return ImportedDeviceContact(
      name: name,
      email: email.isEmpty ? null : email,
      phone: phone.isEmpty ? null : phone,
    );
  }

  static String _displayName(Contact contact) {
    final display = contact.displayName?.trim() ?? '';
    if (display.isNotEmpty) return display;
    final name = contact.name;
    if (name == null) return '';
    return [
      name.first,
      name.middle,
      name.last,
    ].whereType<String>().map((p) => p.trim()).where((p) => p.isNotEmpty).join(' ');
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
