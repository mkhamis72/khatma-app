# إعداد الدخول بحساب جوجل (مرة واحدة)

## أ) في Google Cloud
1. افتح https://console.cloud.google.com واعمل مشروع جديد باسم **Khatma**.
2. من القائمة: **Google Auth Platform** ثم **Branding** ثم **Get started**:
   - App name: `ختمة`، و User support email: إيميلك.
   - Audience: **External**، وبعدين كمّل لحد **Create**.
3. من **Audience** اضغط **Publish app** عشان أي حد يقدر يدخل (مش بس اللي في قائمة التجربة).
4. من **Clients** ثم **Create client**:
   - Application type: **Android**
   - Package name: `com.khatmaapp.khatma`
   - SHA-1 certificate fingerprint:
     `52:5D:77:E5:3B:4A:0F:C4:59:BC:91:99:56:39:F9:AD:A1:9A:93:C2`
   - اضغط **Create**.
5. تاني **Create client**:
   - Application type: **Web application**، والاسم `Supabase`.
   - اضغط **Create**، وانسخ الـ **Client ID** والـ **Client secret**.

## ب) في Supabase
6. **Authentication** ثم **Sign In / Providers** ثم **Google**:
   فعّله، والصق الـ Client ID والـ Client secret بتوع الـ Web، واضغط **Save**.
7. في نفس الصفحة فعّل **Allow manual linking** (عشان الضيف يقدر يربط حسابه بجوجل من غير ما يضيع ختماته).

## ج) ابعت لـ Claude
8. الـ **Client ID** بتاع الـ Web بس (اللي آخره `.apps.googleusercontent.com`).
   الـ Client secret ما تبعتوش؛ ده مكانه Supabase بس.

## د) جوجل في نسخة الويب (اللي بيفتحها لينك الدعوة)
9. في Google Cloud: **Google Auth Platform** ثم **Clients** ثم افتح الـ client اللي اسمه `Supabase` (Web application):
   - تحت **Authorized JavaScript origins** اضغط **Add URI** واكتب: `https://mkhamis72.github.io`
   - تحت **Authorized redirect URIs** اضغط **Add URI** واكتب:
     `https://mmxexrkxogiklmjqqqqk.supabase.co/auth/v1/callback`
   - اضغط **Save**. (التغيير ممكن ياخد كام دقيقة.)
10. في Supabase:
    https://supabase.com/dashboard/project/mmxexrkxogiklmjqqqqk/auth/url-configuration
    - **Site URL**: `https://mkhamis72.github.io/khatma-app/`
    - تحت **Redirect URLs** اضغط **Add URL** واكتب: `https://mkhamis72.github.io/khatma-app/**` واضغط **Save**.

---

## English summary
1. Google Cloud: new project → Google Auth Platform → Branding (External) → Publish app.
2. Clients → Android client: package `com.khatmaapp.khatma`, SHA-1 above (the key CI signs test APKs with).
3. Clients → Web application client: copy Client ID + secret.
4. Supabase → Authentication → Sign In / Providers → Google: enable, paste Web Client ID + secret. Enable **Allow manual linking**.
5. Put the Web Client ID in `BackendConfig.googleWebClientId` (it is public). The Google button stays hidden while it is empty.

6. Web version: in the `Supabase` Web client add JavaScript origin `https://mkhamis72.github.io` and redirect URI `https://mmxexrkxogiklmjqqqqk.supabase.co/auth/v1/callback`. In Supabase URL configuration set Site URL `https://mkhamis72.github.io/khatma-app/` and add Redirect URL `https://mkhamis72.github.io/khatma-app/**`. The web uses the redirect (OAuth) flow; invite links use `?invite=` so they don't clash with the `?code=` Supabase returns.

If the signing key changes (e.g. real release key), add its SHA-1 as another Android client.
