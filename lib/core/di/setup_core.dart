import 'package:get/get.dart';

import '../base/base_controller.dart';
import '../network/api_client.dart';
import '../network/lms_websocket_client.dart';
import '../network/services/auth_storage_service.dart';
import '../storage/local_database.dart';
import '../sync/sync_engine.dart';
import '../utils/getx_helper.dart';

void setupCore() {
  Get.getOrPut(() => BaseController());
  Get.getOrPut(() => AuthStorageService());
  Get.getOrPut(() => LocalDatabase.instance);
  Get.getOrPut(() => ApiClient());
  Get.getOrPut(() => LmsWebSocketClient());
  Get.getOrPut(() => SyncEngine());
}
