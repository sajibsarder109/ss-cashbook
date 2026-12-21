# SS CashBook — হিসাব হোক সহজ

ফ্রি ডিজিটাল হিসাব খাতা অ্যাপ। **সব প্রিমিয়াম ফিচার আনলক, চিরদিন ফ্রি।**
A free digital hisab khata (cash book) app — **all premium features unlocked, free forever.** Original code and branding.

## ফিচার / Features

**ব্যক্তিগত / Personal**
- দৈনিক আয়-ব্যয়, ক্যাটাগরি (বাজার, ভাড়া, যাতায়াত…) + নিজের ক্যাটাগরি যোগ/বদল
- হিসাবের ইতিহাস: search, filter, মাস অনুযায়ী; যেকোনো হিসাব edit/delete
- মাসিক/সাপ্তাহিক বাজেট (সার্বিক + ক্যাটাগরি), progress bar, ৮০% এ সতর্কতা
- সঞ্চয় লক্ষ্য (savings goals) + প্রতিদিন কত জমাতে হবে
- চার্ট: ক্যাটাগরি pie chart, শেষ ৬ মাসের আয়-খরচ bar chart
- নিয়মিত বিল (ভাড়া/বিদ্যুৎ/ইন্টারনেট) — নির্দিষ্ট দিনে auto হিসাব
- উধার-পাওনা: ধার দেওয়া/নেওয়া, ফেরতের তারিখ, বকেয়া সতর্কতা
- অ্যাকাউন্ট: নগদ, ব্যাংক, বিকাশ, নগদ (মোবাইল), রকেট — আলাদা ব্যালেন্স, ট্রান্সফার, অ্যাকাউন্ট edit/delete

**ব্যবসা / Business**
- ক্যাশ ইন / ক্যাশ আউট, ক্রয় ও বিক্রির হিসাব
- কাস্টমার বাকি: প্রোফাইল, বাকি আদায়, পেমেন্ট ইতিহাস
- সাপ্লায়ার ব্যবস্থাপনা ও দেনা
- ইনভেন্টরি: পণ্য, স্টক, কম স্টক সতর্কতা, স্টকের মূল্য
- POS বিক্রি: কার্ট, পরিমাণ, ছাড়, পেমেন্ট অ্যাকাউন্ট, বাকি — ডিজিটাল রসিদ শেয়ার
- লাভ/ক্ষতি ও বিক্রি-খরচ রিপোর্ট (ফ্রি)

**সাধারণ / General**
- বাংলা-প্রথম UI, English toggle, ৳ (লাখ হিসেবে গ্রুপিং, বাংলা সংখ্যা)
- Offline-first: সব ডেটা ফোনেই, JSON ব্যাকআপ export/import, CSV export
- PIN লক (ঐচ্ছিক), dark/light mode, Liquid Glass ডিজাইন
- অ্যাপের ভিতর থেকে সরাসরি GitHub আপডেট

## সীমাবদ্ধতা / Limits

- Cloud sync / SMS gateway নেই — ব্যাকআপ ফাইল ও রসিদ শেয়ার দিয়ে কাজ চলে।
  No cloud sync or SMS gateway; local backup file + shareable receipts instead.
- Recurring bill app খুললে যোগ হয় (background notification নয়)।

## Build

GitHub Actions (`.github/workflows/build-apk.yml`) builds split APKs
`SSCashBook-v<version>-<abi>.apk` on push/tag. Local: `flutter analyze`, `flutter test`.

Package: `com.sajibsarder.ss_cashbook` • Min SDK 24 • Flutter

## License

MIT — see [LICENSE](LICENSE).
