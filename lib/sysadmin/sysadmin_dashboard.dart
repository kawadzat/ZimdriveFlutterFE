import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../auth/auth_store.dart';
import '../core/app_config.dart';
import '../driver/vehicle_api.dart';
import 'sysadmin_vehicle_api.dart';

class SysadminDashboard extends StatefulWidget {
  const SysadminDashboard({super.key});

  @override
  State<SysadminDashboard> createState() => _SysadminDashboardState();
}

class _SysadminDashboardState extends State<SysadminDashboard> {
  List<VehicleResponse> _pendingVehicles = [];
  bool _loading = true;
  String? _error;

  static const _baseUrl = apiBaseUrl;

  @override
  void initState() {
    super.initState();
    _loadPendingVehicles();
  }

  Future<void> _loadPendingVehicles() async {
    final token = AuthStore.instance.token;
    if (token == null || token.isEmpty) {
      setState(() {
        _error = 'Not authenticated';
        _loading = false;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = SysadminVehicleApi(
        baseUrl: _baseUrl,
        authToken: token,
      );
      final list = await api.getPendingVehicles();
      if (mounted) {
        setState(() {
          _pendingVehicles = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _loading = false;
        });
      }
    }
  }

  Future<void> _approveVehicle(VehicleResponse vehicle) async {
    final token = AuthStore.instance.token;
    if (token == null || token.isEmpty) return;

    try {
      final api = SysadminVehicleApi(
        baseUrl: _baseUrl,
        authToken: token,
      );
      await api.approveVehicle(vehicle.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Vehicle approved'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        _loadPendingVehicles();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _rejectVehicle(VehicleResponse vehicle) async {
    final token = AuthStore.instance.token;
    if (token == null || token.isEmpty) return;

    try {
      final api = SysadminVehicleApi(
        baseUrl: _baseUrl,
        authToken: token,
      );
      await api.rejectVehicle(vehicle.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Vehicle rejected'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        _loadPendingVehicles();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sysadmin – Vehicle approval'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _loadPendingVehicles,
            tooltip: 'Refresh',
          ),
          TextButton(
            onPressed: () {
              AuthStore.instance.clear();
              context.go('/home');
            },
            child: const Text('Logout'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadPendingVehicles,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Pending vehicle approvals',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'Vehicles waiting for approval. Approve or reject each vehicle.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 20),
            if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_error != null)
              Card(
                color: Theme.of(context).colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onErrorContainer,
                    ),
                  ),
                ),
              )
            else if (_pendingVehicles.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        size: 48,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No pending vehicles',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'All vehicles have been reviewed',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
              )
            else
              ..._pendingVehicles.map((v) => _PendingVehicleCard(
                    vehicle: v,
                    onApprove: () => _approveVehicle(v),
                    onReject: () => _rejectVehicle(v),
                  )),
          ],
        ),
      ),
    );
  }
}

class _PendingVehicleCard extends StatelessWidget {
  const _PendingVehicleCard({
    required this.vehicle,
    required this.onApprove,
    required this.onReject,
  });

  final VehicleResponse vehicle;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final displayName = (vehicle.make != null && vehicle.model != null)
        ? '${vehicle.make} ${vehicle.model}'
        : vehicle.carName.isNotEmpty
            ? vehicle.carName
            : 'Vehicle #${vehicle.id}';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.directions_car, color: colorScheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${vehicle.registrationNumber} • ${vehicle.yearOfManufacture}${vehicle.color != null ? ' • ${vehicle.color}' : ''}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton.icon(
                  onPressed: onReject,
                  icon: const Icon(Icons.close, size: 18),
                  label: const Text('Reject'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colorScheme.error,
                    side: BorderSide(color: colorScheme.error),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: onApprove,
                  icon: const Icon(Icons.check, size: 18),
                  label: const Text('Approve'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
