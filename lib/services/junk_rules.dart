/// Pure rules for deciding what counts as junk. Kept free of IO so it is easy to test.
class JunkRules {
  static const junkExtensions = {
    '.tmp',
    '.temp',
    '.log',
    '.bak',
    '.old',
    '.thumb',
    '.thumbdata',
    '.crdownload',
    '.part',
    '.dmp',
  };

  static const junkDirNames = {
    '.thumbnails',
    '.cache',
    'cache',
    'temp',
    'tmp',
    'lost.dir',
  };

  /// Folders we never look inside: other apps' private data is off limits and mostly unreadable.
  static const skippedTopLevel = {'Android'};

  static String _ext(String name) {
    final i = name.lastIndexOf('.');
    return i <= 0 ? '' : name.substring(i).toLowerCase();
  }

  static String _name(String path) => path.split('/').last;

  static bool isJunkFile(String path) {
    final name = _name(path);
    if (junkExtensions.contains(_ext(name))) return true;
    // Installer files left behind in Downloads.
    if (_ext(name) == '.apk' && path.contains('/Download/')) return true;
    return false;
  }

  /// True when the file sits inside a folder that is clearly a cache/temp folder.
  static bool isInJunkDir(String path) {
    final parts = path.split('/');
    for (var i = 0; i < parts.length - 1; i++) {
      if (junkDirNames.contains(parts[i].toLowerCase())) return true;
    }
    return false;
  }

  static bool isJunk(String path) => isJunkFile(path) || isInJunkDir(path);
}
