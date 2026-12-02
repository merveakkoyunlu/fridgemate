import 'package:material_ui/material_ui.dart';

import '../../widgets/module_placeholder.dart';

class TasksScreen extends StatelessWidget {
  const TasksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModulePlaceholder(
      title: 'Görevler',
      heading: 'Görev Yönetimi',
      description: 'Ev görevlerini oluşturun, paylaşın ve takip edin.',
      icon: Icons.assignment_outlined,
    );
  }
}
