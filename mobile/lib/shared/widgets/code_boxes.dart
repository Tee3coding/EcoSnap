import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ecosnap/core/theme/app_theme.dart';

// Six boxes that show the typed digits; one invisible field underneath does the typing.
// onComplete runs as soon as the sixth digit is typed.
class CodeBoxes extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback? onChanged;
  final VoidCallback onComplete;
  const CodeBoxes({super.key, required this.controller, required this.focusNode, required this.onComplete, this.onChanged});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListenableBuilder(
      listenable: Listenable.merge([controller, focusNode]),
      builder: (context, _) {
        final digits = controller.text;
        final current = digits.length.clamp(0, 5);
        return GestureDetector(
          onTap: focusNode.requestFocus,
          child: Stack(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var i = 0; i < 6; i++)
                    Container(
                      width: 48,
                      height: 58,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: context.scheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: i == current && focusNode.hasFocus ? context.scheme.primary : c.line,
                          width: i == current && focusNode.hasFocus ? 2 : 1.5,
                        ),
                      ),
                      child: Text(i < digits.length ? digits[i] : '', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                    ),
                ],
              ),
              Positioned.fill(
                child: Opacity(
                  opacity: 0,
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                    onChanged: (v) {
                      onChanged?.call();
                      if (v.length == 6) onComplete();
                    },
                    showCursor: false,
                    enableInteractiveSelection: false,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
