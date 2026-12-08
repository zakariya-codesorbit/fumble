import 'package:country_code_picker/country_code_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';

/// Phone input with country dial-code picker (dark-theme fumble styling).
class PhoneCountryField extends StatefulWidget {
  const PhoneCountryField({
    super.key,
    required this.controller,
    this.initialDialCode,
    this.initialCountryCode,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
    this.onChanged,
    this.onCountryChanged,
    this.onTapOutside,
    this.showLabel = true,
  });

  final TextEditingController controller;
  final String? initialDialCode;
  final String? initialCountryCode;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onCountryChanged;
  final VoidCallback? onTapOutside;
  final bool showLabel;

  /// Country from the device region / current locale (e.g. PK, US).
  static ({String dialCode, String countryCode}) fromDeviceLocale() {
    final locale = WidgetsBinding.instance.platformDispatcher.locale;
    final candidates = <String>[
      if (locale.countryCode != null && locale.countryCode!.isNotEmpty)
        locale.countryCode!.toUpperCase(),
      ...WidgetsBinding.instance.platformDispatcher.locales
          .map((l) => l.countryCode?.toUpperCase())
          .whereType<String>()
          .where((c) => c.isNotEmpty),
    ];

    for (final country in candidates) {
      final match = codes.firstWhere(
        (c) => (c['code'] ?? '').toUpperCase() == country,
        orElse: () => const <String, String>{},
      );
      if (match.isNotEmpty) {
        return (
          dialCode: match['dial_code'] ?? '+1',
          countryCode: match['code'] ?? 'US',
        );
      }
    }
    return (dialCode: '+1', countryCode: 'US');
  }

  static bool isValidNational(String? value) {
    if (value == null || value.trim().isEmpty) return false;
    return value.replaceAll(RegExp(r'\D'), '').length >= 7;
  }

  static String formatFull({
    required String dialCode,
    required String national,
  }) {
    final digits = national.replaceAll(RegExp(r'\D'), '');
    final code = dialCode.startsWith('+') ? dialCode : '+$dialCode';
    return '$code$digits';
  }

  /// Single app-wide phone display format (Base44).
  ///
  /// Always: `+{dial} {national}` with NANP as `+1 202-555-0143`.
  /// Safe to call on raw E.164 or an already-formatted value.
  static String formatDisplay(String? stored) {
    final raw = stored?.trim() ?? '';
    if (raw.isEmpty) return '';
    final parsed = parseStored(raw);
    final digits = parsed.national.replaceAll(RegExp(r'\D'), '');
    final code = parsed.dialCode.startsWith('+')
        ? parsed.dialCode
        : '+${parsed.dialCode}';
    if (digits.isEmpty) return code;
    final national = formatNationalGrouped(
      digits: digits,
      dialCode: code,
    );
    return '$code $national';
  }

  /// Groups national digits for display / input (US: `240-343-5678`).
  static String formatNationalGrouped({
    required String digits,
    required String dialCode,
  }) {
    final clean = digits.replaceAll(RegExp(r'\D'), '');
    final isNanp = dialCode == '+1' || dialCode == '1';
    if (isNanp) {
      final limited =
          clean.length > 10 ? clean.substring(0, 10) : clean;
      final buf = StringBuffer();
      for (var i = 0; i < limited.length; i++) {
        if (i == 3 || i == 6) buf.write('-');
        buf.write(limited[i]);
      }
      return buf.toString();
    }
    // Other countries: groups of 3–4 for readability.
    final buf = StringBuffer();
    for (var i = 0; i < clean.length; i++) {
      if (i > 0 && i % 3 == 0) buf.write(' ');
      buf.write(clean[i]);
    }
    return buf.toString();
  }

