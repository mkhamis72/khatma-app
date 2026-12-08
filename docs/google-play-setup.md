# نشر «ختمة» على Google Play (خطوة بخطوة)

الترتيب مهم. أول خطوتين بيفتحوا الطريق لكل اللي بعدهم.

---

## ١. مفتاح الرفع (Upload key)، مرة واحدة على الكمبيوتر

ده الملف اللي بيثبت إن التحديثات جاية منك. جوجل بتمسك مفتاح التوقيع الحقيقي (Play App Signing)، فلو مفتاح الرفع ضاع ممكن تطلب من جوجل تغييره. برضه احفظه كويس.

**أ) نزّل Java (لو مش عندك):**
https://adoptium.net/temurin/releases/?version=21 ، اختار Windows و .msi، ونزّله وثبّته. وأثناء التثبيت فعّل **Set JAVA_HOME** و **Add to PATH**.

**ب) اعمل المفتاح:** افتح **PowerShell** (من قائمة Start)، واكتب:
```powershell
cd $HOME\Documents
keytool -genkeypair -v -keystore khatma-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload -dname "CN=Khatma, O=Khatma, L=Alexandria, C=EG"
```
- هيطلب **كلمة سر**. اختار واحدة قوية واكتبها مرتين، واحفظها عندك.
- البلد لازم تكون حرفين بس (`C=EG`). لو اتكتبت `Egypt` الموبايل بيرفض يثبّت التطبيق ويقول "App not installed".
- لو سألك على كلمة سر للـ key، اضغط Enter عشان تبقى نفس كلمة السر.

الملف `khatma-upload.jks` هيكون في Documents. **خد منه نسخة** على Google Drive أو فلاشة. **ما تبعتهوش لحد، ولا ليا.**

**ج) حطه في GitHub:**
1. في نفس PowerShell اكتب السطر ده، وهو بينسخ الملف كنص على الحافظة:
   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\Documents\khatma-upload.jks")) | Set-Clipboard
   ```
2. افتح https://github.com/mkhamis72/khatma-app/settings/secrets/actions واضغط **New repository secret** ٤ مرات:

| Name | Secret |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | الصق (Ctrl+V) اللي اتنسخ |
| `ANDROID_KEYSTORE_PASSWORD` | كلمة السر |
| `ANDROID_KEY_ALIAS` | `upload` |
| `ANDROID_KEY_PASSWORD` | نفس كلمة السر |

بعد كده كل دمج في main هيطلّع ملفين في صفحة النسخ: **khatma-N.apk** للتجربة، و **khatma-N.aab** للرفع على Google Play.

> ⚠️ **مرة واحدة بس:** أول APK بالمفتاح الجديد مش هيتثبت فوق القديم. لازم تمسح التطبيق القديم الأول.
> قبل ما تمسحه، اربط حسابك بجوجل أو بالإيميل لو كنت داخل باسمك بس، وإلا الختمات اللي على حساب الضيف هتضيع. وقول الكلام ده لأي حد بيجرب معاك.

**د) بصمة المفتاح لجوجل:** عشان الدخول بجوجل يشتغل مع المفتاح الجديد. في PowerShell:
```powershell
keytool -list -v -keystore $HOME\Documents\khatma-upload.jks -alias upload
```
انسخ السطر اللي جنب **SHA1:**. وبعدين في https://console.cloud.google.com/auth/clients اضغط **Create client** ← **Android** ← Package name `com.khatmaapp.khatma` ← والصق الـ SHA-1 ← **Create**.

---

## ٢. حساب مطوّر Google Play (٢٥ دولار مرة واحدة)

1. https://play.google.com/console/signup ← اختار **Yourself** (حساب شخصي).
2. ادفع الـ ٢٥ دولار وكمّل **التحقق من الهوية**: بطاقة أو باسبور، وممكن ياخد من يوم لكام يوم.
3. هيطلب منك تثبّت تطبيق **Google Play Console** على موبايلك عشان يتأكد إن عندك جهاز أندرويد.
4. الإيميل اللي هتكتبه كـ **Developer email** هيظهر للناس في صفحة التطبيق.

---

## ٣. إنشاء التطبيق في Play Console

**Create app**:
- App name: `ختمة`
- Default language: **Arabic – ar**
- App or game: **App**، و Free or paid: **Free**
- وافق على الإقرارات، واضغط **Create app**.

> اسم الحزمة `com.khatmaapp.khatma` بيتثبت نهائيًا مع أول ملف يترفع، ومينفعش يتغير بعد كده.

---

## ٤. «Set up your app» (من الـ Dashboard)

| البند | الإجابة |
|---|---|
| **Privacy policy** | `https://mkhamis72.github.io/khatma-app/privacy.html` |
| **App access** | All functionality is available without special access (الدخول بالاسم بس كفاية للمراجع) |
| **Ads** | No, my app does not contain ads |
| **Content rating** | الفئة: **All other app types**. جاوب **No** على كل الأسئلة (مفيش عنف ولا محتوى للكبار ولا مشاركة موقع). |
| **Target audience** | **13+** بس (عشان سياسات الأطفال ما تنطبقش) |
| **News app** | No |
| **Data safety** | شوف الجدول اللي تحت |
| **Government app / Financial / Health** | No |

**Data safety:**
- Does your app collect or share user data? **Yes**
- Is all data encrypted in transit? **Yes**
- Do you provide a way to request deletion? **Yes**
- البيانات اللي بتتجمع (Collected، مش Shared، وكلها **App functionality** و **Account management**):
  - **Personal info ← Name**، و **Email address**
  - **Personal info ← User IDs**
  - **App activity ← Other user-generated content** (الختمات والإهداء والدعاء)، و **App interactions** (القراءة)
  - **Device or other IDs** (رمز الإشعارات)
