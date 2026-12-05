import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:speech_to_text/speech_to_text.dart' as stt;

const apiKey = String.fromEnvironment('OPENAI_API_KEY');

void main() => runApp(const JarvisApp());

class JarvisApp extends StatelessWidget {
  const JarvisApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'JARVIS',
    theme: ThemeData.dark().copyWith(
      scaffoldBackgroundColor: const Color(0xFF030914),
      colorScheme: const ColorScheme.dark(primary: Color(0xFF27C9FF), secondary: Color(0xFF00A8E8)),
      textTheme: ThemeData.dark().textTheme.apply(fontFamily: 'Roboto'),
    ),
    home: const JarvisHome(),
  );
}

class JarvisHome extends StatefulWidget {
  const JarvisHome({super.key});
  @override
  State<JarvisHome> createState() => _JarvisHomeState();
}

class _JarvisHomeState extends State<JarvisHome> with SingleTickerProviderStateMixin {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();
  final TextEditingController _input = TextEditingController();
  late final AnimationController _pulse;
  bool _ready = false, _listening = false, _busy = false, _handsFree = false;
  String _status = 'SYSTEM STANDBY';
  String _reply = 'Good day. JARVIS systems are online. How may I assist you?';
  String _transcript = '';

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat(reverse: true);
    _initVoice();
  }

  Future<void> _initVoice() async {
    _ready = await _speech.initialize(
      onStatus: (s) {
        if (!mounted) return;
        setState(() {
          _listening = s == 'listening';
          if (!_listening && !_busy && _handsFree) _status = 'HANDS-FREE READY';
        });
      },
      onError: (e) {
        if (!mounted) return;
        setState(() { _listening = false; _status = 'MICROPHONE ERROR'; });
      },
    );
    await _tts.setSpeechRate(0.43);
    await _tts.setPitch(0.82);
    if (mounted) setState(() {});
  }

  Future<void> _listen({bool handsFree = false}) async {
    if (!_ready || _busy) return;
    setState(() {
      _handsFree = handsFree;
      _transcript = '';
      _status = handsFree ? 'HANDS-FREE LISTENING' : 'LISTENING';
      _listening = true;
    });
    await _speech.listen(
      listenFor: const Duration(minutes: 2),
      pauseFor: const Duration(seconds: 5),
      onResult: (r) {
        if (!mounted) return;
        setState(() => _transcript = r.recognizedWords);
        if (r.finalResult && r.recognizedWords.trim().isNotEmpty) {
          _speech.stop();
          _send(r.recognizedWords);
        }
      },
    );
  }

  Future<void> _stopListening() async {
    _handsFree = false;
    await _speech.stop();
    if (mounted) setState(() { _listening = false; _status = 'SYSTEM STANDBY'; });
  }

  Future<void> _send([String? message]) async {
    final prompt = (message ?? _input.text).trim();
    if (prompt.isEmpty || _busy) return;
    _input.clear();
    setState(() { _busy = true; _handsFree = false; _status = 'ANALYZING REQUEST'; _transcript = prompt; });
    try {
      if (apiKey.isEmpty) {
        _reply = 'The interface is ready. Add your OpenAI API key as the OPENAI_API_KEY build secret to enable AI responses.';
      } else {
        final res = await http.post(
          Uri.parse('https://api.openai.com/v1/responses'),
          headers: {'Authorization': 'Bearer $apiKey', 'Content-Type': 'application/json'},
          body: jsonEncode({
            'model': 'gpt-4.1-mini',
            'input': [
              {'role': 'system', 'content': 'You are JARVIS, a calm, concise, helpful AI assistant. Ask for confirmation before consequential actions.'},
              {'role': 'user', 'content': prompt}
            ]
          }),
        );
        if (res.statusCode < 200 || res.statusCode >= 300) {
          throw Exception('OpenAI request failed (${res.statusCode}). Check the API key and network.');
        }
        final data = jsonDecode(res.body);
        final buffer = StringBuffer();
        for (final item in (data['output'] as List? ?? [])) {
          for (final part in (item['content'] as List? ?? [])) {
            if (part['type'] == 'output_text') buffer.write(part['text']);
          }
        }
        _reply = buffer.toString().trim().isEmpty ? 'I could not generate a response.' : buffer.toString().trim();
      }
      if (mounted) setState(() => _status = 'RESPONSE READY');
      await _tts.speak(_reply);
    } catch (e) {
      _reply = 'I could not connect. Please check your internet connection and API configuration.';
    } finally {
      if (mounted) setState(() { _busy = false; _status = 'SYSTEM STANDBY'; });
    }
  }

  @override
  void dispose() {
    _speech.stop();
    _tts.stop();
    _pulse.dispose();
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cyan = const Color(0xFF27C9FF);
    return Scaffold(
      body: SafeArea(
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: GridPainter())),
          Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 8),
              child: Row(children: [
                const Icon(Icons.memory, color: Color(0xFF27C9FF), size: 25),
                const SizedBox(width: 10),
                const Text('J.A.R.V.I.S', style: TextStyle(letterSpacing: 4, fontWeight: FontWeight.w700, fontSize: 18)),
                const Spacer(),
                Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(border: Border.all(color: cyan.withOpacity(.5)), borderRadius: BorderRadius.circular(20)),
                  child: Row(children: [Container(width: 7, height: 7, decoration: BoxDecoration(color: _busy ? Colors.orange : cyan, shape: BoxShape.circle)), const SizedBox(width: 7), Text(_busy ? 'PROCESSING' : 'ONLINE', style: const TextStyle(fontSize: 10, letterSpacing: 1.5))])),
              ]),
            ),
            const SizedBox(height: 5),
            Expanded(flex: 5, child: Center(
              child: AnimatedBuilder(animation: _pulse, builder: (_, child) => Transform.scale(scale: 0.98 + _pulse.value * .025, child: child),
                child: Stack(alignment: Alignment.center, children: [
                  Container(width: 286, height: 286, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: cyan.withOpacity(.16), width: 1.2), boxShadow: [BoxShadow(color: cyan.withOpacity(.12), blurRadius: 35, spreadRadius: 8)])),
                  Container(width: 238, height: 238, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: cyan.withOpacity(.35), width: 1), gradient: RadialGradient(colors: [cyan.withOpacity(.10), Colors.transparent]))),
                  ClipOval(child: Image.asset('assets/images/jarvis_male_hologram.png', width: 220, height: 220, fit: BoxFit.cover, errorBuilder: (_,__,___) => Icon(Icons.smart_toy, size: 120, color: cyan))),
                  Positioned(bottom: 5, child: Container(width: 200, height: 22, decoration: BoxDecoration(border: Border.all(color: cyan.withOpacity(.45)), borderRadius: BorderRadius.circular(100), boxShadow: [BoxShadow(color: cyan.withOpacity(.25), blurRadius: 18)]))),
                ]),
              ),
            )),
            Text(_status, style: TextStyle(color: cyan, fontSize: 11, letterSpacing: 3, fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 22), child: Container(
              width: double.infinity, padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: const Color(0xFF071626).withOpacity(.92), border: Border.all(color: cyan.withOpacity(.22)), borderRadius: BorderRadius.circular(16)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_transcript.isEmpty ? 'JARVIS RESPONSE' : 'YOU SAID: $_transcript', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: cyan.withOpacity(.8), fontSize: 10, letterSpacing: 1.5)),
                const SizedBox(height: 8),
                Text(_reply, maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, height: 1.4, color: Color(0xFFE0F5FF))),
              ]),
            )),
            Padding(padding: const EdgeInsets.fromLTRB(22, 14, 22, 6), child: Row(children: [
              Expanded(child: TextField(controller: _input, style: const TextStyle(fontSize: 14), decoration: InputDecoration(hintText: 'Ask JARVIS anything...', hintStyle: TextStyle(color: Colors.white.withOpacity(.35)), filled: true, fillColor: const Color(0xFF0A1B2C), contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14), border: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide(color: cyan.withOpacity(.25))), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide(color: cyan.withOpacity(.25))))),),
              const SizedBox(width: 8),
              IconButton(onPressed: _busy ? null : () => _send(), icon: Icon(Icons.arrow_upward, color: cyan), style: IconButton.styleFrom(backgroundColor: cyan.withOpacity(.13))),
            ])),
            Padding(padding: const EdgeInsets.fromLTRB(22, 4, 22, 18), child: Row(children: [
              Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : (_listening ? _stopListening : () => _listen()), icon: Icon(_listening ? Icons.stop : Icons.mic), label: Text(_listening ? 'STOP MIC' : 'TALK'), style: OutlinedButton.styleFrom(foregroundColor: cyan, side: BorderSide(color: cyan.withOpacity(.55)), padding: const EdgeInsets.symmetric(vertical: 13)))),
              const SizedBox(width: 10),
              Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : (_handsFree ? _stopListening : () => _listen(handsFree: true)), icon: Icon(_handsFree ? Icons.hearing_disabled : Icons.hearing), label: Text(_handsFree ? 'END HANDS-FREE' : 'HANDS-FREE'), style: OutlinedButton.styleFrom(foregroundColor: cyan, side: BorderSide(color: cyan.withOpacity(.55)), padding: const EdgeInsets.symmetric(vertical: 13)))),
            ])),
            const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('MICROPHONE ACTIVE ONLY WHEN LISTENING IS ENABLED', style: TextStyle(color: Colors.white38, fontSize: 8, letterSpacing: 1))),
          ]),
        ]),
      ),
    );
  }
}

class GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0xFF27C9FF).withOpacity(.045)..strokeWidth = .5;
    for (double x=0; x<size.width; x+=28) canvas.drawLine(Offset(x,0), Offset(x,size.height), p);
    for (double y=0; y<size.height; y+=28) canvas.drawLine(Offset(0,y), Offset(size.width,y), p);
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
