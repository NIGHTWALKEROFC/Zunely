import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'account.dart';

class VersionStats {
  static String _key(String version, String build) => '${version.replaceAll('.', '_')}_$build';

  static Future<void> report() async {
    try {
      final info = await PackageInfo.fromPlatform();
      final now = _key(info.version, info.buildNumber);
      final p = await SharedPreferences.getInstance();
      final slot = Account.key('reportedVersion');
      final last = p.getString(slot);
      if (last == now) return;
      await FirebaseFirestore.instance.doc('stats/versions').set({
        'counts': {
          now: FieldValue.increment(1),
          if (last != null) last: FieldValue.increment(-1),
        },
      }, SetOptions(merge: true));
      await p.setString(slot, now);
    } catch (_) {}
  }
}
