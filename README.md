# Telegram V2Ray & Sing-box Config Forwarder

پروژه استخراج خودکار کانفیگ‌های **V2Ray** و **Sing-box** از کانال‌های مبدا (با اجازه صاحبان کانال) و ارسال بدون تکرار به کانال‌های مقصد، اجراشده روی **GitHub Actions** همراه با **اپلیکیشن مدیریتی Flutter** (برای **اندروید** و **ویندوز**).

---

## ساختار پروژه

- `.github/workflows/forwarder.yml`: اجرای خودکار ساعتی و دستی (`workflow_dispatch`) + ذخیره خودکار حافظه و آمار در مخزن
- `config/sources.json`: لیست کانال‌های مبدا
- `config/destinations.json`: لیست کانال‌های مقصد، متن پایانی اختصاصی هر مقصد، فیلتر پروتکل و مبدا
- `config/settings.json`: تنظیمات کلی و بازه زمانی اجرا (`interval_hours` مثلاً ۳ ساعت)
- `data/state.json`: حافظه JSON برای نگهداری آخرین `message_id` هر کانال مبدا و هش (`SHA-256`) کانفیگ‌های ارسالی جهت جلوگیری از تکرار
- `data/stats.json`: آمار کل، نتیجه آخرین اجرا، تاریخچه اجراها و آخرین کانفیگ‌های ارسال‌شده
- `backend/`: اسکریپت پایتون (Telethon) + تست‌های واحد (`pytest`) + ابزار ساخت `Session String`
- `app/`: اپلیکیشن فلاتر (Android & Windows) برای مدیریت کامل تنظیمات و مشاهده داشبورد از طریق GitHub API

---

## راه‌اندازی گام‌به‌گام

### ۱. ساخت Session String تلگرام (روی سیستم خودتان)

```bash
pip install -r backend/requirements.txt
python backend/generate_session.py
```

مقادیر `API_ID` و `API_HASH` را از [my.telegram.org](https://my.telegram.org) بگیرید و کد تایید تلگرام را وارد کنید تا `TELEGRAM_SESSION_STRING` تولید شود.

> **هشدار امنیتی:** هرگز `API_ID`، `API_HASH` و `SESSION_STRING` را در فایل‌های مخزن پابلیک قرار ندهید!

### ۲. تنظیم GitHub Secrets در مخزن

در مخزن گیت‌هاب خود به مسیر زیر بروید:
`Settings → Secrets and variables → Actions → New repository secret`

سه Secret زیر را بسازید:
- `TELEGRAM_API_ID`
- `TELEGRAM_API_HASH`
- `TELEGRAM_SESSION_STRING`

همچنین مطمئن شوید در `Settings → Actions → General → Workflow permissions` گزینه **Read and write permissions** فعال است (در فایل workflow نیز تنظیم شده است).

### ۳. ساخت توکن GitHub برای اپلیکیشن فلاتر (PAT)

در گیت‌هاب به مسیر `Settings → Developer settings → Personal access tokens → Fine-grained tokens` بروید و یک توکن فقط برای همین مخزن با دسترسی‌های زیر بسازید:
- **Contents**: `Read and write` (برای تغییر `sources.json`, `destinations.json`, `settings.json`)
- **Actions**: `Read and write` (برای دکمه «اجرای دستی الان» و مشاهده وضعیت اجراها)

### ۴. اجرا یا بیلد اپلیکیشن فلاتر

```bash
cd app
flutter pub get
# برای اجرا روی ویندوز:
flutter run -d windows
# برای ساخت خروجی اندروید (APK):
flutter build apk --release
# برای ساخت خروجی ویندوز:
flutter build windows --release
```

پس از باز کردن اپلیکیشن، وارد تب **اتصال گیت‌هاب** شوید و نام کاربری، نام مخزن، شاخه (`main`) و توکن PAT را ذخیره کنید.

---

## اجرای تست‌ها

```bash
pytest tests/ -v
cd app && flutter test
```
