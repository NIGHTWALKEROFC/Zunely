class _State {
  int failures = 0;
  DateTime? until;
}

class SourceHealth {
  static final Map<String, _State> _states = {};

  static bool available(String name) {
    final until = _states[name]?.until;
    if (until == null) return true;
    if (DateTime.now().isAfter(until)) {
      _states[name]!.until = null;
      return true;
    }
    return false;
  }

  static void success(String name) {
    final s = _states[name];
    if (s == null) return;
    s.failures = 0;
    s.until = null;
  }

  static void failure(String name) {
    final s = _states.putIfAbsent(name, _State.new);
    s.failures++;
    if (s.failures >= 5) {
      s.failures = 0;
      s.until = DateTime.now().add(const Duration(seconds: 90));
    }
  }

  static void reset() => _states.clear();
}
