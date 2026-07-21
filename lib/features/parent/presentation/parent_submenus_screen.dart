import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

class ParentAkademikRaporScreen extends StatelessWidget {
  const ParentAkademikRaporScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('E-rapot Digital'),
      backgroundColor: AppColors.blueGM,
      foregroundColor: Colors.white,
    ),
    body: const Center(child: Text('Data rapor sedang diproses.')),
  );
}

class ParentAkademikAbsensiScreen extends StatelessWidget {
  const ParentAkademikAbsensiScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Rekap Kehadiran'),
      backgroundColor: AppColors.blueGM,
      foregroundColor: Colors.white,
    ),
    body: const Center(child: Text('Fitur sedang dikembangkan.')),
  );
}
