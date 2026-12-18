import 'dart:ui';

import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/models/ama_lead_model.dart';
import 'package:ama_legal_solutions/models/bill_cut_leads_model.dart';
import 'package:ama_legal_solutions/provider/ama/ama_leads_provider.dart';
import 'package:ama_legal_solutions/provider/billcut/billcut_leads_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/utils/contact_launcher.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

class _AmaLeadsAppBar extends StatelessWidget {
  final double screenWidth;

  const _AmaLeadsAppBar({required this.screenWidth});

  @override
  Widget build(BuildContext context) {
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
    );
  }
}

String _formatSyncedAt(DateTime? date) {
  if (date == null) return "Not synced yet";

  return DateFormat('dd MMM yyyy • hh:mm a').format(date);
}

class AdminLeadCard extends StatelessWidget {
  final AmaLeadModel lead;

  const AdminLeadCard({super.key, required this.lead});

  @override
  Widget build(BuildContext context) {
    final isSmall = MediaQuery.of(context).size.width < 360;
    final phone = lead.mobile.toString().trim();
    final hasPhone = phone.isNotEmpty && phone != '0' && phone != 'null';
    return InkWell(
      onTap: hasPhone ? () => FirmContact.call(context, phone: phone) : null,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1E23),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF2A2E35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            /// 🔹 Row 1: Name + SyncedAt
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF9A968F),
                      fontSize: isSmall ? 10 : 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            /// 🔹 Row 2: Source + Mobile
            Row(
              children: [
                Expanded(
                  child: Text(
                    "Source: ${lead.sourceDatabase}",
                    style: GoogleFonts.outfit(
                      color: const Color(0xFFB9B4AC),
                      fontSize: isSmall ? 12 : 13,
                    ),
                  ),
                ),
                const Icon(Icons.call, size: 16, color: Color(0xFF56C288)),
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

            const SizedBox(height: 8),

            /// 🔹 Assigned To
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF23272E),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  "Assigned: ${lead.assignedToRaw.isNotEmpty ? lead.assignedToRaw : lead.assignedTo}",
                  style: GoogleFonts.outfit(
                    color: const Color(0xFFB9B4AC),
                    fontSize: isSmall ? 11 : 12,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AdminBillCutLeadCard extends StatelessWidget {
  final BillcutLead lead;

  const AdminBillCutLeadCard({super.key, required this.lead});

  @override
  Widget build(BuildContext context) {
    final isSmall = MediaQuery.of(context).size.width < 360;
    final phone = (lead.mobile ?? '').trim();
    final hasPhone = phone.isNotEmpty && phone != 'null';

    return InkWell(
      onTap: hasPhone ? () => FirmContact.call(context, phone: phone) : null,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1E23),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF2A2E35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            /// 🔹 Row 1: Name + SyncedAt
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    lead.name ?? "N/A",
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
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF9A968F),
                      fontSize: isSmall ? 10 : 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            /// 🔹 Row 2: Assigned To + Mobile (Responsive)
            Row(
              children: [
                /// Assigned To (left)
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF23272E),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      "Assigned: ${lead.assignedTo ?? '—'}",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        color: const Color(0xFFB9B4AC),
                        fontSize: isSmall ? 11 : 12,
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 10),

                /// Phone (right)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.call, size: 16, color: Color(0xFF56C288)),
                    const SizedBox(width: 6),
                    Text(
                      hasPhone ? phone : '—',
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF56C288),
                        fontSize: isSmall ? 13 : 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class AdminLeadsHeader extends StatelessWidget {
  const AdminLeadsHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final isSmall = MediaQuery.of(context).size.width < 360;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      color: const Color(0xFF1B1E23),
      child: Row(
        children: [
          _head("Name", flex: 2, isSmall: isSmall),
          _head("Source", flex: 1, isSmall: isSmall),
          _head("Mobile", flex: 1, isSmall: isSmall),
          _head("Assigned To", flex: 2, isSmall: isSmall),
        ],
      ),
    );
  }

  Widget _head(String text, {required int flex, required bool isSmall}) {
    return Expanded(
      flex: flex,
      child: Text(
        text,
        style: GoogleFonts.outfit(
          color: const Color(0xFFECE7DF),
          fontSize: isSmall ? 12 : 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class DarkAdminAmaLeadsScreen extends StatefulWidget {
  const DarkAdminAmaLeadsScreen({super.key});

  @override
  State<DarkAdminAmaLeadsScreen> createState() =>
      _DarkAdminAmaLeadsScreenState();
}

class AdminLeadsTabBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onChanged;

  const AdminLeadsTabBar({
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

class _DarkAdminAmaLeadsScreenState extends State<DarkAdminAmaLeadsScreen> {
  final _scroll = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  int _currentTab = 0;
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      context.read<AmaLeadsProvider>().fetchAdminLeads();
      context.read<BillCutLeadsProvider>().fetchAdminLeads();
    });

    _scroll.addListener(() {
      if (!mounted || !_scroll.hasClients) return;
      final pixels = _scroll.position.pixels;
      final max = _scroll.position.maxScrollExtent;
      if (pixels >= max - 200) {
        if (_currentTab == 0) {
          final p = context.read<AmaLeadsProvider>();
          if (p.hasMore && !p.isLoading && !p.isFetchingMore) {
            p.fetchMoreAdmin();
          }
        } else {
          final p = context.read<BillCutLeadsProvider>();
          if (p.hasMore && !p.isLoading && !p.isFetchingMore) {
            p.fetchMoreAdmin();
          }
        }
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    _searchController.clear();

    if (_currentTab == 0) {
      await context.read<AmaLeadsProvider>().fetchAdminLeads(
        reset: true,
        search: '',
      );
    } else {
      await context.read<BillCutLeadsProvider>().fetchAdminLeads(
        reset: true,
        search: '',
      );
    }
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

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final h = MediaQuery.of(context).size.height;

    return Scaffold(
      backgroundColor: const Color(0xFF121417),
      body: Stack(
        children: [
          /// 🌌 Full Screen Background
          Container(width: w, height: h, color: const Color(0xFF121417)),

          /// 🧊 Foreground Content
          SafeArea(
            top: false,
            bottom: false,
            child: Consumer2<AmaLeadsProvider, BillCutLeadsProvider>(
              builder: (context, amaProvider, billCutProvider, _) {
                final isAma = _currentTab == 0;
                return Column(
                  children: [
                    SizedBox(
                      height:
                          kToolbarHeight +
                          MediaQuery.of(context).padding.top +
                          40,
                      child: _AmaLeadsAppBar(screenWidth: w),
                    ),

                    AdminLeadsTabBar(
                      currentIndex: _currentTab,
                      onChanged: (i) {
                        setState(() {
                          _currentTab = i;
                          _searchController.clear();
                        });

                        if (i == 0) {
                          final p = context.read<AmaLeadsProvider>();
                          p.setSearch("", isAdmin: true);
                          // fetch if empty or never loaded
                          if (p.leads.isEmpty && !p.isLoading) {
                            p.fetchAdminLeads(reset: true);
                          }
                        } else {
                          final p = context.read<BillCutLeadsProvider>();
                          p.setSearch("", isAdmin: true);
                          // important: always try to fetch immediately when switching to BillCut
                          // (avoid waiting for debounce). Use reset: false if you want append behavior.
                          if (!p.isLoading) {
                            // If you want to avoid refetch every time and only fetch when empty:
                            // if (p.leads.isEmpty || !p.hasLoadedOnce) p.fetchLeads(name: widget.name, reset: true);
                            p.fetchAdminLeads(reset: true);
                          }
                        }
                      },
                    ),
                    _buildSearch(
                      search: isAma
                          ? amaProvider.search
                          : billCutProvider.search,
                      onChanged: (v) {
                        if (_currentTab == 0) {
                          amaProvider.setSearch(v, isAdmin: true);
                        } else {
                          billCutProvider.setSearch(v, isAdmin: true);
                        }
                      },
                      onClear: () {
                        if (_currentTab == 0) {
                          amaProvider.setSearch("", isAdmin: true);
                        } else {
                          billCutProvider.setSearch("", isAdmin: true);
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
                                  ? ListView(
                                      physics:
                                          const AlwaysScrollableScrollPhysics(),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 24,
                                        vertical: 72,
                                      ),
                                      children: [
                                        Center(
                                          child: Text(
                                            amaProvider.errorMessage ??
                                                "No AMA leads found",
                                            textAlign: TextAlign.center,
                                            style: GoogleFonts.outfit(
                                              color: const Color(0xFF9A968F),
                                            ),
                                          ),
                                        ),
                                      ],
                                    )
                                  : ListView.builder(
                                      controller: _scroll,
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
                                          (amaProvider.isFetchingMore ? 1 : 0),
                                      itemBuilder: (context, index) {
                                        if (index == amaProvider.leads.length) {
                                          return const Padding(
                                            padding: EdgeInsets.symmetric(
                                              vertical: 20,
                                            ),
                                            child: Center(
                                              child: CircularProgressIndicator(
                                                color: Color(0xFFF2CE63),
                                              ),
                                            ),
                                          );
                                        }
                                        final lead = amaProvider.leads[index];
                                        return AdminLeadCard(lead: lead);
                                      },
                                    ))
                            : (billCutProvider.isLoading
                                  ? const Center(
                                      child: CircularProgressIndicator(
                                        color: Color(0xFFF2CE63),
                                      ),
                                    )
                                  : billCutProvider.leads.isEmpty
                                  ? ListView(
                                      physics:
                                          const AlwaysScrollableScrollPhysics(),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 24,
                                        vertical: 72,
                                      ),
                                      children: [
                                        Center(
                                          child: Text(
                                            billCutProvider.errorMessage ??
                                                "No BillCut leads found",
                                            textAlign: TextAlign.center,
                                            style: GoogleFonts.outfit(
                                              color: const Color(0xFF9A968F),
                                            ),
                                          ),
                                        ),
                                      ],
                                    )
                                  : ListView.builder(
                                      controller: _scroll,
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
                                              child: CircularProgressIndicator(
                                                color: Color(0xFFF2CE63),
                                              ),
                                            ),
                                          );
                                        }
                                        final item =
                                            billCutProvider.leads[index];
                                        // it's a BillcutLead already; safe to render
                                        return AdminBillCutLeadCard(lead: item);
                                      },
                                    )),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
