import 'dart:math';

enum FoodTier {
  student('Sinh viên', 'Bình dân, ngon bổ rẻ'),
  premium('Cao cấp', 'Không gian đẹp, chill & sang');

  const FoodTier(this.label, this.subtitle);
  final String label;
  final String subtitle;
}

class FoodOption {
  const FoodOption({
    required this.id,
    required this.name,
    required this.note,
    required this.tier,
    this.isCustom = false,
  });

  final String id;
  final String name;
  final String note;
  final FoodTier tier;
  final bool isCustom;
}

enum TruthDareMode {
  getToKnow('Tìm hiểu nhau', 'Nhẹ nhàng, tâm sự & gần gũi'),
  drinkKing('Drink King', 'Nhậu vui, thử thách & phạt uống');

  const TruthDareMode(this.label, this.subtitle);
  final String label;
  final String subtitle;
}

enum TruthDareKind {
  truth('Thật'),
  dare('Thách');

  const TruthDareKind(this.label);
  final String label;
}

class TruthDarePrompt {
  const TruthDarePrompt({
    required this.id,
    required this.mode,
    required this.kind,
    required this.text,
    this.penalty,
  });

  final String id;
  final TruthDareMode mode;
  final TruthDareKind kind;
  final String text;
  final String? penalty;
}

class CoupleSyncQuestion {
  const CoupleSyncQuestion({
    required this.id,
    required this.question,
    required this.options,
  });

  final String id;
  final String question;
  final List<String> options;
}

const defaultFoodOptions = <FoodOption>[
  FoodOption(
    id: 'st-1',
    name: 'Bún đậu mắm tôm',
    note: 'Mẹt đầy đủ chả cốm, nem rán & trà tắc',
    tier: FoodTier.student,
  ),
  FoodOption(
    id: 'st-2',
    name: 'Mì cay 7 cấp độ',
    note: 'Thi xem ai ăn cay giỏi hơn',
    tier: FoodTier.student,
  ),
  FoodOption(
    id: 'st-3',
    name: 'Ốc & ngao hấp sả',
    note: 'Ngồi vỉa hè tám chuyện tới khuya',
    tier: FoodTier.student,
  ),
  FoodOption(
    id: 'st-4',
    name: 'Bánh tráng nướng & trà sữa',
    note: 'Nhanh gọn, đi dạo công viên sau khi ăn',
    tier: FoodTier.student,
  ),
  FoodOption(
    id: 'st-5',
    name: 'Cơm tấm sườn bì chả',
    note: 'No căng bụng mà cực kỳ tiết kiệm',
    tier: FoodTier.student,
  ),
  FoodOption(
    id: 'st-6',
    name: 'Xiên que & trà chanh',
    note: 'Combo hẹn hò chuẩn sinh viên',
    tier: FoodTier.student,
  ),
  FoodOption(
    id: 'st-7',
    name: 'Bún chả Hà Nội',
    note: 'Thơm lừng chả nướng & nem cua bể',
    tier: FoodTier.student,
  ),
  FoodOption(
    id: 'st-8',
    name: 'Lẩu ly / Lẩu Tokbokki',
    note: 'Nóng hổi, hợp những buổi tối mát trời',
    tier: FoodTier.student,
  ),
  FoodOption(
    id: 'pr-1',
    name: 'Steak & Rượu vang',
    note: 'Bít tết mềm mọng dưới ánh nến lãng mạn',
    tier: FoodTier.premium,
  ),
  FoodOption(
    id: 'pr-2',
    name: 'Sushi / Omakase Nhật',
    note: 'Tươi ngon, tinh tế cho buổi tối đặc biệt',
    tier: FoodTier.premium,
  ),
  FoodOption(
    id: 'pr-3',
    name: 'BBQ Hàn Quốc cao cấp',
    note: 'Thịt nướng hảo hạng, có nhân viên nướng tại bàn',
    tier: FoodTier.premium,
  ),
  FoodOption(
    id: 'pr-4',
    name: 'Lẩu Haidilao / Manwah',
    note: 'Nước lẩu đậm vị, phục vụ chu đáo',
    tier: FoodTier.premium,
  ),
  FoodOption(
    id: 'pr-5',
    name: 'Pizza lò củi & Mì Ý',
    note: 'Quán Ý ấm cúng với phô mai kéo sợi',
    tier: FoodTier.premium,
  ),
  FoodOption(
    id: 'pr-6',
    name: 'Rooftop Bistro ngắm phố',
    note: 'Đồ Âu nhẹ nhàng, view thành phố về đêm',
    tier: FoodTier.premium,
  ),
  FoodOption(
    id: 'pr-7',
    name: 'Dimsum nhà hàng Hoa',
    note: 'Vịt quay, há cảo tôm & trà hoa cúc',
    tier: FoodTier.premium,
  ),
  FoodOption(
    id: 'pr-8',
    name: 'Buffet hải sản',
    note: 'Tôm hùm, hàu nướng & tráng miệng thỏa thích',
    tier: FoodTier.premium,
  ),
];

