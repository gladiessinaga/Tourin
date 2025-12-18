import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class TripDetailPage extends StatelessWidget {
  final DocumentSnapshot tripDoc;

  const TripDetailPage({
    super.key,
    required this.tripDoc,
  });

  // =========================
  // UI THEME (WHITE - BLUE) — UI ONLY
  // =========================
  static const Color _cPrimary = Color(0xFF1E6BFF);
  static const Color _cPrimaryDark = Color(0xFF0F4FD6);
  static const Color _cBg = Color(0xFFF6F9FF);
  static const Color _cText = Color(0xFF0F172A);
  static const Color _cSubtle = Color(0xFF64748B);
  static const Color _cBorder = Color(0xFFE6EEF9);

  TextStyle get _h1 => const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w900,
        height: 1.1,
        letterSpacing: -0.2,
        color: _cText,
      );

  TextStyle get _h2 => const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w900,
        height: 1.15,
        letterSpacing: -0.1,
        color: _cText,
      );

  TextStyle get _muted => const TextStyle(
        fontSize: 13,
        height: 1.35,
        color: _cSubtle,
      );

  Widget _card({required Widget child, EdgeInsets padding = const EdgeInsets.all(14)}) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _cBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    // =========================
    // BACKEND / DATA (TIDAK DIUBAH)
    // =========================
    final data = tripDoc.data() as Map<String, dynamic>;

    final dateFormat = DateFormat('dd MMM yyyy');
    final dayDateFormat = DateFormat('EEE, dd MMM');

    final Timestamp? startTs = data['start_date'];
    final Timestamp? endTs = data['end_date'];

    final DateTime? startDate = startTs?.toDate();
    final DateTime? endDate = endTs?.toDate();

    final String startText = startDate != null ? dateFormat.format(startDate) : '-';
    final String endText = endDate != null ? dateFormat.format(endDate) : '-';

    final String destination = (data['destination'] ?? '') as String;

    final List budgets = (data['budgets'] ?? []) as List;
    final List activitiesByDay = (data['activities_by_day'] ?? []) as List;
    final List reservations = (data['reservations'] ?? []) as List;

    // ✅ cover_base64 (tampilan saja, tidak ubah backend)
    final String? coverBase64 = (data['cover_base64'] as String?)?.trim();

    // ===== summary UX =====
    int totalBudget = 0;
    for (final b in budgets) {
      final amount = (b['amount'] ?? 0);
      if (amount is int) {
        totalBudget += amount;
      } else if (amount is double) {
        totalBudget += amount.toInt();
      } else {
        totalBudget += int.tryParse(amount.toString()) ?? 0;
      }
    }

    int totalDays = 0;
    if (startDate != null && endDate != null) {
      totalDays = endDate.difference(startDate).inDays + 1;
    } else if (activitiesByDay.isNotEmpty) {
      totalDays = activitiesByDay.length;
    }

    int totalActivities = 0;
    for (final d in activitiesByDay) {
      final List acts = d['activities'] ?? [];
      totalActivities += acts.length;
    }

    // =========================
    // UI
    // =========================
    return Scaffold(
      backgroundColor: _cBg,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: _cText,
        title: const Text(
          "Trip Detail",
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        centerTitle: false,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [_cPrimary, _cPrimaryDark],
                ),
              ),
              child: const Icon(Icons.travel_explore_rounded, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _HeaderCard(
                    destination: destination,
                    dateText: "$startText • $endText",
                    totalDays: totalDays,
                    totalActivities: totalActivities,
                    totalBudget: totalBudget,
                    coverBase64: coverBase64,
                    h1: _h1,
                    muted: _muted,
                    card: _card,
                  ),
                  const SizedBox(height: 16),

                  _SectionHeader(
                    title: "Itinerary",
                    subtitle: "Rencana aktivitas per hari perjalananmu.",
                    icon: Icons.map_outlined,
                    h2: _h2,
                    muted: _muted,
                  ),
                  const SizedBox(height: 10),
                  if (activitiesByDay.isEmpty)
                    _EmptyState(
                      text: "Belum ada aktivitas yang tercatat.",
                      card: _card,
                      muted: _muted,
                    )
                  else
                    Column(
                      children: activitiesByDay.map<Widget>((dayData) {
                        final int day = (dayData['day'] ?? 0) is int
                            ? (dayData['day'] ?? 0) as int
                            : int.tryParse((dayData['day'] ?? '0').toString()) ?? 0;

                        final List activities = dayData['activities'] ?? [];

                        String dayLabelDate = '';
                        if (startDate != null && day > 0) {
                          final dateForThisDay = startDate.add(Duration(days: day - 1));
                          dayLabelDate = dayDateFormat.format(dateForThisDay);
                        }

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _DayCard(
                            day: day,
                            dayLabelDate: dayLabelDate,
                            activities: activities,
                            card: _card,
                          ),
                        );
                      }).toList(),
                    ),

                  const SizedBox(height: 16),

                  _SectionHeader(
                    title: "Budget",
                    subtitle: "Rincian pengeluaran yang sudah kamu rencanakan.",
                    icon: Icons.account_balance_wallet_outlined,
                    h2: _h2,
                    muted: _muted,
                  ),
                  const SizedBox(height: 10),
                  if (budgets.isEmpty)
                    _EmptyState(
                      text: "Belum ada budget yang tercatat.",
                      card: _card,
                      muted: _muted,
                    )
                  else
                    _ListCard(
                      card: _card,
                      children: budgets.map<Widget>((b) {
                        final item = (b['item'] ?? '').toString();
                        final desc = (b['desc'] ?? '').toString();
                        final amount = (b['amount'] ?? 0).toString();

                        return _RowTile(
                          leading: _LeadingIcon(icon: Icons.payments_outlined),
                          title: item.trim().isEmpty ? "Budget" : item,
                          subtitle: desc,
                          trailing: Text(
                            "Rp $amount",
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              color: _cPrimary,
                            ),
                          ),
                        );
                      }).toList(),
                    ),

                  const SizedBox(height: 16),

                  _SectionHeader(
                    title: "Reservasi",
                    subtitle: "Hotel, transportasi, atau tiket yang sudah kamu catat.",
                    icon: Icons.bookmark_outline,
                    h2: _h2,
                    muted: _muted,
                  ),
                  const SizedBox(height: 10),
                  if (reservations.isEmpty)
                    _EmptyState(
                      text: "Belum ada reservasi yang tercatat.",
                      card: _card,
                      muted: _muted,
                    )
                  else
                    _ListCard(
                      card: _card,
                      children: reservations.map<Widget>((r) {
                        final title = (r['title'] ?? '').toString();
                        final location = (r['location'] ?? '').toString();
                        final date = (r['date'] ?? '').toString();
                        final time = (r['time'] ?? '').toString();

                        final meta = [
                          if (location.trim().isNotEmpty) location.trim(),
                          if (date.trim().isNotEmpty) date.trim(),
                          if (time.trim().isNotEmpty) time.trim(),
                        ].join(" • ");

                        return _RowTile(
                          leading: _LeadingIcon(icon: Icons.bookmark_outline),
                          title: title.trim().isEmpty ? "Reservasi" : title.trim(),
                          subtitle: meta,
                        );
                      }).toList(),
                    ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================
// UI COMPONENTS (PURE UI)
// ============================

class _HeaderCard extends StatelessWidget {
  final String destination;
  final String dateText;
  final int totalDays;
  final int totalActivities;
  final int totalBudget;
  final String? coverBase64;

  final TextStyle h1;
  final TextStyle muted;
  final Widget Function({required Widget child, EdgeInsets padding}) card;

  static const Color _cPrimary = Color(0xFF1E6BFF);
  static const Color _cPrimaryDark = Color(0xFF0F4FD6);
  static const Color _cText = Color(0xFF0F172A);

  const _HeaderCard({
    required this.destination,
    required this.dateText,
    required this.totalDays,
    required this.totalActivities,
    required this.totalBudget,
    required this.coverBase64,
    required this.h1,
    required this.muted,
    required this.card,
  });

  @override
  Widget build(BuildContext context) {
    Widget coverWidget() {
      if (coverBase64 != null && coverBase64!.trim().isNotEmpty) {
        try {
          final bytes = base64Decode(coverBase64!);
          return Image.memory(
            bytes,
            fit: BoxFit.cover,
            width: double.infinity,
            height: 190,
          );
        } catch (_) {
          // fallback
        }
      }

      return Container(
        height: 190,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              _cPrimary.withOpacity(0.14),
              _cPrimaryDark.withOpacity(0.08),
              Colors.white,
            ],
          ),
        ),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.image_outlined, color: _cPrimary, size: 34),
              SizedBox(height: 8),
              Text(
                "Belum ada cover",
                style: TextStyle(fontWeight: FontWeight.w800, color: _cText),
              ),
            ],
          ),
        ),
      );
    }

    final title = destination.trim().isEmpty ? "Perjalanan tanpa judul" : destination.trim();

    return card(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 190, child: coverWidget()),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: h1),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: _cPrimary.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.calendar_month_rounded, size: 18, color: _cPrimary),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(dateText, style: muted)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _SummaryChip(icon: Icons.today_rounded, label: totalDays > 0 ? "$totalDays hari" : "Durasi belum ada"),
                      _SummaryChip(icon: Icons.list_alt_rounded, label: "$totalActivities aktivitas"),
                      if (totalBudget > 0) _SummaryChip(icon: Icons.account_balance_wallet_outlined, label: "Rp $totalBudget"),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  final IconData icon;
  final String label;

  static const Color _cPrimary = Color(0xFF1E6BFF);

  const _SummaryChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: _cPrimary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _cPrimary.withOpacity(0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: _cPrimary),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: _cPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;

  final TextStyle h2;
  final TextStyle muted;

  static const Color _cPrimary = Color(0xFF1E6BFF);

  const _SectionHeader({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.h2,
    required this.muted,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: _cPrimary.withOpacity(0.10),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: _cPrimary, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: h2.copyWith(color: _cPrimary)),
              const SizedBox(height: 2),
              Text(subtitle, style: muted),
            ],
          ),
        ),
      ],
    );
  }
}

