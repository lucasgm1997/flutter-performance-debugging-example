import 'package:flutter/material.dart';
import 'package:modal_bottom_sheet/modal_bottom_sheet.dart'
    show CupertinoScaffold;

class DummyTab extends StatefulWidget {
  const DummyTab({super.key});

  @override
  State<DummyTab> createState() => _DummyTabState();
}

class _DummyTabState extends State<DummyTab> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dummy tab'),
        backgroundColor: const Color(0xFFFFB347),
      ),
      body: Center(
        child: Column(
          children: [
            ElevatedButton.icon(
              icon: const Icon(Icons.arrow_upward),
              label: const Text('Abrir Bottom Sheet (efeito iOS)'),
              onPressed: () => _openSheet(context),
            ),
          ],
        ),
      ),
    );
  }

  void _openSheet(BuildContext context) {
    // ✅ Versão ESTÁTICA — busca o AnimationController do CupertinoScaffold
    // ancestral via CupertinoScaffold.of(context) e conecta o
    // secondAnimationController, que é o que drive a animação de escala.
    CupertinoScaffold.showCupertinoModalBottomSheet(
      context: context,
      // backgroundColor transparente para o Material dentro controlar o radius
      backgroundColor: Colors.transparent,
      builder: (context) => Material(
        // borderRadius no topo — igual ao iOS nativo
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        color: Colors.white,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle bar
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Opções',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.share),
                title: const Text('Compartilhar'),
                onTap: () => Navigator.pop(context),
              ),
              ListTile(
                leading: const Icon(Icons.edit),
                title: const Text('Editar'),
                onTap: () => Navigator.pop(context),
              ),
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text(
                  'Excluir',
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () => Navigator.pop(context),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}
