import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'account.dart';
import 'cloud_backup.dart';

class Followed {
  final String id;
  final String name;
  final String picture;
  const Followed(this.id, this.name, this.picture);

  Map<String, String> toMap() => {'i': id, 'n': name, 'p': picture};

  factory Followed.fromMap(Map m) => Followed('${m['i']}', '${m['n']}', '${m['p'] ?? ''}');
}

class FollowService extends ChangeNotifier {
  FollowService._();
  static final i = FollowService._();

  List<Followed> items = [];

  String get _key => Account.key('follows');

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    items = [];
    if (raw != null) {
      try {
        items = [for (final m in jsonDecode(raw) as List) Followed.fromMap(m as Map)];
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode([for (final f in items) f.toMap()]));
    CloudBackup.markDirty();
  }

  bool isFollowing(String id) => items.any((f) => f.id == id);

  Future<void> toggle(String id, String name, String picture) async {
    if (id.isEmpty) return;
    if (isFollowing(id)) {
      items.removeWhere((f) => f.id == id);
    } else {
      items.insert(0, Followed(id, name, picture));
      if (items.length > 60) items = items.take(60).toList();
    }
    notifyListeners();
    await _save();
  }

  List<Map<String, String>> export() => [for (final f in items) f.toMap()];

  Future<void> restoreFrom(List list) async {
    items = [for (final m in list) Followed.fromMap(m as Map)];
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode([for (final f in items) f.toMap()]));
    notifyListeners();
  }
}
