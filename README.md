# أوضة وصالة

تطبيق لفرش شقق الإسكان الاجتماعي على أندرويد وiOS، موبايل وتابلت. Flutter للواجهة، وUnity للعرض ثلاثي الأبعاد.

## الإصدارات

| الأداة | الإصدار | السبب |
|---|---|---|
| Flutter | 3.50.4 (Dart 3.14.4) | أحدث stable |
| Unity | **6000.3.31f1** (6.3 LTS) | أحدث LTS بتدعمه إضافة الربط |
| flutter_embed_unity | 2.2.1 | بتدعم Unity 6000.0 و6000.3 فقط |
| Gradle / AGP / Kotlin | 9.5.0 / 9.3.1 / 2.4.20 | الافتراضي في Flutter 3.50 |
| أقل نظام | Android 7.1 (API 25)، iOS 15 | متطلبات Unity 6.3 وFlutter |

**ماترقّيش لـ Unity 6.7 LTS** قبل ما `flutter_embed_unity` تعلن دعمها. الإضافة بتنادي دوال داخلية في Unity، فالإصدار الغلط ممكن يقفل التطبيق وهو شغال.

## نسخة جاهزة من GitHub

كل push على `main` بيشغّل الاختبارات ويبني APK، وبيحطه في صفحة Releases باسم `latest`.

الـ APK بيبقى فيه الـ 3D لما تضيف رخصة Unity المجانية مرة واحدة:

1. نزّل Unity Hub على جهازك وسجّل دخول. مش محتاج تنزّل المحرر نفسه.
2. من Preferences > Licenses > Add اختار الرخصة المجانية (Personal).
3. في GitHub: Settings > Secrets and variables > Actions، ضيف:
   - `UNITY_LICENSE`: محتوى ملف `/Library/Application Support/Unity/Unity_lic.ulf` كله (على ويندوز `C:\ProgramData\Unity\Unity_lic.ulf`)
   - `UNITY_EMAIL`: إيميل حساب Unity
   - `UNITY_PASSWORD`: باسورد حساب Unity (حروف وأرقام بس، الرموز ساعات بتعمل مشاكل)
4. من تبويب Actions شغّل `Android` بزر Run workflow.

## التشغيل

المسقط 2D على أندرويد، من غير Unity:

```bash
cd app && flutter run
```

مع الـ 3D (محتاج Unity متسجل بحسابك ومعاه Android Build Support):

```bash
UNITY=/path/to/Unity tools/export_unity.sh android
```

```bash
cd app && flutter run --dart-define=UNITY=true
```

على ويندوز من غير bash: افتح `unity/` في Unity، غيّر المنصة لأندرويد، شغّل `OdaWSala > Prepare project`، وبعدها `Flutter Embed > Export project to Flutter app` واختار `app/android/unityLibrary`.

### iOS

محتاج Mac وXcode، ولازم تصدّر Unity الأول حتى لو هتجرب الـ 2D بس، لأن إضافة الربط بتعتمد على `UnityFramework`. بعد التصدير اربطه مرة واحدة في Xcode حسب خطوات iOS في [توثيق الإضافة](https://pub.dev/packages/flutter_embed_unity#ios).

## الاختبارات

```bash
cd app && flutter analyze && flutter test
```

`tools/check_unity.sh` بيعمل compile لسكريبتات Unity ويختبر المجسمات من غير رخصة.

## إضافة محتوى

- **شكل شقة:** ملف `apartment-plan/1.0` في `app/assets/plans/` وسطر في `index.json`. مفيش كود.
- **قطعة عفش:** سطر في `app/assets/catalog/catalog.json`. لو الشكل نفسه جديد، تصميماته في `app/lib/src/core/designs.dart`.

التصميم الداخلي في [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).
