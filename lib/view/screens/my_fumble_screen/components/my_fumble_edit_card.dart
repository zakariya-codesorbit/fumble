import 'package:flutter/material.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/screens/my_fumble_screen/components/my_fumble_group_card.dart';
import 'package:fumble/view/widgets/buttons/primary_button.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';
import 'package:fumble/view/widgets/inputs/phone_country_field.dart';

/// Edit My Fumble form — matches Base44 fields (name, phone, WhatsApp, bio).
class MyFumbleEditCard extends StatelessWidget {
  const MyFumbleEditCard({
    super.key,
    required this.nameController,
    required this.phoneController,
    required this.phoneFieldKey,
    required this.phoneDialCode,
    required this.phoneCountryCode,
    required this.whatsAppController,
    required this.whatsAppFieldKey,
    required this.whatsAppDialCode,
    required this.whatsAppCountryCode,
    required this.bioController,
    required this.onPhoneChanged,
    required this.onPhoneCountryChanged,
    required this.onWhatsAppChanged,
    required this.onWhatsAppCountryChanged,
    required this.onChanged,
    required this.onSave,
    required this.isSaving,
  });

  final TextEditingController nameController;
  final TextEditingController phoneController;
  final GlobalKey<PhoneCountryFieldState> phoneFieldKey;
  final String phoneDialCode;
  final String phoneCountryCode;
  final TextEditingController whatsAppController;
  final GlobalKey<PhoneCountryFieldState> whatsAppFieldKey;
  final String whatsAppDialCode;
  final String whatsAppCountryCode;
  final TextEditingController bioController;
  final ValueChanged<String> onPhoneChanged;
  final VoidCallback onPhoneCountryChanged;
  final ValueChanged<String> onWhatsAppChanged;
  final VoidCallback onWhatsAppCountryChanged;
  final VoidCallback onChanged;
  final VoidCallback? onSave;
  final bool isSaving;

  @override
  Widget build(BuildContext context) {
    return MyFumbleGroupCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppConstant.editMyFumble.toText(
            fontSize: 20,
            fontWeight: AppStyle.w700,
            color: AppColors.textPrimary,
          ),
          20.height,
          _LabeledField(
            label: AppConstant.nameLabel,
            child: _EditInput(
              controller: nameController,
              hint: AppConstant.nameHint,
              onChanged: (_) => onChanged(),
            ),
          ),
          16.height,
          _LabeledField(
            label: AppConstant.phoneNumberLabel,
            child: PhoneCountryField(
              key: phoneFieldKey,
              controller: phoneController,
              initialDialCode: phoneDialCode,
              initialCountryCode: phoneCountryCode,
              textInputAction: TextInputAction.next,
              showLabel: false,
              onChanged: (value) {
                onPhoneChanged(value);
                onChanged();
              },
              onCountryChanged: onPhoneCountryChanged,
            ),
          ),
          16.height,
          _LabeledField(
            label: AppConstant.whatsAppNumberLabel,
            child: PhoneCountryField(
              key: whatsAppFieldKey,
              controller: whatsAppController,
              initialDialCode: whatsAppDialCode,
              initialCountryCode: whatsAppCountryCode,
              textInputAction: TextInputAction.next,
              showLabel: false,
              onChanged: (value) {
                onWhatsAppChanged(value);
                onChanged();
              },
              onCountryChanged: onWhatsAppCountryChanged,
            ),
          ),
          16.height,
          _LabeledField(
            label: AppConstant.bioLabel,
            child: _EditInput(
              controller: bioController,
              hint: AppConstant.bioHint,
              maxLines: 4,
              onChanged: (_) => onChanged(),
            ),
          ),
          24.height,
          PrimaryButton(
            buttonName: AppConstant.saveProfile,
            radius: AppStyle.radiusMd,
            onPressed: isSaving ? null : onSave,
          ),
        ],
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        label.toText(
          fontSize: 13,
          fontWeight: AppStyle.w500,
          color: AppColors.textSecondary,
        ),
        8.height,
        child,
      ],
    );
  }
}

class _EditInput extends StatelessWidget {
  const _EditInput({
    required this.controller,
    required this.hint,
    this.maxLines = 1,
    this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final int maxLines;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      cursorColor: AppColors.primary,
      onChanged: onChanged,
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      style: TextStyle(
        fontSize: 16,
        color: AppColors.textPrimary,
        fontFamily: AppStyle.fontFamily,
        fontFamilyFallback: AppStyle.fontFamilyFallback,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(
          fontSize: 14,
          color: AppColors.textDisabled,
          fontFamily: AppStyle.fontFamily,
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
      ),
    );
  }
}
