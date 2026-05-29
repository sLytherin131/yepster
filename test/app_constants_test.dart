import 'package:flutter_test/flutter_test.dart';
import 'package:yepster/core/constants/app_constants.dart';

void main() {
  test('android application id matches plan', () {
    expect(AppConstants.androidApplicationId, 'com.yepster.app');
  });
}
