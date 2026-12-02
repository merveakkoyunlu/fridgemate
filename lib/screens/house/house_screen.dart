import 'package:material_ui/material_ui.dart';

import '../../widgets/module_placeholder.dart';

class HouseScreen extends StatelessWidget {
  const HouseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModulePlaceholder(
      title: 'Ev Yönetimi',
      heading: 'Ortak Evim',
      description: 'Yeni bir ev oluşturun, davet koduyla bir eve katılın ve ev üyelerinizi yönetin.',
      icon: Icons.home_work_outlined,
    );
  }
}
