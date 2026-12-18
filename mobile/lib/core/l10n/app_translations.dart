import 'app_strings.dart';

/// Centralized 4-language translation helper for English (`en`), Amharic (`am`),
/// Afaan Oromo (`om`), and Tigrigna (`ti`).
String tr4(
  AppLanguage lang, {
  required String en,
  required String am,
  required String om,
  required String ti,
}) =>
    switch (lang) {
      AppLanguage.am => am,
      AppLanguage.om => om,
      AppLanguage.ti => ti,
      AppLanguage.en => en,
    };

/// Lookup dictionary for common UI strings across MediConnect screens.
///
/// Falls back to [en] only when a dynamic/unregistered key is passed.
class AppTranslations {
  AppTranslations._();

  static String t(AppLanguage lang, String en) {
    if (lang == AppLanguage.en) return en;
    final entry = _entries[en];
    if (entry == null) return en;
    return switch (lang) {
      AppLanguage.am => entry.$1,
      AppLanguage.om => entry.$2,
      AppLanguage.ti => entry.$3,
      AppLanguage.en => en,
    };
  }

  static const Map<String, (String am, String om, String ti)> _entries = {
    // Navigation & Shell
    'Explore': ('ፈልግ', 'Sakatta’i', 'ድለይ'),
    'Appointments': ('ቀጠሮዎች', 'Beellamoota', 'ቆጸራታት'),
    'Profile': ('መገለጫ', 'Piroofaayilii', 'መግለጺ'),
    'Dashboard': ('ዳሽቦርድ', 'Daashboordii', 'ዳሽቦርድ'),
    'Requests': ('ጥያቄዎች', 'Gaaffilee', 'ሕቶታት'),
    'Queue': ('ወረፋ', 'Tartiiba', 'መስርዕ'),
    'Schedule': ('መርሐግብር', 'Sagantaa', 'ሰሌዳ'),
    'Check-in': ('መግቢያ', 'Galmeessa', 'ምምዝጋብ'),
    'Monitor': ('ክትትል', 'To’annoo', 'ክትትል'),
    'Staff': ('ሰራተኞች', 'Hojjettoota', 'ሰራሕተኛታት'),
    'Reports': ('ሪፖርቶች', 'Gabaasawwan', 'ጸብጻባት'),
    'Home': ('መነሻ', 'Mana', 'መበገሲ'),
    'Apply': ('አመልክት', 'Iyyadhu', 'ኣመልክት'),
    'Applications': ('ማመልከቻዎች', 'Iyyannoowwan', 'መመልከቲታት'),
    'Facilities': ('ተቋማት', 'Dhaabbilee', 'ትካላት'),

    // Common Actions & Labels
    'Back': ('ተመለስ', 'Duubatti', 'ተመለስ'),
    'Close': ('ዝጋ', 'Cufi', 'ዕጸው'),
    'Cancel': ('ሰርዝ', 'Haqi', 'ሰርዝ'),
    'Save': ('አስቀምጥ', 'Olkaa’i', 'ዓቅብ'),
    'Save changes': ('ለውጦችን አስቀምጥ', 'Jijjiiramoota olkaa’i', 'ለውጥታት ዓቅብ'),
    'Refresh': ('አድስ', 'Haaromsuu', 'ኣሐድስ'),
    'Retry': ('ዳግም ሞክር', 'Irra deebi’ii yaali', 'እንደገና ፈትን'),
    'Try again': ('እንደገና ይሞክሩ', 'Irra deebi’ii yaali', 'እንደገና ፈትን'),
    'Continue': ('ቀጥል', 'Itti fufi', 'ቀጽል'),
    'Previous': ('ቀዳሚ', 'Kan duraa', 'ዝሓለፈ'),
    'Submit': ('አስገባ', 'Galchi', 'ኣእቱ'),
    'Approve': ('አጽድቅ', 'Mirkaneessi', 'ኣጽድቕ'),
    'Reject': ('ውድቅ አድርግ', 'Didi', 'ንጸግ'),
    'Edit': ('አርትዕ', 'Gulaali', 'ኣርም'),
    'Edit Profile': ('መገለጫ አርትዕ', 'Piroofaayilii gulaali', 'መግለጺ ኣርም'),
    'Delete': ('ሰርዝ', 'Haqi', 'ደምስስ'),
    'Search': ('ፈልግ', 'Barbaadi', 'ድለይ'),
    'Filter': ('አጣራ', 'Cali', 'ፍለይ'),
    'Filters': ('ማጣሪያዎች', 'Calaltoota', 'መፍለይታት'),
    'Reset': ('ዳግም አስጀምር', 'Deebisii qindeessi', 'ምምላስ'),
    'All': ('ሁሉም', 'Hunda', 'ኩሎም'),
    'Details': ('ዝርዝር', 'Bal’ina', 'ዝርዝር'),
    'Loading...': ('በመጫን ላይ...', 'Fe’amaa jira...', 'ይጽዓን ኣሎ...'),
    'Sign in': ('ግባ', 'Seeni', 'እቶ'),
    'Sign out': ('ውጣ', 'Ba’i', 'ውጻእ'),
    'Register': ('ተመዝገብ', 'Galmaa’i', 'ተመዝገብ'),

    // Auth & Welcome
    'Welcome back': ('እንኳን በደህና ተመለሱ', 'Baga nagaan deebitan', 'ብደሓን ተመሊስኩም'),
    'Sign in with your phone number or email to continue.': (
      'ለመቀጠል በስልክ ቁጥርዎ ወይም በኢሜይልዎ ይግቡ።',
      'Itti fufuuf lakkoofsa bilbilaa ykn imeelii keessaniin seenaa.',
      'ንምቕጻል ብቁጽሪ ስልክኹም ወይ ብኢመይልኩም እተዉ።',
    ),
    'Remember me': ('አስታውሰኝ', 'Na yaadadhu', 'ዘክረኒ'),
    'New to MediConnect Ethiopia?': (
      'ለሜዲኮኔክት ኢትዮጵያ አዲስ ነዎት?',
      'MediConnect Itoophiyaatti haaraa dhaa?',
      'ንMediConnect ኢትዮጵያ ሓድሽ ዲኹም?',
    ),
    'Register a healthcare facility': (
      'የጤና ተቋም ይመዝግቡ',
      'Dhaabbata fayyaa galmeessi',
      'ትካል ጥዕና መዝግቡ',
    ),
    'Already have an account?': (
      'ቀድሞውኑ መለያ አለዎት?',
      'Duraan herrega qabduu?',
      'ቅድሚ ሕጂ ኣካውንት ኣለኩም ዶ?',
    ),
    'Confirm password': ('የይለፍ ቃል ያረጋግጡ', 'Jecha iccitii mirkaneessi', 'ቃል ምስጢር ኣረጋግጽ'),
    'I agree to the Terms of Service and Privacy Policy.': (
      'የአገልግሎት ውሎችን እና የግላዊነት ፖሊሲን እቀበላለሁ።',
      'Haala tajaajilaa fi imaammata dhuunfaa nan fudhadha.',
      'ውዕል ኣገልግሎትን ፖሊሲ ብሕትውናን እቕበል እየ።',
    ),
    'Change password': ('የይለፍ ቃል ቀይር', 'Jecha iccitii jijjiiri', 'ቃል ምስጢር ቀይር'),
    'Reset password': ('የይለፍ ቃል ዳግም አስጀምር', 'Jecha iccitii haaromsi', 'ቃል ምስጢር ኣሐድስ'),
    'Get Started': ('ጀምር', 'Jalqabi', 'ጀምር'),
    'Get started': ('ጀምር', 'Jalqabi', 'ጀምር'),
    'Create Patient Account': ('የታካሚ መለያ ይፍጠሩ', 'Herrega dhukkubsataa uumi', 'ናይ ሕሙም ኣካውንት ፍጠር'),
    'Create your patient account to book and manage visits.': (
      'ቀጠሮዎችን ለመያዝ እና ለመከታተል ይመዝገቡ።',
      'Beellama qabachuu fi hordofuuf galmaa’aa.',
      'ቆጸራታት ንምሓዝን ንምክትታልን ተመዝገቡ።',
    ),
    'Create an applicant account to submit and track facility applications.': (
      'የጤና ተቋም ማመልከቻዎን ለማስገባት መለያ ይፍጠሩ።',
      'Iyyannoo dhaabbata fayyaa galchuu fi hordofuuf galmaa’aa.',
      'መመልከቲ ትካል ጥዕና ንምእታውን ንምክትታልን ተመዝገቡ።',
    ),

    // Settings & Profile
    'Settings': ('ቅንብሮች', 'Qindaa’inoota', 'ቅንብራት'),
    'Notifications': ('ማሳወቂያዎች', 'Beeksisawwan', 'መፍለጢታት'),
    'Language': ('ቋንቋ', 'Afaan', 'ቋንቋ'),
    'Calendar': ('የቀን አቆጣጠር', 'Kalandarii', 'ዓውደ ኣዋርሕ'),
    'Theme': ('ገጽታ', 'Bifa', 'መልክዕ'),
    'Appearance': ('ገጽታ', 'Bifa', 'መልክዕ'),
    'System default': ('የስርዓት ነባሪ', 'Durtii sirnaa', 'ናይ ስርዓት ንቡር'),
    'Light': ('ብርሃን', 'Ifa', 'ብርሃን'),
    'Dark': ('ጨለማ', 'Dukkana', 'ጸልማት'),
    'Accessibility': ('ተደራሽነት', 'Dhaqqabummaa', 'ተበጻሕነት'),
    'Accessibility Settings': ('የተደራሽነት ቅንብሮች', 'Qindaa’ina dhaqqabummaa', 'ቅንብራት ተበጻሕነት'),
    'Phone': ('ስልክ', 'Bilbila', 'ስልኪ'),
    'Email': ('ኢሜይል', 'Imeelii', 'ኢመይል'),
    'Location': ('አካባቢ', 'Iddoo', 'ቦታ'),
    'Role': ('ሚና', 'Gahee', 'ግደ'),
    'Not provided': ('አልተሰጠም', 'Hin kennamne', 'ኣይተዋህበን'),

    // Explore / Discovery
    'Explore facilities': ('ተቋማትን ያስሱ', 'Dhaabbilee sakatta’i', 'ትካላት ድለይ'),
    'Search facilities, specialties': (
      'ተቋማትን፣ ልዩ ሙያዎችን ይፈልጉ',
      'Dhaabbilee fi ogummaa addaa barbaadi',
      'ትካላትን ፍሉይ ክእለታትን ድለይ',
    ),
    'Hospital': ('ሆስፒታል', 'Hospitaala', 'ሆስፒታል'),
    'Clinic': ('ክሊኒክ', 'Kiliinika', 'ክሊኒክ'),
    'Top rated': ('ከፍተኛ ደረጃ', 'Sadarkaa olaanaa', 'ዝለዓለ ደረጃ'),
    'Nearby facilities': ('በአቅራቢያ ያሉ ተቋማት', 'Dhaabbilee dhiyoo jiran', 'ኣብ ቀረባ ዘለዉ ትካላት'),
    'View Details': ('ዝርዝር ይመልከቱ', 'Bal’ina ilaali', 'ዝርዝር ርአ'),
    'Instant confirm': ('ፈጣን ማረጋገጫ', 'Mirkaneessa battalaa', 'ቅጽበታዊ መረጋገጺ'),
    'Staff review': ('የሰራተኛ ግምገማ', 'Gamaaggama hojjettootaa', 'ገምጋም ሰራሕተኛ'),
    'Book Appointment': ('ቀጠሮ ይያዙ', 'Beellama qabadhu', 'ቆጸራ ሓዝ'),
    'Book appointment': ('ቀጠሮ ይያዙ', 'Beellama qabadhu', 'ቆጸራ ሓዝ'),
    'Get Directions': ('አቅጣጫ ያግኙ', 'Kallattii argadhu', 'ኣንፈት ርኸብ'),
    'Directions': ('አቅጣጫዎች', 'Kallattii', 'ኣንፈታት'),
    'Good morning': ('እንደምን አደሩ', 'Akkam bultan', 'ከመይ ሓዲርኩም'),
    'Good afternoon': ('እንደምን ዋሉ', 'Akkam ooltan', 'ከመይ ውዒልኩም'),
    'Good evening': ('እንደምን አመሹ', 'Akkam bultan', 'ከመይ ኣምሲኹም'),
    'Next appointment': ('ቀጣይ ቀጠሮ', 'Beellama itti aanu', 'ዝቕጽል ቆጸራ'),
    'Specialty': ('ልዩ ሙያ', 'Ogummaa addaa', 'ፍሉይ ክእለት'),
    'Reset filters': ('ማጣሪያዎችን ዳግም አስጀምር', 'Calaltoota haqi', 'መፍለይታት ኣጽሪ'),
    'Services': ('አገልግሎቶች', 'Tajaajiloota', 'ኣገልግሎታት'),
    'Location access on': ('የአካባቢ መዳረሻ በርቷል', 'Eyyamni iddoo banaadha', 'ፍቓድ ቦታ ክፉት ኣሎ'),
    'No facilities found': ('ምንም ተቋም አልተገኘም', 'Dhaabbanni hin argamne', 'ትካል ኣይተረኽበን'),
    'No saved facilities yet': ('ምንም የተቀመጡ ተቋማት የሉም', 'Dhaabbanni olkaa’ame hin jiru', 'ዝተዓቀበ ትካል የለን'),
    'Unable to load facilities': ('ተቋማትን መጫን አልተቻለም', 'Dhaabbilee fe’uu hin dandeenye', 'ትካላት ምጽዓን ኣይተኻእለን'),
    'Visit summary': ('የጉብኝት ማጠቃለያ', 'Cuunfaa daawwannaa', 'ጽማቕ ምብጻሕ'),
    'Waitlist': ('የጥበቃ ዝርዝር', 'Tarree eegumsaa', 'ዝርዝር ምጽባይ'),
    'Accept': ('ተቀበል', 'Fudhadhu', 'ተቐበል'),
    'Decline': ('አልፈልግም', 'Didi', 'ንጸግ'),
    'Leave waitlist': ('ከዝርዝሩ ውጣ', 'Tarree keessaa ba’i', 'ካብ ዝርዝር ውጻእ'),
    'Refresh queue': ('ወረፋ አድስ', 'Tartiiba haaromsi', 'መስርዕ ኣሐድስ'),
    'Follow-up in 2 weeks': ('በ2 ሳምንት ውስጥ ተመልሰው ይታዩ', 'Torban 2 booda hordoffii', 'ድሕሪ 2 ሰሙን ምክትታል'),
    'Follow-up in 1 month': ('በ1 ወር ውስጥ ተመልሰው ይታዩ', 'Ji’a 1 booda hordoffii', 'ድሕሪ 1 ወርሒ ምክትታል'),

    // Appointments / Bookings
    'My Appointments': ('የእኔ ቀጠሮዎች', 'Beellamoota koo', 'ቆጸራታተይ'),
    'Track requests, confirmed visits & QR tickets': (
      'ጥያቄዎችን፣ የተረጋገጡ ጉብኝቶችን እና QR ቲኬቶችን ይከታተሉ',
      'Gaaffilee, daawwannaa mirkanaa’anii fi tikeettii QR hordofi',
      'ሕቶታት፣ ዝተረጋገጹ ምብጻሓትን QR ቲኬታትን ተኸታተሉ',
    ),
    'Pending': ('በመጠባበቅ ላይ', 'Eegamaa jira', 'ይጽበ ኣሎ'),
    'Confirmed': ('ተረጋግጧል', 'Mirkanaa’eera', 'ተረጋጊጹ'),
    'Checked-in': ('ገብቷል', 'Galmaa’eera', 'ኣትዩ'),
    'Completed': ('ተጠናቋል', 'Xumurameera', 'ተዛዚሙ'),
    'Cancelled': ('ተሰርዟል', 'Haqameera', 'ተሰሪዙ'),
    'Rejected': ('ውድቅ ተደርጓል', 'Didameera', 'ተነጺጉ'),
    'View QR Ticket': ('QR ቲኬት', 'Tikeettii QR ilaali', 'QR ቲኬት ርአ'),
    'Reschedule': ('ቀይር', 'Yeroo jijjiiri', 'ግዜ ቀይር'),
    'Date & Time': ('ቀን እና ሰዓት', 'Guyyaa fi sa’aatii', 'ዕለትን ሰዓትን'),
    'Reference ID': ('የማጣቀሻ ቁጥር', 'Lakkoofsa wabii', 'መወከሲ ቁጽሪ'),
    'No appointments yet': ('እስካሁን ምንም ቀጠሮ የለም', 'Ammatti beellamni hin jiru', 'ክሳብ ሕጂ ቆጸራ የለን'),
    'Browse Facilities': ('ተቋማትን ያስሱ', 'Dhaabbilee sakatta’i', 'ትካላት ርአ'),
    'Appointment Details': ('የቀጠሮ ዝርዝር', 'Bal’ina beellamaa', 'ዝርዝር ቆጸራ'),
    'Could not load appointments': ('ቀጠሮዎችን መጫን አልተቻለም', 'Beellamoota fe’uu hin dandeenye', 'ቆጸራታት ምጽዓን ኣይተኻእለን'),
    'Select appointment slot': ('ሰዓት ይምረጡ', 'Sa’aatii beellamaa filadhu', 'ሰዓት ቆጸራ ምረጽ'),
    'Confirm booking': ('ቀጠሮ ያረጋግጡ', 'Beellama mirkaneessi', 'ቆጸራ ኣረጋግጽ'),
    'Booking summary': ('የቀጠሮ ማጠቃለያ', 'Cuunfaa beellamaa', 'ጽማቕ ቆጸራ'),
    'Reason for visit (optional)': (
      'የጉብኝት ምክንያት (አማራጭ)',
      'Sababa daawwannaa (dirqama miti)',
      'ምኽንያት ምብጻሕ (ኣማራጺ)',
    ),
    'QR Check-In Ticket': ('የQR መግቢያ ቲኬት', 'Tikeettii QR galmeessaa', 'QR መእተዊ ቲኬት'),

    // Notifications
    'All caught up': ('ሁሉም ታይቷል', 'Hundi dubbifameera', 'ኩሉ ተነቢቡ'),
    'Mark all read': ('ሁሉንም እንደተነበበ ምልክት አድርግ', 'Hunda akka dubbifametti mallatteessi', 'ኩሉ ከም ዝተነበበ ምልክት ግበር'),
    'Unread': ('ያልተነበበ', 'Hin dubbifamne', 'ዘይተነበበ'),
    'Read aloud': ('አንብብ', 'Sagaleedhaan dubbisi', 'ብድምጺ ኣንብብ'),

    // Directions
    'Hospital Directions': ('የሆስፒታል አቅጣጫዎች', 'Kallattii hospitaalaa', 'ኣንፈት ሆስፒታል'),
    'Destination': ('መድረሻ', 'Bakka gahumsaa', 'መብጽሒ'),
    'Starting location': ('የመነሻ አካባቢ', 'Iddoo ka’umsaa', 'መበገሲ ቦታ'),
    'Use location': ('አካባቢ ተጠቀም', 'Iddoo fayyadami', 'ቦታ ተጠቐም'),
    'Change': ('ቀይር', 'Jijjiiri', 'ቀይር'),
    'Live route ready': ('የቀጥታ መንገድ ዝግጁ ነው', 'Daandiin kallattii qophaa’eera', 'ቀጥታዊ መንገዲ ድሉው ኣሎ'),
    'Driving distance': ('የመኪና ርቀት', 'Fageenya konkolaataa', 'ርሕቀት መኪና'),
    'Travel time': ('የጉዞ ጊዜ', 'Yeroo imalaa', 'ግዜ ጉዕዞ'),
    'Refresh route': ('መንገዱን አድስ', 'Daandii haaromsi', 'መንገዲ ኣሐድስ'),
    'Copy Google Maps link': ('የGoogle Maps አገናኝ ቅዳ', 'Liinkii Google Maps garagalchi', 'ሊንክ Google Maps ቅዳሕ'),
  };
}
