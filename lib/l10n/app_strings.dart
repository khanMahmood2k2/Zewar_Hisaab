import 'package:material_ui/material_ui.dart';

/// English and Urdu strings for Zewar Hisaab.
/// Using Flutter's Locale('ur') automatically enables RTL layout direction.
class AppStrings {
  const AppStrings._(this.isUrdu);

  final bool isUrdu;

  static AppStrings of(BuildContext context) {
    final code = Localizations.maybeLocaleOf(context)?.languageCode ?? 'en';
    return AppStrings._(code == 'ur');
  }

  String _t(String en, String ur) => isUrdu ? ur : en;

  String rs(double v) => isUrdu ? 'روپے ${v.round()}' : 'Rs ${v.round()}';

  // Common
  String get appTitle => _t('Zewar Hisaab', 'زیور حساب');
  String get languageToggleLabel => isUrdu ? 'EN' : 'اردو';
  String get languageToggleTooltip =>
      _t('Switch to Urdu', 'انگریزی میں تبدیل کریں');
  String get refresh => _t('Refresh', 'تازہ کریں');
  String get cancel => _t('Cancel', 'منسوخ کریں');
  String get delete => _t('Delete', 'حذف کریں');
  String get tola => _t('Tola', 'تولہ');
  String get masha => _t('Masha', 'ماشہ');
  String get ratti => _t('Ratti', 'رتی');
  String get karat => _t('Karat', 'قیراط');
  String get gold => _t('Gold', 'سونا');
  String get making => _t('Making', 'بنوائی');
  String get wastage => _t('Wastage', 'کاٹ / ضیاع');
  String get stones => _t('Stones', 'نگینے');
  String get total => _t('Total', 'کل رقم');
  String get shop => _t('Shop', 'دکان');
  String get shopName => _t('Shop name', 'دکان کا نام');
  String get shopNameOptional => _t('Shop name (optional)', 'دکان کا نام (اختیاری)');

  // Home
  String get checkBillTitle => _t('Check a bill', 'بل چیک کریں');
  String get checkBillSub => _t(
        'Break down a jewellery bill line by line',
        'زیور کے بل کی تفصیل سطر بہ سطر چیک کریں',
      );
  String get compareShopsTitle => _t('Compare shops', 'دکانوں کا موازنہ');
  String get compareShopsSub =>
      _t('Same piece, two quotes', 'ایک ہی زیور، دو دکانوں کی قیمتیں');
  String get askAssistantTitle =>
      _t('Ask Zewar assistant', 'زیور اسسٹنٹ سے پوچھیں');
  String get askAssistantSub => _t(
        'Explains banwai, wastage and kaat',
        'بنوائی، ضیاع اور کاٹ کی وضاحت',
      );
  String get accountBackupTitle => _t('Account & Backup', 'اکاؤنٹ اور بیک اپ');
  String get accountBackupSubSignedOut => _t(
        'Sign in and back up saved bills',
        'سائن ان کریں اور محفوظ بل بیک اپ کریں',
      );
  String accountBackupSubSignedIn(String email) =>
      _t('Signed in as $email', '$email کے طور پر سائن ان');
  String get removeAdsTitle => _t('Remove Ads (Pro)', 'اشتہارات ہٹائیں (پرو)');
  String get removeAdsSub => _t(
        'One-time purchase via Google Play',
        'گوگل پلے کے ذریعے ایک بار کی خریداری',
      );
  String get proActiveSub =>
      _t('Pro active — ads removed', 'پرو فعال ہے — اشتہارات بند ہیں');
  String get liveRateLabel =>
      _t('Today 24K Rate (per tola)', 'آج کا 24 قیراط ریٹ (فی تولہ)');
  String get rateUnavailable => _t(
        'Tap refresh to fetch live Pakistan rates',
        'پاکستان کے تازہ ریٹ حاصل کرنے کے لیے ریفریش کریں',
      );
  String get rateCachedTag => _t('Saved rate', 'محفوظ ریٹ');
  String get rateLiveTag => _t('Sarafa Bazaar', 'صرافہ بازار ریٹ');
  String get ratePbTag => _t('Daily Sarafa rate', 'یومیہ صرافہ ریٹ');
  String get viewAllRates =>
      _t('Tap to view 24K, 22K, 21K, 18K & Silver', '24K، 22K، 21K، 18K اور چاندی کے ریٹ دیکھیں');

