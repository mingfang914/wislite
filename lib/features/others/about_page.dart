import 'package:flutter/material.dart';


class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Giới thiệu & Chính sách'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Chào mừng đến với WisLite!',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text(
              'WisLite là một dự án mạng xã hội di động được xây dựng bằng Flutter và Firebase, được tạo ra với mục đích học hỏi và khám phá công nghệ...',
              style: TextStyle(fontSize: 16, height: 1.5),
            ),

            const Divider(height: 40),

            Text(
              'Chính sách Cộng đồng',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            _buildPolicyPoint(
              Icons.no_adult_content,
              'Không có nội dung 18+',
              'Nghiêm cấm đăng tải, chia sẻ nội dung khiêu dâm, bạo lực cực đoan.',
            ),
            _buildPolicyPoint(
              Icons.do_not_disturb_outlined,
              'Không thù ghét',
              'Chúng tôi không chấp nhận ngôn từ thù ghét, phân biệt đối xử, chủng tộc hay tấn công cá nhân.',
            ),
            _buildPolicyPoint(
              Icons.do_not_disturb_alt_rounded,
              'Không spam hoặc lừa đảo',
              'Nghiêm cấm các hành vi spam, lừa đảo, hoặc đăng tải thông tin sai lệch có chủ đích.',
            ),
          ],
        ),
      ),
    );
  }

  // Widget con để hiển thị
  Widget _buildPolicyPoint(IconData icon, String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 28, color: Colors.grey[700]),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 4),
                Text(subtitle, style: TextStyle(color: Colors.grey[600])),
              ],
            ),
          ),
        ],
      ),
    );
  }
}