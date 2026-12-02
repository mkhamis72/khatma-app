# الدخول بالإيميل (مرة واحدة)

التطبيق بيبعت كود من ٦ أرقام على الإيميل، والشخص يكتبه في التطبيق.
اللينكات تحت بتفتح الصفحة المطلوبة في مشروعنا على طول، فمش محتاج تدوّر في القوائم.
اعمل الـ SMTP الأول: Supabase ممكن يقفل تعديل القوالب لحد ما يتربط.

## ١. باسورد Gmail للتطبيق
1. https://myaccount.google.com/signinoptions/two-step-verification : اتأكد إن **التحقق بخطوتين** شغال.
2. https://myaccount.google.com/apppasswords : اكتب `khatma` واضغط **Create**.
3. انسخ الـ ١٦ حرف. ده سر: ما تبعتهوش لحد ولا تحطه في GitHub.

## ٢. Gmail كمُرسل (Custom SMTP)
https://supabase.com/dashboard/project/mmxexrkxogiklmjqqqqk/auth/smtp

- **Enable Custom SMTP**: شغّال
- **Sender email**: إيميل الـ Gmail
- **Sender name**: `ختمة`
- **Host**: `smtp.gmail.com`
- **Port**: `587`
- **Username**: إيميل الـ Gmail
- **Password**: الـ ١٦ حرف من غير مسافات
- **Minimum interval** (لو موجودة): سيبها زي ما هي

اضغط **Save**.

## ٣. الإيميل يبعت كود بدل لينك
https://supabase.com/dashboard/project/mmxexrkxogiklmjqqqqk/auth/templates

افتح **Magic Link**:
- **Subject**: `كود الدخول لتطبيق ختمة`
- **Body**:
```html
<div dir="rtl" style="font-size:18px">
<p>كود الدخول لتطبيق ختمة:</p>
<p style="font-size:32px;font-weight:bold">{{ .Token }}</p>
<p>لو ما طلبتش الكود ده، تجاهل الرسالة.</p>
</div>
```
اضغط **Save**، واعمل نفس الحاجة في **Confirm signup**.

## ٤. عدد الإيميلات في الساعة
https://supabase.com/dashboard/project/mmxexrkxogiklmjqqqqk/auth/rate-limits

خلّي حد الإيميلات (Emails sent) **30** في الساعة، واضغط **Save**.

## ٥. التجربة
في التطبيق: اخرج من حسابك، ثم "ادخل بالإيميل"، واكتب إيميلك. هيجيلك كود من ٦ أرقام (بص في Spam لو ما لقيتهوش).

---

# Email sign-in setup (once)

Direct links (project `mmxexrkxogiklmjqqqqk`), in this order:
1. Gmail app password: https://myaccount.google.com/apppasswords (needs 2-step verification).
2. Custom SMTP: `/auth/smtp` — `smtp.gmail.com`, port 587, Gmail address and app password. The built-in sender only reaches project team members, 2 emails/hour.
3. Templates: `/auth/templates` — in **Magic Link** and **Confirm signup**, show `{{ .Token }}` (6-digit code) instead of the link.
4. Rate limits: `/auth/rate-limits` — raise emails per hour (e.g. 30).

Sources: https://supabase.com/docs/guides/auth/auth-smtp, https://supabase.com/docs/guides/auth/auth-email-passwordless, https://supabase.com/docs/guides/auth/rate-limits