const truthDarePrompts = <TruthDarePrompt>[
  TruthDarePrompt(
    id: 'gtk-t1',
    mode: TruthDareMode.getToKnow,
    kind: TruthDareKind.truth,
    text: 'Ấn tượng đầu tiên của bạn về đối phương là gì và giờ có khác không?',
  ),
  TruthDarePrompt(
    id: 'gtk-t2',
    mode: TruthDareMode.getToKnow,
    kind: TruthDareKind.truth,
    text: 'Khoảnh khắc nào bên cạnh người kia khiến bạn thấy bình yên nhất?',
  ),
  TruthDarePrompt(
    id: 'gtk-t3',
    mode: TruthDareMode.getToKnow,
    kind: TruthDareKind.truth,
    text: 'Điều nhỏ nhặt nào người đối diện hay làm mà bạn thấy rất đáng yêu?',
  ),
  TruthDarePrompt(
    id: 'gtk-t4',
    mode: TruthDareMode.getToKnow,
    kind: TruthDareKind.truth,
    text: 'Một buổi hẹn hò mơ ước của hai đứa mà bạn muốn sớm thực hiện là gì?',
  ),
  TruthDarePrompt(
    id: 'gtk-t5',
    mode: TruthDareMode.getToKnow,
    kind: TruthDareKind.truth,
    text: 'Khi buồn hoặc áp lực, bạn muốn người kia ôm im lặng hay lắng nghe bạn kể?',
  ),
  TruthDarePrompt(
    id: 'gtk-t6',
    mode: TruthDareMode.getToKnow,
    kind: TruthDareKind.truth,
    text: 'Có điều gì bạn từng ngại nói nhưng muốn chia sẻ thật lòng hôm nay không?',
  ),
  TruthDarePrompt(
    id: 'gtk-d1',
    mode: TruthDareMode.getToKnow,
    kind: TruthDareKind.dare,
    text: 'Nhìn thẳng vào mắt người kia trong 15 giây và nói một lời khen thật lòng.',
  ),
  TruthDarePrompt(
    id: 'gtk-d2',
    mode: TruthDareMode.getToKnow,
    kind: TruthDareKind.dare,
    text: 'Chụp một tấm ảnh đôi (hoặc selfie ngẫu hứng) bằng PhotoBooth của app ngay!',
  ),
  TruthDarePrompt(
    id: 'gtk-d3',
    mode: TruthDareMode.getToKnow,
    kind: TruthDareKind.dare,
    text: 'Hát hoặc ngân nga 1 câu trong bài hát khiến bạn nhớ đến người đối diện.',
  ),
  TruthDarePrompt(
    id: 'gtk-d4',
    mode: TruthDareMode.getToKnow,
    kind: TruthDareKind.dare,
    text: 'Nắm tay hoặc ôm người kia 10 giây không được bật cười.',
  ),
  TruthDarePrompt(
    id: 'gtk-d5',
    mode: TruthDareMode.getToKnow,
    kind: TruthDareKind.dare,
    text: 'Đặt một biệt danh mới thật dễ thương cho đối phương dùng trong tối nay.',
  ),
  TruthDarePrompt(
    id: 'dk-t1',
    mode: TruthDareMode.drinkKing,
    kind: TruthDareKind.truth,
    text: 'Lần gần nhất bạn ghen hoặc giận vu vơ vì người kia là chuyện gì?',
    penalty: 'Từ chối trả lời: uống 1 ly / 2 ngụm.',
  ),
  TruthDarePrompt(
    id: 'dk-t2',
    mode: TruthDareMode.drinkKing,
    kind: TruthDareKind.truth,
    text: 'Kể 2 tật xấu đáng yêu nhưng hay gây cười của người đối diện.',
    penalty: 'Nghĩ quá 5 giây: uống 1 ngụm.',
  ),
  TruthDarePrompt(
    id: 'dk-t3',
    mode: TruthDareMode.drinkKing,
    kind: TruthDareKind.truth,
    text: 'Trong hai người, ai là người chủ động làm hòa nhiều hơn và vì sao?',
    penalty: 'Né câu hỏi: uống 1 ly.',
  ),
  TruthDarePrompt(
    id: 'dk-t4',
    mode: TruthDareMode.drinkKing,
    kind: TruthDareKind.truth,
    text: 'Điều gì ở người kia khiến bạn rung động ngay từ những ngày đầu?',
    penalty: 'Không trả lời: cả hai cùng cụng 1 ngụm.',
  ),
  TruthDarePrompt(
    id: 'dk-t5',
    mode: TruthDareMode.drinkKing,
    kind: TruthDareKind.truth,
    text: 'Bạn từng lén xem lại tin nhắn cũ hoặc ảnh của đối phương khi nhớ không?',
    penalty: 'Có thì nhấp 1 ngụm ăn mừng, từ chối trả lời uống 2 ngụm.',
  ),
  TruthDarePrompt(
    id: 'dk-t6',
    mode: TruthDareMode.drinkKing,
    kind: TruthDareKind.truth,
    text: 'Nếu chấm độ lãng mạn của người đối diện trên thang 10, bạn cho mấy điểm?',
    penalty:
        'Dưới 8 điểm: người bị chấm uống 1 ngụm; né tránh: bạn uống 2 ngụm.',
  ),
  TruthDarePrompt(
    id: 'dk-d1',
    mode: TruthDareMode.drinkKing,
    kind: TruthDareKind.dare,
    text: 'Cụng ly uống giao bôi và nói một điều chúc cho hai đứa tháng tới.',
    penalty: 'Không thực hiện: uống 2 ngụm.',
  ),
  TruthDarePrompt(
    id: 'dk-d2',
    mode: TruthDareMode.drinkKing,
    kind: TruthDareKind.dare,
    text: 'Giả giọng hoặc diễn lại biểu cảm quen thuộc của người kia khi đang dỗi.',
    penalty: 'Không giống hoặc từ chối: uống 1 ly.',
  ),
  TruthDarePrompt(
    id: 'dk-d3',
    mode: TruthDareMode.drinkKing,
    kind: TruthDareKind.dare,
    text: 'Oẳn tù tì 1 ván: ai thua uống 1 ngụm và khen người thắng 3 câu không lặp.',
    penalty: 'Lặp từ hoặc ngập ngừng: thêm 1 ngụm.',
  ),
  TruthDarePrompt(
    id: 'dk-d4',
    mode: TruthDareMode.drinkKing,
    kind: TruthDareKind.dare,
    text: 'Đọc to 1 tin nhắn đáng nhớ nhất trong cuộc trò chuyện của hai bạn.',
    penalty: 'Không đọc: uống 2 ngụm.',
  ),
  TruthDarePrompt(
    id: 'dk-d5',
    mode: TruthDareMode.drinkKing,
    kind: TruthDareKind.dare,
    text: 'Chụp ảnh check-in ly nước hôm nay và đăng một khoảnh khắc duolet.',
    penalty: 'Từ chối: uống 1 ngụm.',
  ),
];

