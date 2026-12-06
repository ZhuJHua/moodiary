enum AccentMode {
  neutral,
  system,
  custom;

  static AccentMode fromIndex(int index) =>
      index >= 0 && index < values.length ? values[index] : neutral;
}
