import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/formatters.dart';
import '../../config/theme.dart';
import '../../models/ride.dart';
import '../../models/support.dart';
import '../../state/app_state.dart';
import '../../widgets/common.dart';

/// What the report screen opens with: an optional trip and a preselected category.
class ReportArgs {
  const ReportArgs({this.ride, this.category});
  final Ride? ride;
  final String? category;
}

/// Sends a problem report to the Minna Ride team (it appears in the admin's Help requests).
class ReportProblemScreen extends StatefulWidget {
  const ReportProblemScreen({super.key, this.args = const ReportArgs()});
  final ReportArgs args;

  @override
  State<ReportProblemScreen> createState() => _ReportProblemScreenState();
}

class _ReportProblemScreenState extends State<ReportProblemScreen> {
  late String _category = widget.args.category ?? (widget.args.ride != null ? 'ride' : 'other');
  late Ride? _ride = widget.args.ride;
  final _message = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _message.text.trim();
    if (text.length < 10) return showSnack(context, 'Please describe the problem in a sentence or two.');
    setState(() => _sending = true);
    try {
      await context.read<AppState>().submitTicket(category: _category, message: text, ride: _ride);
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, "Thanks, we've got your report. You'll see our reply under Help & Support.");
    } catch (e) {
      if (mounted) showSnack(context, '$e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final trips = context.watch<AppState>().history.take(10).toList();
    if (_ride != null && !trips.contains(_ride)) trips.insert(0, _ride!);

    return Scaffold(
      appBar: AppBar(title: const Text('Report a problem')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            const SectionTitle('What went wrong?'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in supportCategories.entries)
                  ChoiceChip(
                    label: Text(e.value),
                    selected: _category == e.key,
                    onSelected: (_) => setState(() => _category = e.key),
                    selectedColor: AppColors.greenLight,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: _category == e.key ? AppColors.greenDark : AppColors.black,
                    ),
                    side: BorderSide(color: _category == e.key ? AppColors.green : AppColors.grey200),
                    showCheckmark: false,
                  ),
              ],
            ),
            if (_category == 'safety') ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: const Color(0xFFFDECEA), borderRadius: BorderRadius.circular(14)),
                child: const Text('If you are in danger right now, call 112 first. Our safety team reviews these reports with priority.',
                    style: TextStyle(fontWeight: FontWeight.w600, height: 1.35)),
              ),
            ],
            const SizedBox(height: 24),
            const SectionTitle('Which trip?'),
            if (trips.isEmpty)
              const Text('No trips yet. You can still send a report.', style: TextStyle(color: AppColors.grey600))
            else
              DropdownButtonFormField<Ride?>(
                initialValue: _ride,
                isExpanded: true,
                decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12)),
                items: [
                  const DropdownMenuItem<Ride?>(value: null, child: Text('Not about a specific trip')),
                  for (final r in trips)
                    DropdownMenuItem<Ride?>(
                      value: r,
                      child: Text('${shortDate(r.createdAt)} · ${r.pickup.name} → ${r.dropoff.name}',
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (r) => setState(() => _ride = r),
              ),
            const SizedBox(height: 24),
            const SectionTitle('Tell us what happened'),
            TextField(
              controller: _message,
              minLines: 5,
              maxLines: 10,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: _category == 'lost_item'
                    ? 'What did you leave behind, and where were you sitting?'
                    : 'Give as much detail as you can: what happened, and when.',
              ),
            ),
            const SizedBox(height: 12),
            PrimaryButton(label: 'Send report', icon: Icons.send_rounded, loading: _sending, onPressed: _send),
          ],
        ),
      ),
    );
  }
}
