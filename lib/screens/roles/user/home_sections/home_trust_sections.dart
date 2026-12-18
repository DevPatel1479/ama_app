import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/custom_widgets/image_slider.dart'
    show AutoScrollSlider;
import 'package:ama_legal_solutions/models/case_stats_model.dart';
import 'package:ama_legal_solutions/models/model_parsers.dart';
import 'package:ama_legal_solutions/provider/leading_organisation/leading_organisation_slider_provider.dart';
import 'package:ama_legal_solutions/screens/roles/user/dark_theme/dark_user_home_screen.dart'
    show openViewMoreReviews;
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

Widget _skeleton(
  HomePalette p, {
  double? width,
  required double height,
  double radius = 16,
}) {
  return Shimmer.fromColors(
    baseColor: p.shimmerBase,
    highlightColor: p.shimmerHighlight,
    child: Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Trust strip: cases · years · clients (read-only Firestore doc, unchanged)
// ---------------------------------------------------------------------------
class HomeTrustStrip extends StatefulWidget {
  final HomePalette palette;
  const HomeTrustStrip({super.key, required this.palette});

  @override
  State<HomeTrustStrip> createState() => _HomeTrustStripState();
}

class _HomeTrustStripState extends State<HomeTrustStrip> {
  // Created once so parent rebuilds don't re-subscribe (no shimmer flashes).
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _stream =
      FirebaseFirestore.instance
          .collection("cases_ui_data")
          .doc("case_data")
          .snapshots();

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snap) {
        String cases = "10k+", years = "40+", clients = "5k+";
        final data = snap.hasError ? null : snap.data?.data();
        if (data != null) {
          final infoMap = ModelParsers.asMap(data['info']) ?? data;
          final s = CaseStatsModel.fromMap(infoMap);
          cases = s.caseHandled;
          years = s.yrExp;
          clients = s.clientServed;
        }
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: p.card(),
          child: IntrinsicHeight(
            child: Row(
              children: [
                _stat(p, cases, "Cases handled"),
                VerticalDivider(color: p.border, width: 1),
                _stat(p, years, "Years experience"),
                VerticalDivider(color: p.border, width: 1),
                _stat(p, clients, "Clients served"),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _stat(HomePalette p, String value, String label) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: GoogleFonts.outfit(
              fontSize: 21,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: p.caption,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Trusted by leading organisations (single marquee row)
// ---------------------------------------------------------------------------
class HomeTrustedBy extends StatelessWidget {
  final HomePalette palette;
  const HomeTrustedBy({super.key, required this.palette});

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final provider = context.watch<LeadingOrganisationSliderProvider>();
    final logoHeight = (MediaQuery.of(context).size.width * 0.18).clamp(
      60.0,
      90.0,
    );

    if (!provider.loading && provider.images.isEmpty) {
      return const SizedBox.shrink();
    }

    final fadeColor = p.canvas;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HomeSectionHeader(
          palette: p,
          title: "Trusted by leading organisations",
        ),
        if (provider.loading)
          _skeleton(p, height: logoHeight)
        else
          SizedBox(
            height: logoHeight,
            child: Stack(
              children: [
                RepaintBoundary(
                  child: AutoScrollSlider(
                    assets: provider.images,
                    isLight: !p.isDark,
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: _fade(fadeColor, Alignment.centerLeft),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: _fade(fadeColor, Alignment.centerRight),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _fade(Color c, Alignment from) => IgnorePointer(
    child: Container(
      width: 28,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: from,
          end: from == Alignment.centerLeft
              ? Alignment.centerRight
              : Alignment.centerLeft,
          colors: [c, c.withValues(alpha: 0)],
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// What clients say (swipeable)
// ---------------------------------------------------------------------------
const _kReviews = [
  (
    name: "Pratichi Pradhan",
    text:
        "Phenomenal services! Turnaround time was half a day to get the papers in order, at a reasonable price.",
  ),
  (
    name: "Sk Nazir",
    text:
        "Outstanding consultation! AMA Legal Solutions prioritises client satisfaction and delivers quick, effective results.",
  ),
];

class HomeReviews extends StatelessWidget {
  final HomePalette palette;
  const HomeReviews({super.key, required this.palette});

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final width = MediaQuery.of(context).size.width;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HomeSectionHeader(
          palette: p,
          title: "What our clients say",
          actionLabel: "See all",
          onAction: openViewMoreReviews,
        ),
        SizedBox(
          height: 184,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: _kReviews.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) {
              final r = _kReviews[i];
              final initials = r.name
                  .split(RegExp(r"\s+"))
                  .where((s) => s.isNotEmpty)
                  .take(2)
                  .map((s) => s[0].toUpperCase())
                  .join();
              return Container(
                width: width * 0.78,
                padding: const EdgeInsets.all(16),
                decoration: p.card(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ...List.generate(
                          5,
                          (_) => Icon(
                            Icons.star_rounded,
                            size: 17,
                            color: p.goldHighlight,
                          ),
                        ),
                        const Spacer(),
                        Image.asset(
                          AppAssets.googleReviewImg,
                          width: 18,
                          height: 18,
                          fit: BoxFit.contain,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: Text(
                        "“${r.text}”",
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: p.body.copyWith(color: p.textPrimary),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Divider(color: p.border, height: 1),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: p.pillBg,
                          child: Text(
                            initials,
                            style: GoogleFonts.outfit(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: p.accent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            r.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.verified_rounded,
                          size: 14,
                          color: p.isDark
                              ? const Color(0xFF60A5FA)
                              : const Color(0xFF1A73E8),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          "Google Verified",
                          style: GoogleFonts.outfit(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