- **Delete account URL:** `https://mkhamis72.github.io/khatma-app/delete-account.html`

---

## ٥. صفحة المتجر (Main store listing)

- **App name:** `ختمة`
- **Short description** (٨٠ حرف بالكتير):
  `نظّم ختمة القرآن مع عيلتك وأصحابك: قسّم الأجزاء وتابع القراءة لحد الختم`
- **Full description:** النص اللي تحت.
- **App icon:** `docs/store/icon-512.png`
- **Feature graphic:** `docs/store/feature-graphic.png` (١٠٢٤×٥٠٠)
- **Phone screenshots:** من ٢ لـ ٨ صور من موبايلك (الشاشة الرئيسية، الختمة، المصحف، الملخص، الختمة الشخصية). مسموح الصورة العادية من الموبايل.
- **Category:** Books & Reference، و Tags: Quran / Religion.

**Full description:**
```
«ختمة» تطبيق مجاني بيساعدك تختم القرآن الكريم لوحدك أو مع عيلتك وأصحابك.

• ختمة جماعية: اعمل ختمة وقسّمها بالجزء أو الحزب أو نص الحزب أو الربع، وكل واحد يحجز النصيب اللي يقدر عليه.
• إهداء الختمة: على روح متوفى، أو بنية الشفاء، أو نية خاصة، مع دعاء تقدر تعدّله.
• دعوة بالواتساب: ابعت لينك أو كود، واللي معاه آيفون أو كمبيوتر يدخل من المتصفح.
• المصحف جوه التطبيق برواية حفص وبصفحات مصحف المدينة، والقراءة بتتسجّل لوحدها وإنت بتقلّب.
• ملخص الختمة: مين حجز إيه، ومين خلّص، وإيه اللي لسه متاح.
• المشرف يقدر يضيف أفراد العيلة اللي معندهمش التطبيق، ويحجز ويسجّل لهم.
• تنبيه قبل آخر ميعاد، وتأجيل أو فتح الأنصبة المتأخرة.
• ختمات بتتكرر كل أسبوع أو شهر.
• ختمة شخصية بورد يومي من ٧ أيام لحد ٢٤٠ يوم، وتذكير يومي.
• دعاء ختم القرآن ورسالة مشاركة لما الختمة تتم.
• خط كبير ووضع ليلي، وتصميم سهل لكل الأعمار.

مجاني بالكامل ومن غير إعلانات.
خط المصحف من مجمع الملك فهد لطباعة المصحف الشريف.
```

---

## ٦. التجربة المغلقة (شرط للحسابات الشخصية الجديدة)

1. **Test and release ← Testing ← Closed testing ← Create track** (أو استخدم Alpha).
2. **Testers:** اعمل قائمة إيميلات (Gmail) فيها **١٢ واحد على الأقل**. الأحسن ١٥ احتياطي.
3. **Create new release** ← لما يسأل عن **Play App Signing** اختار **Use Google-generated key** ← ارفع ملف **khatma-N.aab** من صفحة النسخ.
4. **Release notes:** `أول نسخة تجريبية`، وبعدين **Review release ← Start rollout**.
5. بعد مراجعة جوجل (ساعات لكام يوم)، ابعت **لينك الانضمام** (Join on the web) للمختبِرين. كل واحد يضغط **Become a tester**، وبعدين ينزّل التطبيق من Play.
6. لازم **١٢ مختبِر على الأقل يفضلوا مشتركين ١٤ يوم ورا بعض**. خليهم يفتحوا التطبيق ويستخدموه فعلًا.

**بعد أول رفع:** في **Test and release ← Setup ← App signing** هتلاقي **App signing key certificate ← SHA-1**. ضيفه كـ Android client تاني في Google Cloud (نفس خطوة ١-د)، عشان الدخول بجوجل يشتغل في النسخة اللي نازلة من Play.

---

## ٧. النشر للكل

بعد الـ ١٤ يوم: **Dashboard ← Apply for production**، وجاوب على أسئلة التجربة: عدد المختبِرين، والتعليقات اللي جت، واللي اتعدّل. بعد الموافقة: **Production ← Create new release** وارفع آخر aab.

---

### حذف الحساب (مطلوب من Google Play)
موجود في **الإعدادات ← احذف حسابي**، وصفحة الويب: `https://mkhamis72.github.io/khatma-app/delete-account.html`.

---

## English summary
1. Upload key: `keytool -genkeypair … -alias upload` on the PC; add 4 repo secrets (ANDROID_KEYSTORE_BASE64/PASSWORD, ANDROID_KEY_ALIAS=upload, ANDROID_KEY_PASSWORD). CI then signs with it and attaches `khatma-N.aab` to the `latest` release on main. First APK with the new key needs the old app uninstalled (guests must link Google/email first). Add the upload key SHA-1 as an Android OAuth client.
2. Play developer account (personal, $25, ID check).
3. Create app (Arabic default, free). Package `com.khatmaapp.khatma` becomes permanent.
4. App content: privacy URL, no ads, 13+, data safety (name, email, user IDs, user content, app interactions, device IDs; encrypted; deletion available).
5. Store listing: texts above, `docs/store/icon-512.png`, `docs/store/feature-graphic.png`, 2–8 phone screenshots.
6. Closed test with ≥12 testers for 14 consecutive days; enable Play App Signing; add Play's app-signing SHA-1 as another Android OAuth client.
7. Apply for production.
Account deletion: Settings → Delete my account; web page `delete-account.html` (use it as the Data safety deletion URL).
