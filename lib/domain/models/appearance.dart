enum Appearance {
  system('system'),
  light('light'),
  dark('dark');

  const Appearance(this.storageValue);

  final String storageValue;

  static Appearance fromStorageValue(String? value) => switch (value) {
    'light' => Appearance.light,
    'dark' => Appearance.dark,
    _ => Appearance.system,
  };
}
