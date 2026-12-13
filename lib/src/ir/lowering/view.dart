/// Which way a value goes.
library;

/// Which way a value goes: what the API sends (`read`) or what is sent to
/// it (`write`, which leaves out `readOnly` properties and keeps
/// `writeOnly` ones).
enum View {
  /// What the API sends: responses.
  read,

  /// What is sent to the API: requests.
  write,
}
