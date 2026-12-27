import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/seismic_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/node_place.dart';
import '../../help/help_sheet.dart';
import '../widgets/node_status_panel.dart';

typedef AddLocation =
    Future<void> Function(String name, String place, {required bool show});
typedef RemoveLocation =
    Future<void> Function(NodePlace place, {required bool isCurrent});

/// "Node Location", as on the node's admin page (LocationView.js).
class AdminLocationScreen extends StatefulWidget {
  final Future<void> Function(NodePlace? place) onSelect;
  final AddLocation onAdd;
  final RemoveLocation onRemove;
  const AdminLocationScreen({
    super.key,
    required this.onSelect,
    required this.onAdd,
    required this.onRemove,
  });

  @override
  State<AdminLocationScreen> createState() => _AdminLocationScreenState();
}

class _AdminLocationScreenState extends State<AdminLocationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _place = TextEditingController();
  bool _show = true;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _place.dispose();
    super.dispose();
  }

  Future<bool> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    var ok = true;
    try {
      await action();
    } catch (_) {
      ok = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not save. Check the internet connection, then sign in again.',
            ),
          ),
        );
      }
    }
    if (mounted) setState(() => _busy = false);
    return ok;
  }

  static String _clean(String s) => s.trim().replaceAll(RegExp(r'\s+'), ' ');

  Future<void> _add() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await _run(
      () => widget.onAdd(_clean(_name.text), _clean(_place.text), show: _show),
    );
    if (!ok || !mounted) return;
    _name.clear();
    _place.clear();
    setState(() => _show = true);
  }

  Future<void> _remove(NodePlace place) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove location?'),
        content: Text(
          '“${place.label}” will be removed. The website and this app go back '
          "to the node's own label.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (yes == true) await _run(() => widget.onRemove(place, isCurrent: true));
  }

  @override
  Widget build(BuildContext context) {
    final locations = context.watch<SeismicProvider>().locations;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Node Location'),
        actions: const [InfoButton('location')],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: locations.available
            ? [_currentCard(locations), const SizedBox(height: 14), _addCard()]
            : const [EmptyCard('Locations are not available yet.')],
      ),
    );
  }

  Widget _currentCard(NodeLocations locations) {
    final current = locations.current;
    final node = locations.nodeLabel;
    final choices = <NodePlace?>[null, ...locations.saved];
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: PanelTitle('Shown to the public'),
          ),
          for (final choice in choices)
            ListTile(
              enabled: !_busy,
              selected: choice?.id == current?.id,
              leading: Icon(
                choice?.id == current?.id
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
              ),
              title: Text(choice?.name ?? node?.name ?? "The node's own label"),
              subtitle: Text(
                choice?.place ?? [?node?.place, '(from the node)'].join(' '),
              ),
              trailing: choice != null && choice.id == current?.id
                  ? IconButton(
                      tooltip: 'Remove',
                      onPressed: _busy ? null : () => _remove(choice),
                      icon: const Icon(
                        Icons.delete_outline,
                        color: AppColors.criticalRed,
                      ),
                    )
                  : null,
              onTap: choice?.id == current?.id
                  ? null
                  : () => _run(() => widget.onSelect(choice)),
            ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Text(
              "The website and this app show it at once. The node's local "
              'dashboard keeps its own label.',
              style: TextStyle(fontSize: 13, color: AppColors.secondaryText),
            ),
          ),
        ],
      ),
    );
  }

  Widget _addCard() {
    String? required(String? v) =>
        v == null || v.trim().isEmpty ? 'Required' : null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PanelTitle('Add location'),
              TextFormField(
                controller: _name,
                enabled: !_busy,
                maxLength: 60,
                validator: required,
                decoration: const InputDecoration(
                  labelText: 'Node name',
                  hintText: 'Davao City Node 1',
                ),
              ),
              TextFormField(
                controller: _place,
                enabled: !_busy,
                maxLength: 80,
                validator: required,
                decoration: const InputDecoration(
                  labelText: 'Place',
                  hintText: 'Davao City, Davao Del Sur',
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _show,
                onChanged: _busy ? null : (v) => setState(() => _show = v!),
                title: const Text('Show it to the public now'),
              ),
              FilledButton.icon(
                onPressed: _busy ? null : _add,
                icon: const Icon(Icons.add_location_alt_outlined),
                label: const Text('Add location'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
