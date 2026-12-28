import '../storage/local_database.dart';
import 'package:flutx_core/core/debug_print.dart';

class HiveInitialization {
  static Future<void> initHive() async {
    try {
      DPrint.info('Initializing LocalDatabase (Hive)...');
      await LocalDatabase.instance.init();
      DPrint.info('LocalDatabase initialized');
    } catch (e) {
      DPrint.error('LocalDatabase initialization failed: $e');
      rethrow;
    }
  }
}