  // Pakistan Gold Rates screen
  String get pakistanRatesTitle =>
      _t('Pakistan Gold Rates', 'پاکستان گولڈ ریٹس');
  String get goldRatesHeading =>
      _t('Gold Rates in Pakistan (PKR)', 'پاکستان میں سونے کے ریٹ (روپے)');
  String get silverRatesHeading =>
      _t('Silver (Chandi) Rates', 'چاندی کے ریٹ');
  String get perTolaCol => _t('Per Tola', 'فی تولہ');
  String get per10gCol => _t('10 Grams', '10 گرام');
  String get perGramCol => _t('1 Gram', '1 گرام');
  String get purityCol => _t('Purity', 'قیراط');
  String get marketDetailsHeading =>
      _t('Market Basis', 'مارکیٹ کی تفصیلات');
  String get intlGoldLabel =>
      _t('International Gold (XAU/oz)', 'عالمی سونا (فی اونس)');
  String get usdPkrLabel => _t('USD to PKR', 'ڈالر سے روپیہ');
  String get updatedAtLabel => _t('Updated', 'آخری اپڈیٹ');
  String get nextUpdateScheduleLabel =>
      _t('Daily rollover', 'روزانہ اپڈیٹ کا وقت');
  String get nextUpdateScheduleValue =>
      _t('12:00 PM PKT (noon)', 'دوپہر 12:00 بجے (PKT)');
  String get localBazaarNote => _t(
        'Daily 24K rate is fetched from the Rawalpindi–Islamabad Sarafa Bazaar benchmark (with international spot fallback) and locked each day at 12:00 PM PKT. Individual shops may vary slightly.',
        'یومیہ 24 قیراط ریٹ راولپنڈی اسلام آباد صرافہ بازار کے معیار سے لیا جاتا ہے اور روزانہ دوپہر 12:00 بجے اپڈیٹ ہوتا ہے۔ مقامی دکانوں میں معمولی فرق ہو سکتا ہے۔',
      );
  String get useInBillCheck =>
      _t('Check a bill with today\'s rate', 'آج کے ریٹ سے بل چیک کریں');

  // Bill check
  String get ratePerTolaLabel => _t(
        '24K rate per tola (Rs, from the shop)',
        '24 قیراط فی تولہ ریٹ (روپے)',
      );
  String get ratePerTolaShort =>
      _t('24K rate per tola (Rs)', '24 قیراط ریٹ فی تولہ (روپے)');
  String get makingPercentLabel => _t('Making charges (%)', 'بنوائی (%)');
  String get makingShort => _t('Making (%)', 'بنوائی (%)');
  String get wastagePercentLabel => _t('Wastage (%)', 'کاٹ / ضیاع (%)');
  String get wastageShort => _t('Wastage (%)', 'ضیاع (%)');
  String get stonesCostLabel => _t('Stones cost (Rs)', 'نگینوں کی قیمت (روپے)');
  String get shopTotalLabel => _t(
        'Total on shop bill (Rs, optional)',
        'دکان کے بل کی کل رقم (اختیاری)',
      );
  String get checkBillButton => _t('Check bill', 'بل چیک کریں');
  String get shopGapLabel =>
      _t('Shop total minus ours', 'دکان کے بل اور ہمارے حساب میں فرق');
  String get saveRecordButton => _t('Save record', 'ریکارڈ محفوظ کریں');
  String get savedLocally => _t('Saved locally', 'فون میں محفوظ ہو گیا');
  String get savedAndBackedUp => _t(
        'Saved locally and backed up to cloud',
        'فون اور کلاؤڈ دونوں میں محفوظ ہو گیا',
      );
  String get fetchRateTooltip =>
      _t('Fetch latest 24K rate', 'تازہ ترین 24 قیراط ریٹ لائیں');
  String liveRateLoaded(double r) =>
      _t('Live 24K rate: ${rs(r)}', 'تازہ 24 قیراط ریٹ: ${rs(r)}');
  String savedRateLoaded(double r) =>
      _t('Saved 24K rate: ${rs(r)}', 'محفوظ 24 قیراط ریٹ: ${rs(r)}');
  String get rateFetchFailed => _t(
        'Could not fetch 24K rate. Enter it manually.',
        'ریٹ حاصل نہیں ہو سکا۔ براہ کرم خود درج کریں۔',
      );

