import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../constants.dart';
import 'cart_screen.dart';
import 'chat_screen.dart';
import 'product_screen.dart';
import 'profile_screen.dart';

import '../widgets/custom_text.dart';

class HomeScreen extends StatefulWidget {
  final String username;
  const HomeScreen({super.key, this.username = ''});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  final PageController _pageController = PageController();

  // Index of the Cart page inside the PageView.
  static const int _cartIndex = 1;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  // Lab 3 - ENHANCEMENT 2: Chat is opened from the FloatingActionButton.
  // Lab 6: the FAB now redirects to the real Chat List UI.
  void _openChat() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ChatScreen()),
    );
  }

  /// First name of the logged-in user, passed as route arguments by the
  /// splash / sign-in screen (used as the Profile app-bar title).
  String _firstName(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map && (args['firstName'] ?? '').toString().isNotEmpty) {
      return args['firstName'].toString();
    }
    return widget.username.isNotEmpty ? widget.username : 'Profile';
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          elevation: 2,
          title: (_selectedIndex == 0)
              ? Image.asset('assets/images/app_logo.png', height: 36.h)
              : CustomText(
                  text: (_selectedIndex == _cartIndex)
                      ? 'Cart'
                      : (_selectedIndex == 2)
                      ? _firstName(context)
                      : 'Home',
                  fontSize: 20.sp,
                  fontWeight: FontWeight.w600,
                ),
          actions: [
            IconButton(
              icon: Icon(Icons.settings, size: 24.sp),
              onPressed: () => Navigator.pushNamed(context, '/settings'),
            ),
          ],
        ),
        body: PageView(
          physics: const NeverScrollableScrollPhysics(),
          controller: _pageController,
          children: const <Widget>[
            ProductScreen(),
            // ENHANCEMENT 1: new Cart page rendering the /carts endpoint
            CartScreen(),
            // Lab 4 - ENHANCEMENT 3: profile of the saved user
            ProfileScreen(),
          ],
          onPageChanged: (page) {
            setState(() {
              _selectedIndex = page;
            });
          },
        ),
        // ENHANCEMENT 2: Chat as a FloatingActionButton,
        // hidden while the Cart page is showing.
        floatingActionButton: _selectedIndex == _cartIndex
            ? null
            : FloatingActionButton(
                backgroundColor: kAccent,
                foregroundColor: Colors.black87,
                tooltip: 'Chat',
                onPressed: _openChat,
                child: const Icon(Icons.chat),
              ),
        bottomNavigationBar: BottomNavigationBar(
          showSelectedLabels: false, //selected item
          showUnselectedLabels: false, //unselected item
          onTap: _onTappedBar,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.shopping_bag),
              label: 'Shop',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.shopping_cart),
              label: 'Cart',
            ),
            BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
          ],
          currentIndex: _selectedIndex,
        ),
      ),
    );
  }

  void _onTappedBar(int value) {
    setState(() {
      _selectedIndex = value;
    });
    _pageController.jumpToPage(value);
  }
}
