// Design tokens — the ONLY file in lib/ allowed to contain Color(0x...) literals
// or raw spacing/radius/size magic numbers.
import 'package:flutter/material.dart';

// ---------------------------------------------------------------------------
// Color palette — light theme
// ---------------------------------------------------------------------------

const Color kLightPrimary = Color(0xFF5B5BD6);
const Color kLightOnPrimary = Color(0xFFFFFFFF);
const Color kLightPrimaryContainer = Color(0xFFE4E4FF);
const Color kLightTertiary = Color(0xFFF2A93B); // amber accent
const Color kLightBackground = Color(0xFFF7F7FB);
const Color kLightSurface = Color(0xFFFFFFFF);
const Color kLightSurfaceVariant = Color(0xFFECECF5);
const Color kLightOutline = Color(0xFFD6D6E4);
const Color kLightTextPrimary = Color(0xFF1A1B2E);
const Color kLightTextSecondary = Color(0xFF6B6C85);
const Color kLightSuccess = Color(0xFF2FA37A);
const Color kLightWarning = Color(0xFFE08A1E);
const Color kLightError = Color(0xFFD64550);
const Color kLightErrorContainer = Color(0xFFFFDADB);

// Derived — clearly marked, not in the spec palette table
const Color kLightOnPrimaryContainer = Color(0xFF1B1B4B); // derived
const Color kLightOnTertiary = Color(0xFF1A1B2E); // derived (both themes)
const Color kLightOnError = Color(0xFFFFFFFF); // derived

// Secondary roles reuse primary (derived)
const Color kLightSecondary = kLightPrimary;
const Color kLightOnSecondary = kLightOnPrimary;
const Color kLightSecondaryContainer = kLightPrimaryContainer;
const Color kLightOnSecondaryContainer = kLightOnPrimaryContainer;

// Light-theme chip states (derived; not in the spec palette table)
const Color kLightChipBorder = Color(0xFF8A8BA8); // derived
const Color kLightChipTonalFill = Color(0xFFE4E4FF); // derived
const Color kLightChipTonalLabel = Color(0xFF3A3A9E); // derived
const Color kLightChipTonalPressed = Color(0xFFD4D4FA); // derived
const Color kLightChipDisabledLabel = Color(0xFF9A9BB0); // derived

// Shared elevation colors
const Color kShadowColor = Color(0xFF000000);
const Color kScrimColor = Color(0xFF000000);

// ---------------------------------------------------------------------------
// Color palette — dark theme
// ---------------------------------------------------------------------------

const Color kDarkPrimary = Color(0xFF9A9AF5);
const Color kDarkOnPrimary = Color(0xFF1B1B4B);
const Color kDarkPrimaryContainer = Color(0xFF3A3A9E);
const Color kDarkTertiary = Color(0xFFFFC766); // amber accent
const Color kDarkBackground = Color(0xFF0F1020);
const Color kDarkSurface = Color(0xFF181A2E);
const Color kDarkSurfaceVariant = Color(0xFF232640);
const Color kDarkOutline = Color(0xFF34375A);
const Color kDarkTextPrimary = Color(0xFFECECF8);
const Color kDarkTextSecondary = Color(0xFFA3A5C4);
const Color kDarkSuccess = Color(0xFF5FD3A8);
const Color kDarkWarning = Color(0xFFFFB04D);
const Color kDarkError = Color(0xFFFF8A92);
const Color kDarkErrorContainer = Color(0xFF5C1A1E);

// Derived — clearly marked
const Color kDarkOnPrimaryContainer = Color(0xFFE4E4FF); // derived
const Color kDarkOnTertiary = Color(0xFF1A1B2E); // derived (both themes)
const Color kDarkOnError = Color(0xFF1A1B2E); // derived

// Secondary roles reuse primary (derived)
const Color kDarkSecondary = kDarkPrimary;
const Color kDarkOnSecondary = kDarkOnPrimary;
const Color kDarkSecondaryContainer = kDarkPrimaryContainer;
const Color kDarkOnSecondaryContainer = kDarkOnPrimaryContainer;

// Dark-theme chip states. These reuse the existing dark palette so the dark
// chip look stays exactly as it was before the light-theme chip change.
const Color kDarkChipBorder = kDarkOutline; // #34375A
const Color kDarkChipTonalFill = kDarkSurfaceVariant; // #232640
const Color kDarkChipTonalLabel = kDarkTextPrimary; // #ECECF8

