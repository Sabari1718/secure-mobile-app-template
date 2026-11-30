import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 4-Digit & 6-Digit Banking OTP Input with Glowing Cyber-Borders, Auto-Advance & Paste Listener
class OtpPinInput extends StatefulWidget {
  final int length;
  final ValueChanged<String> onCompleted;
  final ValueChanged<String>? onChanged;
  final bool hasError;
  final bool enabled;

  const OtpPinInput({
    super.key,
    this.length = 4,
    required this.onCompleted,
    this.onChanged,
    this.hasError = false,
    this.enabled = true,
  });

  @override
  State<OtpPinInput> createState() => _OtpPinInputState();
}

class _OtpPinInputState extends State<OtpPinInput> {
  late List<TextEditingController> _controllers;
  late List<FocusNode> _focusNodes;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(widget.length, (_) => TextEditingController());
    _focusNodes = List.generate(widget.length, (_) => FocusNode());

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.enabled) {
        _focusNodes[0].requestFocus();
      }
    });
  }

  @override
  void dispose() {
    for (var c in _controllers) {
      c.dispose();
    }
    for (var f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _handleChanged(int index, String value) {
    // If multi-digits pasted (e.g. "123456")
    if (value.length > 1) {
      final digits = value.replaceAll(RegExp(r'\D'), '');
      for (int i = 0; i < widget.length; i++) {
        if (i < digits.length) {
          _controllers[i].text = digits[i];
        }
      }
      final fullOtp = _controllers.map((c) => c.text).join();
      widget.onChanged?.call(fullOtp);
      if (fullOtp.length == widget.length) {
        FocusScope.of(context).unfocus();
        widget.onCompleted(fullOtp);
      } else if (digits.length < widget.length) {
        _focusNodes[digits.length].requestFocus();
      }
      return;
    }

    if (value.isNotEmpty) {
      if (index < widget.length - 1) {
        _focusNodes[index + 1].requestFocus();
      } else {
        _focusNodes[index].unfocus();
      }
    }

    final fullOtp = _controllers.map((c) => c.text).join();
    widget.onChanged?.call(fullOtp);

    if (fullOtp.length == widget.length) {
      widget.onCompleted(fullOtp);
    }
  }

  void _handleKeyEvent(int index, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.backspace) {
      if (_controllers[index].text.isEmpty && index > 0) {
        _controllers[index - 1].clear();
        _focusNodes[index - 1].requestFocus();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(widget.length, (index) {
        final isFocused = _focusNodes[index].hasFocus;
        final hasValue = _controllers[index].text.isNotEmpty;

        final borderColor = widget.hasError
            ? const Color(0xFFEF4444)
            : (isFocused
                ? const Color(0xFF38BDF8)
                : (hasValue
                    ? const Color(0xFF2563EB).withValues(alpha: 0.8)
                    : const Color(0xFF1E293B)));

        final shadowColor = widget.hasError
            ? const Color(0xFFEF4444).withValues(alpha: 0.3)
            : (isFocused
                ? const Color(0xFF0284C7).withValues(alpha: 0.4)
                : Colors.transparent);

        final double boxWidth = widget.length <= 4 ? 64 : 50;
        final double boxHeight = widget.length <= 4 ? 64 : 60;

        return SizedBox(
          width: boxWidth,
          height: boxHeight,
          child: KeyboardListener(
            focusNode: FocusNode(),
            onKeyEvent: (event) => _handleKeyEvent(index, event),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              decoration: BoxDecoration(
                color: const Color(0xFF0D1527).withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: borderColor,
                  width: isFocused ? 2.0 : 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: shadowColor,
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Center(
                child: TextField(
                  controller: _controllers[index],
                  focusNode: _focusNodes[index],
                  enabled: widget.enabled,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  maxLength: 6,
                  style: const TextStyle(
                    color: Color(0xFFFFFFFF),
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                  cursorColor: const Color(0xFF38BDF8),
                  cursorWidth: 2.2,
                  decoration: const InputDecoration(
                    counterText: '',
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  onChanged: (val) => _handleChanged(index, val),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
