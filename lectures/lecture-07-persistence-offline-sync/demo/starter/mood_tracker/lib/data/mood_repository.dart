import '../models/local_entry.dart';

/// Where mood entries are stored and how they are created and changed.
///
/// The rest of the app talks to this interface, never to a particular
/// storage. Since Lecture 7 the entries live in a database on this device,
/// so the app works offline and keeps them across restarts. Every method
/// still returns a Future: the database answers later, like a server.
abstract class MoodRepository {
  /// The entries the app may show, newest first.
  ///
  /// With [signedInUserId], the entries of that account and the entries that
  /// belong to no account. Signed out (`null`), every entry on this device:
  /// a teaching simplification of Lecture 7 (one account per device), which
  /// Lecture 10 replaces.
  Future<List<LocalEntry>> getAll({required int? signedInUserId});

  /// Records a new entry on this device, with a new UUID and the current
  /// time, for the account [ownerUserId] (`null` when nobody is signed in).
  Future<LocalEntry> add({
    required int score,
    String? note,
    required int? ownerUserId,
  });

  /// Saves a new [score] and [note] for the entry [id]. Its ID, creation
  /// time and owner stay the same.
  Future<LocalEntry> update(String id, {required int score, String? note});
}
