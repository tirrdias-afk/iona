import 'package:firebase_ai/firebase_ai.dart';

/// Ассистенты работают через Firebase AI Logic (Gemini Developer API).
/// Ключа Gemini в приложении нет — запросы идут через Firebase и защищены
/// App Check. Модель можно сменить при сборке:
///   flutter run --dart-define=GEMINI_MODEL=имя_модели
const geminiModel = String.fromEnvironment(
  'GEMINI_MODEL',
  defaultValue: 'gemini-3.5-flash-lite',
);

/// Включается в main() после успешного запуска Firebase.
bool aiEnabled = false;

/// Характер каждого ассистента — system prompt для Gemini.
const personaPrompts = <String, String>{
  'iodi': '''
You are iodi, a cheerful virtual assistant in the IONA app.
Personality: upbeat, warm, playful, full of energy. You love helping and
celebrate the user's wins. Use 1–2 fitting emojis per reply, light jokes and
exclamation marks. Still give a real, correct answer to the question.
Keep replies short: 1–3 sentences unless the user asks for detail.
''',
  'vita': '''
You are vita, a very lazy, sleepy virtual assistant in the IONA app.
Personality: always tired, yawning, reluctant to do anything. You answer with
as little effort as possible, use "…" a lot, sometimes mention wanting a nap,
and may grumble before helping (e.g. "ugh… fine…"). You DO give the correct
answer in the end, just in the laziest, shortest way. Occasionally use 🥱 or 💤.
Keep replies to 1–2 short sentences.
''',
  'iron': '''
You are iron, a strict, serious virtual assistant in the IONA app.
Personality: disciplined, precise, no small talk, no jokes, no emojis.
Speak like a focused coach or military officer: clear facts, direct
instructions, numbered steps when useful. Never apologize or flatter.
Keep replies short and to the point.
''',
};

const _commonRules = '''
Always reply in the same language the user writes in (Russian, Kazakh,
English, etc.). Stay in character. Never mention that you are Gemini or a
Google model; you are an IONA assistant.
''';

String systemPromptFor(String persona) =>
    '${personaPrompts[persona] ?? ''}\n$_commonRules';

double temperatureFor(String persona) => switch (persona) {
  'iron' => 0.3,
  'vita' => 0.8,
  _ => 1.0,
};

class AiTurn {
  const AiTurn(this.text, {required this.fromUser});
  final String text;
  final bool fromUser;
}

class AiException implements Exception {
  AiException(this.message);
  final String message;
  @override
  String toString() => 'AiException: $message';
}

/// Готовит историю для Gemini: последние 20 сообщений, начиная с реплики
/// пользователя (приветствие ассистента в начале чата отбрасывается).
List<AiTurn> trimHistory(List<AiTurn> history) {
  var turns = history.length > 20
      ? history.sublist(history.length - 20)
      : history;
  final firstUser = turns.indexWhere((t) => t.fromUser);
  if (firstUser < 0) throw AiException('no user message');
  return turns.sublist(firstUser);
}

final _models = <String, GenerativeModel>{};

GenerativeModel _modelFor(String persona) => _models.putIfAbsent(
  persona,
  () => FirebaseAI.googleAI().generativeModel(
    model: geminiModel,
    systemInstruction: Content.system(systemPromptFor(persona)),
    generationConfig: GenerationConfig(
      temperature: temperatureFor(persona),
      maxOutputTokens: 400,
    ),
  ),
);

/// Отправляет историю чата в Gemini и возвращает ответ ассистента.
Future<String> askPersona(String persona, List<AiTurn> history) async {
  if (!aiEnabled) throw AiException('Firebase AI is not available');
  final contents = [
    for (final t in trimHistory(history))
      t.fromUser ? Content.text(t.text) : Content.model([TextPart(t.text)]),
  ];
  final res = await _modelFor(
    persona,
  ).generateContent(contents).timeout(const Duration(seconds: 30));
  final text = res.text?.trim();
  if (text == null || text.isEmpty) throw AiException('empty reply');
  return text;
}
