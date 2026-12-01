# الدخول بالإيميل (مرة واحدة)

التطبيق بيبعت كود من ٦ أرقام على الإيميل، والشخص يكتبه في التطبيق.

## ١. خلّي الإيميل يبعت الكود (مش لينك)
في Supabase: **Authentication** ثم **Emails** (أو Email Templates).

افتح **Magic Link** وحط ده مكان المحتوى، واحفظ:

- **Subject**: `كود الدخول لتطبيق ختمة`
- **Body**:
```html
<div dir="rtl" style="font-family: sans-serif; font-size: 18px">
  <p>السلام عليكم،</p>
  <p>كود الدخول لتطبيق ختمة:</p>
  <p style="font-size: 32px; font-weight: bold; letter-spacing: 6px">{{ .Token }}</p>
  <p>لو ما طلبتش الكود ده، تجاهل الرسالة.</p>
</div>
```

اعمل نفس الحاجة في **Confirm signup** (ده اللي بيروح لأول مرة حد يدخل).

## ٢. خلّي الإيميلات توصل لأي حد
إيميل Supabase المجاني بيبعت بس لأعضاء فريق المشروع، وحوالي رسالتين في الساعة. عشان يوصل للعيلة لازم SMTP خاص. أسهل طريقة بحساب Gmail:

1. في حساب جوجل: فعّل **التحقق بخطوتين** (2-Step Verification).
2. افتح https://myaccount.google.com/apppasswords واعمل **App password** باسم `khatma`. هيديك ١٦ حرف: ده سر، ما تبعتهوش لحد.
3. في Supabase: **Authentication** ثم **Emails** ثم **SMTP Settings**، فعّل **Enable Custom SMTP**:
   - **Sender email**: إيميل الـ Gmail بتاعك
   - **Sender name**: `ختمة`
   - **Host**: `smtp.gmail.com`
   - **Port**: `465`
   - **Username**: إيميل الـ Gmail بتاعك
   - **Password**: الـ App password (الـ ١٦ حرف)
4. احفظ. وبعدها في **Authentication** ثم **Rate Limits** ارفع **emails per hour** لـ ٣٠ مثلًا.

## ٣. التجربة
في التطبيق: "ادخل بالإيميل"، اكتب إيميلك، وهيجيلك الكود (بص في Spam لو ما لقيتهوش).

---

# Email sign-in setup (once)

1. Authentication → Email templates: in **Magic Link** and **Confirm signup**, use `{{ .Token }}` (the 6-digit code) instead of the link.
2. The built-in sender only reaches project team members (about 2/hour). Set **Custom SMTP** (e.g. Gmail with an App password: `smtp.gmail.com`, port 465) and raise the email rate limit.
3. The button is on by default (`EMAIL_LOGIN`, `lib/core/backend/backend_config.dart`).