  // Compare
  String get pieceDetails => _t('Piece details', 'زیور کی تفصیلات');
  String get firstQuote => _t('First quote', 'پہلی دکان کی قیمت');
  String get secondQuote => _t('Second quote', 'دوسری دکان کی قیمت');
  String get defaultShopA => _t('Shop A', 'دکان 1');
  String get defaultShopB => _t('Shop B', 'دکان 2');
  String get compareQuotesButton => _t('Compare quotes', 'قیمتوں کا موازنہ کریں');
  String get itemColumn => _t('Item', 'مد');
  String get diffColumn => _t('A - B', 'فرق');
  String get sameTotal =>
      _t('Both shops have the same total.', 'دونوں دکانوں کی کل قیمت برابر ہے۔');
  String cheaperBy(String winner, double savings) => _t(
        '$winner is cheaper by ${rs(savings)}',
        '$winner میں ${rs(savings)} کم قیمت ہے',
      );

  // Chat & Report
  String get assistantTitle => _t('Zewar assistant', 'زیور اسسٹنٹ');
  String get aiDisclaimer => _t(
        'AI answers can be wrong. The bill check does the maths.',
        'اے آئی کا جواب غلط ہو سکتا ہے۔ درست حساب کے لیے بل چیک استعمال کریں۔',
      );
  String get signInForChatBanner => _t(
        'Sign in to chat with the Zewar assistant.',
        'زیور اسسٹنٹ سے بات کرنے کے لیے سائن ان کریں۔',
      );
  String get chatHint =>
      _t('Ask, e.g. What is wastage?', 'سوال پوچھیں، مثلاً کاٹ کیا ہوتی ہے؟');
  List<String> get chatSuggestions => isUrdu
      ? const [
          'یہ ایپ کیسے استعمال کریں؟',
          'ضیاع (Wastage) کیا ہوتا ہے؟',
          'بنوائی (Making charge) کیا ہے؟',
          '22K اور 24K میں کیا فرق ہے؟',
        ]
      : const [
          'How do I use this app?',
          'What is wastage / kaat?',
          'What are making charges?',
          '22K vs 24K gold?',
        ];
  String get chatEmptyPrompt => _t(
        'Ask about Pakistani gold bills or how to use Zewar Hisaab.',
        'پاکستانی سونے کے بل یا زیور حساب ایپ کے استعمال کے بارے میں پوچھیں۔',
      );
  String get chatReachError => _t(
        'Could not reach the assistant. Check your internet and server.',
        'اسسٹنٹ سے رابطہ نہیں ہو سکا۔ انٹرنیٹ اور سرور چیک کریں۔',
      );
  String get chatSignInRequired => _t(
        'Please sign in first to use the Zewar assistant.',
        'زیور اسسٹنٹ استعمال کرنے کے لیے پہلے سائن ان کریں۔',
      );
  String get report => _t('Report', 'رپورٹ کریں');
  String get reported => _t('Reported', 'رپورٹ ہو گیا');
  String get reportDialogTitle => _t('Report AI answer', 'جواب کی رپورٹ کریں');
  String get reportDialogPrompt => _t(
        'Why are you reporting this response?',
        'آپ اس جواب کی رپورٹ کیوں کر رہے ہیں؟',
      );
  List<String> get reportReasons => isUrdu
      ? const [
          'غلط یا گمراہ کن معلومات',
          'سرمایہ کاری یا مذہبی فتویٰ دیا گیا',
          'نامناسب یا غیر محفوظ مواد',
          'دیگر',
        ]
      : const [
          'Incorrect or misleading info',
          'Gave investment or religious ruling',
          'Inappropriate or unsafe content',
          'Other',
        ];
  String get detailsOptional => _t('Details (optional)', 'تفصیلات (اختیاری)');
  String get submitReport => _t('Submit report', 'رپورٹ جمع کریں');
  String get reportSubmitted => _t(
        'Report submitted. Thank you for helping improve Zewar Hisaab.',
        'رپورٹ موصول ہو گئی۔ زیور حساب کو بہتر بنانے کا شکریہ۔',
      );
  String get reportSavedLocally => _t(
        'Report saved locally (server unreachable).',
        'رپورٹ فون میں محفوظ ہو گئی (سرور سے رابطہ نہ ہو سکا)۔',
      );

