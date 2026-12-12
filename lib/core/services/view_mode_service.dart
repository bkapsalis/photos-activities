import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How a category or location tab lays out its photos.
enum PhotoViewMode {
  /// The staggered grid, each tile as tall as its photo's shape needs.
  masonry,

  /// A thumbnail strip with the selected photo shown large beneath it.
  carousel;

  PhotoViewMode get toggled =>
      this == PhotoViewMode.masonry ? PhotoViewMode.carousel : PhotoViewMode.masonry;

  static PhotoViewMode? parse(Object? name) =>
      PhotoViewMode.values.asNameMap()[name];
}

/// Remembers the reader's chosen [PhotoViewMode]: on the device (localStorage
/// on web), so the app opens in it at once, and with their account, so it
/// follows them to their other devices and browsers.
///
/// Failing to read or write it must never get in the way of showing photos,
/// so every step swallows its own errors and falls back to the grid.
class ViewModeService {
  static const prefsKey = 'photo_view_mode';

  final AccountViewModeStore _account;

  /// Set by [save]: what the reader picks now beats anything still loading.
  bool _chosen = false;

  ViewModeService({AccountViewModeStore account = const AccountViewModeStore()})
    : _account = account;

  /// The choice to show: first this device's, at once, then the account's
  /// if it differs, a choice made on another device. A choice made on this
  /// device before the account kept one is given to the account.
  Stream<PhotoViewMode> load() async* {
    final local = await _readLocal();
    yield local ?? PhotoViewMode.masonry;

    final PhotoViewMode? remembered;
    try {
      remembered = await _account.read();
    } catch (e) {
      // Unknown, so not "none": giving it this device's could overwrite a
      // newer choice from another.
      debugPrint('[view mode] could not read the account preference: $e');
      return;
    }
    if (_chosen) return;
    if (remembered != null) {
      if (remembered == local) return;
      await _writeLocal(remembered);
      yield remembered;
    } else if (local != null) {
      await _writeAccount(local);
    }
  }

  Future<void> save(PhotoViewMode mode) async {
    _chosen = true;
    await _writeLocal(mode);
    await _writeAccount(mode);
  }

  Future<PhotoViewMode?> _readLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return PhotoViewMode.parse(prefs.getString(prefsKey));
    } catch (e) {
      debugPrint('[view mode] could not read preference: $e');
      return null;
    }
  }

  Future<void> _writeLocal(PhotoViewMode mode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, mode.name);
    } catch (e) {
      debugPrint('[view mode] could not save preference: $e');
    }
  }

  Future<void> _writeAccount(PhotoViewMode mode) async {
    try {
      await _account.write(mode);
    } catch (e) {
      debugPrint('[view mode] could not save the account preference: $e');
    }
  }
}

/// The account's copy of the choice: a field of users/{uid}, which only its
/// owner may read or write and which deleting the account removes.
class AccountViewModeStore {
  static const field = 'photoViewMode';

  const AccountViewModeStore();

  /// Null for a guest, whose account lives on one device and so has
  /// nowhere to follow them to, and when signed out.
  DocumentReference<Map<String, dynamic>>? get _doc {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) return null;
    return FirebaseFirestore.instance.collection('users').doc(user.uid);
  }

  /// Null when there is no account copy yet.
  Future<PhotoViewMode?> read() async {
    final snapshot = await _doc?.get();
    return PhotoViewMode.parse(snapshot?.data()?[field]);
  }

  Future<void> write(PhotoViewMode mode) async {
    await _doc?.set({field: mode.name}, SetOptions(merge: true));
  }
}
