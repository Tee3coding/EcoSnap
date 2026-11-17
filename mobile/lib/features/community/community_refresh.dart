import 'package:flutter/foundation.dart';

// Bumped whenever the set of people you can see changes (you blocked or unblocked someone),
// so the Community feed reloads at once instead of showing the old list.
final communityRefresh = ValueNotifier<int>(0);
