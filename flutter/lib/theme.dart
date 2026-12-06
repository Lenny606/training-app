import 'package:flutter/material.dart';

const _lightInk = Color(0xFF0F172A);
const _lightInkSoft = Color(0xFF475569);
const _lightLagoon = Color(0xFF0EA5E9);
const _lightBg = Color(0xFFF8FAFC);
const _lightDanger = Color(0xFFB91C1C);

const _darkInk = Color(0xFFF8FAFC);
const _darkInkSoft = Color(0xFF94A3B8);
const _darkLagoon = Color(0xFF00F0FF);
const _darkBg = Color(0xFF0B0F19);
const _darkDanger = Color(0xFFF87171);

@immutable
class ApexColors extends ThemeExtension<ApexColors> {
  const ApexColors({
    required this.rest,
    required this.learning,
    required this.success,
    required this.line,
    required this.chip,
    required this.inkSoft,
  });

  final Color rest;
  final Color learning;
  final Color success;
  final Color line;
  final Color chip;
  final Color inkSoft;

  static const light = ApexColors(
    rest: Color(0xFF059669),
    learning: Color(0xFF9333EA),
    success: Color(0xFF047857),
    line: Color(0x260EA5E9),
    chip: Color(0xCCE2E8F0),
    inkSoft: _lightInkSoft,
  );

  static const dark = ApexColors(
    rest: Color(0xFF34D399),
    learning: Color(0xFFC084FC),
    success: Color(0xFF34D399),
    line: Color(0x1F00F0FF),
    chip: Color(0xCC1E293B),
    inkSoft: _darkInkSoft,
  );

  @override
  ApexColors copyWith({
    Color? rest,
    Color? learning,
    Color? success,
    Color? line,
    Color? chip,
    Color? inkSoft,
  }) {
    return ApexColors(
      rest: rest ?? this.rest,
      learning: learning ?? this.learning,
      success: success ?? this.success,
      line: line ?? this.line,
      chip: chip ?? this.chip,
      inkSoft: inkSoft ?? this.inkSoft,
    );
  }

  @override
  ApexColors lerp(ThemeExtension<ApexColors>? other, double t) {
    if (other is! ApexColors) return this;
    return ApexColors(
      rest: Color.lerp(rest, other.rest, t)!,
      learning: Color.lerp(learning, other.learning, t)!,
      success: Color.lerp(success, other.success, t)!,
      line: Color.lerp(line, other.line, t)!,
      chip: Color.lerp(chip, other.chip, t)!,
      inkSoft: Color.lerp(inkSoft, other.inkSoft, t)!,
    );
  }
}

ThemeData _build({
  required Brightness brightness,
  required Color lagoon,
  required Color onLagoon,
  required Color bg,
  required Color ink,
  required Color inkSoft,
  required Color danger,
  required ApexColors extra,
}) {
  final scheme = ColorScheme.fromSeed(seedColor: lagoon, brightness: brightness)
      .copyWith(
        primary: lagoon,
        onPrimary: onLagoon,
        error: danger,
        surface: bg,
        onSurface: ink,
        onSurfaceVariant: inkSoft,
      );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    extensions: [extra],
  );
}

ThemeData lightTheme() => _build(
  brightness: Brightness.light,
  lagoon: _lightLagoon,
  onLagoon: Colors.white,
  bg: _lightBg,
  ink: _lightInk,
  inkSoft: _lightInkSoft,
  danger: _lightDanger,
  extra: ApexColors.light,
);

ThemeData darkTheme() => _build(
  brightness: Brightness.dark,
  lagoon: _darkLagoon,
  onLagoon: _darkBg,
  bg: _darkBg,
  ink: _darkInk,
  inkSoft: _darkInkSoft,
  danger: _darkDanger,
  extra: ApexColors.dark,
);

extension ApexColorsContext on BuildContext {
  ApexColors get apexColors => Theme.of(this).extension<ApexColors>()!;
}