  // Account & Backup
  String get signIn => _t('Sign in', 'سائن ان');
  String get createAccount => _t('Create account', 'اکاؤنٹ بنائیں');
  String get signInForBackupTitle =>
      _t('Sign in for cloud backup', 'کلاؤڈ بیک اپ کے لیے سائن ان کریں');
  String get signInForBackupSub => _t(
        'Back up your saved bills and unlock the Zewar assistant.',
        'محفوظ بلز کا بیک اپ رکھیں اور زیور اسسٹنٹ استعمال کریں۔',
      );
  String get email => _t('Email', 'ای میل');
  String get fullName => _t('Full name', 'پورا نام');
  String get passwordHint =>
      _t('Password (min 8 chars)', 'پاس ورڈ (کم از کم 8 حروف)');
  String get chooseAvatar => _t('Choose avatar photo', 'تصویر منتخب کریں');
  String get changeAvatar => _t('Change avatar photo', 'تصویر تبدیل کریں');
  String get pickFromGallery => _t('Choose from gallery', 'گیلری سے منتخب کریں');
  String get takePhoto => _t('Take a photo', 'کیمرے سے تصویر لیں');
  String get missingName =>
      _t('Please enter your name.', 'براہ کرم اپنا نام درج کریں۔');
  String get missingAvatar => _t(
        'Please choose an avatar photo.',
        'براہ کرم اپنی تصویر منتخب کریں۔',
      );
  String get avatarPickFailed => _t(
        'Could not load the selected photo.',
        'منتخب تصویر لوڈ نہیں ہو سکی۔',
      );
  String get serverSettingsTitle => _t('PocketBase Server URL', 'پاکٹ بیس سرور ایڈریس');
  String get serverUrlHint => _t('e.g. http://127.0.0.1:8090', 'مثلاً http://127.0.0.1:8090');
  String get serverUrlHelper => _t(
        'USB / ADB reverse: http://127.0.0.1:8090\nEmulator: http://10.0.2.2:8090\nWi-Fi: http://<PC-IP>:8090 (run pocketbase serve --http=0.0.0.0:8090)',
        'USB / ADB: http://127.0.0.1:8090\nایمولیٹر: http://10.0.2.2:8090\nوائی فائی: http://<PC-IP>:8090',
      );
  String get saveAndTest => _t('Save & test', 'محفوظ اور ٹیسٹ کریں');
  String serverConnectedMsg(String url) =>
      _t('Connected to $url', '$url سے رابطہ کامیاب');
  String serverUnreachableMsg(String url) => _t(
        'Saved $url, but server did not respond. Make sure PocketBase is running.',
        '$url محفوظ ہو گیا، لیکن سرور سے جواب نہیں ملا۔ چیک کریں کہ PocketBase چل رہا ہے۔',
      );
  String connectionErrorMsg(String url) => _t(
        'Cannot connect to PocketBase at $url. Tap the server icon above to set the right URL.',
        '$url پر PocketBase سے رابطہ نہیں ہو سکا۔ اوپر سرور آئیکن سے ایڈریس تبدیل کریں۔',
      );
  String get releaseConnectionErrorMsg => _t(
        'Cannot reach the server right now. Please check your internet connection and try again.',
        'ابھی سرور سے رابطہ نہیں ہو سکا۔ اپنا انٹرنیٹ چیک کریں اور دوبارہ کوشش کریں۔',
      );
  String get switchToSignIn => _t(
        'Already have an account? Sign in',
        'پہلے سے اکاؤنٹ ہے؟ سائن ان کریں',
      );
  String get switchToSignUp => _t(
        'New here? Create an account',
        'نیا صارف؟ نیا اکاؤنٹ بنائیں',
      );
  String get invalidEmail =>
      _t('Please enter a valid email address.', 'درست ای میل درج کریں۔');
  String get shortPassword => _t(
        'Password must be at least 8 characters.',
        'پاس ورڈ کم از کم 8 حروف کا ہونا چاہیے۔',
      );
  String get accountCreatedMsg =>
      _t('Account created & signed in', 'اکاؤنٹ بن گیا اور سائن ان ہو گیا');
  String get signedInMsg => _t('Signed in', 'سائن ان ہو گیا');
  String get signedOutMsg => _t('Signed out', 'سائن آؤٹ ہو گیا');
  String get signOut => _t('Sign out', 'سائن آؤٹ');
  String get backupAndSync => _t('Backup & Sync', 'بیک اپ اور سنک');
  String syncCompleteMsg(int uploaded, int downloaded) => _t(
        'Backup complete: $uploaded uploaded, $downloaded restored.',
        'بیک اپ مکمل: $uploaded اپ لوڈ، $downloaded بحال ہوئے۔',
      );
  String savedBillsHeader(int count) =>
      _t('Saved bills ($count)', 'محفوظ بلز ($count)');
  String get noSavedBills => _t(
        'No saved bills yet. Check a bill and tap Save record.',
        'ابھی کوئی بل محفوظ نہیں ہے۔ بل چیک کر کے محفوظ کریں۔',
      );

