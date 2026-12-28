import 'package:get/get.dart';

import '../../features/auth/controller/auth_controller.dart';
import '../../features/chat_screen/controller/chat_controller.dart';
import '../../features/courses/controller/learning_controller.dart';
import '../utils/getx_helper.dart';

void setupControllers() {
  Get.getOrPut(() => AuthController());
  Get.getOrPut(() => LearningController());
  Get.getOrPut(() => ChatController());
}
