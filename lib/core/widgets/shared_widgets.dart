import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../services/firestore_service.dart';

/// The longest place name or region the rules accept (newPhoto and
/// ownerDetailsEdit in firestore.rules). Typing stops there rather than
/// letting an upload be refused at the end.
const maxPlaceNameLength = 100;
final placeNameLimit = [LengthLimitingTextInputFormatter(maxPlaceNameLength)];

/// Margins around the app's form dialogs. Material's default leaves 40
/// points each side, which on a phone with a large display size (a Pixel 7
/// Pro set to a bigger "Display size" is about 345 points wide) left the
/// forms about 217 points of room — too little for a title beside its close
/// button, or "Museums - Historic Sites" in a dropdown.
const dialogInsetPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 24);

class UserAvatar extends StatelessWidget {
  final String initials;
  final Color color;
  final double size;

  const UserAvatar({
    super.key,
    required this.initials,
    required this.color,
    this.size = 32,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.38,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class LocationPill extends StatelessWidget {
  final String locationName;
  final bool showDot;

  const LocationPill({
    super.key,
    required this.locationName,
    this.showDot = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.pillBackground,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: AppColors.pillDot,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: AutoScrollText(
              locationName,
              style: const TextStyle(
                color: AppColors.pillText,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One line of text that scrolls sideways on a loop when it is too long for
/// its space, so a long place name can still be read in full: it rests at
/// the start, slides left until the start comes round again, and rests.
/// Text that fits stays still, and so does everything when the phone is set
/// to remove animations (it ends in "…" then).
class AutoScrollText extends StatelessWidget {
  final String text;
  final TextStyle? style;

  const AutoScrollText(this.text, {super.key, this.style});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Measured the way Text will draw it.
        var style = DefaultTextStyle.of(context).style.merge(this.style);
        if (MediaQuery.boldTextOf(context)) {
          style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
        }
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        final textWidth = painter.width;
        painter.dispose();

        if (textWidth <= constraints.maxWidth ||
            (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
          return Text(
            text,
            style: style,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          );
        }
        return _ScrollingText(text: text, style: style, textWidth: textWidth);
      },
    );
  }
}

class _ScrollingText extends StatefulWidget {
  final String text;
  final TextStyle style;
  final double textWidth;

  const _ScrollingText({
    required this.text,
    required this.style,
    required this.textWidth,
  });

  @override
  State<_ScrollingText> createState() => _ScrollingTextState();
}

class _ScrollingTextState extends State<_ScrollingText>
    with SingleTickerProviderStateMixin {
  /// Space between the end of the text and its next copy.
  static const _gap = 24.0;
  static const _rest = Duration(seconds: 2);
  static const _pixelsPerSecond = 30.0;

  late final AnimationController _controller = AnimationController(vsync: this);

  /// How far one loop moves: once the copy sits where the text began, the
  /// jump back to the start can't be seen.
  double get _lap => widget.textWidth + _gap;

  Duration get _slide =>
      Duration(milliseconds: (_lap / _pixelsPerSecond * 1000).round());

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(_ScrollingText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.textWidth != widget.textWidth) _start();
  }

  void _start() {
    _controller
      ..duration = _rest + _slide
      ..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slide = Interval(
      _rest.inMilliseconds / _controller.duration!.inMilliseconds,
      1,
    );
    final line = Text(
      widget.text,
      style: widget.style,
      maxLines: 1,
      softWrap: false,
    );
    // Its own layer, so each frame repaints just the text and not the photo
    // card around it.
    return RepaintBoundary(
      child: UnconstrainedBox(
        constrainedAxis: Axis.vertical,
        alignment: AlignmentDirectional.centerStart,
        clipBehavior: Clip.hardEdge,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) => Transform.translate(
            offset: Offset(-_lap * slide.transform(_controller.value), 0),
            child: child,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              line,
              const SizedBox(width: _gap),
              // A screen reader reads the name once.
              ExcludeSemantics(child: line),
            ],
          ),
        ),
      ),
    );
  }
}

class HeartCount extends StatelessWidget {
  final int count;
  final double iconSize;
  final Color? color;

  const HeartCount({
    super.key,
    required this.count,
    this.iconSize = 16,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.favorite,
          size: iconSize,
          color: color ?? AppColors.heartRed,
        ),
        const SizedBox(width: 3),
        Text(
          count.toString(),
          style: TextStyle(
            fontSize: iconSize * 0.8,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

/// Location name entry field that offers previously-used location names
/// (subcategories within the selected category) as a dropdown, with an
/// option to enter a brand new one.
class LocationNameField extends StatefulWidget {
  final String category;
  final TextEditingController controller;
  final FirestoreService firestoreService;
  final bool isDense;

  const LocationNameField({
    super.key,
    required this.category,
    required this.controller,
    required this.firestoreService,
    this.isDense = false,
  });

  @override
  State<LocationNameField> createState() => _LocationNameFieldState();
}

class _LocationNameFieldState extends State<LocationNameField> {
  static const _addNewValue = '__add_new_location__';

  bool _isNewEntry = false;

  /// Subscribed once per category. Created in build, it restarted on every
  /// setState here, such as switching between picking and typing a name.
  late Stream<List<String>> _locations = widget.firestoreService
      .streamDistinctLocations(widget.category);

  @override
  void didUpdateWidget(covariant LocationNameField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.category != widget.category) {
      _locations = widget.firestoreService.streamDistinctLocations(
        widget.category,
      );
      // Locations are scoped to category, so switching category invalidates
      // whatever was picked/typed before.
      _isNewEntry = false;
      widget.controller.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<String>>(
      // If the list cannot load, snapshot.data stays null and the reader can
      // still type a name, so no error view is needed here.
      stream: _locations,
      builder: (context, snapshot) {
        final locations = snapshot.data ?? const <String>[];

        if (_isNewEntry || locations.isEmpty) {
          return TextFormField(
            controller: widget.controller,
            inputFormatters: placeNameLimit,
            decoration: InputDecoration(
              labelText: 'Location Name',
              hintText: 'e.g. Vasona Lake, Almaden Lake',
              border: const OutlineInputBorder(),
              isDense: widget.isDense,
              suffixIcon: locations.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.list),
                      tooltip: 'Choose an existing location',
                      onPressed: () => setState(() => _isNewEntry = false),
                    )
                  : null,
            ),
            validator: (val) => (val == null || val.trim().isEmpty)
                ? 'Please enter a location name'
                : null,
          );
        }

        final currentValue = locations.contains(widget.controller.text)
            ? widget.controller.text
            : null;

        return DropdownButtonFormField<String>(
          initialValue: currentValue,
          // Fit the field and cut long names short, rather than overflow it.
          isExpanded: true,
          decoration: InputDecoration(
            labelText: 'Location Name',
            hintText: 'Select a location',
            border: const OutlineInputBorder(),
            isDense: widget.isDense,
          ),
          items: [
            ...locations.map(
              (loc) => DropdownMenuItem(
                value: loc,
                child: Text(loc, overflow: TextOverflow.ellipsis),
              ),
            ),
            const DropdownMenuItem(
              value: _addNewValue,
              child: Text('+ Add new location'),
            ),
          ],
          validator: (val) => (val == null || val.isEmpty)
              ? 'Please select or add a location'
              : null,
          onChanged: (val) {
            if (val == _addNewValue) {
              setState(() => _isNewEntry = true);
              widget.controller.clear();
            } else if (val != null) {
              setState(() => widget.controller.text = val);
            }
          },
        );
      },
    );
  }
}

/// Whether an upload records where its photos were taken. Off is for a
/// photo taken somewhere private, like home: its position is then left out
/// of what is saved, so it is never public. The uploaded file carries none
/// either way (see ImageProcessingService).
class IncludeLocationSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;

  /// Several photos are being uploaded at once.
  final bool plural;

  const IncludeLocationSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.plural = false,
  });

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      value: value,
      onChanged: onChanged,
      title: Text(
        plural
            ? 'Include where these photos were taken'
            : 'Include where this photo was taken',
      ),
      subtitle: Text(
        value
            ? 'Shown on the map'
            : plural
            ? 'Left out: they won\'t appear on the map'
            : 'Left out: it won\'t appear on the map',
      ),
    );
  }
}