const coupleSyncQuestions = <CoupleSyncQuestion>[
  CoupleSyncQuestion(
    id: 'cs-1',
    question: 'Cuối tuần trời mưa mát mẻ, buổi hẹn lý tưởng của hai bạn là gì?',
    options: [
      'Đi ăn lẩu nóng hổi',
      'Nằm nhà xem phim & ăn vặt',
      'Ngồi quán cà phê nghe nhạc acoustic',
      'Đội mưa đi dạo ăn vặt vỉa hè',
    ],
  ),
  CoupleSyncQuestion(
    id: 'cs-2',
    question:
        'Khi có hiểu lầm nhỏ, cả hai thường làm hòa bằng cách nào nhanh nhất?',
    options: [
      'Ôm một cái là hết giận',
      'Rủ nhau đi ăn món ngon',
      'Ngồi nói thẳng nhẹ nhàng',
      'Nhắn một tin nhắn xin lỗi dễ thương',
    ],
  ),
  CoupleSyncQuestion(
    id: 'cs-3',
    question:
        'Nếu được đi du lịch 2 ngày 1 đêm ngay tuần này, hai bạn chọn đâu?',
    options: [
      'Đà Lạt hoặc vùng núi se lạnh',
      'Biển xanh nắng vàng',
      'Staycation ngay trong thành phố',
      'Phượt cung đường mới gần nhà',
    ],
  ),
  CoupleSyncQuestion(
    id: 'cs-4',
    question: 'Món quà bất ngờ nào khiến đối phương mỉm cười cả ngày?',
    options: [
      'Một bó hoa hoặc thiệp viết tay',
      'Đồ ăn/thức uống đúng món yêu thích',
      'Một món đồ đôi dùng hằng ngày',
      'Một buổi tối bất ngờ tự tay chuẩn bị',
    ],
  ),
  CoupleSyncQuestion(
    id: 'cs-5',
    question: 'Ai là người hay trì hoãn "5 phút nữa" mỗi lần chuẩn bị đi chơi?',
    options: [
      'Chắc chắn là Người 1',
      'Chắc chắn là Người 2',
      'Cả hai chậm đều như nhau',
      'Không ai cả, luôn đúng giờ',
    ],
  ),
  CoupleSyncQuestion(
    id: 'cs-6',
    question: 'Sau một ngày dài mệt mỏi, hai bạn nạp lại năng lượng bằng gì?',
    options: [
      'Ngủ sớm ôm nhau nạp pin',
      'Đi dạo hóng gió buổi tối',
      'Tám chuyện trên trời dưới biển',
      'Cùng nhau chơi game hoặc xem clip hài',
    ],
  ),
];

/// Returns the slice index pointed to by the top pointer after rotating clockwise
/// by [rotationRadians]. Slice 0 starts at `-pi / 2` (12 o'clock) minus half slice
/// or at `-pi / 2` clockwise; we align slice [i] centered at `-pi / 2 + i * sweep`.
int wheelIndexForRotation(double rotationRadians, int count) {
  if (count <= 0) return 0;
  final sweep = (2 * pi) / count;
  final normalized = ((-rotationRadians) % (2 * pi) + (2 * pi)) % (2 * pi);
  return ((normalized + sweep / 2) ~/ sweep) % count;
}

/// Picks a random item from [pool], avoiding [lastId] whenever [pool] has > 1 items.
T pickAvoidingLast<T>(
  List<T> pool,
  String Function(T) idOf,
  String? lastId,
  Random random,
) {
  if (pool.length == 1) return pool.first;
  final filtered = lastId == null
      ? pool
      : pool.where((item) => idOf(item) != lastId).toList();
  final source = filtered.isEmpty ? pool : filtered;
  return source[random.nextInt(source.length)];
}
