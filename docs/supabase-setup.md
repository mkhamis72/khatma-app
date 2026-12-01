# إعداد Supabase (مرة واحدة)

1. افتح مشروعك على supabase.com.
2. من القائمة الجانبية: **SQL Editor** ثم **New query**.
3. انسخ محتوى ملف `supabase/migrations/20261201000000_init.sql` كله، والصقه، واضغط **Run**.
   لازم يظهر "Success. No rows returned".
4. من القائمة: **Authentication** ثم **Sign In / Providers**، وفعّل
   **Allow anonymous sign-ins** واضغط **Save**.
   ده اللي بيسمح بالدخول بالاسم بس.

لما يبقى فيه ملف SQL جديد في `supabase/migrations`، شغّله بنفس الطريقة.

---

# Supabase setup (once)

1. SQL Editor → New query → paste `supabase/migrations/20261201000000_init.sql` → Run.
2. Authentication → Sign In / Providers → enable **Allow anonymous sign-ins** → Save.

Run each new file in `supabase/migrations` the same way, in order.
