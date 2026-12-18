import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/custom_widgets/golden_light_theme_layout.dart';
import 'package:ama_legal_solutions/provider/teams/team_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/screens/features/dark_theme/dark_meet_team_screen.dart'
    show TeamMemberCard;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart' show GoogleFonts;
import 'package:provider/provider.dart';

class LightMeetTeamScreen extends StatefulWidget {
  const LightMeetTeamScreen({super.key});

  @override
  State<LightMeetTeamScreen> createState() => _LightMeetTeamScreenState();
}

class _LightMeetTeamScreenState extends State<LightMeetTeamScreen> {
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
    final media = MediaQuery.of(context);
    final screenWidth = media.size.width;
    final topPadding = media.padding.top;
    final bottomPadding = media.padding.bottom;

    const int crossAxisCount = 2;
    final double spacing = 16;
    final double itemWidth = (screenWidth - spacing * (crossAxisCount + 1)) / 2;
    final double itemHeight = itemWidth * 1.1;
    final appBarHeight = screenWidth * 0.16;
    return Scaffold(
      extendBody: true,
      backgroundColor: const Color(0xFFFBF7EE),

      appBar: PreferredSize(
        preferredSize: Size.fromHeight(topPadding + appBarHeight),
        child: Container(
          padding: EdgeInsets.only(
            top: topPadding,
            left: screenWidth * 0.02,
            right: screenWidth * 0.04,
          ),
          decoration: const BoxDecoration(
            color: Color(0xFFFBF7EE),
            border: Border(
              bottom: BorderSide(color: Color(0xFFEAE0CD), width: 1),
            ),
          ),
          child: SizedBox(
            height: appBarHeight,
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
                    color: const Color(0xFF2D2319),
                  ),
                  onPressed: () => AppNavigation.goBack(context),
                  splashRadius: 24,
                ),

                SizedBox(width: screenWidth * 0.02),

                Expanded(
                  child: Text(
                    "Meet the Team",
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF2D2319),
                      fontSize: screenWidth * 0.056,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: GradientTopLayout(
        screenName: "home",
        keepExpanded: false,
        child: Consumer<TeamProvider>(
          builder: (context, provider, _) {
            final members = provider.members;
            final isLoading = provider.isLoading;

            return SafeArea(
              child: RefreshIndicator(
                color: const Color(0xFFE2BC42),
                backgroundColor: Colors.white,
                onRefresh: () => provider.fetchTeam(refresh: true),
                child: CustomScrollView(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  slivers: [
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
                                padding: const EdgeInsets.symmetric(
                                  vertical: 64,
                                ),
                                child: Center(
                                  child: Column(
                                    children: [
                                      Text(
                                        provider.errorMessage ??
                                            'No team members found',
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.outfit(
                                          color: const Color(0xFF766A5C),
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
                                              0xFF2D2319,
                                            ),
                                            foregroundColor: const Color(
                                              0xFFFFFBF1,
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
                                      child: TeamMemberCard(
                                        member: members[i],
                                        isLight: true,
                                      ),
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
                                              color: Color(0xFFE2BC42),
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
              ),
            );
          },
        ),
      ),
    );
  }
}
