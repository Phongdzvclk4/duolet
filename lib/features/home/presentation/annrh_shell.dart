import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../chat/presentation/chat_screen.dart';
import '../../local/application/local_session_controller.dart';
import '../../local/models/local_session.dart';
import '../../local/presentation/local_scaffold.dart';
import '../../moments/presentation/camera_screen.dart';
import '../../moments/presentation/local_photo.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../../core/services/notification_service.dart';

const annrhGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFE1E9FC), Color(0xFFF7D4E8), Color(0xFFFFEDCB)],
);

class AnnrhShell extends ConsumerStatefulWidget {
  const AnnrhShell({super.key});
  @override
  ConsumerState<AnnrhShell> createState() => _AnnrhShellState();
}

class _AnnrhShellState extends ConsumerState<AnnrhShell> {
  final _pages = PageController(initialPage: 1);
  int _page = 1;
  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int index) => _pages.animateToPage(
    index,
    duration: const Duration(milliseconds: 280),
    curve: Curves.easeOut,
  );
  @override
  Widget build(BuildContext context) {
    final s = ref.watch(localSessionProvider).asData?.value;
    if (s == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final inActiveChat = _page == 2 && s.activeCouple != null;
    return Scaffold(
      resizeToAvoidBottomInset: inActiveChat,
      body: Stack(
        children: [
          Container(decoration: const BoxDecoration(gradient: annrhGradient)),
          PageView(
            controller: _pages,
            onPageChanged: (page) => setState(() => _page = page),
            children: [
              CameraScreen(
                embedded: true,
                active: _page == 0,
                onClose: () => _go(1),
              ),
              _Dashboard(session: s, camera: () => _go(0), chat: () => _go(2)),
              _PartnerChatPage(session: s, back: () => _go(1)),
            ],
          ),
          if (!inActiveChat)
            Positioned(
              bottom: MediaQuery.paddingOf(context).bottom + 16,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _page == 0
                        ? const Color(0xFF262525)
                        : const Color(0xFFFDF9F0),
                    borderRadius: BorderRadius.circular(45),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x22000000),
                        blurRadius: 30,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < 3; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: IconButton(
                            tooltip: [
                              'Máy ảnh',
                              'Trang chủ',
                              'Ghép đôi & Chat',
                            ][i],
                            onPressed: () => _go(i),
                            style: IconButton.styleFrom(
                              backgroundColor: _page == i
                                  ? const Color(0xFF1F1D1B)
                                  : Colors.transparent,
                              foregroundColor: _page == i || _page == 0
                                  ? Colors.white
                                  : const Color(0xFF242020),
                              padding: const EdgeInsets.all(17),
                            ),
                            icon: Icon(
                              [
                                Icons.camera_alt_rounded,
                                Icons.home_rounded,
                                Icons.chat_bubble_rounded,
                              ][i],
                              size: 26,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          if (s.busy)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(child: LinearProgressIndicator()),
            ),
        ],
      ),
    );
  }
}

class _Dashboard extends ConsumerWidget {
  const _Dashboard({
    required this.session,
    required this.camera,
    required this.chat,
  });
  final LocalSession session;
  final VoidCallback camera, chat;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = demoTime(ref.watch(localNowProvider), session.offsetDays);
    final photos = session.visiblePosts.reversed.take(3).toList();
    return SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 132),
        children: [
          SizedBox(
            height: 220,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Container(color: const Color(0xFFEBDFD4)),
                if (photos.isNotEmpty)
                  Row(
                    children: [
                      for (final p in photos)
                        Expanded(
                          child: Transform.rotate(
                            angle: photos.indexOf(p).isEven ? -.06 : .06,
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: LocalPhoto(filename: p.filename),
                            ),
                          ),
                        ),
                    ],
                  )
                else
                  const Center(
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
                  ),
                const Positioned(
                  bottom: 14,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Text(
                      'annrh  •  made for two',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${['THỨ HAI', 'THỨ BA', 'THỨ TƯ', 'THỨ NĂM', 'THỨ SÁU', 'THỨ BẢY', 'CHỦ NHẬT'][now.weekday - 1]}, ${now.day} THÁNG ${now.month}',
                        style: const TextStyle(
                          color: Color(0xFF82777F),
                          letterSpacing: 1.5,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Xin chào, ${session.me.name}',
                        style: const TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => context.push('/profile'),
                  tooltip: 'Hồ sơ',
                  icon: CircleAvatar(
                    backgroundColor: const Color(0xFFF4E8D1),
                    child: Text(
                      session.me.name.substring(0, 1).toUpperCase(),
                      style: const TextStyle(color: Color(0xFFBB7729)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.0,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _FeatureCard(
                  'Đăng annrh',
                  'Gửi một khoảnh khắc hôm nay.',
                  Icons.send_outlined,
                  camera,
                ),
                _FeatureCard(
                  'PhotoBooth',
                  'Bốn khung hình, một câu chuyện.',
                  Icons.photo_library_outlined,
                  () => context.push('/photobooth'),
                ),
                _FeatureCard(
                  'Không gian ảnh',
                  'Gom từng ngày thành cây kỷ niệm.',
                  Icons.park_outlined,
                  () => context.push('/space'),
                ),
                _FeatureCard(
                  'Kỷ niệm',
                  'Ngày nào mình đã đăng gì?',
                  Icons.calendar_month_outlined,
                  () => context.push('/calendar'),
                ),
                _FeatureCard(
                  'Trò chơi',
                  'Phá tàu, Caro & minigame cặp đôi.',
                  Icons.casino_outlined,
                  () => context.push('/games'),
                ),
                _FeatureCard(
                  'Trò chuyện',
                  session.activeCouple == null
                      ? 'Ghép đôi và bắt đầu chat.'
                      : 'Nhắn với ${session.nameOf(session.activeCouple!.partnerOf(session.selectedId))}.',
                  Icons.chat_bubble_outline,
                  chat,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard(this.title, this.subtitle, this.icon, this.tap);
  final String title, subtitle;
  final IconData icon;
  final VoidCallback tap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white.withValues(alpha: .48),
    borderRadius: BorderRadius.circular(28),
    child: InkWell(
      onTap: tap,
      borderRadius: BorderRadius.circular(28),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 28, color: const Color(0xFFB9751A)),
            const Spacer(),
            Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -.6,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFF8D7E82), fontSize: 13),
            ),
          ],
        ),
      ),
    ),
  );
}

