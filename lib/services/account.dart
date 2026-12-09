class Account {
  static String uid = 'guest';

  static void set(String? id) => uid = (id == null || id.isEmpty) ? 'guest' : id;

  static String key(String name) => '$uid:$name';
}
