import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:provider/provider.dart';

import '../../constants/app_config.dart';
import '../../model/emergency_request_model.dart';
import '../../model/emergency_technician_location.dart';
import '../../model/technician_directory_profile.dart';
import '../../repository/technician_repository.dart';
import '../technician_profile/technician_profile_screen.dart';

const _customerMarkerImage = 'fixio-emergency-customer';
const _technicianMarkerImage = 'fixio-assigned-technician';

String emergencyTrackingMessage(String status) {
  switch (status) {
    case 'pending':
      return 'Searching for a technician. Live tracking starts after acceptance.';
    case 'assigned':
      return 'A technician is assigned. Live tracking starts after acceptance.';
    case 'accepted':
      return 'The technician accepted the request. Waiting for the first GPS update.';
    case 'en_route':
      return 'The technician is on the way. The map shows the latest shared GPS position.';
    case 'arrived':
      return 'The technician has arrived. Tracking remains available until the request ends.';
    case 'completed':
      return 'The request is complete. Technician tracking has stopped.';
    case 'cancelled':
      return 'The request was cancelled. Technician tracking has stopped.';
    default:
      return 'Technician tracking status is unavailable.';
  }
}

@immutable
class EmergencyLiveMapMarkers {
  const EmergencyLiveMapMarkers({
    required this.customer,
    required this.technician,
  });

  final LatLng? customer;
  final LatLng? technician;
}

EmergencyLiveMapMarkers emergencyLiveMapMarkers({
  required EmergencyRequestModel request,
  required EmergencyTechnicianLocation? latestLocation,
  required String technicianId,
  required DateTime now,
}) {
  final customer = request.hasValidCoordinates
      ? LatLng(request.latitude, request.longitude)
      : null;
  final technician =
      latestLocation != null &&
          latestLocation.requestId == request.id &&
          latestLocation.technicianId == technicianId &&
          latestLocation.isFreshAt(now)
      ? LatLng(latestLocation.latitude, latestLocation.longitude)
      : null;
  return EmergencyLiveMapMarkers(customer: customer, technician: technician);
}

class EmergencyTrackingMapLegend extends StatelessWidget {
  const EmergencyTrackingMapLegend({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white.withValues(alpha: 0.96),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _LegendItem(
              color: Color(0xFF1976D2),
              icon: Icons.person,
              label: 'Confirmed emergency location',
            ),
            SizedBox(height: 5),
            _LegendItem(
              color: Color(0xFF2E7D32),
              icon: Icons.build,
              label: "Technician's latest GPS",
            ),
            SizedBox(height: 5),
            _LegendItem(
              color: Color(0xFF1976D2),
              icon: Icons.my_location,
              label: 'Your device GPS (when permitted)',
              isDeviceLocation: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.icon,
    required this.label,
    this.isDeviceLocation = false,
  });

  final Color color;
  final IconData icon;
  final String label;
  final bool isDeviceLocation;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 6),
        if (isDeviceLocation)
          Container(
            width: 7,
            height: 7,
            margin: const EdgeInsets.only(right: 6),
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1.5),
            ),
          ),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(fontSize: 11, color: Color(0xFF243247)),
          ),
        ),
      ],
    );
  }
}

class EmergencyRoutingUnavailablePanel extends StatelessWidget {
  const EmergencyRoutingUnavailablePanel({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.alt_route),
          title: Text('Road route unavailable'),
          subtitle: Text(
            'This Galli Maps package does not expose route geometry, distance, or travel duration.',
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.straighten),
          title: Text('Road distance'),
          subtitle: Text('Unavailable'),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.schedule),
          title: Text('Estimated arrival'),
          subtitle: Text('Unavailable'),
        ),
      ],
    );
  }
}

class EmergencyLiveMap extends StatefulWidget {
  const EmergencyLiveMap({
    super.key,
    required this.request,
    required this.technicianId,
    required this.technicianLocation,
  });

  final EmergencyRequestModel request;
  final String technicianId;
  final EmergencyTechnicianLocation technicianLocation;

  @override
  State<EmergencyLiveMap> createState() => _EmergencyLiveMapState();
}

