import 'package:flutter_test/flutter_test.dart';
import 'package:iona/ai_client.dart';

void main() {
  test('each persona has its own character prompt', () {
    expect(personaPrompts.keys, containsAll(['iodi', 'vita', 'iron']));
    expect(systemPromptFor('vita'), contains('lazy'));
    expect(systemPromptFor('iodi'), contains('cheerful'));
    expect(systemPromptFor('iron'), contains('serious'));
    expect(systemPromptFor('iron'), contains('same language'));
  });

  test('strict iron is calmer than cheerful iodi', () {
    expect(temperatureFor('iron'), lessThan(temperatureFor('iodi')));
  });

  test('history starts with the user and keeps the last 20 turns', () {
    final turns = trimHistory(const [
      AiTurn('Hi… 🥱', fromUser: false),
      AiTurn('2+2?', fromUser: true),
      AiTurn('4…', fromUser: false),
    ]);
    expect(turns.first.fromUser, isTrue);
    expect(turns, hasLength(2));

    final long = [
      for (var i = 0; i < 30; i++) AiTurn('$i', fromUser: i.isEven),
    ];
    final cut = trimHistory(long);
    expect(cut.length, lessThanOrEqualTo(20));
    expect(cut.last.text, '29');
  });

  test('asking without Firebase fails so the app uses offline replies', () {
    expect(
      () => askPersona('iodi', const [AiTurn('hi', fromUser: true)]),
      throwsA(isA<AiException>()),
    );
  });
}
