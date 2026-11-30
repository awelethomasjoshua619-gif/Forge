enum IronReaction {
  forge(
    id: 'forge',
    label: 'FORGE',
    description: 'Standard held & executed',
    svgAsset: 'assets/icons/flame.svg',
  ),
  respect(
    id: 'respect',
    label: 'RESPECT',
    description: 'Brotherhood respect & honor',
    svgAsset: 'assets/icons/swords.svg',
  ),
  gains(
    id: 'gains',
    label: 'GAINS',
    description: 'Physical & discipline victory',
    svgAsset: 'assets/icons/dumbbell.svg',
  ),
  wisdom(
    id: 'wisdom',
    label: 'WISDOM',
    description: 'Mindset & strategic insight',
    svgAsset: 'assets/icons/brain.svg',
  ),
  stand(
    id: 'stand',
    label: 'STAND',
    description: 'Got your back, brother',
    svgAsset: 'assets/icons/shield.svg',
  );

  final String id;
  final String label;
  final String description;
  final String svgAsset;

  const IronReaction({
    required this.id,
    required this.label,
    required this.description,
    required this.svgAsset,
  });

  static IronReaction fromId(String? id) {
    if (id == null) return IronReaction.forge;
    return IronReaction.values.firstWhere(
      (r) => r.id == id,
      orElse: () => IronReaction.forge,
    );
  }
}
