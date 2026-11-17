import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';

class AppDropdown<T> extends StatelessWidget {
  final T? value;
  final List<(T?, String)> items;
  final ValueChanged<T?>? onChanged;
  final String? hint;
  final String? label;
  final IconData? icon;
  final String? errorText;
  final double menuHeight;

  const AppDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.hint,
    this.label,
    this.icon,
    this.errorText,
    this.menuHeight = 260,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final current = items.indexWhere((e) => e.$1 == value);
    return DropdownMenu<int>(
      key: ValueKey('$value-${items.length}-${items.map((e) => e.$2).join('|').hashCode}'),
      expandedInsets: EdgeInsets.zero,
      initialSelection: current < 0 ? null : current,
      enabled: onChanged != null,
      hintText: hint,
      label: label == null ? null : Text(label!),
      errorText: errorText,
      leadingIcon: icon == null ? null : Icon(icon, color: c.muted),
      requestFocusOnTap: false,
      enableFilter: false,
      menuHeight: menuHeight,
      inputDecorationTheme: Theme.of(context).inputDecorationTheme,
      menuStyle: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(context.scheme.surface),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
      ),
      dropdownMenuEntries: [
        for (var i = 0; i < items.length; i++) DropdownMenuEntry<int>(value: i, label: items[i].$2),
      ],
      onSelected: onChanged == null ? null : (i) => i == null ? null : onChanged!(items[i].$1),
    );
  }
}
