import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:ytalk/providers/app_state_provider.dart';
import 'package:ytalk/providers/user_provider.dart';
import 'package:ytalk/providers/chat_provider.dart';
import 'package:ytalk/providers/call_provider.dart';
import 'package:ytalk/providers/language_provider.dart';
import 'package:ytalk/services/logger_service.dart';
import 'package:ytalk/l10n/app_localizations.dart';
import 'package:ytalk/services/database_service.dart';
import 'package:ytalk/services/network_service.dart';
import 'package:ytalk/services/webrtc_service.dart';
import 'package:ytalk/services/notification_service.dart';
import 'package:ytalk/services/audio_service.dart';
import 'package:ytalk/screens/welcome_screen.dart';
import 'package:ytalk/screens/chat_list_screen.dart';
import 'package:ytalk/theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize logger first for debugging
  await LoggerService.instance.initialize();
  await LoggerService.instance.systemInfo();
  await LoggerService.instance.cleanOldLogs();
  
  // Initialize platform-specific database factory first
  await DatabaseService.initializePlatform();
  
  // Initialize services
  await DatabaseService().initialize();
  await NetworkService().initialize();
  await WebRTCService().initialize();
  await NotificationService().initialize();
  await AudioService().initialize();
  
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (context) => AppStateProvider()),
        ChangeNotifierProvider(create: (context) => UserProvider()),
            ChangeNotifierProxyProvider<UserProvider, ChatProvider>(
              create: (context) => ChatProvider(),
              update: (context, userProvider, chatProvider) {
                if (chatProvider != null) {
                  chatProvider.initialize(userProvider);
                  return chatProvider;
                } else {
                  final newChatProvider = ChatProvider();
                  newChatProvider.initialize(userProvider);
                  return newChatProvider;
                }
              },
            ),
        ChangeNotifierProvider(create: (context) => CallProvider()),
        ChangeNotifierProvider(create: (context) => LanguageProvider()),
      ],
      child: Consumer<LanguageProvider>(
        builder: (context, languageProvider, child) {
          return MaterialApp(
            title: 'YTalk',
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: ThemeMode.system,
            locale: languageProvider.currentLocale,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: LanguageProvider.supportedLocales,
            home: const AppRouter(),
            debugShowCheckedModeBanner: false,
          );
        },
      ),
    );
  }
}

class AppRouter extends StatefulWidget {
  const AppRouter({super.key});

  @override
  State<AppRouter> createState() => _AppRouterState();
}

class _AppRouterState extends State<AppRouter> {
  @override
  void initState() {
    super.initState();
    _checkUserSetup();
  }

  void _checkUserSetup() async {
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    await userProvider.loadUserData();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<UserProvider>(
      builder: (context, userProvider, child) {
        if (userProvider.isLoading) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }
        
        if (userProvider.currentUser == null) {
          return const WelcomeScreen();
        }
        
        return const ChatListScreen();
      },
    );
  }
}
