import 'dart:async';

class HostRateLimiter {
  HostRateLimiter({
    DateTime Function()? clock,
    Future<void> Function(Duration)? delay,
    this.minimumInterval = const Duration(milliseconds: 1100),
  }) : _clock = clock ?? DateTime.now,
       _delay = delay ?? Future<void>.delayed;

  final DateTime Function() _clock;
  final Future<void> Function(Duration) _delay;
  final Duration minimumInterval;
  final Map<String, DateTime> _lastRequest = {};
  final Map<String, Future<void>> _queues = {};

  Future<void> waitFor(String host) async {
    final previousQueue = _queues[host] ?? Future<void>.value();
    final turn = Completer<void>();
    _queues[host] = turn.future;
    await previousQueue;
    try {
      final previous = _lastRequest[host];
      if (previous != null) {
        final remaining = minimumInterval - _clock().difference(previous);
        if (remaining > Duration.zero) await _delay(remaining);
      }
      _lastRequest[host] = _clock();
    } finally {
      turn.complete();
    }
  }
}
