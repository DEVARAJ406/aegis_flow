import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_colors.dart';

/// Custom 4-6 digit numeric keypad with masked dots used by Owner PIN Setup,
/// Guest PIN Setup, and Dual-Verification Hub.
class PinPadWidget extends StatelessWidget {
  const PinPadWidget({
    super.key,
    required this.enteredPin,
    required this.maxLength,
    required this.onDigit,
    required this.onBackspace,
    this.onClear,
    this.accentColor = AppColors.trustBlue,
  });

  final String enteredPin;
  final int maxLength;
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback? onClear;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Masked PIN dots
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(maxLength, (idx) {
            final filled = idx < enteredPin.length;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              margin: const EdgeInsets.symmetric(horizontal: 10),
              width: filled ? 18 : 15,
              height: filled ? 18 : 15,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: filled
                    ? accentColor
                    : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                border: Border.all(
                  color: filled ? accentColor : Colors.transparent,
                  width: 2,
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 28),
        // Numeric grid
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: row
                  .map(
                    (digit) => _KeyButton(
                      label: digit,
                      isDark: isDark,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        if (enteredPin.length < maxLength) {
                          onDigit(digit);
                        }
                      },
                    ),
                  )
                  .toList(),
            ),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            SizedBox(
              width: 78,
              height: 60,
              child: onClear != null
                  ? TextButton(
                      onPressed: onClear,
                      child: Text(
                        'Clear',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.lightTextMuted,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            _KeyButton(
              label: '0',
              isDark: isDark,
              onTap: () {
                HapticFeedback.lightImpact();
                if (enteredPin.length < maxLength) {
                  onDigit('0');
                }
              },
            ),
            SizedBox(
              width: 78,
              height: 60,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  HapticFeedback.selectionClick();
                  onBackspace();
                },
                child: Icon(
                  Icons.backspace_outlined,
                  size: 24,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.deepNavy,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _KeyButton extends StatelessWidget {
  const _KeyButton({
    required this.label,
    required this.isDark,
    required this.onTap,
  });

  final String label;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isDark ? AppColors.darkSurfaceAlt : AppColors.lightSurface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          width: 78,
          height: 60,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: isDark ? AppColors.darkTextPrimary : AppColors.deepNavy,
            ),
          ),
        ),
      ),
    );
  }
}
