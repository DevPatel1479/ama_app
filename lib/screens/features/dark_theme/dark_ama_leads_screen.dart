import 'dart:ui';

import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/models/ama_lead_model.dart';
import 'package:ama_legal_solutions/models/bill_cut_leads_model.dart';
import 'package:ama_legal_solutions/provider/ama/ama_leads_provider.dart';
import 'package:ama_legal_solutions/provider/billcut/billcut_leads_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/utils/contact_launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

class _AmaLeadsHeaderBar extends StatelessWidget {
  final double screenWidth;

  const _AmaLeadsHeaderBar({required this.screenWidth});

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top;
    return SizedBox(
      height: kToolbarHeight + topPad + 35,
      child: ClipRect(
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
              top: topPad + 8,
              left: 10,
              right: 10,
              bottom: 12,
            ),
            alignment: Alignment.centerLeft,
            child: Row(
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
                  'Leads',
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
      ),
    );
  }
}

String _formatSyncedAt(DateTime? date) {
  if (date == null) return "Not synced yet";

  return DateFormat('dd MMM yyyy • hh:mm a').format(date);
}

class LeadsTabBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onChanged;

  const LeadsTabBar({
    super.key,
    required this.currentIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final isSmall = w < 360;

    return Container(
      margin: EdgeInsets.symmetric(horizontal: w * 0.04, vertical: 8),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1E23),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF2A2E35)),
      ),
      child: Row(
        children: [
          _tabItem("AMA Leads", 0, isSmall),
          _tabItem("BillCut Leads", 1, isSmall),
        ],
      ),
    );
  }

  Widget _tabItem(String title, int index, bool isSmall) {
    final isActive = currentIndex == index;

    return Expanded(
      child: GestureDetector(
        onTap: () => onChanged(index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: EdgeInsets.symmetric(vertical: isSmall ? 10 : 12),
          decoration: BoxDecoration(
            color: isActive ? const Color(0xFFF2CE63) : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Center(
            child: Text(
              title,
              style: GoogleFonts.outfit(
                color: isActive
                    ? const Color(0xFF121417)
                    : const Color(0xFF9A968F),
                fontSize: isSmall ? 12 : 14,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LeadCard extends StatelessWidget {
  final AmaLeadModel lead;

  const LeadCard({super.key, required this.lead});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final isSmall = w < 360;
    final phone = lead.mobile.toString().trim();
    final hasPhone = phone.isNotEmpty && phone != '0' && phone != 'null';

    return GestureDetector(
      onTap: hasPhone ? () => FirmContact.call(context, phone: phone) : null,
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: w * 0.04, vertical: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1E23),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF2A2E35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            /// ✅ Name + Synced At (right aligned)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                /// Name (left)
                Expanded(
                  child: Text(
                    lead.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      color: const Color(0xFFECE7DF),
                      fontSize: isSmall ? 14 : 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),

                const SizedBox(width: 8),

                /// Synced At (right)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF23272E),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _formatSyncedAt(lead.syncedAt),
                    textAlign: TextAlign.right,
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF9A968F),
                      fontSize: isSmall ? 10 : 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 6),

            Text(
              "Source: ${lead.sourceDatabase}",
              style: GoogleFonts.outfit(
                color: const Color(0xFFB9B4AC),
                fontSize: isSmall ? 12 : 13,
              ),
            ),

            const SizedBox(height: 6),

            Row(
              children: [
                const Icon(Icons.call, color: Color(0xFF56C288), size: 16),
                const SizedBox(width: 6),
                Text(
                  hasPhone ? phone : '—',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF56C288),
                    fontSize: isSmall ? 13 : 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class BillcutLeadCard extends StatelessWidget {
  final BillcutLead lead;
  const BillcutLeadCard({super.key, required this.lead});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final isSmall = w < 360;
    final phone = (lead.mobile ?? '').trim();
    final hasPhone = phone.isNotEmpty && phone != 'null';

    return GestureDetector(
      onTap: hasPhone ? () => FirmContact.call(context, phone: phone) : null,
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: w * 0.04, vertical: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1E23),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF2A2E35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Name + synced
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    lead.name ?? 'Unknown',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      color: const Color(0xFFECE7DF),
                      fontSize: isSmall ? 14 : 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF23272E),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _formatSyncedAt(lead.syncedDate),
                    textAlign: TextAlign.right,
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF9A968F),
                      fontSize: isSmall ? 10 : 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),

            Row(
              children: [
                const Icon(Icons.call, color: Color(0xFF56C288), size: 16),
                const SizedBox(width: 6),
                Text(
                  lead.mobile ?? '—',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF56C288),
                    fontSize: isSmall ? 13 : 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class DarkAmaLeadsScreen extends StatefulWidget {
  final String name;
  const DarkAmaLeadsScreen({super.key, required this.name});

  @override
  State<DarkAmaLeadsScreen> createState() => _DarkAmaLeadsScreenState();
}

class _DarkAmaLeadsScreenState extends State<DarkAmaLeadsScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  int _currentTab = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      context.read<AmaLeadsProvider>().fetchLeads(name: widget.name);
      context.read<BillCutLeadsProvider>().fetchLeads(name: widget.name);
    });

    _scrollController.addListener(() {
      if (!mounted || !_scrollController.hasClients) return;
      final pixels = _scrollController.position.pixels;
      final max = _scrollController.position.maxScrollExtent;
      if (pixels >= max - 200) {
        if (_currentTab == 0) {
          final p = context.read<AmaLeadsProvider>();
          if (p.hasMore && !p.isLoading && !p.isFetchingMore) p.fetchMore();
        } else {
          final p = context.read<BillCutLeadsProvider>();
          if (p.hasMore && !p.isLoading && !p.isFetchingMore) p.fetchMore();
        }
      }
    });
  }

  Future<void> _onRefresh() async {
    _searchController.clear();
    if (_currentTab == 0) {
      await context.read<AmaLeadsProvider>().fetchLeads(
        name: widget.name,
        reset: true,
        search: '',
      );
    } else {
      await context.read<BillCutLeadsProvider>().fetchLeads(
        name: widget.name,
        reset: true,
        search: '',
      );
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Widget _buildSearch({
    required String search,
    required Function(String) onChanged,
    required VoidCallback onClear,
  }) {
    final w = MediaQuery.of(context).size.width;
    final isSmall = w < 360;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, isSmall ? 6 : 10, 16, isSmall ? 6 : 10),
      child: TextField(
        controller: _searchController,
        onChanged: onChanged,
        style: GoogleFonts.outfit(
          color: const Color(0xFFECE7DF),
          fontSize: isSmall ? 13 : 15,
        ),
        cursorColor: const Color(0xFFF2CE63),
        decoration: InputDecoration(
          hintText: "Search by name or phone",
          hintStyle: GoogleFonts.outfit(color: const Color(0xFF9A968F)),
          prefixIcon: const Icon(
            Icons.search,
            color: Color(0xFF9A968F),
            size: 20,
          ),
          suffixIcon: search.isNotEmpty
              ? IconButton(
                  icon: const Icon(
                    Icons.close,
                    color: Color(0xFF9A968F),
                    size: 18,
                  ),
                  onPressed: () {
                    _searchController.clear();
                    onClear();
                    FocusManager.instance.primaryFocus?.unfocus();
                  },
                )
              : null,
          filled: true,
          fillColor: const Color(0xFF1B1E23),
          contentPadding: EdgeInsets.symmetric(vertical: isSmall ? 10 : 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF2A2E35)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF2A2E35)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFF2CE63), width: 1.4),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyOrError({
    required String emptyLabel,
    required String? errorMessage,
  }) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 72),
      children: [
        Center(
          child: Column(
            children: [
              Text(
                errorMessage ?? emptyLabel,
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  color: const Color(0xFF9A968F),
                  fontSize: 14.5,
                ),
              ),
              if (errorMessage != null) ...[
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: _onRefresh,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF2CE63),
                    foregroundColor: const Color(0xFF121417),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text("Retry"),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFF121417),
        body: SizedBox.expand(
          child: Container(
            color: const Color(0xFF121417),
            child: SafeArea(
              top: false,
              bottom: false,
              child: Consumer2<AmaLeadsProvider, BillCutLeadsProvider>(
                builder: (context, amaProvider, billCutProvider, _) {
                  final isAma = _currentTab == 0;

                  return Column(
                    children: [
                      _AmaLeadsHeaderBar(screenWidth: w),
                      LeadsTabBar(
                        currentIndex: _currentTab,
                        onChanged: (i) {
                          setState(() {
                            _currentTab = i;
                            _searchController.clear();
                          });

                          if (i == 0) {
                            final p = context.read<AmaLeadsProvider>();
                            p.fetchLeads(
                              name: widget.name,
                              reset: true,
                              search: '',
                            );
                          } else {
                            final p = context.read<BillCutLeadsProvider>();
                            p.fetchLeads(
                              name: widget.name,
                              reset: true,
                              search: '',
                            );
                          }
                        },
                      ),
                      _buildSearch(
                        search: isAma
                            ? amaProvider.search
                            : billCutProvider.search,
                        onChanged: (v) {
                          if (_currentTab == 0) {
                            amaProvider.setSearch(v);
                          } else {
                            billCutProvider.setSearch(v);
                          }
                        },
                        onClear: () {
                          if (_currentTab == 0) {
                            amaProvider.setSearch("");
                          } else {
                            billCutProvider.setSearch("");
                          }
                        },
                      ),
                      Expanded(
                        child: RefreshIndicator(
                          onRefresh: _onRefresh,
                          color: const Color(0xFFF2CE63),
                          backgroundColor: const Color(0xFF1B1E23),
                          child: isAma
                              ? (amaProvider.isLoading
                                    ? const Center(
                                        child: CircularProgressIndicator(
                                          color: Color(0xFFF2CE63),
                                        ),
                                      )
                                    : amaProvider.leads.isEmpty
                                    ? _buildEmptyOrError(
                                        emptyLabel: "No AMA leads found",
                                        errorMessage: amaProvider.errorMessage,
                                      )
                                    : ListView.builder(
                                        controller: _scrollController,
                                        physics:
                                            const AlwaysScrollableScrollPhysics(),
                                        padding: EdgeInsets.only(
                                          bottom:
                                              MediaQuery.of(
                                                context,
                                              ).padding.bottom +
                                              16,
                                        ),
                                        itemCount:
                                            amaProvider.leads.length +
                                            (amaProvider.isFetchingMore
                                                ? 1
                                                : 0),
                                        itemBuilder: (context, index) {
                                          if (index ==
                                              amaProvider.leads.length) {
                                            return const Padding(
                                              padding: EdgeInsets.symmetric(
                                                vertical: 20,
                                              ),
                                              child: Center(
                                                child:
                                                    CircularProgressIndicator(
                                                      color: Color(0xFFF2CE63),
                                                    ),
                                              ),
                                            );
                                          }
                                          final lead = amaProvider.leads[index];
                                          return LeadCard(lead: lead);
                                        },
                                      ))
                              : (billCutProvider.isLoading
                                    ? const Center(
                                        child: CircularProgressIndicator(
                                          color: Color(0xFFF2CE63),
                                        ),
                                      )
                                    : billCutProvider.leads.isEmpty
                                    ? _buildEmptyOrError(
                                        emptyLabel: "No BillCut leads found",
                                        errorMessage:
                                            billCutProvider.errorMessage,
                                      )
                                    : ListView.builder(
                                        controller: _scrollController,
                                        physics:
                                            const AlwaysScrollableScrollPhysics(),
                                        padding: EdgeInsets.only(
                                          bottom:
                                              MediaQuery.of(
                                                context,
                                              ).padding.bottom +
                                              16,
                                        ),
                                        itemCount:
                                            billCutProvider.leads.length +
                                            (billCutProvider.isFetchingMore
                                                ? 1
                                                : 0),
                                        itemBuilder: (context, index) {
                                          if (index ==
                                              billCutProvider.leads.length) {
                                            return const Padding(
                                              padding: EdgeInsets.symmetric(
                                                vertical: 20,
                                              ),
                                              child: Center(
                                                child:
                                                    CircularProgressIndicator(
                                                      color: Color(0xFFF2CE63),
                                                    ),
                                              ),
                                            );
                                          }
                                          final item =
                                              billCutProvider.leads[index];
                                          return BillcutLeadCard(lead: item);
                                        },
                                      )),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