enum _DeviceGpsStatus {
  checking,
  enabled,
  permissionDenied,
  serviceDisabled,
  unavailable,
}

class _EmergencyLiveMapState extends State<EmergencyLiveMap> {
  MapLibreMapController? _controller;
  Symbol? _customerSymbol;
  Symbol? _technicianSymbol;
  bool _styleReady = false;
  bool _imagesReady = false;
  bool _syncingMarkers = false;
  bool _syncMarkersAgain = false;
  bool _didInitialCustomerCenter = false;
  bool _didInitialFit = false;
  String? _mapError;
  _DeviceGpsStatus _deviceGpsStatus = _DeviceGpsStatus.checking;
  Timer? _freshnessTimer;

  @override
  void initState() {
    super.initState();
    _checkDeviceGps();
    _freshnessTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _syncMarkers(),
    );
  }

  @override
  void dispose() {
    _freshnessTimer?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant EmergencyLiveMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.request.id != widget.request.id ||
        oldWidget.request.latitude != widget.request.latitude ||
        oldWidget.request.longitude != widget.request.longitude ||
        oldWidget.technicianLocation.latitude !=
            widget.technicianLocation.latitude ||
        oldWidget.technicianLocation.longitude !=
            widget.technicianLocation.longitude) {
      _syncMarkers();
    }
  }

  Future<void> _checkDeviceGps() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          setState(() => _deviceGpsStatus = _DeviceGpsStatus.serviceDisabled);
        }
        return;
      }

      final permission = await Geolocator.checkPermission();
      final granted =
          permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
      if (mounted) {
        setState(
          () => _deviceGpsStatus = granted
              ? _DeviceGpsStatus.enabled
              : _DeviceGpsStatus.permissionDenied,
        );
      }
    } on Exception {
      if (mounted) {
        setState(() => _deviceGpsStatus = _DeviceGpsStatus.unavailable);
      }
    }
  }

  void _onMapCreated(MapLibreMapController controller) {
    _controller = controller;
    controller.onSymbolTapped.add(_onSymbolTapped);
  }

  Future<void> _onStyleLoaded() async {
    final controller = _controller;
    if (controller == null) return;
    try {
      await controller.addImage(
        _customerMarkerImage,
        await _buildMarkerImage(
          color: const Color(0xFF1976D2),
          icon: Icons.person,
        ),
      );
      await controller.addImage(
        _technicianMarkerImage,
        await _buildMarkerImage(
          color: const Color(0xFF2E7D32),
          icon: Icons.build,
        ),
      );
      _imagesReady = true;
      _styleReady = true;
      await _syncMarkers();
    } on PlatformException {
      if (mounted) {
        setState(
          () => _mapError = 'The map markers could not be loaded. The location details remain available below.',
        );
      }
    } on StateError catch (error) {
      if (mounted) setState(() => _mapError = error.message);
    }
  }

  Future<Uint8List> _buildMarkerImage({
    required Color color,
    required IconData icon,
  }) async {
    const imageSize = 96;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final center = const Offset(imageSize / 2, 39);

    canvas.drawPath(
      Path()
        ..moveTo(24, 53)
        ..lineTo(imageSize / 2, 94)
        ..lineTo(72, 53)
        ..close(),
      Paint()..color = color,
    );
    canvas.drawCircle(center, 31, Paint()..color = color);
    canvas.drawCircle(
      center,
      31,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    final iconPainter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontSize: 36,
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          color: Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    iconPainter.paint(
      canvas,
      Offset(
        center.dx - iconPainter.width / 2,
        center.dy - iconPainter.height / 2,
      ),
    );

    final image = await recorder.endRecording().toImage(imageSize, imageSize);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (bytes == null) {
      throw StateError('The map marker image could not be encoded.');
    }
    return bytes.buffer.asUint8List();
  }

  Future<void> _syncMarkers() async {
    if (!_styleReady || !_imagesReady || _controller == null || !mounted) {
      return;
    }
    if (_syncingMarkers) {
      _syncMarkersAgain = true;
      return;
    }

    _syncingMarkers = true;
    try {
      do {
        _syncMarkersAgain = false;
        await _syncMarkersOnce();
      } while (_syncMarkersAgain && mounted);
    } on PlatformException {
      if (mounted) {
        setState(
          () => _mapError = 'Live map markers could not be updated. Check the connection and try again.',
        );
      }
    } finally {
      _syncingMarkers = false;
    }
  }

  Future<void> _syncMarkersOnce() async {
    final controller = _controller;
    if (controller == null || !mounted) return;
    final markers = emergencyLiveMapMarkers(
      request: widget.request,
      latestLocation: widget.technicianLocation,
      technicianId: widget.technicianId,
      now: DateTime.now(),
    );

    if (markers.customer == null) {
      final symbol = _customerSymbol;
      if (symbol != null) {
        await controller.removeSymbol(symbol);
        _customerSymbol = null;
      }
    } else if (_customerSymbol == null) {
      _customerSymbol = await controller.addSymbol(
        SymbolOptions(
          geometry: markers.customer,
          iconImage: _customerMarkerImage,
          iconSize: 0.72,
          iconAnchor: 'bottom',
        ),
        const {'role': 'customer'},
      );
    } else if (_customerSymbol!.options.geometry != markers.customer) {
      await controller.updateSymbol(
        _customerSymbol!,
        SymbolOptions(geometry: markers.customer),
      );
    }

    if (markers.technician == null) {
      final symbol = _technicianSymbol;
      if (symbol != null) {
        await controller.removeSymbol(symbol);
        _technicianSymbol = null;
      }
    } else if (_technicianSymbol == null) {
      _technicianSymbol = await controller.addSymbol(
        SymbolOptions(
          geometry: markers.technician,
          iconImage: _technicianMarkerImage,
          iconSize: 0.72,
          iconAnchor: 'bottom',
        ),
        const {'role': 'technician'},
      );
    } else if (_technicianSymbol!.options.geometry != markers.technician) {
      await controller.updateSymbol(
        _technicianSymbol!,
        SymbolOptions(geometry: markers.technician),
      );
    }

    if (!_didInitialCustomerCenter && markers.customer != null) {
      _didInitialCustomerCenter = true;
      if (markers.technician == null) {
        await _recenter(markers.customer!);
      } else {
        _didInitialFit = true;
        await _fitBoth();
      }
    } else if (!_didInitialFit && markers.technician != null) {
      _didInitialFit = true;
      await _fitBoth();
    }
  }

  void _onSymbolTapped(Symbol symbol) {
    if (symbol.data?['role'] == 'technician') {
      _showTechnicianDetails();
    }
  }

  void _showTechnicianDetails() {
    final repository = context.read<TechnicianRepository>();
    final profileFuture = repository.getAssignedTechnicianProfile(
      technicianId: widget.technicianId,
      emergencyRequestId: widget.request.id,
    );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: FutureBuilder<AssignedTechnicianProfile>(
          future: profileFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const ListTile(
                leading: CircularProgressIndicator(),
                title: Text('Loading assigned technician'),
              );
            }
            if (snapshot.hasError || snapshot.data == null) {
              return const ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('Technician details unavailable'),
                subtitle: Text('Unable to load the assigned profile.'),
              );
            }

            final technician = snapshot.data!;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.person, color: Color(0xFF2E7D32)),
                  title: Text(
                    technician.name.trim().isEmpty
                        ? 'Technician name unavailable'
                        : technician.name,
                  ),
                  subtitle: Text('Service: ${widget.request.category}'),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => AssignedTechnicianProfileScreen(
                              technicianId: widget.technicianId,
                              emergencyRequestId: widget.request.id,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('View technician profile'),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _recenter(LatLng point) async {
    await _controller?.animateCamera(CameraUpdate.newLatLngZoom(point, 15));
  }

  Future<void> _fitBoth() async {
    final markers = emergencyLiveMapMarkers(
      request: widget.request,
      latestLocation: widget.technicianLocation,
      technicianId: widget.technicianId,
      now: DateTime.now(),
    );
    final customer = markers.customer;
    final technician = markers.technician;
    if (customer == null) return;
    if (technician == null) {
      await _recenter(customer);
      return;
    }
    if (customer == technician) {
      await _recenter(customer);
      return;
    }

    await _controller?.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(
            _min(customer.latitude, technician.latitude),
            _min(customer.longitude, technician.longitude),
          ),
          northeast: LatLng(
            _max(customer.latitude, technician.latitude),
            _max(customer.longitude, technician.longitude),
          ),
        ),
        left: 44,
        top: 100,
        right: 56,
        bottom: 86,
      ),
    );
  }

  double _min(double first, double second) => first < second ? first : second;

  double _max(double first, double second) => first > second ? first : second;

  @override
  Widget build(BuildContext context) {
    final customer = widget.request.hasValidCoordinates
        ? LatLng(widget.request.latitude, widget.request.longitude)
        : const LatLng(0, 0);
    final markers = emergencyLiveMapMarkers(
      request: widget.request,
      latestLocation: widget.technicianLocation,
      technicianId: widget.technicianId,
      now: DateTime.now(),
    );
    final showDeviceGps = _deviceGpsStatus == _DeviceGpsStatus.enabled;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 340,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Stack(
              children: [
                MapLibreMap(
                  initialCameraPosition: CameraPosition(
                    target: customer,
                    zoom: 14,
                  ),
                  styleString: AppConfig.galliMapsLightStyleUri,
                  myLocationEnabled: showDeviceGps,
                  myLocationTrackingMode: MyLocationTrackingMode.none,
                  onMapCreated: _onMapCreated,
                  onStyleLoadedCallback: _onStyleLoaded,
                ),
                const Positioned(
                  top: 8,
                  left: 8,
                  child: EmergencyTrackingMapLegend(),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: Column(
                    children: [
                      _MapControl(
                        tooltip: 'Zoom in',
                        icon: Icons.add,
                        onPressed: () =>
                            _controller?.animateCamera(CameraUpdate.zoomIn()),
                      ),
                      const SizedBox(height: 6),
                      _MapControl(
                        tooltip: 'Zoom out',
                        icon: Icons.remove,
                        onPressed: () =>
                            _controller?.animateCamera(CameraUpdate.zoomOut()),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: 8,
                  right: 8,
                  bottom: 8,
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _MapControl(
                        tooltip: 'Recenter on customer',
                        icon: Icons.person_pin_circle_outlined,
                        onPressed: markers.customer == null
                            ? null
                            : () => _recenter(markers.customer!),
                      ),
                      _MapControl(
                        tooltip: 'Recenter on technician',
                        icon: Icons.build,
                        onPressed: markers.technician == null
                            ? null
                            : () => _recenter(markers.technician!),
                      ),
                      _MapControl(
                        tooltip: 'Fit both locations',
                        icon: Icons.fit_screen,
                        onPressed: markers.customer == null ? null : _fitBoth,
                      ),
                    ],
                  ),
                ),
                if (_mapError != null)
                  Positioned(
                    left: 8,
                    right: 8,
                    top: 78,
                    child: Card(
                      color: Colors.white.withValues(alpha: 0.96),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Text(
                          _mapError!,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        const EmergencyRoutingUnavailablePanel(),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            showDeviceGps ? Icons.my_location : Icons.location_disabled,
          ),
          title: const Text('Current device GPS'),
          subtitle: Text(_deviceGpsMessage),
        ),
      ],
    );
  }

  String get _deviceGpsMessage {
    switch (_deviceGpsStatus) {
      case _DeviceGpsStatus.checking:
        return 'Checking location permission and GPS availability.';
      case _DeviceGpsStatus.enabled:
        return 'The native blue dot shows this device GPS; it is separate from the confirmed emergency pin.';
      case _DeviceGpsStatus.permissionDenied:
        return 'Device GPS dot hidden because location permission is not granted. The confirmed emergency pin is unchanged.';
      case _DeviceGpsStatus.serviceDisabled:
        return 'Device GPS dot hidden because GPS is disabled. The confirmed emergency pin is unchanged.';
      case _DeviceGpsStatus.unavailable:
        return 'Device GPS status could not be checked. The confirmed emergency pin is unchanged.';
    }
  }
}

class _MapControl extends StatelessWidget {
  const _MapControl({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 3,
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, size: 19),
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}
