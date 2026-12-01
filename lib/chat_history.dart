class ChatHistory<T> {
  ChatHistory(Map<String, List<T>> initial) : _data = Map.of(initial);

  final Map<String, List<T>> _data;

  List<T> of(String key) => _data.putIfAbsent(key, () => <T>[]);

  void add(String key, T message) => of(key).add(message);

  void clear(String key) => of(key).clear();
}
