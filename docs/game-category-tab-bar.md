# Game category tab bar

`GameCategoryTabBar` is a transparent, 44 pt horizontal category strip with a stationary glass capsule. Labels scroll underneath the capsule; its width and the labels’ color and weight interpolate with page progress.

## Appearance and layout

- iOS 26 uses interactive `UIGlassEffect` with a continuous capsule corner, white border. No custom drop shadow is added; native glass supplies its own depth. Earlier versions use an ultra-thin dark blur.
- Labels sit above the glass as siblings. Cell widths use 14 pt bold text measurement plus 32 pt padding, with 8 pt spacing.
- Section insets center the first and last tabs. Dragging snaps the projected destination to the nearest tab center.
- `layoutHeight` is 44 pt; the capsule is 36 pt tall.

## Host integration

`MainViewController` pins the bar to the safe-area top and lets its horizontal pager fill the view. Each session table disables automatic inset adjustment and receives a top inset of safe-area height plus `layoutHeight`. Inset changes preserve a table’s position at the top. A horizontal stack pins all four edges to the pager’s content layout guide, matches its frame height, and constrains every page to the frame width. Auto Layout owns page frames and content size. The pager preserves fractional progress when its width changes.

On iOS 26, the pager and tables use the soft top scroll-edge effect. `setScrollEdgeScrollView(_:)` connects the bar’s top-edge interaction to the active table. The former full-width blur overlay is removed so moving page content can show through the glass. The bar is explicitly brought above the pager. Because the app installs an opaque navigation appearance globally, this screen overrides it with a transparent navigation appearance without changing pushed screens.

## API and synchronization

- `init(titles:)`: fixed titles for the life of the component.
- `selectedIndex`: read-only nearest or explicitly selected tab.
- `selectTab(at:animated:)`: select from code, without a host selection callback.
- `setPageProgress(_:animated:)`: drive the bar from continuous pager progress.
- `setShowsInactiveTabs(_:)`: fade unselected labels while retaining the selected label.
- `setScrollEdgeScrollView(_:)`: update the active scroll view for the native edge treatment.

The delegate reports taps and completed snaps through `didSelectTabAt`, direct bar scrubbing through `didScrollToPageProgress`, and completed bar animations through `tabBarDidEndScrolling`. Programmatic updates suppress progress callbacks. Nonanimated updates clear their guard synchronously; a snap already at its destination also reports completion.

The host mirrors direct bar scrubbing into the pager using a scoped feedback guard. Pager gestures restore pager ownership and show all labels. The active list hides inactive tabs when scrolling down and restores them within 12 pt of the top or on upward scrolling more than 48 pt from the bottom.

The application-specific long-press options, badges, and context menus from the source app are not included.
