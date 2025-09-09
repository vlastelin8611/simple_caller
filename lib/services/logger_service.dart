import 'dart:io';
import 'dart:developer' as developer;

enum LogLevel { debug, info, warning, error }

class LoggerService {
  static LoggerService? _instance;
  static LoggerService get instance => _instance ??= LoggerService._internal();
  LoggerService._internal();

  late Directory _logsDir;
  late File _logFile;
  
  Future<void> initialize() async {
    try {
      // Создаем папку logs в корне проекта
      final currentDir = Directory.current;
      _logsDir = Directory('${currentDir.path}/logs');
      
      if (!await _logsDir.exists()) {
        await _logsDir.create(recursive: true);
      }

      // Файл с текущей датой
      final now = DateTime.now();
      final dateStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      _logFile = File('${_logsDir.path}/ytalk_$dateStr.log');

      await log(LogLevel.info, 'LoggerService', 'Logger initialized successfully');
      await log(LogLevel.info, 'System', 'App started at ${now.toIso8601String()}');
      await log(LogLevel.info, 'System', 'Working directory: ${currentDir.path}');
      await log(LogLevel.info, 'System', 'Log file: ${_logFile.path}');
    } catch (e) {
      developer.log('Failed to initialize logger: $e', name: 'LoggerService');
    }
  }

  Future<void> log(LogLevel level, String component, String message) async {
    try {
      final now = DateTime.now();
      final timestamp = now.toIso8601String();
      final levelStr = level.name.toUpperCase().padRight(7);
      final componentStr = component.padRight(15);
      
      final logEntry = '[$timestamp] [$levelStr] [$componentStr] $message\n';

      // Пишем в файл
      await _logFile.writeAsString(logEntry, mode: FileMode.append);
      
      // Дублируем в консоль для отладки
      developer.log(message, name: component, level: _getLogLevelValue(level));
      
      // В debug режиме также выводим в stdout
      if (level == LogLevel.error || level == LogLevel.warning) {
        print('[$levelStr] [$componentStr] $message');
      }
    } catch (e) {
      developer.log('Failed to write log: $e', name: 'LoggerService');
    }
  }

  int _getLogLevelValue(LogLevel level) {
    switch (level) {
      case LogLevel.debug:
        return 700;
      case LogLevel.info:
        return 800;
      case LogLevel.warning:
        return 900;
      case LogLevel.error:
        return 1000;
    }
  }

  // Удобные методы для логирования
  Future<void> debug(String component, String message) async {
    await log(LogLevel.debug, component, message);
  }

  Future<void> info(String component, String message) async {
    await log(LogLevel.info, component, message);
  }

  Future<void> warning(String component, String message) async {
    await log(LogLevel.warning, component, message);
  }

  Future<void> error(String component, String message) async {
    await log(LogLevel.error, component, message);
  }

  // Логирование сетевых событий
  Future<void> networkEvent(String event, Map<String, dynamic> data) async {
    final dataStr = data.entries.map((e) => '${e.key}=${e.value}').join(', ');
    await info('Network', '$event: $dataStr');
  }

  // Логирование пользовательских действий
  Future<void> userAction(String action, Map<String, dynamic> data) async {
    final dataStr = data.entries.map((e) => '${e.key}=${e.value}').join(', ');
    await info('UserAction', '$action: $dataStr');
  }

  // Системная информация
  Future<void> systemInfo() async {
    try {
      await info('System', 'Platform: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}');
      await info('System', 'Dart version: ${Platform.version}');
      
      // Информация о сетевых интерфейсах
      final interfaces = await NetworkInterface.list();
      for (final interface in interfaces) {
        await info('Network', 'Interface: ${interface.name}');
        for (final address in interface.addresses) {
          await info('Network', '  Address: ${address.address} (${address.type})');
        }
      }
    } catch (e) {
      await error('System', 'Failed to get system info: $e');
    }
  }

  // Очистка старых логов (оставляем только последние 7 дней)
  Future<void> cleanOldLogs() async {
    try {
      final files = await _logsDir.list().toList();
      final cutoffDate = DateTime.now().subtract(const Duration(days: 7));
      
      for (final file in files) {
        if (file is File && file.path.contains('ytalk_')) {
          final stat = await file.stat();
          if (stat.modified.isBefore(cutoffDate)) {
            await file.delete();
            await info('Logger', 'Deleted old log file: ${file.path}');
          }
        }
      }
    } catch (e) {
      await error('Logger', 'Failed to clean old logs: $e');
    }
  }
}

// Глобальный экземпляр для удобства
final logger = LoggerService.instance;
