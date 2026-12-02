# IONA

Flutter-приложение: три ИИ-ассистента следят за приёмом йода, витаминов и железа.

- **Сайт:** https://tirrdias-afk.github.io/iona/
- **Firebase-проект:** `iona-3f7b4` — https://console.firebase.google.com/project/iona-3f7b4/overview

## Что сделано

### Деплой
- Репозиторий на GitHub, сайт на **GitHub Pages**.
- Каждый `git push` в `main` сам собирает веб-версию и публикует её
  (`.github/workflows/deploy.yml`, ~5 минут).

### ИИ-ассистенты (Gemini через Firebase AI Logic)
| Ассистент | Отвечает за | Характер |
|---|---|---|
| **iodi** (синий) | йод | весёлый, эмодзи, шутки |
| **vita** (фиолетовая) | витамины | ленивая и сонная: «ugh… fine…», но отвечает правильно |
| **iron** (зелёный) | железо | строгий, коротко и по делу, без эмодзи |

- Промпты характеров — `lib/ai_client.dart` (`personaPrompts`). Модель — `gemini-3.5-flash-lite`.
- Отвечают на языке пользователя, помнят переписку своего чата (последние 20 сообщений).
- **Ключа Gemini в коде нет**: запросы идут через Firebase AI Logic.
- **App Check** (Fraud Defense / reCAPTCHA Enterprise) пропускает запросы только с нашего сайта.
  Ключ сайта (публичный) — в `lib/main.dart`, `_recaptchaSiteKey`.
- Если ИИ недоступен — ассистенты отвечают офлайн-заготовками (`_replyFor` в `lib/main.dart`).

### Вход и база данных
- **Вход через Google** (Firebase Authentication): кнопка «continue with google».
  Кто уже входил — сразу попадает на главный экран. Выход — в профиле.
  «continue with icloud» пока пускает без аккаунта (данные не сохраняются).
- **Firestore** (регион `eur3`), код — `lib/cloud.dart`:

  ```
  users/{uid}                                — name, email, photoUrl, healthInfo, createdAt, lastSeenAt
  users/{uid}/chats/{iodi|vita|iron}/messages — text, fromUser, createdAt
  users/{uid}/intakes/{yyyy-MM-dd}            — iodi, vita, iron: доля дневной нормы 0..1
  ```
- **Правила безопасности** — `firestore.rules`: каждый пользователь читает и пишет только `users/{своё uid}`.
- Профиль (имя, health info) синхронизируется с облаком при изменении в настройках.
- Чаты сохраняются и подгружаются при открытии (последние 50 сообщений).

### Дашборд и отчёты на реальных данных
- «норма на сегодня», «до идеального месяца», «серия» и недельные столбики считаются по `intakes`
  (`lib/intakes.dart`).
- **Пока нет устройства, приём отмечается тапом по карточке «норма на сегодня»** (+25% за тап).
- Страница отчёта (календарь) показывает реальные 30 дней для вошедшего пользователя,
  без входа — демо-данные.

## Что осталось команде
- [ ] **Устройство IONA:** сейчас подключение — заглушка (`lib/onboarding/pages/device_page.dart`).
  Данные с устройства записывать через `addIntake(persona, amount: …)` из `lib/cloud.dart`;
  тап по карточке тогда можно убрать.
- [ ] **Вход через Apple** («continue with icloud») — нужен аккаунт Apple Developer.
- [ ] **Android:** для входа через Google добавить SHA-1 в настройках Firebase-проекта;
  App Check на Android — Play Integrity (в debug — debug-провайдер).
- [ ] **Персональные советы:** передавать ассистентам health info и прогресс из `intakes`.
- [ ] Настройки (язык, звук, напоминания) пока хранятся только локально (`lib/app_settings.dart`).
- [ ] Кнопка «отчёт» на странице отчёта пока показывает только «Отчёт формируется…».
- [ ] `applicationId` Android всё ещё `com.example.iona` — сменить до публикации в Play Store.

## Запуск локально

```bash
flutter pub get
flutter run -d chrome
flutter test
```

На Windows для сборки с плагинами нужен включённый **Developer Mode**
(`start ms-settings:developers`). Если его нет — просто пушьте в `main`, GitHub соберёт сам.

### Firebase
- Правила Firestore: `firebase deploy --only firestore:rules` (нужен `firebase login` с доступом к проекту).
- Переподключить платформы: `flutterfire configure --project=iona-3f7b4`.
- Сменить модель Gemini: `flutter run --dart-define=GEMINI_MODEL=…`.
- Новый домен для сайта добавить в **Authentication → Settings → Authorized domains**
  и в домены ключа Fraud Defense (Google Cloud → Security → Fraud Defense).

## Важные файлы
| Файл | Что внутри |
|---|---|
| `lib/main.dart` | запуск Firebase и App Check, экран чата с ассистентами |
| `lib/ai_client.dart` | характеры ассистентов и запросы к Gemini |
| `lib/cloud.dart` | вход через Google, профиль, чаты и приёмы в Firestore |
| `lib/intakes.dart` | расчёт нормы, серии, месяца и недели |
| `lib/home_page.dart` | главный экран (дашборды трёх ассистентов) |
| `lib/report_page.dart` | отчёт с календарём |
| `firestore.rules` | правила доступа к базе |
| `.github/workflows/deploy.yml` | сборка и публикация сайта |
