import 'package:get/get.dart';

import '../../features/auth/repositories/auth_repository.dart';
import '../../features/auth/repositories/auth_repository_impl.dart';
import '../../features/chat_screen/repositories/chat_repository.dart';
import '../../features/courses/repositories/learning_repository.dart';
import '../utils/getx_helper.dart';

void setupRepository() {
  Get.getOrPut<AuthRepository>(() => AuthRepositoryImpl(apiClient: Get.find()));
  Get.getOrPut<LearningRepository>(() => LearningRepository());
  Get.getOrPut<ChatRepository>(() => ChatRepository());
}
