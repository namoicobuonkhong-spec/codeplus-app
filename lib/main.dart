import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'cart.dart';
import 'models.dart';
import 'screens/cart_screen.dart';
import 'screens/home_screen.dart';
import 'screens/library_screen.dart';
import 'screens/me_screen.dart';
import 'theme.dart';

AppConfig appConfig = AppConfig.fallback();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent));
  await Cart.I.load();
  Api.I.config().then((c) => appConfig = c).catchError((_) => appConfig);
  runApp(const CodePlusApp());
}

class CodePlusApp extends StatelessWidget {
  const CodePlusApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CodePlus Sách',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const Shell(),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => ShellState();
}

class ShellState extends State<Shell> {
  int tab = 0;
  void go(int i) => setState(() => tab = i);

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onOpenLibrary: () => go(1)),
      const LibraryScreen(),
      CartScreen(onShop: () => go(1)),
      const MeScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: tab, children: pages),
      bottomNavigationBar: AnimatedBuilder(
        animation: Cart.I,
        builder: (context, _) => NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: go,
          destinations: [
            const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Trang chủ'),
            const NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book_rounded), label: 'Thư viện'),
            NavigationDestination(
              icon: Badge(isLabelVisible: Cart.I.count > 0, label: Text('${Cart.I.count}'), child: const Icon(Icons.shopping_cart_outlined)),
              selectedIcon: Badge(isLabelVisible: Cart.I.count > 0, label: Text('${Cart.I.count}'), child: const Icon(Icons.shopping_cart_rounded)),
              label: 'Giỏ hàng',
            ),
            const NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Của tôi'),
          ],
        ),
      ),
    );
  }
}