  // Play Billing / Pro
  String get proTitle => _t('Zewar Hisaab Pro', 'زیور حساب پرو');
  String get proActiveHeadline => _t(
        'Thank you for supporting Zewar Hisaab!',
        'زیور حساب کی حمایت کا شکریہ!',
      );
  String get proActiveBody => _t(
        'All banner ads are removed on this device.',
        'اس ڈیوائس پر تمام اشتہارات ہٹا دیے گئے ہیں۔',
      );
  String get proOfferHeadline =>
      _t('Remove ads with a one-time upgrade', 'ایک بار ادائیگی سے اشتہارات ہٹائیں');
  String get proOfferBody => _t(
        'Enjoy an ad-free experience while checking bills and comparing shops.',
        'بل چیک کرتے اور موازنہ کرتے وقت بغیر اشتہارات کے استعمال کریں۔',
      );
  String get buyProButton => _t('Upgrade to Pro', 'پرو حاصل کریں');
  String get restorePurchasesButton =>
      _t('Restore purchases', 'خریداری بحال کریں');
  String get storeUnavailable => _t(
        'Google Play Billing is unavailable on this device or store account.',
        'اس ڈیوائس پر گوگل پلے بلنگ دستیاب نہیں ہے۔',
      );
  String get productNotConfigured => _t(
        'Product not found in Play Console yet. Configure product ID "zewar_remove_ads" in Google Play Console to enable live purchases.',
        'پلے کنسول میں پروڈکٹ ابھی شامل نہیں کی گئی۔ لائیو خریداری کے لیے "zewar_remove_ads" شامل کریں۔',
      );
  String get purchaseRestored =>
      _t('Purchase restore requested.', 'خریداری بحال کرنے کی درخواست بھیج دی گئی۔');