// ---------------------------------------------------------------------------
// Subject colors (10 fixed, same in both themes)
// ---------------------------------------------------------------------------

/// An ordered list of the 10 subject colors.
/// Index 0 = Indigo, 1 = Teal, 2 = Coral, 3 = Amber, 4 = Sky,
/// 5 = Rose, 6 = Lime, 7 = Violet, 8 = Slate, 9 = Orange.
const List<Color> kSubjectColors = [
  Color(0xFF5B5BD6), // Indigo
  Color(0xFF2BB5A0), // Teal
  Color(0xFFF2705E), // Coral
  Color(0xFFF2A93B), // Amber
  Color(0xFF4DA3F0), // Sky
  Color(0xFFE5619A), // Rose
  Color(0xFF8BC34A), // Lime
  Color(0xFF9B6BE0), // Violet
  Color(0xFF6B7A99), // Slate
  Color(0xFFF28A3B), // Orange
];

/// Named accessors for subject colors.
const Color kSubjectIndigo = Color(0xFF5B5BD6);
const Color kSubjectTeal = Color(0xFF2BB5A0);
const Color kSubjectCoral = Color(0xFFF2705E);
const Color kSubjectAmber = Color(0xFFF2A93B);
const Color kSubjectSky = Color(0xFF4DA3F0);
const Color kSubjectRose = Color(0xFFE5619A);
const Color kSubjectLime = Color(0xFF8BC34A);
const Color kSubjectViolet = Color(0xFF9B6BE0);
const Color kSubjectSlate = Color(0xFF6B7A99);
const Color kSubjectOrange = Color(0xFFF28A3B);

// ---------------------------------------------------------------------------
// Spacing
// ---------------------------------------------------------------------------

const double kSpace4 = 4;
const double kSpace8 = 8;
const double kSpace12 = 12;
const double kSpace16 = 16;
const double kSpace24 = 24;
const double kSpace32 = 32;

/// The standard horizontal padding on every screen.
const double kScreenPaddingH = 20;

// ---------------------------------------------------------------------------
// Radii
// ---------------------------------------------------------------------------

const double kRadiusCard = 20;
const double kRadiusButton = 14;
const double kRadiusBottomSheet = 28;

/// Chip shape is a stadium (fully rounded); use [StadiumBorder].

// ---------------------------------------------------------------------------
// Touch target
// ---------------------------------------------------------------------------

/// Minimum touch target size in logical pixels.
const double kMinTouchTarget = 48;

/// Maximum height of a tall bottom sheet (the Subject Picker) as a fraction of
/// the screen height, so the search field and the pinned button stay visible.
const double kSheetMaxHeightFraction = 0.85;

// ---------------------------------------------------------------------------
// Button sizes
// ---------------------------------------------------------------------------

/// Minimum height for the large primary-action pill button.
const double kPrimaryButtonMinHeight = 64;

/// Alpha value (0–255) for the soft shadow on the primary action button.
const int kPrimaryButtonShadowAlpha = 40;

// ---------------------------------------------------------------------------
// Log screen
// ---------------------------------------------------------------------------

/// Minimum height of one Log session row, so a row is a comfortable target.
const double kLogRowMinHeight = 64;

/// Diameter of the subject color dot on a Log row.
const double kLogDotSize = 12;

/// Distance between a Log row card and its neighbors.
const double kLogRowGap = kSpace8;

/// Bottom padding of the Log list so the FAB never covers the last row.
const double kLogListBottomPadding = 96;

/// Remaining scroll extent below which the next page is requested.
const double kLogLoadMoreThreshold = 400;

/// Vertical padding inside a status badge.
const double kBadgePaddingV = 2;

/// Horizontal padding inside a status badge.
const double kBadgePaddingH = kSpace8;

/// Alpha (0-255) of the soft background behind a warning status badge.
const int kWarningBadgeBackgroundAlpha = 28;

// ---------------------------------------------------------------------------
// Subject Picker
// ---------------------------------------------------------------------------

/// Radius of the leading plan-colour dot on a Recent chip.
const double kRecentChipDotRadius = 5;

// ---------------------------------------------------------------------------
// Session detail (T-21)
// ---------------------------------------------------------------------------

