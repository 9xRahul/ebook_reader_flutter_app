import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'bloc/ebook_bloc.dart';
import 'bloc/ebook_event.dart';
import 'screens/home_screen.dart';

import 'services/api_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiService.initBaseUrl();
  runApp(const EbookReaderApp());
}

class EbookReaderApp extends StatelessWidget {
  const EbookReaderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<EbookBloc>(
          create: (context) => EbookBloc()..add(FetchEbooks()),
        ),
      ],
      child: MaterialApp(
        title: 'Libiris',
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: const Color(
            0xFF0F2027,
          ), // Deep teal/navy background
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xFF162B34),
            foregroundColor: Colors.white,
            elevation: 0,
          ),
          drawerTheme: const DrawerThemeData(
            backgroundColor: Color(0xFF162B34),
          ),
          cardTheme: const CardThemeData(
            color: Color(0xFF1E3743),
            elevation: 2,
          ),
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFF00ACC1), // Cyan accent
            surface: Color(0xFF1E3743),
            onSurface: Colors.white,
          ),
          useMaterial3: true,
        ),
        home: const HomeScreen(),
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}