/// The wide layout for a screen with room for it, the phone layout otherwise.
///
/// Width alone is not enough: a phone held sideways is wider than
/// [breakpoint] but too short for the wide layout's header, sidebar and tabs,
/// which left the carousel overflowing. It keeps the phone layout, whose
/// header scrolls out of the way.
class ResponsiveLayout extends StatelessWidget {
  final Widget mobileLayout;
  final Widget webLayout;
  final double breakpoint;

  /// The least height the wide layout gets. Every phone held sideways is
  /// shorter; every iPad, either way up, is taller.
  final double minWideHeight;

  const ResponsiveLayout({
    super.key,
    required this.mobileLayout,
    required this.webLayout,
    this.breakpoint = 600,
    this.minWideHeight = 600,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= breakpoint &&
            constraints.maxHeight >= minWideHeight) {
          return webLayout;
        }
        return mobileLayout;
      },
    );
  }
}

/// Keeps a page's content to a comfortable reading width on a tablet or a
/// wide window, centred, so lines and list rows don't run across the whole
/// screen. On a phone it changes nothing.
class ReadableWidth extends StatelessWidget {
  final double maxWidth;
  final Widget child;

  const ReadableWidth({super.key, this.maxWidth = 720, required this.child});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }
}

class CategoryChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const CategoryChip({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.divider,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : AppColors.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
