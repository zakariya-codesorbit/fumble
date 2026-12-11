import 'package:flutter/material.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/widgets/buttons/text_button_widget.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';

class AppErrorState extends StatelessWidget {
  const AppErrorState({super.key, required this.onRetry, this.message});

  final VoidCallback onRetry;
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            (message ?? AppConstant.somethingWrong).toText(
              color: AppColors.textPrimary,
              fontSize: 16,
              fontWeight: AppStyle.w400,
              textAlign: TextAlign.center,
            ),
            12.height,
            TextButtonWidget(buttonName: AppConstant.retry, onPressed: onRetry),
          ],
        ),
      ),
    );
  }
}
