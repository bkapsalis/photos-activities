import 'package:flutter/material.dart';
import '../../../core/data/mock_data.dart';
import '../../../core/services/firestore_service.dart';
import '../../../core/utils/photo_search.dart';
import '../../../core/utils/photo_sorting.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/shared_widgets.dart';
import '../../../core/widgets/upload_access.dart';
import '../../auth/account_button.dart';
import '../../auth/upgrade_account_screen.dart';
import '../../profile/profile_screen.dart';
import '../../explore/explore_view.dart';
import '../../safety/blocked_photos_notice.dart';
import '../../map/photo_map_view.dart';
import '../../../core/utils/permissions.dart';
import '../../../core/services/analytics_service.dart';
import '../../../core/services/view_mode_service.dart';
import 'delete_location_dialog.dart';
import 'home_sheets.dart';
import 'location_tab_bar.dart';
import 'map_toggle.dart';
import 'photo_feed_view.dart';
import 'photo_masonry_grid.dart';
import 'search_elsewhere.dart';
import 'view_mode_toggle_button.dart';

class MobileHomeLayout extends StatefulWidget {
  final int selectedCategoryIndex;
  final ValueChanged<int> onCategoryChanged;
  final String? selectedLocation;
  final ValueChanged<String?> onLocationChanged;
  final PhotoViewMode viewMode;
  final VoidCallback onViewModeToggled;

  /// Changes whenever another page asks for a particular location tab (see
  /// FeedNavigator). The tab itself arrives in [selectedCategoryIndex] and
  /// [selectedLocation]; this is the cue to show the plain feed for it.
  final int showFeedRequests;

  /// The photo the carousel should centre on for that request.
  final String? focusPhotoId;
  final Function(String photoId)? onPhotoTap;
  final Function(String locationName)? onChatTap;

  const MobileHomeLayout({
    super.key,
    required this.selectedCategoryIndex,
    required this.onCategoryChanged,
    required this.selectedLocation,
    required this.onLocationChanged,
    required this.viewMode,
    required this.onViewModeToggled,
    this.showFeedRequests = 0,
    this.focusPhotoId,
    this.onPhotoTap,
    this.onChatTap,
  });

  @override
  State<MobileHomeLayout> createState() => _MobileHomeLayoutState();
}

class _MobileHomeLayoutState extends State<MobileHomeLayout> {
  String _searchQuery = '';
  final _searchController = TextEditingController();

  /// Lets the Home tab scroll the feed back to the top.
  final _feedScrollController = ScrollController();

  /// The whole screen's scroll, header included; see [_scrollableBelowHeight].
  final _pageScrollController = ScrollController();

  /// Below this height (a phone held sideways) the header scrolls away.
  /// Every phone held upright is taller.
  static const _scrollableBelowHeight = 500.0;

  /// Whether the screen was short at the last layout, so turning the phone
  /// is noticed once rather than on every rebuild.
  bool _short = false;

  /// Home is the only tab with a screen of its own. Profile opens as a pushed
  /// route and Explore/Map have nothing to show yet, so this stays 0 except
  /// while one of those is genuinely selected.
  int _navIndex = 0;

  /// Set while the map is showing: where a second tap on Map goes back to.
  MapReturnPoint<int>? _mapReturn;

  @override
  void didUpdateWidget(MobileHomeLayout old) {
    super.didUpdateWidget(old);
    if (widget.showFeedRequests != old.showFeedRequests) _showRequestedFeed();
  }