  /// Best-effort split of a stored E.164-ish value into dial code + national.
  static ({String dialCode, String countryCode, String national}) parseStored(
    String? stored, {
    String? fallbackDialCode,
    String? fallbackCountryCode,
  }) {
    final device = fromDeviceLocale();
    final fbDial = fallbackDialCode ?? device.dialCode;
    final fbCountry = fallbackCountryCode ?? device.countryCode;

    final raw = stored?.trim() ?? '';
    if (raw.isEmpty) {
      return (dialCode: fbDial, countryCode: fbCountry, national: '');
    }
    if (!raw.startsWith('+')) {
      return (
        dialCode: fbDial,
        countryCode: fbCountry,
        national: raw.replaceAll(RegExp(r'\D'), ''),
      );
    }
    final digits = raw.substring(1).replaceAll(RegExp(r'\D'), '');
    for (var len = 4; len >= 1; len--) {
      if (digits.length <= len) continue;
      final code = '+${digits.substring(0, len)}';
      final match = codes.firstWhere(
        (c) => c['dial_code'] == code,
        orElse: () => const <String, String>{},
      );
      if (match.isNotEmpty) {
        return (
          dialCode: code,
          countryCode: match['code'] ?? fbCountry,
          national: digits.substring(len),
        );
      }
    }
    return (dialCode: fbDial, countryCode: fbCountry, national: digits);
  }

  @override
  State<PhoneCountryField> createState() => PhoneCountryFieldState();
}

class PhoneCountryFieldState extends State<PhoneCountryField> {
  late String _dialCode;
  late String _countryCode;

  String get dialCode => _dialCode;

  String get fullNumber => PhoneCountryField.formatFull(
    dialCode: _dialCode,
    national: widget.controller.text,
  );

  @override
  void initState() {
    super.initState();
    final device = PhoneCountryField.fromDeviceLocale();
    _dialCode = widget.initialDialCode ?? device.dialCode;
    _countryCode = widget.initialCountryCode ?? device.countryCode;
  }

  /// Updates the picker from an external source (e.g. GPS country).
  void applyCountry({required String countryCode, required String dialCode}) {
    final nextCountry = countryCode.trim().toUpperCase();
    final nextDial = dialCode.trim().isEmpty ? _dialCode : dialCode.trim();
    if (nextCountry.isEmpty) return;
    if (_countryCode == nextCountry && _dialCode == nextDial) return;
    setState(() {
      _countryCode = nextCountry;
      _dialCode = nextDial;
    });
  }

