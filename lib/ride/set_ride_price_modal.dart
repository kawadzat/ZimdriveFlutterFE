import 'package:flutter/material.dart';

/// Formats distance in meters as "X.X km" or "XXX m".
String _formatDistance(double meters) {
  if (meters < 1000) return '${meters.round()} m';
  return '${(meters / 1000).toStringAsFixed(1)} km';
}

class SetRidePriceModal extends StatefulWidget {
  const SetRidePriceModal({
    super.key,
    required this.rideId,
    required this.fromLocation,
    required this.toLocation,
    this.distanceMeters,
    required this.onConfirm,
  });

  final int rideId;
  final String fromLocation;
  final String toLocation;
  final double? distanceMeters;
  final void Function(num price) onConfirm;

  @override
  State<SetRidePriceModal> createState() => _SetRidePriceModalState();
}

class _SetRidePriceModalState extends State<SetRidePriceModal> {
  final _formKey = GlobalKey<FormState>();
  final _priceController = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final price = num.tryParse(_priceController.text.trim());
    if (price == null || price <= 0) return;

    setState(() => _submitting = true);
    widget.onConfirm(price);
    if (mounted) Navigator.of(context).pop();
    if (mounted) setState(() => _submitting = false);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _formKey,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.attach_money,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Set ride price',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _LocationRow(
                  icon: Icons.trip_origin,
                  color: Colors.green,
                  label: 'From',
                  value: widget.fromLocation,
                ),
                const SizedBox(height: 8),
                _LocationRow(
                  icon: Icons.place,
                  color: Colors.red,
                  label: 'To',
                  value: widget.toLocation,
                ),
                if (widget.distanceMeters != null) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(Icons.straighten, size: 20, color: Theme.of(context).colorScheme.primary),
                      const SizedBox(width: 12),
                      Text(
                        'Distance: ${_formatDistance(widget.distanceMeters!)}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 20),
                TextFormField(
                  controller: _priceController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Your offer (USD)',
                    prefixIcon: const Icon(Icons.payments_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Enter your price';
                    final n = num.tryParse(v.trim());
                    if (n == null || n <= 0) return 'Enter a valid amount';
                    return null;
                  },
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _submitting ? null : _submit,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Text(_submitting ? 'Confirming...' : 'Confirm price'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LocationRow extends StatelessWidget {
  const _LocationRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Colors.grey[600],
                    ),
              ),
              Text(
                value,
                style: Theme.of(context).textTheme.bodyMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
