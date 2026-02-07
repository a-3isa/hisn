// lib/data/adhkar_data.dart
// Static data for Adhkar categories to override DB values

/// Map of Category ID to Names (Arabic and English)
/// Used to display category names from code instead of database
const Map<int, Map<String, String>> adhkarCategoryNames = {
  1: {'ar': 'أذكار الصباح', 'en': 'Words of remembrance for morning'},
  2: {'ar': 'أذكار المساء', 'en': 'Words of remembrance for evening'},
  3: {
    'ar': 'أذكار الاستيقاظ من النوم',
    'en': 'supplications for when you wake up',
  },
  4: {'ar': 'أذكار النوم', 'en': 'What to say before sleeping'},
  5: {
    'ar': 'دعاء الخروج من الخلاء',
    'en': 'Invocation for leaving the restroom',
  },
  6: {'ar': 'الذكر قبل الوضوء', 'en': 'What to say before performing ablution'},
  7: {
    'ar': 'الذكر بعد الفراغ من الوضوء',
    'en': 'What to say upon completing ablution',
  },
  8: {
    'ar': 'الذكر عند الخروج من المنزل',
    'en': 'What to say when leaving the home',
  },
  9: {
    'ar': 'الذكر عند دخول المنزل',
    'en': 'What to say when entering the home',
  },
  10: {
    'ar': 'دعاء الذهاب إلى المسجد',
    'en': 'Invocation for going to the mosque',
  },
  11: {'ar': 'دعاء دخول المسجد', 'en': 'Invocation for entering the mosque'},
  12: {
    'ar': 'دعاء الخروج من المسجد',
    'en': 'Invocation for leaving the mosque',
  },
  13: {
    'ar': 'أذكار الآذان',
    'en': 'What to say upon hearing the Athan (call to prayer)',
  },
  14: {'ar': 'دعاء ُلبْس الثوب', 'en': 'Invocation when getting dressed'},
  15: {
    'ar': 'دعاء ُلبْس الثوب الجديد',
    'en': 'Invocation when putting on new clothes',
  },
  16: {
    'ar': 'الدعاء لمن لبس ثوبا جديدا',
    'en': 'Invocations for someone who has put on new clothes',
  },
  17: {'ar': 'ما يقول إذا وضع ثوبه', 'en': 'What to say when undressing'},
  18: {
    'ar': 'دعاء الاستفتاح',
    'en': 'Invocations for the beginning of the prayer',
  },
  19: {
    'ar': 'دعاء الركوع',
    'en': 'Invocations during Ruki\' (bowing in prayer)',
  },
  20: {
    'ar': 'دعاء الرفع من الركوع',
    'en': 'Invocations for rising from the Ruki\'',
  },
  21: {'ar': 'دعاء السجود', 'en': 'Invocations during Sujood'},
  22: {
    'ar': 'دعاء الجلسة بين السجدتين',
    'en': 'Invocations for sitting between two prostrations',
  },
  23: {
    'ar': 'دعاء سجود التلاوة',
    'en': 'Supplications for prostrating due to recitation of the Qur\'an',
  },
  24: {'ar': 'التشهد', 'en': 'Invocation for At-Tashahhud (sitting in prayer)'},
  25: {
    'ar': 'الصلاة على النبي بعد التشهد',
    'en': 'How to recite blessings on the Prophet after the Tashahhud',
  },
  26: {
    'ar': 'الدعاء بعد التشهد الأخير قبل السلام',
    'en': 'Invocations after the final Tash-ahhud and before ending the prayer',
  },
  27: {
    'ar': 'الأذكار بعد السلام من الصلاة',
    'en': 'What to say after completing the prayer',
  },
  28: {
    'ar': 'دعاء صلاة الاستخارة',
    'en': 'Istikharah (seeking Allah\'s Counsel)',
  },
  29: {
    'ar': 'الدعاء إذا تقلب ليلا',
    'en': 'Invocation to say if you stir in the night',
  },
  30: {
    'ar': 'دعاء الفزع في النوم و من بُلِيَ بالوحشة',
    'en':
        'What to say if you are afraid to go to sleep or feel lonely and depressed',
  },
  31: {
    'ar': 'ما يفعل من رأى الرؤيا أو الحلم',
    'en': 'What to do if you have a bad dream or nightmare',
  },
  32: {
    'ar': 'دعاء قنوت الوتر',
    'en': 'Invocations for Qunut in the Witr prayer',
  },
  33: {
    'ar': 'الذكر عقب السلام من الوتر',
    'en': 'What to say immediately following the Witr prayer',
  },
  34: {
    'ar': 'دعاء الهم والحزن',
    'en': 'Invocations in times of worry and grief',
  },
  35: {'ar': 'دعاء الكرب', 'en': 'Invocations for anguish'},
  36: {
    'ar': 'دعاء لقاء العدو و ذي السلطان',
    'en': 'Invocations for when you meet an adversary or a powerful ruler.',
  },
  37: {
    'ar': 'دعاء من خاف ظلم السلطان',
    'en': 'Invocations against the oppression of rulers',
  },
  38: {'ar': 'الدعاء على العدو', 'en': 'Invocation against an enemy'},
  39: {
    'ar': 'ما يقول من خاف قوما',
    'en': 'What to say if you fear people may harm you',
  },
  40: {
    'ar': 'دعاء من أصابه وسوسة في الإيمان',
    'en': 'Invocations for if you are stricken by in your faith',
  },
  41: {'ar': 'دعاء قضاء الدين', 'en': 'Invocations for the setting of a debt'},
  42: {
    'ar': 'دعاء الوسوسة في الصلاة و القراءة',
    'en':
        'Invocation against the distractions of Satan during the prayer and recitation of the Quran',
  },
  43: {
    'ar': 'دعاء من استصعب عليه أمر',
    'en': 'Invocation for when you find something becoming difficult for you',
  },
  44: {
    'ar': 'ما يقول ويفعل من أذنب ذنبا',
    'en': 'What to say and do if you commit a sin',
  },
  45: {
    'ar': 'دعاء طرد الشيطان و وساوسه',
    'en': 'Invocations against the Devil and his promptings',
  },
  46: {
    'ar': 'الدعاء حينما يقع ما لا يرضاه أو ُ غلب على أمره',
    'en':
        'Invocation for when something you dislike happens, or for when you fail to achieve what you attempt to do',
  },
  47: {
    'ar': 'ﺗﻬنئة المولود له وجوابه',
    'en': 'Congratulations for new parents and how they should respond',
  },
  48: {
    'ar': 'ما يعوذ به الأولاد',
    'en': 'How to seek Allah\'s protection for children',
  },
  49: {
    'ar': 'الدعاء للمريض في عيادته',
    'en': 'Invocations for visiting the sick',
  },
  50: {'ar': 'فضل عيادة المريض', 'en': 'The reward for visiting the sick'},
  51: {
    'ar': 'دعاء المريض الذي يئس من حياته',
    'en': 'Invocations of the terminal ill',
  },
  52: {
    'ar': 'تلقين المحتضر',
    'en': 'What to encourage the dying person to say',
  },
  53: {
    'ar': 'دعاء من أصيب بمصيبة',
    'en': 'Invocation for when tragedy strikes',
  },
  54: {
    'ar': 'الدعاء عند إغماض الميت',
    'en': 'Invocation for closing the eyes of the dead',
  },
  55: {
    'ar': 'الدعاء للميت في الصلاة عليه',
    'en': 'Invocations for the dead in the Funeral prayer',
  },
  56: {
    'ar': 'الدعاء للفرط في الصلاة عليه',
    'en': 'Invocations for a child in the Funeral prayer',
  },
  57: {'ar': 'دعاء التعزية', 'en': 'Invocation for the bereaved'},
  58: {
    'ar': 'الدعاء عند إدخال الميت القبر',
    'en': 'Invocation to be recited when placing the dead in his grave',
  },
  59: {
    'ar': 'الدعاء بعد دفن الميت',
    'en': 'Invocation to be recited after burying the dead',
  },
  60: {'ar': 'دعاء زيارة القبور', 'en': 'Invocation for visiting the graves'},
  61: {'ar': 'دعاء الريح', 'en': 'Invocations for when the wind blows'},
  62: {'ar': 'دعاء الرعد', 'en': 'Invocation for when it thunder'},
  63: {'ar': 'من أدعية الاستسقاء', 'en': 'Some invocations for rain'},
  64: {'ar': 'الدعاء إذا نزل المطر', 'en': 'Invocation for when it rains'},
  65: {'ar': 'الذكر بعد نزول المطر', 'en': 'Supplication after it rains'},
  66: {
    'ar': 'من أدعية الاستصحاء',
    'en': 'Invocation for the withholding of the rain',
  },
  67: {'ar': 'دعاء رؤية الهلال', 'en': 'Invocation for sighting the new moon'},
  68: {
    'ar': 'الدعاء عند إفطار الصائم',
    'en': 'Invocations for breaking the fast',
  },
  69: {'ar': 'الدعاء قبل الطعام', 'en': 'Invocations before eating'},
  70: {'ar': 'الدعاء عند الفراغ من الطعام', 'en': 'Invocations after eating'},
  71: {
    'ar': 'دعاء الضيف لصاحب الطعام',
    'en': 'A dinner guest\'s invocation for his host',
  },
  72: {
    'ar': 'التعريض بالدعاء لطلب الطعام أو الشراب',
    'en': 'Invocation for someone who gives you drink or offers it to you',
  },
  73: {
    'ar': 'الدعاء إذا أفطر عند أهل بيت',
    'en':
        'Invocation for a family who invites you to break your fast with them',
  },
  74: {
    'ar': 'دعاء الصائم إذا حضر الطعام ولم يفطر',
    'en':
        'Invocation for someone who offers you food when you are fasting, which you decline',
  },
  75: {
    'ar': 'ما يقول الصائم إذا سابه أحد',
    'en': 'What to say when you are fasting and someone is rude to you',
  },
  76: {
    'ar': 'الدعاء عند رؤية باكورة الثمر',
    'en': 'Invocation for when you see the first dates of the season',
  },
  77: {'ar': 'دعاء العطاس', 'en': 'Invocation for sneezing'},
  78: {
    'ar': 'ما يقال للكافر إذا عطس فحمد الله',
    'en': 'What to say to the disbeliever if he sneezes and praises Allah',
  },
  79: {'ar': 'الدعاء للمتزوج', 'en': 'Invocation for the groom'},
  80: {
    'ar': 'دعاء المتزوج و شراء الدابة',
    'en':
        'The groom’s supplication on the wedding night or when buying an animal',
  },
  81: {
    'ar': 'الدعاء قبل إتيان الزوجة',
    'en': 'Invocation to be recited before intercourse',
  },
  82: {'ar': 'دعاء الغضب', 'en': 'Invocation for anger'},
  83: {
    'ar': 'دعاء من رأى مبتلى',
    'en': 'What to say if you see someone afflicted by misfortune',
  },
  84: {
    'ar': 'ما يقال في اﻟﻤﺠلس',
    'en': 'What to say while sitting in an assembly',
  },
  85: {
    'ar': 'كفارة اﻟﻤﺠلس',
    'en': 'The Expiation of Assembly - Kaffaratul-Majlis',
  },
  86: {
    'ar': 'الدعاء لمن قال غفر الله لك',
    'en': 'vocation for someone who says: May Allah forgive you',
  },
  87: {
    'ar': 'الدعاء لمن صنع إليك معروفا',
    'en': 'Invocation for someone who does good to you',
  },
  88: {
    'ar': 'ما يعصم الله به من الدجال',
    'en': 'Invocation for Allah\'s protection from the False Messiah',
  },
  89: {
    'ar': 'الدعاء لمن قال إني أحبك في الله',
    'en':
        'Invocation for someone who tells you I love you for the sake of Allah',
  },
  90: {
    'ar': 'الدعاء لمن عرض عليك ماله',
    'en': 'Invocation for someone who offers you a share of his wealth',
  },
  91: {
    'ar': 'الدعاء لمن أقرض عند القضاء',
    'en':
        'Invocation (upon receipt of the loan) for someone who lends you money',
  },
  92: {'ar': 'دعاء الخوف من الشرك', 'en': 'Invocation for fear of Shirk'},
  93: {
    'ar': 'الدعاء لمن قال بارك الله فيك',
    'en': 'Invocation for someone who tells you: May Allah bless you',
  },
  94: {'ar': 'دعاء كراهية الطيرة', 'en': 'Invocation against evil portent'},
  95: {
    'ar': 'دعاء الركوب',
    'en': 'Invocation for riding in a vehicle or on an animal',
  },
  96: {'ar': 'دعاء السفر', 'en': 'Invocation for traveling'},
  97: {
    'ar': 'دعاء دخول القرية أو البلدة',
    'en': 'Invocation for entering a town or city',
  },
  98: {'ar': 'دعاء دخول السوق', 'en': 'Invocation for entering a market'},
  99: {
    'ar': 'الدعاء إذا تعس المركوب',
    'en': 'Invocation for when your vehicle or mount begins to fail',
  },
  100: {
    'ar': 'دعاء المسافر للمقيم',
    'en': ' The traveler\'s invocation for the one he leaves behind',
  },
  101: {
    'ar': 'دعاء المقيم للمسافر',
    'en': 'The resident\'s invocations for the traveler',
  },
  102: {
    'ar': 'التكبير و التسبيح في سير السفر',
    'en': 'Glorifying and magnifying Allah on the journey',
  },
  103: {
    'ar': 'دعاء المسافر إذا أسحر',
    'en': 'The traveler\'s invocation at dawn',
  },
  104: {
    'ar': 'الدعاء إذا نزل مترلا في سفر أو غيره',
    'en': 'Invocation for a layover (stopping along the way) on the journey',
  },
  105: {
    'ar': 'ذكر الرجوع من السفر',
    'en': 'What to say upon returning from a Journey',
  },
  106: {
    'ar': 'ما يقول من أتاه أمر يسره أو يكرهه',
    'en': 'What to say if something happens to please you or to displease you',
  },
  107: {
    'ar': 'فضل الصلاة على النبي صلى الله عليه و سلم',
    'en':
        'The excellence of asking for Allah\'s blessings upon the Prophet pbuh',
  },
  108: {'ar': 'إفشاء السلام', 'en': 'spreading the greetings of Salam (Peace)'},
  109: {
    'ar': 'كيف يرد السلام على الكافر إذا سلم',
    'en': 'How to reply to a disbeliever if he says Salam to you',
  },
  110: {
    'ar': 'الدُّعاءُ عِنْدَ سَمَاعِ صِياحِ الدِّيكِ ونَهِيقِ الْحِمَارِ',
    'en': 'Invocation upon hearing the cock\'s crow or the bray of a donkey',
  },
  111: {
    'ar': 'دعاء نباح الكلاب بالليل',
    'en': 'Invocation upon hearing a dog barking in the night',
  },
  112: {
    'ar': 'الدعاء لمن سببته',
    'en': 'Invocation for someone you have spoken ill to',
  },
  113: {
    'ar': 'ما يقول المسلم إذا مدح المسلم',
    'en': 'How a Muslim should praise another Muslim',
  },
  114: {
    'ar': 'ما يقول المسلم إذا زكي',
    'en': 'What a Muslim should say when he is praised',
  },
  115: {
    'ar': 'كيف يلبي المحرم في الحج أو العمرة ؟',
    'en': 'The pilgrim\'s announcement of his arrival for Hajj or Umrah',
  },
  116: {
    'ar': 'التكبير إذا أتى الركن الأسود',
    'en': 'Saying Allahu Akbar when passing the Black Stone',
  },
  117: {
    'ar': 'الدعاء بين الركن اليماني والحجر الأسود',
    'en':
        'Invocation to be recited between the Yemenite Corner and the Black Stone',
  },
  118: {
    'ar': 'دعاء الوقوف على الصفا والمروة',
    'en': 'Invocation to be recited while standing at Safa and Marwah',
  },
  119: {
    'ar': 'الدعاء يوم عرفة',
    'en': 'Invocation to be recited on the Day of Arafat',
  },
  120: {
    'ar': 'الذكر عند المشعر الحرام',
    'en': 'Supplication to be recited at the sacred area of Muzdalifah',
  },
  121: {
    'ar': 'التكبير عند رمي الجمار مع كل حصاة',
    'en': 'Saying Allahu Akbar while stoning the three pillars at Mina',
  },
  122: {
    'ar': 'دعاء التعجب والأمر السار',
    'en': 'What to say when surprised or startled',
  },
  123: {
    'ar': 'ما يفعل من أتاه أمر يسره',
    'en': 'What to say when something that pleases you happens',
  },
  124: {
    'ar': 'ما يقول من أحس وجعا في جسده',
    'en': 'What to say when you feel a pain in your body',
  },
  125: {
    'ar': 'دعاء من خشي أن يصيب شيئا بعينه',
    'en':
        'What to say when you fear you may afflict something with the evil eye',
  },
  126: {
    'ar': 'ما يقال عند الفزع',
    'en': 'What to say when you feel frightened',
  },
  127: {
    'ar': 'ما يقول عند الذبح أو النحر',
    'en': 'What to say when slaughtering or sacrificing an animal',
  },
  128: {
    'ar': 'ما يقول لرد كيد مردة الشياطين',
    'en': 'What to say to foil the devil\'s plots',
  },
  129: {'ar': 'الاستغفار و التوبة', 'en': 'Repentance and seeking forgiveness'},
  130: {
    'ar': 'فضل التسبيح و التحميد، و التهليل، و التكبير',
    'en': 'The excellence of remembering Allah',
  },
  131: {'ar': 'كيف كان النبي يسبح؟', 'en': 'How the Prophet glorified Allah'},
  132: {
    'ar': 'من أنواع الخير والآداب الجامعة',
    'en': 'Types of goodness and good etiquette for community life',
  },
  133: {'ar': 'دعاء دخول الخلاء', 'en': 'Invocation for entering the restroom'},
};
