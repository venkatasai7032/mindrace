import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/config/app_config.dart';

void main() {
  test('level thresholds', () {
    expect(AppConfig.levelForXp(0), 1);
    expect(AppConfig.levelForXp(999), 1);
    expect(AppConfig.levelForXp(1000), 2);
    expect(AppConfig.levelForXp(2999), 2);
    expect(AppConfig.levelForXp(3000), 3);
    expect(AppConfig.levelForXp(8000), 4);
    expect(AppConfig.levelForXp(20000), 5);
    expect(AppConfig.levelForXp(999999), 5);
  });

  test('progress within a level', () {
    expect(AppConfig.levelProgress(0), 0);
    expect(AppConfig.levelProgress(500), closeTo(0.5, 0.0001));
    expect(AppConfig.levelProgress(1000), 0);
    expect(AppConfig.levelProgress(20000), 1);
  });

  test('xp to next level', () {
    expect(AppConfig.xpToNextLevel(0), 1000);
    expect(AppConfig.xpToNextLevel(1500), 1500);
    expect(AppConfig.xpToNextLevel(20000), 0);
  });

  test('level names', () {
    expect(AppConfig.levelName(1), 'Rookie');
    expect(AppConfig.levelName(5), 'Legend');
    expect(AppConfig.levelName(99), 'Legend');
  });
}
