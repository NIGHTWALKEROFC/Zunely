import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/config.dart';
import 'account.dart';
import 'user_service.dart';

class ReferralService {
  static const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static const _prefix = 'zunely-ref:';

  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static String link(String code) => '${Config.websiteHome}?ref=$code';

  static bool valid(String code) => RegExp(r'^[A-Z2-9]{8}$').hasMatch(code);

  static Future<String> ensureCode() async {
    final snap = await UserService.doc.get();
    final existing = '${snap.data()?['refCode'] ?? ''}';
    if (valid(existing)) return existing;
    final rnd = Random.secure();
    for (var attempt = 0; attempt < 5; attempt++) {
      final code = String.fromCharCodes([for (var i = 0; i < 8; i++) _alphabet.codeUnitAt(rnd.nextInt(_alphabet.length))]);
      if ((await _db.doc('referrals/$code').get()).exists) continue;
      final batch = _db.batch();
      batch.update(UserService.doc, {'refCode': code});
      batch.set(_db.doc('referrals/$code'), {'owner': UserService.user.uid, 'count': 0});
      await batch.commit();
      return code;
    }
    throw Exception('code');
  }

  static Future<int> joined(String code) async {
    final d = await _db.doc('referrals/$code').get();
    return ((d.data()?['count'] ?? 0) as num).toInt();
  }

  static Future<bool> redeem(String raw) async {
    final code = raw.trim().toUpperCase();
    if (!valid(code)) return false;
    final me = await UserService.doc.get();
    final data = me.data() ?? {};
    if (data['referredBy'] != null || data['refCode'] == code) return false;
    final target = await _db.doc('referrals/$code').get();
    if (!target.exists || target.data()?['owner'] == UserService.user.uid) return false;
    final batch = _db.batch();
    batch.update(UserService.doc, {'referredBy': code});
    batch.update(_db.doc('referrals/$code'), {'count': FieldValue.increment(1)});
    try {
      await batch.commit();
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> autoRedeem() async {
    final p = await SharedPreferences.getInstance();
    final slot = Account.key('refChecked');
    if (p.getBool(slot) == true) return;
    await p.setBool(slot, true);
    try {
      final clip = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim() ?? '';
      if (!clip.startsWith(_prefix)) return;
      if (await redeem(clip.substring(_prefix.length))) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    } catch (_) {}
  }
}