  /// Shows the location tab another page asked for: out of Explore or the
  /// map and back to the feed, with nothing hiding its photos. Like the Home
  /// reset, except the requested tab is kept rather than set back to "All".
  void _showRequestedFeed() {
    _navIndex = 0;
    _mapReturn = null;
    _searchQuery = '';
    _searchController.clear();
    // With a photo to return to, the grid scrolls to it; otherwise the top.
    _gridFocusPending = widget.focusPhotoId != null;
    if (!_gridFocusPending) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_feedScrollController.hasClients) _feedScrollController.jumpTo(0);
      });
    }
  }

  /// Set by a request that names a photo; cleared once the grid has scrolled
  /// to it, so later rebuilds leave the reader's scroll position alone.
  bool _gridFocusPending = false;

  @override
  void dispose() {
    _searchController.dispose();
    _feedScrollController.dispose();
    _pageScrollController.dispose();
    super.dispose();
  }

  /// Tapping Home returns the feed to its default view rather than doing
  /// nothing: clear the search, drop back to the "All" location tab, and
  /// scroll to the top. Whichever of those is already true is simply a no-op.
  void _resetToHome() {
    setState(() {
      _navIndex = 0;
      _mapReturn = null;
      _searchQuery = '';
      _searchController.clear();
    });
    widget.onLocationChanged(null);
    if (_pageScrollController.hasClients) {
      _pageScrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
    if (_feedScrollController.hasClients) {
      _feedScrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  void _openMap() {
    setState(() {
      _mapReturn = MapReturnPoint(
        view: _navIndex,
        categoryIndex: widget.selectedCategoryIndex,
        location: widget.selectedLocation,
        search: _searchController.text,
      );
      _navIndex = 2;
    });
  }

  /// The second tap on Map: back to the screen, category, location tab and
  /// search the map was opened from. Anything changed while on the map is
  /// undone, since that is where the reader asked to return to.
  void _leaveMap() {
    final back = _mapReturn;
    if (back == null) return _resetToHome();
    setState(() {
      _navIndex = back.view;
      _mapReturn = null;
      _searchController.text = back.search;
      _searchQuery = back.search.trim().toLowerCase();
    });
    if (widget.selectedCategoryIndex != back.categoryIndex) {
      widget.onCategoryChanged(back.categoryIndex);
    }
    if (widget.selectedLocation != back.location) {
      widget.onLocationChanged(back.location);
    }
  }

  /// A different location tab starts at its top, not wherever the last
  /// one was scrolled to — the grid is the same widget either way.
  void _changeLocation(String? location) {
    widget.onLocationChanged(location);
    if (_feedScrollController.hasClients) _feedScrollController.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final currentCategory = categories[widget.selectedCategoryIndex];
    final firestoreService = FirestoreService();

    // Hidden screens kept alive under the map, so returning finds them
    // exactly as they were left. Only the one the map was opened from.
    final mapFrom = _navIndex == 2 ? _mapReturn?.view : null;
    final keepExplore = _navIndex == 1 || mapFrom == 1;
    final keepFeed = _navIndex == 0 || mapFrom == 0;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_navIndex != 1)
              KeyedSubtree(
                key: const ValueKey('feed'),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final short =
                        constraints.maxHeight < _scrollableBelowHeight;
                    // Turned sideways, go straight to the photos, header
                    // scrolled away; turned back upright, where nothing
                    // scrolls, bring the header back.
                    if (short != _short) {
                      _short = short;
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (!_pageScrollController.hasClients) return;
                        final position = _pageScrollController.position;
                        _pageScrollController.jumpTo(
                          short ? position.maxScrollExtent : 0,
                        );
                      });
                    }
                    return CustomScrollView(
                      controller: _pageScrollController,
                      // On a phone held sideways the header alone nearly
                      // fills the screen, leaving the carousel's large photo
                      // no room, so there the whole screen scrolls and the
                      // header can be pushed out of the way.
                      physics: short
                          ? const ClampingScrollPhysics()
                          : const NeverScrollableScrollPhysics(),
                      slivers: [
                        SliverToBoxAdapter(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // App bar area
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  8,
                                  16,
                                  0,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      // The title doubles as a Home button, the way a site's
                                      // logo usually does. Same reset as the Home tab.
                                      child: InkWell(
                                        onTap: _resetToHome,
                                        borderRadius: BorderRadius.circular(8),
                                        child: Semantics(
                                          button: true,
                                          label:
                                              "Bill's Bay Area Fun Activities, return to home",
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 4,
                                              horizontal: 4,
                                            ),
                                            // The full name doesn't fit beside the
                                            // buttons on a phone, so it takes two lines,
                                            // as on the website and the sign-in screen.
                                            child: const Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  "Bill's Bay Area",
                                                  style: TextStyle(
                                                    fontSize: 20,
                                                    fontWeight: FontWeight.bold,
                                                    color:
                                                        AppColors.textPrimary,
                                                  ),
                                                ),
                                                Text(
                                                  'Fun Activities',
                                                  style: TextStyle(
                                                    fontSize: 14,
                                                    color:
                                                        AppColors.textSecondary,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        // Grid/carousel only applies to the photo feed,
                                        // not the map that shares this header.
                                        if (_navIndex == 0)
                                          ViewModeToggleButton(
                                            mode: widget.viewMode,
                                            onPressed: widget.onViewModeToggled,
                                          ),
                                        // Location chat list button
                                        IconButton(
                                          icon: const Icon(
                                            Icons.forum_outlined,
                                            size: 24,
                                          ),
                                          tooltip: 'Location Chats',
                                          onPressed: () => showLocationChats(
                                            context,
                                            category: currentCategory,
                                            firestoreService: firestoreService,
                                            onChatTap: widget.onChatTap,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        const AccountButton(size: 36),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),

                              // Guest prompt — hidden once the account is registered
                              const GuestBanner(),
                              const SizedBox(height: 8),

                              // Search bar
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                child: TextField(
                                  controller: _searchController,
                                  onChanged: (val) => setState(
                                    () =>
                                        _searchQuery = val.trim().toLowerCase(),
                                  ),
                                  decoration: InputDecoration(
                                    hintText: 'Search locations...',
                                    hintStyle: const TextStyle(
                                      fontSize: 14,
                                      color: AppColors.textSecondary,
                                    ),
                                    prefixIcon: const Icon(
                                      Icons.search,
                                      size: 20,
                                    ),
                                    suffixIcon: _searchQuery.isNotEmpty
                                        ? IconButton(
                                            icon: const Icon(
                                              Icons.clear,
                                              size: 18,
                                            ),
                                            onPressed: () {
                                              _searchController.clear();
                                              setState(() => _searchQuery = '');
                                            },
                                          )
                                        : null,
                                    contentPadding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(
                                        color: AppColors.divider,
                                      ),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(
                                        color: AppColors.divider,
                                      ),
                                    ),
                                    filled: true,
                                    fillColor: AppColors.surfaceVariant,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),

                              // Category tabs
                              SizedBox(
                                height: 36,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  itemCount: categories.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 8),
                                  itemBuilder: (context, index) {
                                    return CategoryChip(
                                      label: categories[index],
                                      isSelected:
                                          index == widget.selectedCategoryIndex,
                                      onTap: () =>
                                          widget.onCategoryChanged(index),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: 14),
                            ],
                          ),
                        ),

                        // Photo feed (Firestore Stream). Fills whatever the
                        // header leaves. On a short screen it is always a
                        // whole screen tall, running on below the bottom
                        // edge until the header scrolls away: given only
                        // what the header leaves there, the carousel's strip
                        // and caption overflowed and its photo had no room.
                        SliverFillRemaining(
                          child: OverflowBox(
                            alignment: Alignment.topCenter,
                            minHeight: short ? constraints.maxHeight : null,
                            maxHeight: short ? constraints.maxHeight : null,
                            child: CategoryPhotosBuilder(
                              category: currentCategory,
                              builder: (context, categoryPhotos) {
                                // Tabs are built from every photo in the category so the strip
                                // stays stable while searching inside one location.
                                final tabs = LocationTabs.fromPhotos(
                                  categoryPhotos,
                                );
                                final activeLocation = tabs.resolve(
                                  widget.selectedLocation,
                                );

                                var photos = activeLocation == null
                                    ? categoryPhotos
                                    : categoryPhotos
                                          .where(
                                            (p) =>
                                                p.location.name.trim() ==
                                                activeLocation,
                                          )
                                          .toList();

                                // Apply search filter
                                if (_searchQuery.isNotEmpty) {
                                  photos = photos
                                      .where(
                                        (p) => matchesSearch(p, _searchQuery),
                                      )
                                      .toList();
                                }

                                // Most-liked first, within whichever tab is showing.
                                photos = photos.sortedByPopularity();

                                final map = PhotoMapView(
                                  photos: photos,
                                  onPhotoTap: widget.onPhotoTap,
                                );

                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    LocationTabBar(
                                      tabs: tabs,
                                      selectedLocation: activeLocation,
                                      onLocationChanged: _changeLocation,
                                      // Bulk delete spans other people's photos: moderators only.
                                      onDeleteLocation: !isAdmin()
                                          ? null
                                          : (name) => DeleteLocationDialog.show(
                                              context,
                                              category: currentCategory,
                                              locationName: name,
                                              photoCount:
                                                  tabs.counts[name] ?? 0,
                                            ),
                                    ),
                                    const SizedBox(height: 12),
                                    Expanded(
                                      child: FeedUnderMap(
                                        showMap: _navIndex == 2,
                                        keepFeed: keepFeed,
                                        // An empty map says when the reader's
                                        // blocks emptied it, as the feed does.
                                        map:
                                            photos.isEmpty &&
                                                _searchQuery.isEmpty
                                            ? BlockedPhotosNotice(
                                                category: currentCategory,
                                                location: activeLocation,
                                                otherwise: map,
                                              )
                                            : map,
                                        feed: photos.isEmpty
                                            ? _EmptyFeed(
                                                searchQuery: _searchQuery,
                                                category: currentCategory,
                                                location: activeLocation,
                                                elsewhere: SearchElsewhere(
                                                  query: _searchQuery,
                                                  categoryIndex: widget
                                                      .selectedCategoryIndex,
                                                  location: activeLocation,
                                                  onCategoryChanged:
                                                      widget.onCategoryChanged,
                                                  onAllLocations: () =>
                                                      _changeLocation(null),
                                                ),
                                              )
                                            : PhotoFeedView(
                                                mode: widget.viewMode,
                                                // A phone has too little room
                                                // to fit the large photo under
                                                // the strip.
                                                carouselScrollsAsPage: true,
                                                focusPhotoId:
                                                    widget.focusPhotoId,
                                                focusRequest:
                                                    widget.showFeedRequests,
                                                photos: photos,
                                                onPhotoTap: widget.onPhotoTap,
                                                masonry: PhotoMasonryGrid(
                                                  photos: photos,
                                                  onPhotoTap: widget.onPhotoTap,
                                                  controller:
                                                      _feedScrollController,
                                                  physics:
                                                      const BouncingScrollPhysics(
                                                        parent:
                                                            AlwaysScrollableScrollPhysics(),
                                                      ),
                                                  crossAxisCount: 2,
                                                  spacing: 12,
                                                  padding:
                                                      const EdgeInsets.fromLTRB(
                                                        16,
                                                        0,
                                                        16,
                                                        24,
                                                      ),
                                                  focusPhotoId:
                                                      _gridFocusPending
                                                      ? widget.focusPhotoId
                                                      : null,
                                                  onFocusDone: () =>
                                                      _gridFocusPending = false,
                                                ),
                                              ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            if (keepExplore)
              KeyedSubtree(
                key: const ValueKey('explore'),
                child: Offstage(
                  offstage: _navIndex != 1,
                  child: TickerMode(
                    enabled: _navIndex == 1,
                    child: ExploreView(onPhotoTap: widget.onPhotoTap),
                  ),
                ),
              ),
          ],
        ),
      ),

      // FAB with 3 upload options. Only the feed offers uploading: Explore is
      // read-only, and on the map the button sits over the tiles and
      // pins without belonging to the place being looked at. Only for those
      // allowed to upload; see UploadAccess.
      floatingActionButton: _navIndex != 0
          ? null
          : UploadAccess(
              builder: (context, canUpload) => !canUpload
                  ? const SizedBox.shrink()
                  : FloatingActionButton(
                      onPressed: () =>
                          showUploadOptions(context, currentCategory),
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      child: const Icon(Icons.add, size: 28),
                    ),
            ),

      bottomNavigationBar: NavigationBar(
        selectedIndex: _navIndex,
        onDestinationSelected: (index) {
          switch (index) {
            case 0:
              _resetToHome();
            case 1:
              // Explore toggles, as on the web: a second tap goes back to the
              // feed, on the category, location tab and search left there.
              setState(() {
                _navIndex = _navIndex == 1 ? 0 : 1;
                _mapReturn = null;
              });
            case 2:
              // Map toggles: a second tap goes back where it came from.
              _navIndex == 2 ? _leaveMap() : _openMap();
            case 3:
              // Profile is a pushed route, so the bar stays on Home behind it.
              ProfileScreen.show(context);
          }
          AnalyticsService.screen(
            index == 3
                ? 'profile'
                : const ['home', 'explore', 'map'][_navIndex],
          );
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Map',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _EmptyFeed extends StatelessWidget {
  final String searchQuery;
  final String category;
  final String? location;

  /// Where else the search finds photos; shown only while searching.
  final Widget elsewhere;

  const _EmptyFeed({
    required this.searchQuery,
    required this.category,
    required this.location,
    required this.elsewhere,
  });

  @override
  Widget build(BuildContext context) {
    final scopeLabel = location ?? category;
    final message = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          searchQuery.isNotEmpty ? Icons.search_off : Icons.add_a_photo,
          size: 64,
          color: AppColors.textSecondary,
        ),
        const SizedBox(height: 12),
        Text(
          searchQuery.isNotEmpty
              ? 'No photos match "$searchQuery" in $scopeLabel'
              : 'No photos yet in $scopeLabel',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          textAlign: TextAlign.center,
        ),
        if (searchQuery.isNotEmpty) elsewhere,
        if (searchQuery.isEmpty)
          UploadAccess(
            builder: (context, canUpload) => !canUpload
                ? const SizedBox.shrink()
                : const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Tap + to upload your first photo!',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
          ),
      ],
    );
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: searchQuery.isNotEmpty
            ? message
            : BlockedPhotosNotice(
                category: category,
                location: location,
                otherwise: message,
              ),
      ),
    );
  }
}
