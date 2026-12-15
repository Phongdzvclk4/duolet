import 'package:material_ui/material_ui.dart';

import '../../local/models/local_session.dart';
import '../../moments/presentation/local_photo.dart';

class MomentPoster extends StatefulWidget {
  const MomentPoster({super.key, required this.photos});
  final List<LocalPost> photos;
  @override
  State<MomentPoster> createState() => _MomentPosterState();
}

class _MomentPosterState extends State<MomentPoster> {
  final _controller = PageController();
  int _page = 0;
  @override
  void didUpdateWidget(covariant MomentPoster oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changed =
        oldWidget.photos.map((p) => p.id).join('|') !=
        widget.photos.map((p) => p.id).join('|');
    if (changed) {
      _page = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _controller.hasClients) _controller.jumpToPage(0);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    return SizedBox(
      height: 220,
      child: ColoredBox(
        color: const Color(0xFFEBDFD4),
        child: photos.isEmpty
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.photo_camera_back_outlined,
                      size: 64,
                      color: Color(0xFFB78963),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'những ngày nhỏ xíu, thương thật nhiều',
                      style: TextStyle(color: Color(0xFF92715F)),
                    ),
                  ],
                ),
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  PageView.builder(
                    key: const ValueKey('home-poster-carousel'),
                    controller: _controller,
                    itemCount: photos.length,
                    onPageChanged: (page) => setState(() => _page = page),
                    itemBuilder: (context, index) => Semantics(
                      label: 'Ảnh ${index + 1} trên ${photos.length}',
                      child: LocalPhoto(
                        key: ValueKey('poster-${photos[index].id}'),
                        filename: photos[index].filename,
                        height: 220,
                      ),
                    ),
                  ),
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 75,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0xA6000000)],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Positioned(
                    left: 18,
                    bottom: 18,
                    child: IgnorePointer(
                      child: Text(
                        'duolet  •  made for two',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                  if (photos.length > 1)
                    Positioned(
                      right: 16,
                      bottom: 13,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x55000000),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${_page + 1}/${photos.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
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
