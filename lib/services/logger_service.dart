class LoggerService {

  /// Print log to the diagnostic output console.
  static Future<void> log(String message, {String level = 'INFO', Object? error, StackTrace? stackTrace}) async {
    final now = DateTime.now().toIso8601String();
    final logLine = '[$now] [$level] $message${error != null ? ' | Error: $error' : ''}${stackTrace != null ? '\n$stackTrace' : ''}\n';
    
    print(logLine);
  }

  static Future<void> info(String message) => log(message, level: 'INFO');
  
  static Future<void> warning(String message) => log(message, level: 'WARNING');
  
  static Future<void> error(String message, [Object? error, StackTrace? stackTrace]) => 
      log(message, level: 'ERROR', error: error, stackTrace: stackTrace);

  static Future<String> readLogs() async {
    return 'File logging is disabled.';
  }

  static Future<void> clearLogs() async {
    // No-op
  }
}