/// Minimum height of one editable segment row, so the row is a touch target.
const double kSegmentRowMinHeight = 56;

/// Size of the leading warning icon in the missing-end banner.
const double kSessionBannerIconSize = 24;

/// Alpha (0-255) of the tinted background of the missing-end banner.
const int kSessionBannerBackgroundAlpha = 28;

/// Minimum height of the inline "Remove pause" action.
const double kSessionInlineActionMinHeight = kMinTouchTarget;

/// Vertical gap between fields inside the segment edit sheet.
const double kSessionSheetFieldGap = kSpace16;

// ---------------------------------------------------------------------------
// Pending session banner (T-24)
// ---------------------------------------------------------------------------

/// Size of the leading warning icon and the trailing chevron.
const double kPendingBannerIconSize = 24;

/// Alpha (0-255) of the warning tint behind the pending banner.
const int kPendingBannerBackgroundAlpha = 28;

/// Minimum height of the tappable pending banner.
const double kPendingBannerMinHeight = kMinTouchTarget;

// ---------------------------------------------------------------------------
// Plan sparkline (T-32)
// ---------------------------------------------------------------------------

/// Minimum height of the Plan Detail seven-day sparkline.
const double kSparklineMinHeight = 40;

/// Stroke width of the sparkline path and its rest-day baseline.
const double kSparklineStrokeWidth = 2;

/// Radius of the dot marking the current study day.
const double kSparklineDotRadius = 3;

/// Alpha (0-255) of the rest-day baseline behind the sparkline.
const int kSparklineBaselineAlpha = 48;

// ---------------------------------------------------------------------------
// Motion
// ---------------------------------------------------------------------------

const Duration kDurationFast = Duration(milliseconds: 200);
const Duration kDurationNormal = Duration(milliseconds: 300);
const Curve kCurveDefault = Curves.easeOut;

// Visual polish (T-38). Transitions stay in the 200-300 ms ease-out range;
// the count-up and the pulse are separate, longer effects.

/// Short state transition (chips, small fades).
const Duration kMotionShort = Duration(milliseconds: 200);

/// Medium state transition (paused label, halo fade, heatmap colours).
const Duration kMotionMedium = Duration(milliseconds: 250);

/// Long state transition (timeline growth, chart swap).
const Duration kMotionLong = Duration(milliseconds: 300);

/// Dashboard total count-up (A-5, A-6).
const Duration kMotionCountUp = Duration(milliseconds: 600);

/// One breath of the Focus Screen halo (half of a full pulse cycle).
const Duration kMotionPulseHalfCycle = Duration(milliseconds: 1500);

/// Calm ease-out for every transition (A-1).
const Curve kMotionCurveTransition = Curves.easeOut;

/// Symmetric ease for the breathing halo (A-2).
const Curve kMotionCurvePulse = Curves.easeInOut;

/// Largest scale the halo reaches at the end of a half cycle.
const double kPulseHaloMaxScale = 1.08;

/// Halo opacity at the start of a half cycle.
const double kPulseHaloOpacityBegin = 0.22;

/// Halo opacity at the end of a half cycle.
const double kPulseHaloOpacityEnd = 0.04;

/// Ring opacity while the session is paused (A-3).
const double kPulsePausedRingOpacity = 0.4;

/// Stroke width of the soft halo ring behind the timer ring.
const double kPulseHaloWidth = 10;

/// Maximum diameter of the Focus Screen ring (it shrinks on narrow screens).
const double kFocusRingMaxSize = 300;

// ---------------------------------------------------------------------------
// Day timeline (T-38)
// ---------------------------------------------------------------------------

/// Height of the thin rail drawn behind the timeline blocks.
const double kTimelineTrackHeight = 6;

/// Height of one coloured study block.
const double kTimelineBlockHeight = 28;

/// Smallest drawn width of a block, so a very short segment stays visible.
const double kTimelineMinBlockWidth = 3;

/// Maximum corner radius of a block (halved for narrow blocks).
const double kTimelineBlockRadius = 6;

/// Outline width that separates adjacent blocks without moving them.
const double kTimelineBlockOutlineWidth = 1;

/// Number of hour labels under the track (0, 25, 50 and 75 percent).
const int kTimelineLabelCount = 4;

