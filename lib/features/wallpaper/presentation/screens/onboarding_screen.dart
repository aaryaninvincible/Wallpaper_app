import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/glass_card.dart';
import '../../../../common/widgets/glass_button.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({Key? key}) : super(key: key);

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<OnboardingItem> _items = [
    OnboardingItem(
      title: "LiveWall X",
      description: "A premium, production-ready wallpaper experience inspired by Nothing OS & OneUI.",
      icon: Icons.wallpaper,
      bgUrl: "https://images.unsplash.com/photo-1618005182384-a83a8bd57fbe?w=600",
    ),
    OnboardingItem(
      title: "Liquid Physics",
      description: "Touch your screen to experience fluid, physics-based 3D water ripple waves on your background.",
      icon: Icons.waves,
      bgUrl: "https://images.unsplash.com/photo-1541701494587-cb58502866ab?w=600",
    ),
    OnboardingItem(
      title: "Multi-API Engine",
      description: "Access millions of 4K/8K static and live video wallpapers. Switch providers in a single tap.",
      icon: Icons.api,
      bgUrl: "https://images.unsplash.com/photo-1509198397868-475647b2a1e5?w=600",
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Background Image with heavy blur
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 500),
            child: Container(
              key: ValueKey<int>(_currentPage),
              decoration: BoxDecoration(
                image: DecorationImage(
                  image: NetworkImage(_items[_currentPage].bgUrl),
                  fit: BoxFit.cover,
                  colorFilter: ColorFilter.mode(
                    Colors.black.withOpacity(0.65),
                    BlendMode.darken,
                  ),
                ),
              ),
            ),
          ),
          
          // Page Content
          SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: TextButton(
                    onPressed: () => context.go('/home'),
                    child: const Text(
                      "SKIP",
                      style: TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                ),
                
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    onPageChanged: (page) {
                      setState(() {
                        _currentPage = page;
                      });
                    },
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
                        child: Center(
                          child: GlassCard(
                            padding: const EdgeInsets.all(32.0),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFF073A).withOpacity(0.15),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: const Color(0xFFFF073A).withOpacity(0.3)),
                                  ),
                                  child: Icon(
                                    item.icon,
                                    size: 40,
                                    color: const Color(0xFFFF073A),
                                  ),
                                ),
                                const SizedBox(height: 32),
                                Text(
                                  item.title,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 26,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  item.description,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.7),
                                    fontSize: 15,
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                
                // Indicators & Action Buttons
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 32.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Dots Indicator
                      Row(
                        children: List.generate(_items.length, (index) {
                          final isSelected = _currentPage == index;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            width: isSelected ? 24.0 : 8.0,
                            height: 8.0,
                            margin: const EdgeInsets.symmetric(horizontal: 4.0),
                            decoration: BoxDecoration(
                              color: isSelected ? const Color(0xFFFF073A) : Colors.grey.shade700,
                              borderRadius: BorderRadius.circular(4.0),
                            ),
                          );
                        }),
                      ),
                      
                      // Action Button
                      SizedBox(
                        width: 120,
                        child: GlassButton(
                          onTap: () {
                            if (_currentPage == _items.length - 1) {
                              context.go('/home');
                            } else {
                              _pageController.nextPage(
                                duration: const Duration(milliseconds: 400),
                                curve: Curves.easeInOut,
                              );
                            }
                          },
                          borderRadius: 30,
                          child: Text(
                            _currentPage == _items.length - 1 ? "START" : "NEXT",
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class OnboardingItem {
  final String title;
  final String description;
  final IconData icon;
  final String bgUrl;

  OnboardingItem({
    required this.title,
    required this.description,
    required this.icon,
    required this.bgUrl,
  });
}
