import 'package:flutter_test/flutter_test.dart';
import 'package:md3music/services/netease/netease_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('登录凭据只认 MUSIC_U，匿名 MUSIC_A 不作为登录', () async {
    SharedPreferences.setMockInitialValues({});
    final auth = NeteaseAuth.instance;
    await auth.logout();

    expect(await auth.saveCookie('MUSIC_A=visitor-token'), isFalse);
    expect(auth.isLoggedIn, isFalse);

    expect(
      await auth.saveCookie(
        'MUSIC_U=member-token; __csrf=csrf-token',
        nickname: '网易云用户',
        userId: '10086',
      ),
      isTrue,
    );
    expect(auth.isLoggedIn, isTrue);
    expect(auth.nickname, '网易云用户');
    expect(auth.userId, '10086');

    await auth.logout();
    expect(auth.isLoggedIn, isFalse);
    expect(auth.nickname, isNull);
    expect(auth.userId, isNull);
  });
}