/// Size of the right-edge chevron shown when a block is clipped.
const double kTimelineMarkerSize = 16;

/// Height reserved for the hour label row.
const double kTimelineLabelHeight = 18;

/// Vertical offset of the thin track inside the block row.
const double kTimelineTrackTop =
    (kTimelineBlockHeight - kTimelineTrackHeight) / 2;

/// Gap between the track and the hour labels.
const double kTimelineLabelGap = kSpace4;

/// Gap between the track and the "continues past day end" caption.
const double kTimelineCaptionTopGap = kSpace4;

// ---------------------------------------------------------------------------
// Font families
// ---------------------------------------------------------------------------

const String kFontPlusJakartaSans = 'PlusJakartaSans';
const String kFontInter = 'Inter';
const String kFontNotoSansBengali = 'NotoSansBengali';

/// Every text style includes this as its fontFamilyFallback so Bangla text renders.
const List<String> kFontFallback = [kFontNotoSansBengali];
// ---------------------------------------------------------------------------
// Stats (T-28)
// ---------------------------------------------------------------------------

/// Height of one segment in the Day/Week/Month selector; matches the minimum
/// touch target.
const double kStatsSegmentHeight = kMinTouchTarget;

/// Inner padding of the segmented control's track.
const double kStatsSegmentPadding = kSpace4;

/// Size of the previous/next arrows beside the Stats date label.
const double kStatsArrowIconSize = 24;

/// Height of a percentage bar in the Stats breakdown.
const double kStatsPercentBarHeight = 6;

/// Width reserved for a right-aligned whole-number percentage.
const double kStatsPercentLabelWidth = 44;

/// Diameter of the plan/subject colour dot in the breakdown.
const double kStatsBreakdownDotSize = 12;

/// Extra left inset of a subject row under its plan row.
const double kStatsSubjectIndent = kSpace24;

/// Vertical padding inside one breakdown row.
const double kStatsBreakdownRowPaddingV = kSpace12;

/// Icon size of the Stats empty state.
const double kStatsEmptyIconSize = 48;

/// Height of the thin reload bar under the Stats range navigator.
const double kStatsRefreshBarHeight = 2;

/// Bottom padding so the last Stats row clears the shell and mini timer bar.
const double kStatsListBottomPadding = kSpace32;

// ---------------------------------------------------------------------------
// Week chart (T-29)
// ---------------------------------------------------------------------------

/// Height of the Week chart plot (axes included).
const double kStatsChartHeight = 220;

/// Width reserved for the Y-axis labels at 1.0 text scale.
const double kStatsChartYAxisWidth = 52;

/// Height reserved for the weekday labels under the plot.
const double kStatsChartXAxisHeight = 28;

/// Corner radius of the rounded top of each stacked bar.
const double kStatsChartBarRadius = 6;

/// Bar width as a fraction of one day's slot.
const double kStatsChartBarWidthFactor = 0.5;

/// Lower clamp for a bar width on very narrow screens.
const double kStatsChartBarMinWidth = 20;

/// Upper clamp so a bar never looks like a block on wide screens.
const double kStatsChartBarMaxWidth = 36;

/// Extra vertical touch slop around a bar (the horizontal slop fills the
/// whole day slot).
const double kStatsChartTouchExtra = 4;

/// Maximum tooltip line width before wrapping a long plan name.
const double kStatsChartTooltipMaxWidth = 200;

/// Opacity (0-255) of the soft horizontal grid lines.
const int kStatsChartGridAlpha = 28;

/// Stroke width of the soft horizontal grid lines.
const double kStatsChartGridStrokeWidth = 1;

// ---------------------------------------------------------------------------
// Month heatmap (T-30)
// ---------------------------------------------------------------------------

/// Height of one heatmap cell hit area; matches the minimum touch target.
const double kHeatmapCellHeight = kMinTouchTarget;

/// Inner gap of a heatmap cell. The 48dp hit area stays unbroken while this
/// gap creates the visual space between cells.
const double kHeatmapCellGap = 2;

/// Width of the amber ring around the current study day.
const double kHeatmapTodayBorderWidth = 2;

/// Opacity of a future day, which cannot be tapped yet.
const double kHeatmapFutureOpacity = 0.4;

/// Size of one legend swatch below the grid.
const double kHeatmapLegendSwatchSize = kSpace12;

