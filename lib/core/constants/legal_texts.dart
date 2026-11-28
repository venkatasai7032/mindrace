/// Plain-language privacy + terms summaries, written for a parent reading on a
/// phone in a hurry. Telugu first-class, not a machine translation.
///
/// The full legal documents are published in Phase 9; this screen must still be
/// truthful today (it describes exactly what the code does).
class LegalTexts {
  const LegalTexts._();

  static List<String> privacyBullets(String languageCode) =>
      languageCode == 'te' ? _privacyTe : _privacyEn;

  static List<String> termsBullets(String languageCode) =>
      languageCode == 'te' ? _termsTe : _termsEn;

  static const List<String> _privacyEn = <String>[
    'We store only what the daily lap needs: your child\'s nickname, class, medium, avatar, answers, XP, coins and streak — plus your email for receipts and support.',
    'We never collect photos, contacts, location, microphone, camera or advertising ID. No ads are shown to your child.',
    'Other students can see a racer nickname on a leaderboard only if you allowed it. Never a real name or photo.',
    'Data is stored with Google Firebase (Mumbai region) and encrypted in transit. Access is limited to your parent account.',
    'You can erase everything from this screen at any time. Child data is deleted within 30 days; billing records are kept for 8 years as Indian tax law requires.',
    'Questions, corrections or complaints: grievance@mindrace.in',
  ];

  static const List<String> _privacyTe = <String>[
    'దినసరి lap కి కావలసినవి మాత్రమే నిల్వ చేస్తాము: మీ పిల్లల nickname, class, medium, avatar, జవాబులు, XP, coins, streak — అలాగే receipts మరియు support కోసం మీ email.',
    'ఫోటోలు, contacts, location, microphone, camera లేదా advertising ID మేము ఎప్పటికీ సేకరించము. మీ పిల్లలకు ads చూపించము.',
    'మీరు అనుమతి ఇస్తే తప్ప, ఇతర విద్యార్థులు leaderboard లో racer nickname చూడలేరు. అసలు పేరు లేదా ఫోటో ఎప్పటికీ కనిపించదు.',
    'డేటా Google Firebase (Mumbai region) లో నిల్వ ఉంటుంది, ప్రయాణంలో encrypt అవుతుంది. Access మీ parent account కి మాత్రమే.',
    'ఇక్కడి నుంచి ఎప్పుడైనా అన్నీ తొలగించవచ్చు. పిల్లల డేటా 30 రోజుల్లో తొలగించబడుతుంది; billing records మాత్రం Indian tax law ప్రకారం 8 సంవత్సరాలు ఉంచుతాము.',
    'ప్రశ్నలు, సవరణలు లేదా ఫిర్యాదులకు: grievance@mindrace.in',
  ];

  static const List<String> _termsEn = <String>[
    'MindRace is a study-habit app for students in classes 6–10. It is not a school, a coaching centre, or a guarantee of marks.',
    'Rewards are virtual. Coins and badges have no cash value and cannot be exchanged for money.',
    'The account belongs to the parent or guardian. One subscription covers up to three children.',
    'Billing is handled by Google Play. You can cancel any time from Play Store → Subscriptions and keep access until the paid period ends.',
    'Do not attempt to break, copy or resell the app or its question bank. Accounts used to attack the service or other users can be suspended.',
    'This is a summary. The full Terms and Privacy Policy are published before public launch (Phase 9).',
  ];

  static const List<String> _termsTe = <String>[
    'MindRace అనేది 6–10 తరగతుల విద్యార్థులకు అలవాటు (habit) యాప్. ఇది పాఠశాల కాదు, ట్యూషన్ సెంటర్ కాదు, మార్కుల హామీ కాదు.',
    'రివార్డులు అన్నీ virtual. Coins మరియు badges కి నగదు విలువ లేదు, డబ్బుకు మార్చుకోలేరు.',
    'ఖాతా తల్లిదండ్రుల/గార్డియన్ పేరుతో ఉంటుంది. ఒక subscription తో ముగ్గురు పిల్లల వరకు వాడుకోవచ్చు.',
    'బిల్లింగ్ Google Play ద్వారా జరుగుతుంది. Play Store → Subscriptions లో ఎప్పుడైనా cancel చేయవచ్చు; చెల్లించిన కాలం వరకు యాప్ వాడవచ్చు.',
    'యాప్ లేదా ప్రశ్నల నిల్వను దెబ్బతీయడం, కాపీ చేయడం, అమ్మడం చేయకండి. సేవను లేదా ఇతర యూజర్లను దాడి చేయడానికి వాడిన ఖాతాలను నిలిపివేయవచ్చు.',
    'ఇది సంక్షిప్త సారాంశం. పూర్తి Terms మరియు Privacy Policy పబ్లిక్ లాంచ్ (Phase 9) ముందు ప్రచురిస్తాము.',
  ];
}
