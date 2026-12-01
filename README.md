# منظومة إسناد
واجهة عربية لإدارة صرف واستلام السيارات، مرتبطة بمشروع Supabase المخصص لها.
- site/index.html: الواجهة.
- database/schema.sql: مخطط قاعدة البيانات (مطبق بالفعل على مشروع إسناد، لا تعِد تنفيذه).
- الدخول: أنشئ مستخدماً في Supabase Authentication > Users، ثم اعتمده من SQL Editor:
```sql
insert into public.esnad_members(user_id,display_name)
select id,'مسؤول الإمداد والتموين' from auth.users where email='REPLACE_WITH_APPROVED_EMAIL';
```
لا تحفظ كلمات المرور أو ملفات المعاملات في GitHub. جميع الأعضاء المعتمدين في هذه النسخة لديهم صلاحية تسجيل المعاملات؛ لم يتم تقسيم الصلاحيات بحسب الجهات بعد.
التخزين الخاص esnad-pdfs يقبل PDF حتى 5 MB. الموقع الأولي منشور مباشرة على Cloudflare Worker من نسخة GitHub؛ الربط التلقائي يتطلب إعادة اعتماد تطبيق Cloudflare Workers & Pages على GitHub. لا تُستخدم بيانات أو وثائق رسمية قبل اعتماد الجهة المختصة واختبار الصلاحيات.
