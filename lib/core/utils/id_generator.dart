class IdGenerator {
  static int _counter = 0;

  static String next(String prefix) {
    _counter++;
    final seq = _counter.toString().padLeft(4, '0');
    final stamp = DateTime.now().microsecondsSinceEpoch % 1000000;
    return '$prefix-$seq-$stamp';
  }
}
