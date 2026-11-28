# Soundify

Soundify پروژهٔ میان‌ترم درس برنامه‌نویسی موبایل است. اپلیکیشن با Flutter برای اندروید ساخته شده و کاتالوگ، حساب کاربری، پلی‌لیست‌ها و استریم را از سرور درس دریافت می‌کند.

## اجرا

- Flutter 3.47.9 و Dart 3.13.7، پلتفرم‌های Android SDK 35 و 36، Android Build Tools 36.0.0، NDK 28.2.13676358، CMake 3.22.1، JDK سازگار با Gradle و یک گوشی یا شبیه‌ساز اندروید ۷ به بالا لازم است.
- برای بررسی اولیه، وضعیت ابزارها را با `flutter doctor -v` ببینید. برای استفاده از بیومتریک، در تنظیمات گوشی دست‌کم یک اثر انگشت یا چهره ثبت کنید.
- برای ساخت حساب آزمایشی به ایمیل در دسترس نیاز دارید. سرویس درس ایمیل تأیید و بازیابی رمز را به همان نشانی می‌فرستد.

```powershell
flutter pub get
flutter devices
flutter run
```

آدرس API `https://soundify.easyfound.ir/api/v1/` است. [مستندات سرور](https://soundify.easyfound.ir/docs) · [قرارداد OpenAPI](https://soundify.easyfound.ir/schema)

## قابلیت‌ها

- معرفی یک‌باره در اولین اجرا، ثبت‌نام، تأیید ایمیل با OTP، ورود با رمز و بازیابی رمز
- تمدید خودکار نشست، ذخیرهٔ امن توکن و بازکردن نشست با بیومتریک در صورت فعال‌سازی از بخش حساب
- کاتالوگ، منتخب‌ها، مرور براساس خواننده، جست‌وجوی آنلاین، علاقه‌مندی‌ها و مدیریت پلی‌لیست
- صف استریم، جابه‌جایی در قطعه، مینی‌پلیر، پلیر تمام‌صفحه و اکولایزر در دستگاه سازگار
- پخش در پس‌زمینه و کنترل از اعلان رسانه و صفحهٔ قفل اندروید
- نمایش وضعیت شبیه‌ساز و نشانه‌های معمول Root در تنظیمات امنیتی

### روند OTP در API درس

ثبت‌نام ایمیل حاوی کد شش‌رقمی را ارسال می‌کند. `POST /auth/otp/verify` حساب را تأیید می‌کند و طبق قرارداد سرور وضعیت `verified` را برمی‌گرداند. صدور `access` و `refresh` در `POST /auth/login` با ایمیل و رمز انجام می‌شود. در اپ، کاربر بعد از تأیید به فرم ورود با ایمیل ازپیش‌واردشده برمی‌گردد. بازیابی رمز مسیر و کد جداگانه دارد. [قرارداد OpenAPI](https://soundify.easyfound.ir/schema)

### کتابخانه‌ها

| کتابخانه | کاربرد |
| --- | --- |
| `dio` | درخواست‌های HTTPS، زمان انتظار، خطاهای شبکه و تمدید نشست |
| `flutter_secure_storage` | نگهداری جفت توکن در فضای رمزنگاری‌شدهٔ اندروید |
| `local_auth` | تأیید بیومتریک با رابط سیستمی |
| `shared_preferences` | وضعیت معرفی و فعال‌بودن بیومتریک |
| `provider` | تزریق وابستگی و به‌روزرسانی رابط |
| `just_audio` | استریم، صف، seek و اکولایزر اندروید |
| `just_audio_background` و `audio_session` | اعلان، دکمه‌های رسانه و مدیریت نشست صوتی |
| `flutter_localizations` | مؤلفه‌های محلی‌شده و چیدمان فارسی |

فونت [Vazirmatn](https://github.com/rastikerdar/vazirmatn) با [مجوز OFL](assets/fonts/OFL.txt) در پروژه قرار دارد.

## آزمون و APK

```powershell
flutter analyze
flutter test
flutter build apk --release --target-platform=android-arm64
```

برای ساخت APK امضاشده، مسیر keystore و مقادیر `storePassword`، `keyAlias` و `keyPassword` را در فایل محلی `android/key.properties` تنظیم کنید. کلید و فایل تنظیمات امضا خارج از Git نگهداری می‌شوند. خروجی در `build/app/outputs/flutter-apk/app-release.apk` قرار می‌گیرد. [راهنمای امضای اندروید در Flutter](https://docs.flutter.dev/deployment/android)
