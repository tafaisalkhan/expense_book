import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:myexpence/features/sms_parser/domain/services/sms_parser_service.dart';

class VoiceExpenseInputButton extends StatefulWidget {
  final ValueChanged<SmsParseResult> onParsed;

  const VoiceExpenseInputButton({super.key, required this.onParsed});

  @override
  State<VoiceExpenseInputButton> createState() =>
      _VoiceExpenseInputButtonState();
}

class _VoiceExpenseInputButtonState extends State<VoiceExpenseInputButton> {
  final SpeechToText _speech = SpeechToText();
  bool _isListening = false;
  String _lastTranscript = '';

  @override
  void dispose() {
    if (_isListening) {
      _speech.stop();
    }
    super.dispose();
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _speech.stop();
      setState(() => _isListening = false);
      if (_lastTranscript.trim().isNotEmpty) {
        widget.onParsed(SmsParserService.parseSmsText(_lastTranscript));
      }
      return;
    }

    final available = await _speech.initialize(
      onError: (_) {
        if (mounted) setState(() => _isListening = false);
      },
      onStatus: (status) {
        if ((status == 'done' || status == 'notListening') && mounted) {
          setState(() => _isListening = false);
        }
      },
    );

    if (!available) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Speech recognition is not available on this device.')),
        );
      }
      return;
    }

    _lastTranscript = '';
    setState(() => _isListening = true);
    await _speech.listen(
      onResult: (result) {
        _lastTranscript = result.recognizedWords;
        if (result.finalResult && _lastTranscript.trim().isNotEmpty) {
          widget.onParsed(SmsParserService.parseSmsText(_lastTranscript));
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: _isListening ? 'Stop Voice Input' : 'Speak Expense',
      icon: Icon(
        _isListening ? Icons.mic : Icons.mic_none,
        color: _isListening ? Colors.red : null,
      ),
      onPressed: _toggleListening,
    );
  }
}