/// Gap between legend swatches.
const double kHeatmapLegendSwatchGap = kSpace4;

/// Gap between the legend's words and its swatches.
const double kHeatmapLegendLabelGap = kSpace8;

/// Gap between the weekday header and the first week row.
const double kHeatmapHeaderGap = kSpace8;

/// Gap between the last week row and the legend.
const double kHeatmapLegendTopGap = kSpace16;

/// Top gap of the empty-month message under the legend.
const double kHeatmapEmptyTextTopGap = kSpace12;

// ---------------------------------------------------------------------------
// Day view and Day Detail (T-31)
// ---------------------------------------------------------------------------

/// Height of the stacked subject bar on Day Detail.
const double kDayBarHeight = 12;

/// Corner radius of the stacked subject bar.
const double kDayBarRadius = 6;

/// Smallest flex a non-empty subject segment may get, so a tiny segment stays
/// visible on a narrow screen.
const int kDayBarMinFlex = 1;

/// Diameter of a legend colour dot under the stacked bar.
const double kDayLegendDotSize = 8;

/// Horizontal gap between legend items.
const double kDayLegendGap = kSpace12;

/// Vertical gap between legend rows when the legend wraps.
const double kDayLegendRunGap = kSpace8;

/// Gap between the stacked bar and its legend.
const double kDayBarToLegendGap = kSpace12;

/// Icon size of the Day Detail empty state.
const double kDayEmptyIconSize = 48;

// ---------------------------------------------------------------------------
// Settings CSV export (T-35)
// ---------------------------------------------------------------------------

/// Diameter of the inline progress indicator while a CSV export runs.
const double kExportProgressSize = 20;

/// Stroke width of the inline CSV export progress indicator.
const double kExportProgressStrokeWidth = 2;

// ---------------------------------------------------------------------------
// Onboarding (T-36)
// ---------------------------------------------------------------------------

/// Diameter of the primaryContainer circle on the Welcome step.
const double kOnboardingIllustrationSize = 120;

/// Icon size inside the Welcome illustration.
const double kOnboardingIllustrationIconSize = 56;

/// Diameter of an inactive step-indicator dot.
const double kOnboardingStepDotSize = 8;

/// Width of the highlighted step-indicator dot.
const double kOnboardingStepDotActiveWidth = 24;

/// Gap between step-indicator dots.
const double kOnboardingStepDotGap = kSpace8;

/// Gap between the Welcome illustration and its heading.
const double kOnboardingIllustrationGap = kSpace24;

/// Gap between stacked onboarding text blocks.
const double kOnboardingTextGap = kSpace12;

/// Leading icon size on the day-start tile.
const double kOnboardingTileIconSize = 24;

/// Vertical gap above the onboarding bottom action bar.
const double kOnboardingBottomBarGap = kSpace16;

// ---------------------------------------------------------------------------
// Empty, error and loading states (T-37)
// ---------------------------------------------------------------------------

/// Maximum width of the empty-state text column, so long lines stay readable.
const double kEmptyStateMaxWidth = 320;

/// Diameter of the decorative circle in a normal empty state.
const double kEmptyIllustrationSize = 96;

/// Diameter of the decorative circle in a compact empty state.
const double kEmptyIllustrationCompactSize = 72;

/// Icon size inside the normal illustration circle.
const double kEmptyIllustrationIconSize = 44;

/// Icon size inside the compact illustration circle.
const double kEmptyIllustrationCompactIconSize = 32;

/// Diameter of the small amber accent dot on the illustration.
const double kEmptyIllustrationDotSize = 12;

/// Inset of the amber dot from the top-right of the circle.
const double kEmptyIllustrationDotInset = 8;

/// Default bottom padding under an empty state, clearing a FAB or mini bar.
const double kEmptyStateBottomInset = kSpace24;

/// Diameter of the amber accent dot in a compact illustration.
const double kEmptyIllustrationCompactDotSize = kSpace8;

/// Diameter of the full-size loading indicator.
const double kLoadingIndicatorSize = kSpace32;

/// Diameter of the compact loading indicator.
const double kLoadingIndicatorCompactSize = kSpace24;

/// Stroke width of the full-size loading indicator.
const double kLoadingStrokeWidth = 3;

/// Stroke width of the compact loading indicator.
const double kLoadingCompactStrokeWidth = 2;