  // Branding, Splash, Auth Gate & Theme
  String get appTagline => _t(
        'Check your jewellery bill before you pay',
        'ادائیگی سے پہلے اپنے زیور کا بل چیک کریں',
      );
  String get welcomeBack => _t('Welcome back', 'خوش آمدید');
  String get loginSubtitle => _t(
        'Sign in to view live rates, check bills, and sync your records.',
        'لائیو ریٹ دیکھنے، بل چیک کرنے اور ریکارڈ محفوظ کرنے کے لیے سائن ان کریں۔',
      );
  String get signupSubtitle => _t(
        'Create your account to save and back up jewellery bills.',
        'اپنے زیور کے بل محفوظ اور بیک اپ کرنے کے لیے اکاؤنٹ بنائیں۔',
      );
  String get continueAsGuest =>
      _t('Continue offline without account', 'بغیر اکاؤنٹ کے آف لائن جاری رکھیں');
  String get themeToggleTooltip =>
      _t('Switch light/dark theme', 'لائٹ / ڈارک تھیم تبدیل کریں');
  String greetingWithName(String name) => _t('Assalam-o-Alaikum, $name', 'السلام علیکم، $name');
  String get quickActionsHeading => _t('Tools & Features', 'ٹولز اور سہولیات');
  String get accountSectionHeading => _t('Account & Settings', 'اکاؤنٹ اور سیٹنگز');
  String get signOutConfirmTitle => _t('Sign out?', 'سائن آؤٹ کریں؟');
  String get signOutConfirmBody => _t(
        'Your locally saved bills stay on this device, and you can sign back in anytime.',
        'فون میں محفوظ بل اسی ڈیوائس پر رہیں گے، آپ کسی بھی وقت دوبارہ سائن ان کر سکتے ہیں۔',
      );
  String get loadingLabel => _t('Preparing your app...', 'ایپ تیار کی جا رہی ہے...');

  // Gold Shops Map & Reviews
  String get shopsMapTitle => _t('Gold Shops Map', 'سونے کی دکانوں کا نقشہ');
  String get shopsMapSub => _t(
        'Find shops on map, read ratings & reviews',
        'نقشے پر دکانیں دیکھیں، ریٹنگ اور جائزے پڑھیں',
      );
  String get searchShopsHint =>
      _t('Search shop, bazaar or city...', 'دکان، بازار یا شہر تلاش کریں...');
  String get allCitiesLabel => _t('All', 'تمام');
  String get mapViewLabel => _t('Map view', 'نقشہ دیکھیں');
  String get listViewLabel => _t('List view', 'فہرست دیکھیں');
  String get addShopButton => _t('Add shop', 'دکان شامل کریں');
  String get addShopTitle => _t('Add a gold shop', 'نئی دکان شامل کریں');
  String get cityLabel => _t('City', 'شہر');
  String get addressLabel => _t('Address / Bazaar', 'پتہ / بازار');
  String get phoneOptionalLabel => _t('Phone (optional)', 'فون نمبر (اختیاری)');
  String get tapMapToPlacePin => _t(
        'Tap anywhere on the map to place the shop pin.',
        'دکان کا نشان لگانے کے لیے نقشے پر کہیں بھی ٹیپ کریں۔',
      );
  String get signInToAddShop => _t(
        'Sign in first to add a shop to the map.',
        'نقشے پر دکان شامل کرنے کے لیے پہلے سائن ان کریں۔',
      );
  String get shopAddedMsg =>
      _t('Shop added to the map!', 'دکان نقشے پر شامل کر دی گئی!');
  String get offlineShopsBanner => _t(
        'Showing starter/cached locations (server unreachable).',
        'ابتدائی یا محفوظ مقامات دکھائے جا رہے ہیں (سرور دستیاب نہیں)۔',
      );
  String get noShopsFound =>
      _t('No shops match your filter.', 'کوئی دکان نہیں ملی۔');
  String shopsCountLabel(int count) =>
      _t('$count shop${count == 1 ? "" : "s"}', '$count دکانیں');
  String get newShopTag => _t('New', 'نئی');
  String get viewReviewsButton =>
      _t('Reviews & Rate', 'جائزے اور ریٹنگ');
  String reviewCountLabel(int count) =>
      _t('$count review${count == 1 ? "" : "s"}', '$count جائزے');
  String get rateThisShop => _t('Rate this shop', 'اس دکان کو ریٹنگ دیں');
  String get signInToReview => _t(
        'Sign in to leave a star rating and write a review for other buyers.',
        'اسٹار ریٹنگ اور جائزہ لکھنے کے لیے سائن ان کریں۔',
      );
  String get writeReviewHint => _t(
        'Share your experience (making charges, transparency, behaviour)...',
        'اپنا تجربہ لکھیں (بنوائی، دیانتداری، رویہ)...',
      );
  String get submitReviewButton => _t('Post review', 'جائزہ پوسٹ کریں');
  String get reviewSubmitted =>
      _t('Review posted! Thank you.', 'آپ کا جائزہ شامل ہو گیا۔ شکریہ!');
  String get reviewDeleted => _t('Review deleted.', 'جائزہ حذف کر دیا گیا۔');
  String get reviewsHeading => _t('User Reviews', 'صارفین کے جائزے');
  String get noReviewsYet => _t(
        'No reviews yet. Be the first to rate this shop!',
        'ابھی تک کوئی جائزہ نہیں۔ سب سے پہلے اپنی رائے دیں!',
      );
  String get reviewsLoadFailed => _t(
        'Could not load reviews right now. Pull or tap refresh.',
        'جائزے لوڈ نہیں ہو سکے۔ دوبارہ ریفریش کریں۔',
      );

