/// Where an entry stands between this device and the server.
///
/// This is transport state, not content: it is stored apart from the entry
/// (in the `entry_sync` table) and never sent to the server. The same values
/// describe a queued operation (in the `outbox` table): `pending`, `syncing`,
/// `failed` or `conflict`.
enum SyncStatus {
  /// Saved on this device and not queued. An entry recorded while nobody was
  /// signed in has no owner and stays like this: it is never sent.
  localOnly,

  /// A change is queued and waits for the next sync.
  pending,

  /// A change of this entry is being sent right now.
  syncing,

  /// The server has acknowledged the newest local version.
  synced,

  /// The last attempt failed: no answer in time, no connection, a server
  /// error (5xx), or a refusal such as 422. The change stays queued with the
  /// same operation ID.
  failed,

  /// The server holds a newer version (409). The local change is kept and
  /// waits until the user has reviewed both versions.
  conflict,
}