  @override
  void didUpdateWidget(PhoneCountryField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialDialCode != widget.initialDialCode ||
        oldWidget.initialCountryCode != widget.initialCountryCode) {
      final device = PhoneCountryField.fromDeviceLocale();
      _dialCode = widget.initialDialCode ?? device.dialCode;
      _countryCode = widget.initialCountryCode ?? device.countryCode;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.showLabel) ...[
          AppConstant.phoneLabel.toText(
            color: AppColors.primary,
            fontSize: 12,
            fontWeight: AppStyle.w600,
            letterSpacing: 1.2,
          ),
          8.height,
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 52.h,
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: CountryCodePicker(
                key: ValueKey(_countryCode),
                onChanged: (code) {
                  setState(() {
                    _dialCode = code.dialCode ?? _dialCode;
                    _countryCode = code.code ?? _countryCode;
                  });
                  widget.onCountryChanged?.call();
                  widget.onChanged?.call(fullNumber);
                },
                onInit: (code) {
                  if (code == null) return;
                  _dialCode = code.dialCode ?? _dialCode;
                  _countryCode = code.code ?? _countryCode;
                },
                initialSelection: _countryCode,
                showFlag: true,
                showDropDownButton: true,
                flagWidth: 22,
                padding: EdgeInsets.zero,
                margin: EdgeInsets.zero,
                textStyle: TextStyle(
                  fontSize: 15,
                  fontWeight: AppStyle.w500,
                  color: AppColors.textPrimary,
                  fontFamilyFallback: AppStyle.fontFamilyFallback,
                ),
                dialogTextStyle: TextStyle(
                  fontSize: 15,
                  color: AppColors.textPrimary,
                  fontFamilyFallback: AppStyle.fontFamilyFallback,
                ),
                searchStyle: TextStyle(
                  fontSize: 14,
                  color: AppColors.textPrimary,
                  fontFamilyFallback: AppStyle.fontFamilyFallback,
                ),
                searchDecoration: InputDecoration(
                  hintText: AppConstant.searchCountry,
                  hintStyle: TextStyle(
                    color: AppColors.textSecondary,
                    fontFamilyFallback: AppStyle.fontFamilyFallback,
                  ),
                  filled: true,
                  fillColor: AppColors.inputFill,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppStyle.radiusMd),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppStyle.radiusMd),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppStyle.radiusMd),
                    borderSide: const BorderSide(color: AppColors.primary),
                  ),
                ),
                dialogBackgroundColor: AppColors.surfaceElevated,
                backgroundColor: AppColors.surfaceElevated,
                barrierColor: AppColors.background.withValues(alpha: 0.72),
                boxDecoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  border: Border(
                    top: BorderSide(
                      color: AppColors.primary.withValues(alpha: 0.22),
                    ),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.onPrimary.withValues(alpha: 0.55),
                      blurRadius: 28,
                      offset: const Offset(0, -8),
                    ),
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.10),
                      blurRadius: 18,
                      offset: const Offset(0, -2),
                    ),
                  ],
                ),
                headerText: AppConstant.selectCountry,
                headerTextStyle: TextStyle(
                  fontSize: 16,
                  fontWeight: AppStyle.w600,
                  color: AppColors.textPrimary,
                  fontFamilyFallback: AppStyle.fontFamilyFallback,
                ),
                closeIcon: const Icon(
                  Icons.close_rounded,
                  color: AppColors.textSecondary,
                ),
                pickerStyle: PickerStyle.bottomSheet,
              ),
            ),
            10.width,
            Expanded(
              child: TextFormField(
                controller: widget.controller,
                keyboardType: TextInputType.phone,
                textInputAction: widget.textInputAction,
                autofillHints: const [AutofillHints.telephoneNumberNational],
                onFieldSubmitted: widget.onSubmitted,
                onChanged: (_) => widget.onChanged?.call(fullNumber),
                cursorColor: AppColors.primary,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: AppStyle.w400,
                  color: AppColors.textPrimary,
                  fontFamily: AppStyle.fontFamily,
                  fontFamilyFallback: AppStyle.fontFamilyFallback,
                ),
                inputFormatters: [
                  _NationalPhoneFormatter(dialCode: _dialCode),
                ],
                onTapOutside: (_) {
                  FocusScope.of(context).unfocus();
                  widget.onTapOutside?.call();
                },
                validator: (value) {
                  if (value == null || value.isBlank) return null;
                  if (!PhoneCountryField.isValidNational(value)) {
                    return AppConstant.phoneInvalid;
                  }
                  return null;
                },
                decoration: InputDecoration(
                  hintText: AppConstant.phoneHint,
                  hintStyle: TextStyle(
                    fontSize: 14,
                    fontWeight: AppStyle.w400,
                    color: AppColors.textDisabled,
                    fontFamilyFallback: AppStyle.fontFamilyFallback,
                  ),
                  filled: true,
                  fillColor: AppColors.background,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  errorStyle: TextStyle(
                    fontSize: 12,
                    color: AppColors.error,
                    fontFamilyFallback: AppStyle.fontFamilyFallback,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Formats national number while typing (US: `240-343-5678`).
class _NationalPhoneFormatter extends TextInputFormatter {
  _NationalPhoneFormatter({required this.dialCode});

  final String dialCode;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final maxLen = (dialCode == '+1' || dialCode == '1') ? 10 : 15;
    final limited =
        digits.length > maxLen ? digits.substring(0, maxLen) : digits;
    final formatted = PhoneCountryField.formatNationalGrouped(
      digits: limited,
      dialCode: dialCode.startsWith('+') ? dialCode : '+$dialCode',
    );
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
