import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:assessment_borno/core/network/api_client.dart';
import 'package:assessment_borno/core/network/network_result.dart';
import 'package:assessment_borno/core/network/services/auth_storage_service.dart';
import 'package:assessment_borno/core/storage/local_database.dart';
import 'package:assessment_borno/features/auth/controller/auth_controller.dart';
import 'package:assessment_borno/features/auth/models/auth_models.dart';
import 'package:assessment_borno/features/auth/models/request/login_request_model.dart';
import 'package:assessment_borno/features/auth/models/request/register_request_model.dart';
import 'package:assessment_borno/features/auth/repositories/auth_repository.dart';
import 'package:assessment_borno/features/auth/screens/login_screen.dart';

class _FakeAuthRepo implements AuthRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  NetworkResult<AuthResultModel> login(LoginRequestModel request) async {
    throw UnimplementedError();
  }

  @override
  NetworkResult<AuthResultModel> register(RegisterRequestModel request) async {
    throw UnimplementedError();
  }
}

void main() {
  setUp(() {
    Get.testMode = true;
    Get.reset();
    Get.put<AuthRepository>(_FakeAuthRepo());
    Get.put<AuthController>(
      AuthController(
        authRepo: Get.find<AuthRepository>(),
        authStorage: AuthStorageService(),
        db: LocalDatabase.instance,
        apiClient: ApiClient(),
      ),
    );
  });

  tearDown(() {
    Get.reset();
  });

  testWidgets('LoginScreen validates empty fields and fills demo student',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const GetMaterialApp(home: LoginScreen()),
    );

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Use Demo'), findsOneWidget);

    await tester.tap(find.text('Sign In'));
    await tester.pump();
    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);

    await tester.tap(find.text('Use Demo'));
    await tester.pump();
    expect(find.text('student@lms.test'), findsWidgets);
    expect(find.text('password123'), findsOneWidget);
  });
}
