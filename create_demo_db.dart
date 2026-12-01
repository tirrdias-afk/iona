import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

const _personas = <Map<String, String>>[
  {
    'name': 'iodi',
    'color': '#19A7F5',
    'temper': 'cheerful',
    'greeting': "Hi, I'm your virtual assistant.",
    'time': '2026-11-27T10:00:00Z',
  },
  {
    'name': 'vita',
    'color': '#CB1DF0',
    'temper': 'sleepy',
    'greeting': 'Hi… I\'m your virtual assistant… 🥱',
    'time': '2026-11-27T11:15:00Z',
  },
  {
    'name': 'iron',
    'color': '#8FE81A',
    'temper': 'serious',
    'greeting': "Hello. I'm your virtual assistant.",
    'time': '2026-11-27T12:30:00Z',
  },
];

const _messages = <Map<String, String>>[
  {
    'persona': 'iodi',
    'sender': 'assistant',
    'body': "Hi, I'm your virtual assistant.",
    'time': '2026-11-27T10:00:00Z',
  },
  {
    'persona': 'iodi',
    'sender': 'user',
    'body': 'Hey! How are you?',
    'time': '2026-11-27T10:00:12Z',
  },
  {
    'persona': 'iodi',
    'sender': 'assistant',
    'body': 'Hey hey! So good to see you 👋',
    'time': '2026-11-27T10:00:14Z',
  },
  {
    'persona': 'iodi',
    'sender': 'user',
    'body': 'Tell me a joke',
    'time': '2026-11-27T10:01:03Z',
  },
  {
    'persona': 'iodi',
    'sender': 'assistant',
    'body':
        'Why do programmers prefer dark mode? Because light attracts bugs 🐛',
    'time': '2026-11-27T10:01:05Z',
  },
  {
    'persona': 'vita',
    'sender': 'assistant',
    'body': 'Hi… I\'m your virtual assistant… 🥱',
    'time': '2026-11-27T11:15:00Z',
  },
  {
    'persona': 'vita',
    'sender': 'user',
    'body': 'Are you asleep?',
    'time': '2026-11-27T11:15:20Z',
  },
  {
    'persona': 'vita',
    'sender': 'assistant',
    'body': 'Hmm? Oh… hi… 🥱',
    'time': '2026-11-27T11:15:23Z',
  },
  {
    'persona': 'vita',
    'sender': 'user',
    'body': 'I am tired too',
    'time': '2026-11-27T11:16:02Z',
  },
  {
    'persona': 'vita',
    'sender': 'assistant',
    'body': 'Yes… sleep… great idea… zzz',
    'time': '2026-11-27T11:16:05Z',
  },
  {
    'persona': 'iron',
    'sender': 'assistant',
    'body': "Hello. I'm your virtual assistant.",
    'time': '2026-11-27T12:30:00Z',
  },
  {
    'persona': 'iron',
    'sender': 'user',
    'body': 'What is the status?',
    'time': '2026-11-27T12:30:11Z',
  },
  {
    'persona': 'iron',
    'sender': 'assistant',
    'body': 'Short answer: it depends. I need more data.',
    'time': '2026-11-27T12:30:12Z',
  },
  {
    'persona': 'iron',
    'sender': 'user',
    'body': 'Understood',
    'time': '2026-11-27T12:30:40Z',
  },
  {
    'persona': 'iron',
    'sender': 'assistant',
    'body': 'Acknowledged.',
    'time': '2026-11-27T12:30:41Z',
  },
];

void main() {
  final db = sqlite3.open('iona_chat_demo.db');
  try {
    db.execute('PRAGMA foreign_keys = ON');
    db.execute('''
      CREATE TABLE IF NOT EXISTS personas (
        id INTEGER PRIMARY KEY,
        name TEXT NOT NULL UNIQUE,
        color_hex TEXT NOT NULL,
        temper TEXT NOT NULL,
        greeting TEXT NOT NULL
      )
    ''');
    db.execute('''
      CREATE TABLE IF NOT EXISTS conversations (
        id INTEGER PRIMARY KEY,
        persona_id INTEGER NOT NULL REFERENCES personas(id),
        title TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    db.execute('''
      CREATE TABLE IF NOT EXISTS messages (
        id INTEGER PRIMARY KEY,
        conversation_id INTEGER NOT NULL REFERENCES conversations(id),
        sender TEXT NOT NULL CHECK (sender IN ('user', 'assistant')),
        body TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    db.execute('CREATE INDEX IF NOT EXISTS messages_conversation_idx ON messages(conversation_id)');

    db.execute('DELETE FROM messages');
    db.execute('DELETE FROM conversations');
    db.execute('DELETE FROM personas');

    final conversationIds = <String, int>{};
    for (var i = 0; i < _personas.length; i++) {
      final p = _personas[i];
      final id = i + 1;
      db.execute(
        'INSERT INTO personas (id, name, color_hex, temper, greeting) VALUES (?, ?, ?, ?, ?)',
        [id, p['name'], p['color'], p['temper'], p['greeting']],
      );
      db.execute(
        'INSERT INTO conversations (id, persona_id, title, created_at) VALUES (?, ?, ?, ?)',
        [id, id, 'Demo chat with ${p['name']}', p['time']],
      );
      conversationIds[p['name']!] = id;
    }

    var messageId = 0;
    for (final m in _messages) {
      messageId++;
      db.execute(
        'INSERT INTO messages (id, conversation_id, sender, body, created_at) VALUES (?, ?, ?, ?, ?)',
        [
          messageId,
          conversationIds[m['persona']!],
          m['sender'],
          m['body'],
          m['time'],
        ],
      );
    }

    final personas = db.select('SELECT COUNT(*) AS n FROM personas').first['n'];
    final conversations = db.select('SELECT COUNT(*) AS n FROM conversations').first['n'];
    final messages = db.select('SELECT COUNT(*) AS n FROM messages').first['n'];
    stderr.writeln(
      'iona_chat_demo.db: $personas personas, $conversations conversations, $messages messages',
    );
  } finally {
    db.close();
  }
}
