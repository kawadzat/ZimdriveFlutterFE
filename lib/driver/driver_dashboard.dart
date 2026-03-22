import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../auth/auth_store.dart';
import '../core/app_config.dart';
import 'add_ride_modal.dart';
import 'vehicle_api.dart';

class DriverDashboard extends StatefulWidget {
  const DriverDashboard({super.key});

  @override
  State<DriverDashboard> createState() => _DriverDashboardState();
}

class _DriverDashboardState extends State<DriverDashboard> {
  int _index = 0;
  int _vehiclesRefreshKey = 0;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    const baseUrl = apiBaseUrl;

    final pages = <Widget>[
      _HomeTab(colorScheme: colorScheme),
      _MyVehiclesTab(
        key: ValueKey(_vehiclesRefreshKey),
        baseUrl: baseUrl,
        authToken: AuthStore.instance.token,
      ),
      const _TripsTab(),
      const _AddRidePlaceholderTab(),
      const _ProfileTab(),
    ];

    return _DriverDashboardContent(
      baseUrl: baseUrl,
      colorScheme: colorScheme,
      index: _index,
      onIndexChanged: (i) => setState(() => _index = i),
      pages: pages,
      onAddVehicleTap: () => _showAddVehicleDialog(context, baseUrl),
    );
  }

  void _showAddVehicleDialog(BuildContext context, String baseUrl) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AddRideModal(
        baseUrl: baseUrl,
        authToken: AuthStore.instance.token,
        onSuccess: () => setState(() => _vehiclesRefreshKey++),
      ),
    );
  }
}

class _DriverDashboardContent extends StatelessWidget {
  const _DriverDashboardContent({
    required this.baseUrl,
    required this.colorScheme,
    required this.index,
    required this.onIndexChanged,
    required this.pages,
    required this.onAddVehicleTap,
  });

  final String baseUrl;
  final ColorScheme colorScheme;
  final int index;
  final ValueChanged<int> onIndexChanged;
  final List<Widget> pages;
  final VoidCallback onAddVehicleTap;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver dashboard'),
        actions: [
          TextButton(
            onPressed: () {
              AuthStore.instance.clear();
              context.go('/home');
            },
            child: const Text('Logout'),
          ),
        ],
      ),
      body: SafeArea(child: pages[index]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) {
          if (value == 3) {
            onAddVehicleTap();
            return;
          }
          onIndexChanged(value);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.directions_car_outlined),
            selectedIcon: Icon(Icons.directions_car),
            label: 'My Vehicles',
          ),
          NavigationDestination(
            icon: Icon(Icons.route_outlined),
            selectedIcon: Icon(Icons.route),
            label: 'Trips',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_road_outlined),
            selectedIcon: Icon(Icons.add_road),
            label: 'Add Vehicle',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _HomeTab extends StatelessWidget {
  const _HomeTab({required this.colorScheme});

  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 0,
          color: colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'You’re online',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Waiting for ride requests.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onPrimaryContainer,
                      ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                title: 'Today',
                value: '0 trips',
                icon: Icons.today_outlined,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                title: 'Earnings',
                value: '\$0.00',
                icon: Icons.payments_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _SectionTitle(title: 'Quick actions'),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Go online (coming soon)')),
            );
          },
          icon: const Icon(Icons.power_settings_new),
          label: const Text('Go online'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Open requests (coming soon)')),
            );
          },
          icon: const Icon(Icons.inbox_outlined),
          label: const Text('View requests'),
        ),
      ],
    );
  }
}

class _MyVehiclesTab extends StatefulWidget {
  const _MyVehiclesTab({
    super.key,
    required this.baseUrl,
    this.authToken,
  });

  final String baseUrl;
  final String? authToken;

  @override
  State<_MyVehiclesTab> createState() => _MyVehiclesTabState();
}

class _MyVehiclesTabState extends State<_MyVehiclesTab> {
  List<VehicleResponse> _vehicles = [];
  int _pendingCount = 0;
  int _approvedCount = 0;
  int _rejectedCount = 0;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadVehicles();
  }

  Future<void> _loadVehicles() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = VehicleApi(
        baseUrl: widget.baseUrl,
        authToken: widget.authToken,
      );
      final status = await api.getVehicleStatus();
      if (mounted) {
        setState(() {
          _vehicles = status.vehicles;
          _pendingCount = status.pending;
          _approvedCount = status.approved;
          _rejectedCount = status.rejected;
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

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: _loadVehicles,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SectionTitle(title: 'My Vehicles'),
          if (!_loading && _vehicles.isNotEmpty) ...[
            const SizedBox(height: 8),
            _StatusSummaryChips(
              pending: _pendingCount,
              approved: _approvedCount,
              rejected: _rejectedCount,
              colorScheme: colorScheme,
            ),
          ],
          const SizedBox(height: 12),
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
          else if (_vehicles.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      Icons.directions_car_outlined,
                      size: 48,
                      color: Theme.of(context).colorScheme.outline,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No vehicles yet',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Add a vehicle using the Add Vehicle button',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
            )
          else
            ..._vehicles.map((v) => _VehicleCard(vehicle: v)),
        ],
      ),
    );
  }
}

class _StatusSummaryChips extends StatelessWidget {
  const _StatusSummaryChips({
    required this.pending,
    required this.approved,
    required this.rejected,
    required this.colorScheme,
  });

  final int pending;
  final int approved;
  final int rejected;
  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _StatusChip(
          label: 'Pending',
          count: pending,
          color: colorScheme.tertiary,
        ),
        _StatusChip(
          label: 'Approved',
          count: approved,
          color: colorScheme.primary,
        ),
        _StatusChip(
          label: 'Rejected',
          count: rejected,
          color: colorScheme.error,
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(width: 6),
          Text(
            '$count',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
          ),
        ],
      ),
    );
  }
}

class _VehicleCard extends StatelessWidget {
  const _VehicleCard({required this.vehicle});

  final VehicleResponse vehicle;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final statusColor = switch (vehicle.status) {
      VehicleStatus.pendingApproval => colorScheme.tertiary,
      VehicleStatus.approved => colorScheme.primary,
      VehicleStatus.rejected => colorScheme.error,
    };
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
                  child: Text(
                    displayName,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    vehicle.status.displayText,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: statusColor,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${vehicle.registrationNumber} • ${vehicle.yearOfManufacture}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddRidePlaceholderTab extends StatelessWidget {
  const _AddRidePlaceholderTab();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}

class _TripsTab extends StatelessWidget {
  const _TripsTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        _SectionTitle(title: 'Trips'),
        SizedBox(height: 8),
        Text('No trips yet. Completed trips will appear here.'),
      ],
    );
  }
}

class _ProfileTab extends StatelessWidget {
  const _ProfileTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        _SectionTitle(title: 'Profile'),
        SizedBox(height: 8),
        Text('Driver profile details will appear here.'),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
  });

  final String title;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      color: colorScheme.surfaceVariant.withOpacity(0.4),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.labelLarge,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

