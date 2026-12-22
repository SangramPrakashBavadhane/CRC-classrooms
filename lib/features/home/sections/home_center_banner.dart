import 'package:flutter/material.dart';

import '../../../core/app_theme.dart';
import 'home_feature_list_section.dart';

/// Center rectangular box on Home: circular carousel supporting BOTH:
/// - Touch / drag swiping (Android, iOS, Web)
/// - Clickable Left/Right arrows + clickable dots (Laptop / Desktop / Web)
/// Styled with the Soft Periwinkle → Lavender Hero Gradient from the design guide.
class HomeCenterBanner extends StatefulWidget {
  final List<HomeFeatureItem> items;

  const HomeCenterBanner({
    super.key,
    required this.items,
  });

  @override
  State<HomeCenterBanner> createState() => _HomeCenterBannerState();
}

class _HomeCenterBannerState extends State<HomeCenterBanner> {
  static const int _loopMultiplier = 1000;

  late PageController _controller;
  int _activeIndex = 0;

  static const List<(Color iconColor, Color bgColor)> _palette = [
    (AppTheme.blueIcon, AppTheme.blueBg),
    (AppTheme.emeraldIcon, AppTheme.emeraldBg),
    (AppTheme.amberIcon, AppTheme.amberBg),
    (AppTheme.purpleIcon, AppTheme.purpleBg),
  ];

  @override
  void initState() {
    super.initState();
    _initController();
  }

  void _initController() {
    final len = widget.items.length;
    final initialPage = len > 1 ? len * _loopMultiplier : 0;
    _controller = PageController(initialPage: initialPage);
    _activeIndex = 0;
  }

  @override
  void didUpdateWidget(covariant HomeCenterBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length) {
      _controller.dispose();
      _initController();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goPrevious() {
    if (widget.items.length <= 1 || !_controller.hasClients) return;
    _controller.previousPage(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _goNext() {
    if (widget.items.length <= 1 || !_controller.hasClients) return;
    _controller.nextPage(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _goToDot(int targetIndex) {
    final len = widget.items.length;
    if (len <= 1 || !_controller.hasClients) return;
    final currentPage = _controller.page?.round() ?? len * _loopMultiplier;
    final currentMod = currentPage % len;
    final diff = targetIndex - currentMod;
    if (diff == 0) return;
    _controller.animateToPage(
      currentPage + diff,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;

    if (items.isEmpty) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        height: 215,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: AppTheme.heroBannerGradient,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.borderHero),
          boxShadow: const [AppTheme.softCardShadow],
        ),
        alignment: Alignment.center,
        child: const Text(
          'No options enabled for your role.',
          style: TextStyle(color: AppTheme.textMuted, fontSize: 14),
        ),
      );
    }

    final isLooping = items.length > 1;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      height: 215,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: AppTheme.heroBannerGradient,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderHero),
        boxShadow: const [AppTheme.softCardShadow],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: isLooping ? null : 1,
                  onPageChanged: (page) {
                    setState(() => _activeIndex = page % items.length);
                  },
                  itemBuilder: (_, index) {
                    final modIdx = index % items.length;
                    final item = items[modIdx];
                    final (iconColor, bgColor) =
                        _palette[modIdx % _palette.length];

                    return InkWell(
                      onTap: item.onTap,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          isLooping ? 56 : 22,
                          20,
                          isLooping ? 56 : 22,
                          8,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                color: bgColor,
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: const [AppTheme.softCardShadow],
                              ),
                              child: Icon(
                                item.icon,
                                size: 26,
                                color: iconColor,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item.title,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: AppTheme.primaryBlueGradient,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'Open',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      SizedBox(width: 4),
                                      Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 14,
                                        color: Colors.white,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              item.subtitle,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (isLooping)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (int i = 0; i < items.length; i++)
                        GestureDetector(
                          onTap: () => _goToDot(i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: i == _activeIndex ? 22 : 7,
                            height: 7,
                            decoration: BoxDecoration(
                              gradient: i == _activeIndex
                                  ? AppTheme.tealEmeraldGradient
                                  : null,
                              color: i == _activeIndex
                                  ? null
                                  : AppTheme.borderHero,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
          if (isLooping) ...[
            Positioned(
              left: 10,
              top: 0,
              bottom: 16,
              child: Center(
                child: _CarouselArrowButton(
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Previous',
                  onTap: _goPrevious,
                ),
              ),
            ),
            Positioned(
              right: 10,
              top: 0,
              bottom: 16,
              child: Center(
                child: _CarouselArrowButton(
                  icon: Icons.chevron_right_rounded,
                  tooltip: 'Next',
                  onTap: _goNext,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CarouselArrowButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _CarouselArrowButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surfaceWhite,
      shape: const CircleBorder(
        side: BorderSide(color: AppTheme.borderLight),
      ),
      elevation: 0,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(icon, size: 22, color: AppTheme.blueIcon),
          ),
        ),
      ),
    );
  }
}
