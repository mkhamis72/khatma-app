# إعداد الإشعارات (مرة واحدة)

الإشعارات بتوصل للموبايل لما:
- حد يطلب ينضم لختمة بموافقة (للمشرفين)،
- المشرف يوافق على طلبك،
- الختمة تخلص (للكل)،
- يفضل أقل من يومين على ميعاد ختمة لسه ما خلصتش (للمشرفين، ولكل واحد نصيبه لسه ما خلصش).

## ١. ملف SQL
في Supabase: **SQL Editor** ثم **New query**، والصق محتوى
`supabase/migrations/20261204000000_push_notifications.sql` واضغط **Run**.

## ٢. مفتاح Firebase (ما تبعتهوش لحد)
1. في https://console.firebase.google.com افتح مشروع khatma.
2. الترس ⚙️ جنب Project Overview ثم **Project settings** ثم تبويب **Service accounts**.
3. اضغط **Generate new private key** ثم **Generate key**. هينزل ملف JSON.

الملف ده سري: ما تبعتهوش في الشات ولا تحطه في GitHub. هيتحط في Supabase بس.

## ٣. السر في Supabase
1. في Supabase: **Edge Functions** ثم **Secrets**.
2. **Name**: `FCM_SERVICE_ACCOUNT`
3. **Value**: افتح ملف الـ JSON اللي نزل بأي محرر نصوص (Notepad مثلًا)، انسخ كل اللي فيه والصقه.
4. اضغط **Save**.

## ٤. الدالة اللي بتبعت الإشعارات
1. في Supabase: **Edge Functions** ثم **Deploy a new function** ثم **Via Editor**.
2. سمّيها `notify` بالظبط.
3. امسح الكود اللي موجود، والصق محتوى ملف `supabase/functions/notify/index.ts`، واضغط **Deploy function**.
4. بعد ما تتنشر، افتح الدالة ثم **Details** (أو Settings)، واقفل **Enforce JWT verification** (Verify JWT) واحفظ.
   ده لازم عشان قاعدة البيانات تقدر تصحّيها. الدالة ما بتعملش حاجة غير إنها تبعت الإشعارات اللي مستنية.

## ٥. التجربة
نزّل الـ APK الجديد على موبايلين، وافتح التطبيق ووافق على الإشعارات.
اعمل ختمة "بموافقة" من موبايل، واطلب تنضم من التاني: المفروض الأول يجيله إشعار "طلب انضمام".

لو الإشعار ما وصلش: في Supabase افتح **Edge Functions** ثم `notify` ثم **Logs** وابعتلي اللي مكتوب.

---

# Push notifications setup (once)

1. Run `supabase/migrations/20261204000000_push_notifications.sql` in the SQL Editor. It enables `pg_net` and `pg_cron` and schedules the deadline check every 15 minutes.
2. Firebase console → Project settings → Service accounts → **Generate new private key**. Keep the JSON private.
3. Supabase → Edge Functions → Secrets → add `FCM_SERVICE_ACCOUNT` with the whole JSON as the value.
4. Supabase → Edge Functions → Deploy a new function → Via Editor → name `notify` → paste `supabase/functions/notify/index.ts` → Deploy. Then turn **off** JWT verification for it: the database wakes it with no credentials, and it only sends what is already queued in `public.notifications`.
5. Install the new APK on two phones and allow notifications. A join request to an approval khatma should notify its admins.

How it works: database triggers and the cron job write rows to `public.notifications`; each insert wakes `notify` through `pg_net`; the function takes waiting rows with `take_notifications()` and sends them with FCM HTTP v1 to the tokens in `public.push_tokens`. The function URL is in `public.notify_function_url()`.
