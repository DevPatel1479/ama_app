import 'dart:ui';

import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/models/team_member_model.dart';
import 'package:ama_legal_solutions/provider/teams/team_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

class _MeetTeamAppBar extends SliverPersistentHeaderDelegate {
  final double screenWidth;
  final double topPadding;

  _MeetTeamAppBar({required this.screenWidth, required this.topPadding});

  final double extraHeight = 40; // tall glass

  @override
  double get minExtent => kToolbarHeight + topPadding + extraHeight;

  @override
  double get maxExtent => kToolbarHeight + topPadding + extraHeight;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF121417).withValues(alpha: 0.92),
            border: const Border(
              bottom: BorderSide(color: Color(0xFF292D34), width: 1),
            ),
          ),
          padding: EdgeInsets.only(
            top: MediaQuery.of(context).padding.top + 8,
            left: 10,
            right: 10,
            bottom: 12,
          ),
          alignment: Alignment.centerLeft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              IconButton(
                padding: EdgeInsets.zero,
                icon: Image.asset(
                  AppAssets.backArrowIcon,
                  width: screenWidth * 0.06,
                  height: screenWidth * 0.06,
                  fit: BoxFit.contain,
                  color: const Color(0xFFECE7DF),
                ),
                onPressed: () => AppNavigation.goBack(context),
                splashRadius: 24,
              ),
              const SizedBox(width: 16),
              Text(
                'Meet the Team',
                style: GoogleFonts.outfit(
                  color: const Color(0xFFECE7DF),
                  fontSize: 21,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _MeetTeamAppBar oldDelegate) =>
      oldDelegate.topPadding != topPadding ||
      oldDelegate.screenWidth != screenWidth;
}

class DarkMeetTeamScreen extends StatefulWidget {
  const DarkMeetTeamScreen({super.key});

  @override
  State<DarkMeetTeamScreen> createState() => _DarkMeetTeamScreenState();
}

class _DarkMeetTeamScreenState extends State<DarkMeetTeamScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Provider.of<TeamProvider>(context, listen: false).fetchTeam();
    });

    _scrollController.addListener(() {
      if (!mounted || !_scrollController.hasClients) return;
      final provider = Provider.of<TeamProvider>(context, listen: false);
      if (_scrollController.position.pixels >=
              _scrollController.position.maxScrollExtent - 200 &&
          !provider.isLoading &&
          provider.hasMore) {
        provider.fetchTeam();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final topPadding = MediaQuery.of(context).padding.top;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    const int crossAxisCount = 2;
    final double spacing = 16;
    final double itemWidth = (screenWidth - spacing * (crossAxisCount + 1)) / 2;
    final double itemHeight = itemWidth * 1.1;

    return Scaffold(
      backgroundColor: const Color(0xFF121417),
      body: Container(
        color: const Color(0xFF121417),
        child: Consumer<TeamProvider>(
          builder: (context, provider, _) {
            final members = provider.members;
            final isLoading = provider.isLoading;

            return RefreshIndicator(
              color: const Color(0xFFF2CE63),
              backgroundColor: const Color(0xFF1B1E23),
              onRefresh: () => provider.fetchTeam(refresh: true),
              child: CustomScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _MeetTeamAppBar(
                      screenWidth: screenWidth,
                      topPadding: topPadding,
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      spacing,
                      spacing,
                      spacing,
                      bottomPadding + spacing,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: members.isEmpty && !isLoading
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: 64),
                              child: Center(
                                child: Column(
                                  children: [
                                    Text(
                                      provider.errorMessage ??
                                          'No team members found',
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.outfit(
                                        color: const Color(0xFF9A968F),
                                        fontSize: 15,
                                      ),
                                    ),
                                    if (provider.errorMessage != null) ...[
                                      const SizedBox(height: 12),
                                      ElevatedButton.icon(
                                        onPressed: () =>
                                            provider.fetchTeam(refresh: true),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(
                                            0xFFF2CE63,
                                          ),
                                          foregroundColor: const Color(
                                            0xFF121417,
                                          ),
                                          elevation: 0,
                                        ),
                                        icon: const Icon(Icons.refresh),
                                        label: const Text('Retry'),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            )
                          : Wrap(
                              spacing: spacing,
                              runSpacing: spacing,
                              alignment: members.length % 2 == 1
                                  ? WrapAlignment.center
                                  : WrapAlignment.start,
                              children: [
                                for (int i = 0; i < members.length; i++)
                                  SizedBox(
                                    width: itemWidth,
                                    height: itemHeight,
                                    child: TeamMemberCard(member: members[i]),
                                  ),

                                if (isLoading)
                                  SizedBox(
                                    width: screenWidth,
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(
                                        vertical: 16,
                                      ),
                                      child: Center(
                                        child: SizedBox(
                                          width: 30,
                                          height: 30,
                                          child: CircularProgressIndicator(
                                            color: Color(0xFFF2CE63),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class TeamMemberCard extends StatelessWidget {
  final TeamMember member;
  final bool isLight;
  const TeamMemberCard({super.key, required this.member, this.isLight = false});

  @override
  Widget build(BuildContext context) {
    final p = HomePalette(!isLight);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Image container
        Expanded(
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: p.card(radius: 16),
            child: member.image.isNotEmpty
                ? CachedNetworkImage(
                    imageUrl: member.image,
                    fit: BoxFit.cover,
                    placeholder: (_, __) => Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: p.goldHighlight,
                          strokeWidth: 2.2,
                        ),
                      ),
                    ),
                    errorWidget: (_, __, ___) => Container(
                      color: p.surfaceAlt,
                      child: Icon(Icons.person, color: p.textMuted, size: 40),
                    ),
                  )
                : Container(
                    color: p.surfaceAlt,
                    child: Center(
                      child: Icon(Icons.person, color: p.textMuted, size: 40),
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          member.name,
          textAlign: TextAlign.center,
          style: GoogleFonts.outfit(
            color: p.textPrimary,
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 3),
        Text(
          member.position,
          textAlign: TextAlign.center,
          style: GoogleFonts.outfit(
            color: p.textMuted,
            fontSize: 12.5,
            fontWeight: FontWeight.w400,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
