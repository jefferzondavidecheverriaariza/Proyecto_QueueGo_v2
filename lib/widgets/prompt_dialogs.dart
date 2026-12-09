import 'package:flutter/material.dart';

/// Diálogos con campo de texto. El controlador vive DENTRO del diálogo y se
/// libera cuando el diálogo desaparece (así no se usa un controlador ya
/// liberado mientras se anima el cierre).

Future<double?> showNumberPrompt(
  BuildContext context, {
  required String title,
  required String label,
  double? initial,
  String? prefix,
}) {
  return showDialog<double>(
    context: context,
    builder: (_) => _NumberPrompt(
      title: title,
      label: label,
      initial: initial,
      prefix: prefix,
    ),
  );
}

Future<String?> showTextPrompt(
  BuildContext context, {
  required String title,
  required String hint,
  int minLength = 1,
  int maxLength = 400,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _TextPrompt(
      title: title,
      hint: hint,
      minLength: minLength,
      maxLength: maxLength,
    ),
  );
}

class _NumberPrompt extends StatefulWidget {
  final String title;
  final String label;
  final double? initial;
  final String? prefix;

  const _NumberPrompt({
    required this.title,
    required this.label,
    this.initial,
    this.prefix,
  });

  @override
  State<_NumberPrompt> createState() => _NumberPromptState();
}

class _NumberPromptState extends State<_NumberPrompt> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initial == null ? '' : widget.initial!.round().toString(),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final value = double.tryParse(
      _controller.text.replaceAll('.', '').replaceAll(',', '').trim(),
    );

    if (value == null || value <= 0) {
      setState(() => _error = 'Ingresa un valor mayor que cero.');
      return;
    }

    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        onSubmitted: (_) => _save(),
        decoration: InputDecoration(
          labelText: widget.label,
          prefixText: widget.prefix,
          errorText: _error,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _save, child: const Text('Guardar')),
      ],
    );
  }
}

class _TextPrompt extends StatefulWidget {
  final String title;
  final String hint;
  final int minLength;
  final int maxLength;

  const _TextPrompt({
    required this.title,
    required this.hint,
    required this.minLength,
    required this.maxLength,
  });

  @override
  State<_TextPrompt> createState() => _TextPromptState();
}

class _TextPromptState extends State<_TextPrompt> {
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send() {
    final text = _controller.text.trim();

    if (text.length < widget.minLength) {
      setState(
        () => _error = 'Escribe al menos ${widget.minLength} caracteres.',
      );
      return;
    }

    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLines: 4,
        maxLength: widget.maxLength,
        decoration: InputDecoration(
          hintText: widget.hint,
          errorText: _error,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _send, child: const Text('Enviar')),
      ],
    );
  }
}
