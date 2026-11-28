/// Asset-free racer avatars for Phase 1.
///
/// Puli artwork (docs/04-brand-guide.md §4) replaces these emoji in Phase 2;
/// the `id` is the stable contract, so stored profiles keep working.
class AvatarOption {
  const AvatarOption({required this.id, required this.emoji});

  final String id;
  final String emoji;
}

class Avatars {
  const Avatars._();

  static const String defaultId = 'av_puli';

  static const List<AvatarOption> all = <AvatarOption>[
    AvatarOption(id: 'av_puli', emoji: '🐯'),
    AvatarOption(id: 'av_rocket', emoji: '🚀'),
    AvatarOption(id: 'av_bolt', emoji: '⚡'),
    AvatarOption(id: 'av_flag', emoji: '🏁'),
    AvatarOption(id: 'av_star', emoji: '⭐'),
    AvatarOption(id: 'av_lion', emoji: '🦁'),
    AvatarOption(id: 'av_panda', emoji: '🐼'),
    AvatarOption(id: 'av_owl', emoji: '🦉'),
  ];

  static String emojiFor(String id) {
    for (final AvatarOption option in all) {
      if (option.id == id) return option.emoji;
    }
    return all.first.emoji;
  }
}