class _DayCard extends StatelessWidget {
  final int day;
  final String dayLabelDate;
  final List activities;

  final Widget Function({required Widget child, EdgeInsets padding}) card;

  static const Color _cPrimary = Color(0xFF1E6BFF);
  static const Color _cText = Color(0xFF0F172A);
  static const Color _cSubtle = Color(0xFF64748B);

  const _DayCard({
    required this.day,
    required this.dayLabelDate,
    required this.activities,
    required this.card,
  });

  @override
  Widget build(BuildContext context) {
    return card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: _cPrimary.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.flag_rounded, size: 16, color: _cPrimary),
                    const SizedBox(width: 6),
                    Text(
                      day > 0 ? "Day $day" : "Day",
                      style: const TextStyle(fontWeight: FontWeight.w900, color: _cPrimary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (dayLabelDate.isNotEmpty)
                Text(
                  dayLabelDate,
                  style: const TextStyle(fontSize: 12, color: _cSubtle, fontWeight: FontWeight.w600),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (activities.isEmpty)
            const Text(
              "Belum ada aktivitas di hari ini.",
              style: TextStyle(fontSize: 13, color: _cSubtle),
            )
          else
            Column(
              children: activities.map<Widget>((act) {
                final String timeText = (act['time'] ?? '').toString();
                final String activityText = (act['activity'] ?? '').toString();
                return _TimelineRow(timeText: timeText, activityText: activityText);
              }).toList(),
            ),
        ],
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  final String timeText;
  final String activityText;

  static const Color _cPrimary = Color(0xFF1E6BFF);
  static const Color _cText = Color(0xFF0F172A);
  static const Color _cSubtle = Color(0xFF64748B);

  const _TimelineRow({
    required this.timeText,
    required this.activityText,
  });

  @override
  Widget build(BuildContext context) {
    final displayTime = timeText.trim().isEmpty ? "--:--" : timeText.trim();
    final displayAct = activityText.trim().isEmpty ? "Aktivitas" : activityText.trim();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 74,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: _cPrimary.withOpacity(0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _cPrimary.withOpacity(0.16)),
            ),
            child: Text(
              displayTime,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: _cPrimary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Column(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: _cPrimary,
                    shape: BoxShape.circle,
                  ),
                ),
                Container(
                  width: 2,
                  height: 26,
                  color: _cPrimary.withOpacity(0.18),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              displayAct,
              style: const TextStyle(
                fontSize: 14,
                height: 1.35,
                fontWeight: FontWeight.w700,
                color: _cText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ListCard extends StatelessWidget {
  final List<Widget> children;
  final Widget Function({required Widget child, EdgeInsets padding}) card;

  const _ListCard({required this.children, required this.card});

  @override
  Widget build(BuildContext context) {
    return card(
      padding: EdgeInsets.zero,
      child: Column(
        children: _withDividers(children),
      ),
    );
  }

  List<Widget> _withDividers(List<Widget> tiles) {
    final out = <Widget>[];
    for (int i = 0; i < tiles.length; i++) {
      out.add(tiles[i]);
      if (i != tiles.length - 1) {
        out.add(const Divider(height: 1, thickness: 1, color: Color(0xFFE6EEF9)));
      }
    }
    return out;
  }
}

class _RowTile extends StatelessWidget {
  final Widget leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;

  static const Color _cText = Color(0xFF0F172A);
  static const Color _cSubtle = Color(0xFF64748B);

  const _RowTile({
    required this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          leading,
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w900, color: _cText),
                ),
                if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: const TextStyle(fontSize: 13, color: _cSubtle, height: 1.3),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 10),
            trailing!,
          ],
        ],
      ),
    );
  }
}

class _LeadingIcon extends StatelessWidget {
  final IconData icon;

  static const Color _cPrimary = Color(0xFF1E6BFF);

  const _LeadingIcon({required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: _cPrimary.withOpacity(0.10),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: _cPrimary, size: 20),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String text;
  final Widget Function({required Widget child, EdgeInsets padding}) card;
  final TextStyle muted;

  static const Color _cPrimary = Color(0xFF1E6BFF);

  const _EmptyState({
    required this.text,
    required this.card,
    required this.muted,
  });

  @override
  Widget build(BuildContext context) {
    return card(
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: _cPrimary.withOpacity(0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.info_outline_rounded, color: _cPrimary),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: muted)),
        ],
      ),
    );
  }
}
