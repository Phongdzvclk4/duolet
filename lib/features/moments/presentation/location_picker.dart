import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../local/models/local_session.dart';

Future<PostLocation?> pickMomentLocation(
  BuildContext context,
  PostLocation? initial,
) => Navigator.of(context).push<PostLocation>(
  MaterialPageRoute(builder: (_) => LocationPickerScreen(initial: initial)),
);

class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({super.key, this.initial, this.readOnly = false});
  final PostLocation? initial;
  final bool readOnly;
  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  final _map = MapController();
  late final _label = TextEditingController(text: widget.initial?.label ?? '');
  late LatLng? _point = widget.initial == null
      ? null
      : LatLng(widget.initial!.latitude, widget.initial!.longitude);
  bool _tileError = false;
  int _retry = 0;
  @override
  void dispose() {
    _label.dispose();
    _map.dispose();
    super.dispose();
  }

  void _select(LatLng point, [String? label]) => setState(() {
    _point = point;
    if (label != null) _label.text = label;
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.readOnly ? 'Vị trí khoảnh khắc' : 'Chọn vị trí · Việt Nam',
      ),
    ),
    body: SafeArea(
      child: Column(
        children: [
          if (!widget.readOnly)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  const Text('Chạm bản đồ để ghim nơi bạn muốn chia sẻ.'),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final place in const [
                        ('Hà Nội', 21.0285, 105.8542),
                        ('Đà Nẵng', 16.0544, 108.2022),
                        ('TP. Hồ Chí Minh', 10.7769, 106.7009),
                      ])
                        ActionChip(
                          label: Text(place.$1),
                          onPressed: () {
                            final point = LatLng(place.$2, place.$3);
                            _select(point, place.$1);
                            _map.move(point, 12);
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _map,
                  options: MapOptions(
                    initialCenter: _point ?? const LatLng(16.2, 106.3),
                    initialZoom: _point == null ? 5 : 13,
                    minZoom: 4,
                    maxZoom: 18,
                    onTap: widget.readOnly
                        ? null
                        : (_, point) => _select(point),
                  ),
                  children: [
                    TileLayer(
                      key: ValueKey(_retry),
                      urlTemplate: const String.fromEnvironment(
                        'MAP_TILE_URL',
                        defaultValue:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      ),
                      userAgentPackageName: 'com.coupleapp.couple_app',
                      errorTileCallback: (_, _, _) {
                        if (!_tileError) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) setState(() => _tileError = true);
                          });
                        }
                      },
                    ),
                    if (_point != null)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _point!,
                            width: 48,
                            height: 48,
                            alignment: Alignment.topCenter,
                            child: const Icon(
                              Icons.location_on,
                              color: Color(0xFFBD526E),
                              size: 46,
                            ),
                          ),
                        ],
                      ),
                    Align(
                      alignment: Alignment.bottomRight,
                      child: ColoredBox(
                        color: Colors.white,
                        child: TextButton(
                          onPressed: () => launchUrl(
                            Uri.parse(
                              'https://www.openstreetmap.org/copyright',
                            ),
                          ),
                          child: const Text(
                            '© OpenStreetMap contributors',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_tileError)
                  Align(
                    alignment: Alignment.topCenter,
                    child: Material(
                      color: Colors.white,
                      child: TextButton.icon(
                        icon: const Icon(Icons.refresh),
                        label: const Text('Không tải được bản đồ · Thử lại'),
                        onPressed: () => setState(() {
                          _tileError = false;
                          _retry++;
                        }),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.readOnly)
                  Text(widget.initial?.label ?? '', textAlign: TextAlign.center)
                else
                  TextField(
                    controller: _label,
                    maxLength: 120,
                    decoration: const InputDecoration(
                      labelText: 'Tên địa điểm',
                      hintText: 'Ví dụ: Quán cà phê buổi hẹn đầu',
                    ),
                  ),
                if (_point != null)
                  Text(
                    '${_point!.latitude.toStringAsFixed(5)}, ${_point!.longitude.toStringAsFixed(5)}',
                    textAlign: TextAlign.center,
                  ),
                if (!widget.readOnly)
                  FilledButton.icon(
                    icon: const Icon(Icons.location_on_outlined),
                    onPressed: _point == null
                        ? null
                        : () {
                            final label = _label.text.trim();
                            Navigator.pop(
                              context,
                              PostLocation(
                                latitude: _point!.latitude,
                                longitude: _point!.longitude,
                                label: label.isEmpty
                                    ? 'Địa điểm đã ghim'
                                    : label,
                              ),
                            );
                          },
                    label: const Text('Gắn vị trí này'),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class MomentLocationChip extends StatelessWidget {
  const MomentLocationChip({super.key, required this.location});
  final PostLocation location;
  @override
  Widget build(BuildContext context) => ActionChip(
    avatar: const Icon(Icons.location_on_outlined, size: 18),
    label: Text(location.label, overflow: TextOverflow.ellipsis),
    onPressed: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LocationPickerScreen(initial: location, readOnly: true),
      ),
    ),
  );
}
