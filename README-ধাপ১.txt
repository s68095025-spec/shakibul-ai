সাকিবুল এআই — ধাপ ১ (ডাটাবেস + লগইন + প্রোফাইল)

কী কী আছে
- schema.sql   : ১৪টি টেবিল, ইন্ডেক্স, নিরাপত্তা নিয়ম (RLS), নোটিফিকেশন, মডারেশন লগ, স্টোরেজ বাকেট
- account.html : লগইন, নতুন অ্যাকাউন্ট ও প্রোফাইল এডিট পেজ
- config.js    : আপনার Supabase URL ও anon key বসানোর ফাইল

সেটআপ (কম্পিউটারে করুন)
1. https://supabase.com এ অ্যাকাউন্ট খুলে New project বানান।
2. বাম মেনু SQL Editor -> New query। schema.sql ফাইলের পুরো লেখা পেস্ট করে Run চাপুন।
   (একবারই চালাবেন। "Success" দেখলে ঠিক আছে।)
3. Project Settings -> API পেজ থেকে
   - Project URL
   - anon (publishable) key
   কপি করে config.js ফাইলে বসান।
   ⚠️ "service_role" বা "secret" key কখনও config.js বা এই চ্যাটে দেবেন না।
4. আগের ফাইলের (index.html, api ফোল্ডার) সাথে account.html ও config.js
   একই ফোল্ডারে রেখে GitHub এ আপলোড করুন। Vercel নিজে নতুন করে সাইট বানাবে।
5. সাইটে /account.html এ গিয়ে নিজের অ্যাকাউন্ট খুলুন ও ইউজারনেম ঠিক করুন।
6. নিজেকে মালিক (owner) বানাতে Supabase SQL Editor এ চালান:
   update public.profiles set role = 'owner' where username = 'আপনার_ইউজারনেম';
7. Supabase -> Authentication -> URL Configuration এ আপনার Vercel সাইটের লিংক দিন।

এখনও নেই (পরের ধাপে আসবে)
- ভিডিও আপলোড, ফিড, লাইক/কমেন্ট স্ক্রিন, শর্টস প্লেয়ার, অ্যাডমিন প্যানেল, ডেমো সেন্টার।
- ডাটাবেসের নিয়ম আগেই তৈরি থাকায় ওই ফিচারগুলো পরে সরাসরি জুড়ে যাবে।

মনে রাখুন
- ভিডিও রূপান্তর ও স্ট্রিমিংয়ের জন্য পরে Mux বা Cloudflare Stream লাগবে (খরচ আছে)।
- সাইট চালুর আগে কমিউনিটি গাইডলাইন, গোপনীয়তা নীতি ও কপিরাইট অভিযোগের পেজ দরকার।
