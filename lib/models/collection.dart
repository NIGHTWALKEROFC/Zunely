class Collection {
  final String id;
  final String kind;
  final String title;
  final String subtitle;
  final String art;

  const Collection({
    required this.id,
    required this.kind,
    required this.title,
    this.subtitle = '',
    this.art = '',
  });

  bool get isAlbum => kind == 'album';
}
