// FAQ answers for the recycling assistant (English, with Malay and Chinese keywords so questions in those
// languages find them too). They only state rules that are fixed in the app. Things an administrator can
// change (points per item, photos per day, voucher days) are left out, so these answers do not go stale:
// the assistant's quick options and its live facts cover those.
// Edit or hide any of them on the admin site, Assistant page.

export const FAQS = [
  {
    question: 'How do I earn points?',
    answer: 'Tap the scan button and send a clear photo of one recyclable item. When it is approved you earn points for every item. See Profile, Recycling guide for what each type is worth.',
    keywords: ['earn', 'get points', 'collect points', 'cara dapat mata', 'dapat mata', 'kumpul mata', '赚积分', '获得积分', '怎么得分'],
  },
  {
    question: 'How does automatic approval work?',
    answer: 'If the AI is very sure about a clear photo of a recyclable item, it is approved straight away without waiting for an administrator. Your points are then held until a branch confirms your drop-off. Photos the AI is unsure about are checked by an administrator instead.',
    keywords: ['automatic', 'auto', 'approved', 'approve', 'automatik', 'diluluskan', '自动', '批准'],
  },
  {
    question: 'Why are my points on hold?',
    answer: 'A photo that was approved automatically gives its points only after a branch confirms you dropped the item off. Book a drop-off from Profile, Recent activity. If nothing is confirmed within 14 days, the held points are lost.',
    keywords: ['hold', 'on hold', 'why held', 'pending', 'tertahan', 'ditahan', '冻结', '保留', '待确认'],
  },
  {
    question: 'When do I get my held points?',
    answer: 'As soon as the branch manager marks your drop-off as completed. The branch can adjust the points if the items were different from the photo.',
    keywords: ['held points', 'release', 'when do i get', 'confirmed', 'received', 'bila dapat', 'dilepaskan', '何时', '确认收到'],
  },
  {
    question: 'Why was my photo rejected?',
    answer: 'Photos are rejected when they are blurry, too dark, show more than one kind of item, are not a real photo (screenshots and drawings), or do not show a recyclable item. The reason is shown in Profile, Recent activity. Retake it in daylight with one item filling the frame.',
    keywords: ['rejected', 'reject', 'declined', 'not accepted', 'ditolak', 'ditolak gambar', '被拒', '拒绝', '不通过'],
  },
  {
    question: 'How do I take a good photo?',
    answer: 'Use daylight, hold the phone steady, and show one item against a plain background so it fills the frame. Rinse the item first. Avoid screenshots, drawings or photos of a screen.',
    keywords: ['good photo', 'take photo', 'tips', 'blur', 'blurry', 'gambar jelas', 'ambil gambar', '拍照', '清晰', '模糊'],
  },
  {
    question: 'How do I book a drop-off?',
    answer: 'After a photo is approved automatically, tap Schedule drop-off (or open it from Profile, Recent activity). Choose a branch, a day up to 14 days ahead, and a time, then confirm. Bring the item at that time.',
    keywords: ['book', 'booking', 'schedule', 'appointment', 'tempah', 'tempahan', '预约', '预订', '投放'],
  },
  {
    question: 'Can I change or cancel my booking?',
    answer: 'Yes, up to 2 hours before the time. Open Profile, Recent activity, tap the booking, then Reschedule or Cancel booking. Your held points stay on hold, so you can book another time before the deadline.',
    keywords: ['cancel', 'reschedule', 'change booking', 'change time', 'batal', 'tukar masa', '取消', '改期', '更改预约'],
  },
  {
    question: 'What happens if I miss a drop-off?',
    answer: 'The booking is marked as missed and your points stay on hold, so you can book again before the deadline. Missing 3 bookings within 30 days pauses new bookings for a while.',
    keywords: ['missed', 'miss', 'no show', 'did not go', 'tidak hadir', 'terlepas', '错过', '没去', '缺席'],
  },
  {
    question: 'How do I use my voucher?',
    answer: 'Open the Rewards tab, then My vouchers, and show the voucher code to the shop or staff. They mark it as used. Each voucher can be used once and expires after a set time.',
    keywords: ['use voucher', 'voucher', 'show code', 'baucar', 'guna baucar', '优惠券', '使用优惠券', '兑换券'],
  },
  {
    question: 'Can I get my points back after redeeming a reward?',
    answer: 'No. Points are spent when you redeem a reward, so check the reward and its cost before you confirm. An administrator can only adjust points in special cases.',
    keywords: ['refund', 'points back', 'undo redeem', 'return points', 'pulangkan mata', 'tebus semula', '退还', '退回积分'],
  },
  {
    question: 'I forgot my password',
    answer: 'On the login screen tap Forgot password, enter your email, then type the 6-digit code we email you (it works for 15 minutes) and choose a new password.',
    keywords: ['forgot password', 'password', 'reset password', 'lupa kata laluan', 'kata laluan', '忘记密码', '密码', '重置'],
  },
  {
    question: 'I did not receive my verification code',
    answer: 'Check your spam folder, then tap Send a new code on the confirm screen. A code works for 15 minutes and only the newest one is valid. Make sure the email address you typed is correct.',
    keywords: ['verification', 'verify', 'code not received', 'no code', 'email code', 'kod pengesahan', 'tiada kod', '验证码', '没收到', '收不到'],
  },
  {
    question: 'How do I block or report someone?',
    answer: 'Tap the three dots on their post, comment or profile and choose Block or Report. Blocked people disappear from your feed and cannot follow or comment on you. You can unblock them in Profile, Blocked people.',
    keywords: ['block', 'report', 'unblock', 'sekat', 'laporkan', 'buka sekat', '屏蔽', '举报', '拉黑'],
  },
  {
    question: 'Where can I see my past photos and bookings?',
    answer: 'Open Profile, then Recent activity. It lists every photo with its status and any drop-off booking. Tap a photo that is waiting for a drop-off to book or view it.',
    keywords: ['history', 'recent activity', 'past photos', 'my submissions', 'sejarah', 'aktiviti', '记录', '历史', '最近活动'],
  },
  {
    question: 'How do I hide the chat button?',
    answer: 'Press and hold the round chat button to hide it for now, or turn it off completely with the Recycling assistant switch in Profile. You can turn it back on there at any time.',
    keywords: ['hide chat', 'chat button', 'turn off assistant', 'remove button', 'sembunyi', 'matikan', '隐藏', '关闭助手', '聊天按钮'],
  },
];
