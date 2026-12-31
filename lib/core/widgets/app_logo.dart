import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_strings.dart';
import '../theme/app_text_styles.dart';

/// App logo mark + "DMS" word mark, with the tagline underneath if asked.
class AppLogo extends StatelessWidget {
  const AppLogo({
    super.key,
    this.size = 36,
    this.showName = true,
    this.showTagline = false,
  });

  final double size;
  final bool showName;
  final bool showTagline;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(size * 0.3),
          child: Image.asset(
            'assets/icon/logo_mark.png',
            width: size,
            height: size,
            fit: BoxFit.cover,
            semanticLabel: AppStrings.appName,
          ),
        ),
        if (showName) ...[
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.appName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.title.copyWith(fontSize: size * 0.56),
                ),
                if (showTagline)
                  Text(
                    AppStrings.tagline,
                    style: AppTextStyles.body.copyWith(
                      fontSize: size * 0.3,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