class _PartnerChatPage extends StatelessWidget {
  const _PartnerChatPage({required this.session, required this.back});

  final LocalSession session;
  final VoidCallback back;

  @override
  Widget build(BuildContext context) {
    if (session.activeCouple != null) {
      return ChatScreen(embedded: true, onBack: back);
    }
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 120),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                onPressed: back,
                tooltip: 'Về trang chủ',
                icon: const Icon(Icons.arrow_back),
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .72),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7D4E8).withValues(alpha: .65),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 32,
                      color: Color(0xFFBA4D67),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Ghép đôi và bắt đầu chat',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Khi đã ghép đôi, toàn bộ cuộc trò chuyện của hai bạn sẽ hiện ngay tại đây.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF6B5D61)),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => context.push('/pairing'),
                      icon: const Icon(Icons.favorite_outline),
                      label: const Text('Ghép bằng mã mời'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => context.push('/match'),
                      icon: const Icon(Icons.shuffle),
                      label: const Text('Để hệ thống ghép người lạ'),
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }
}

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});
  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    LocalSession session,
  ) async {
    final input = TextEditingController(text: session.me.name);
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Sửa tên'),
        content: TextField(controller: input, maxLength: 50, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, input.text),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    if (name != null && context.mounted) {
      await localAction(
        context,
        () => ref.read(localSessionProvider.notifier).editProfile(name, null),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(localSessionProvider).asData?.value;
    if (session == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      body: Stack(
        children: [
          Container(decoration: const BoxDecoration(gradient: annrhGradient)),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 36),
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () =>
                          context.canPop() ? context.pop() : context.go('/'),
                      tooltip: 'Về trang chủ',
                      icon: const Icon(Icons.arrow_back),
                    ),
                    const SizedBox(width: 4),
                    const Text(
                      'Hồ sơ',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                Center(
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFFB9751A),
                        width: 2,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      session.me.name.substring(0, 1).toUpperCase(),
                      style: const TextStyle(
                        fontSize: 38,
                        color: Color(0xFFB9751A),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  session.me.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  session.me.email,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFF82777F)),
                ),
                const SizedBox(height: 28),
                const Text(
                  'KẾT NỐI',
                  style: TextStyle(
                    color: Color(0xFF82777F),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Card(
                  color: Colors.white.withValues(alpha: .5),
                  elevation: 0,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.favorite_border),
                        title: const Text('Người đang ghép'),
                        subtitle: Text(
                          session.activeCouple == null
                              ? 'Chưa kết nối'
                              : session.nameOf(
                                  session.activeCouple!.partnerOf(
                                    session.selectedId,
                                  ),
                                ),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/pairing'),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.shuffle),
                        title: const Text('Hệ thống ghép người lạ'),
                        subtitle: const Text(
                          'Tự nguyện tham gia hàng đợi ghép 1-1',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/match'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'TỔNG QUÁT',
                  style: TextStyle(
                    color: Color(0xFF82777F),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Card(
                  color: Colors.white.withValues(alpha: .5),
                  elevation: 0,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.person_outline),
                        title: const Text('Sửa tên'),
                        subtitle: Text(session.me.name),
                        onTap: () => _edit(context, ref, session),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.cake_outlined),
                        title: const Text('Sửa ngày sinh'),
                        subtitle: Text(session.me.birthday ?? 'Chưa đặt'),
                        onTap: () async {
                          final d = await showDatePicker(
                            context: context,
                            initialDate: DateTime(2000),
                            firstDate: DateTime(1900),
                            lastDate: DateTime.now(),
                          );
                          if (d != null && context.mounted) {
                            await localAction(
                              context,
                              () => ref
                                  .read(localSessionProvider.notifier)
                                  .editProfile(
                                    session.me.name,
                                    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
                                  ),
                            );
                          }
                        },
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.badge_outlined),
                        title: const Text('Giới tính'),
                        subtitle: Text(
                          profileGenders[session.me.gender] ?? 'Chưa đặt',
                        ),
                      ),
                    ],
                  ),
                ),
                if (!ref.watch(demoModeProvider))
                  TextButton.icon(
                    onPressed: () => localAction(
                      context,
                      () => ref.read(notificationServiceProvider).enable(),
                    ),
                    icon: const Icon(Icons.notifications_outlined),
                    label: const Text('Bật thông báo tin nhắn'),
                  ),
                if (ref.watch(demoModeProvider))
                  ExpansionTile(
                    title: const Text('Công cụ thử local'),
                    subtitle: const Text('Đồng hồ và tài khoản mô phỏng'),
                    children: [
                      Text(
                        'Hồ sơ mẫu: an / binh / chi @annrh.local\nMật khẩu: Annrh123!\nNgày thử: +${session.offsetDays}',
                        textAlign: TextAlign.center,
                      ),
                      TextButton(
                        onPressed: () => localAction(
                          context,
                          () => ref
                              .read(localSessionProvider.notifier)
                              .advanceDay(),
                        ),
                        child: const Text('Tiến thêm một ngày thử'),
                      ),
                    ],
                  ),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: session.busy
                      ? null
                      : () => localAction(
                          context,
                          () =>
                              ref.read(localSessionProvider.notifier).logout(),
                        ),
                  icon: const Icon(Icons.logout),
                  label: const Text('Đăng xuất'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