  // Bill & Quote Scanner (Photo / PDF)
  String get scanBillTitle => _t('Scan bill (Photo / PDF)', 'بل اسکین کریں (تصویر / PDF)');
  String get scanBillSub => _t(
        'Upload a receipt photo or PDF to auto-fill and verify the maths.',
        'رسید کی تصویر یا PDF اپ لوڈ کریں تاکہ حساب خود بخود چیک ہو سکے۔',
      );
  String get scanQuoteButton => _t('Scan quote (Photo / PDF)', 'کوٹ اسکین کریں');
  String get scanBillSourceTitle =>
      _t('Upload bill or quote', 'بل یا کوٹ اپ لوڈ کریں');
  String get uploadPdfOption => _t('Upload PDF file', 'PDF فائل اپ لوڈ کریں');
  String get scanningBillLabel =>
      _t('Reading bill & extracting values...', 'بل پڑھا جا رہا ہے...');
  String get signInToScanBill => _t(
        'Sign in first to scan a bill photo or PDF.',
        'بل اسکین کرنے کے لیے پہلے سائن ان کریں۔',
      );
  String get scanSuccessBanner => _t(
        'Bill scanned! Please double-check the filled numbers below.',
        'بل اسکین ہو گیا! براہ کرم درج شدہ اعداد کی تصدیق کر لیں۔',
      );
  String get scanQuoteSuccessMsg => _t(
        'Quote scanned and filled! Double-check values before paying.',
        'کوٹ اسکین اور درج ہو گیا! ادائیگی سے پہلے تصدیق کر لیں۔',
      );
  String get scanEmptyFileError =>
      _t('Selected file is empty.', 'منتخب فائل خالی ہے۔');
  String get scanFileTooLargeError => _t(
        'File is too large. Please upload a photo or PDF under 6 MB.',
        'فائل بہت بڑی ہے۔ 6 MB سے چھوٹی تصویر یا PDF منتخب کریں۔',
      );
  String get scanNoFieldsError => _t(
        'No readable jewellery bill numbers found in this file.',
        'اس فائل میں زیور کے بل کے واضح اعداد نہیں ملے۔',
      );
  String get scanFailedError => _t(
        'Could not scan this file. Check your connection and server.',
        'یہ فائل اسکین نہیں ہو سکی۔ انٹرنیٹ اور سرور چیک کریں۔',
      );
}
