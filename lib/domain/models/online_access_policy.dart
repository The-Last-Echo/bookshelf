class OnlineAccessPolicy {
  const OnlineAccessPolicy({
    required this.onlineLookupEnabled,
    required this.sourceSettings,
  });

  final bool onlineLookupEnabled;
  final Map<String, bool> sourceSettings;

  bool canUse(String sourceId) =>
      onlineLookupEnabled && (sourceSettings[sourceId] ?? false);
}
