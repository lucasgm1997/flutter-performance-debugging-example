import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';

// ---------------------------------------------------------------------------
// Objeto "pesado" — simula um buffer de imagem de ~4 MB cada
// ---------------------------------------------------------------------------
class HeavyObject {
  final String id;

  /// 1024 * 1024 * 4 bytes ≈ 4 MB (como um frame RGBA de 1024×1024 px)
  final Uint8List buffer = Uint8List(1024 * 1024 * 4);

  HeavyObject(this.id) {
    // Preenche com dados para garantir que a memória seja realmente alocada
    // (sem isso, o SO pode usar lazy allocation)
    for (var i = 0; i < buffer.length; i += 4096) {
      buffer[i] = i & 0xFF;
    }
  }
}

// ---------------------------------------------------------------------------
// Widget
// ---------------------------------------------------------------------------
class PageWithHighMemoryConsumed extends StatefulWidget {
  const PageWithHighMemoryConsumed({super.key});

  @override
  State<PageWithHighMemoryConsumed> createState() =>
      _PageWithHighMemoryConsumedState();
}

class _PageWithHighMemoryConsumedState extends State<PageWithHighMemoryConsumed>
    with SingleTickerProviderStateMixin {
  // -----------------------------------------------------------------------
  // Recursos que consomem memória
  // -----------------------------------------------------------------------

  /// 50 objetos × ~4 MB = ~200 MB alocados
  final List<HeavyObject> _heavyObjects = [];

  /// StreamController aberto — mantém recursos de IO
  late final StreamController<int> _streamController;
  StreamSubscription<int>? _subscription;

  /// AnimationController — mantém um Ticker ativo (uso de CPU + memória)
  late final AnimationController _animationController;

  int _streamEvents = 0;
  bool _isAllocating = false;

  // -----------------------------------------------------------------------
  // Ciclo de vida
  // -----------------------------------------------------------------------

  @override
  void initState() {
    super.initState();

    // Cria o AnimationController (não libera → vazamento sem dispose)
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();

    // Cria o stream e escuta (não cancelar → vazamento sem dispose)
    _streamController = StreamController<int>.broadcast();
    _subscription = _streamController.stream.listen((event) {
      if (mounted) {
        setState(() => _streamEvents = event);
      }
    });

    // Simula eventos periódicos no stream
    Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (_streamController.isClosed) {
        timer.cancel();
        return;
      }
      _streamController.add(timer.tick);
    });
  }

  @override
  void dispose() {
    // -----------------------------------------------------------------------
    // LIBERAÇÃO CORRETA — após isso o GC pode coletar tudo abaixo
    // -----------------------------------------------------------------------

    // 1. Cancela a assinatura do stream (evita callbacks após dispose)
    _subscription?.cancel();
    _subscription = null;

    // 2. Fecha o StreamController (libera recursos internos)
    _streamController.close();

    // 3. Descarta o AnimationController (para o Ticker, libera a referência)
    _animationController.dispose();

    // 4. Remove todas as referências fortes aos objetos pesados.
    //    Com a lista vazia e o widget destruído, ninguém mais aponta para
    //    os HeavyObject → o GC pode coletar os ~200 MB automaticamente.
    _heavyObjects.clear();

    super.dispose();
  }

  // -----------------------------------------------------------------------
  // Lógica de alocação
  // -----------------------------------------------------------------------

  Future<void> _allocateMemory() async {
    setState(() => _isAllocating = true);

    // Aloca em lotes para não travar a UI por muito tempo
    for (var i = 0; i < 50; i++) {
      _heavyObjects.add(HeavyObject('object_$i'));
      // Cede o controle para o event loop a cada 5 objetos
      if (i % 5 == 0) await Future.delayed(Duration.zero);
    }

    if (mounted) setState(() => _isAllocating = false);
  }

  void _freeMemory() {
    // Remove as referências → GC fará o resto
    setState(() => _heavyObjects.clear());
  }

  // -----------------------------------------------------------------------
  // UI
  // -----------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final allocatedMb = _heavyObjects.length * 4; // ~4 MB por objeto

    return Scaffold(
      appBar: AppBar(title: const Text('Memory Leak Demo')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // --- Painel de status ---
            Card(
              color: Colors.grey.shade900,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '📦 Objetos alocados: ${_heavyObjects.length}',
                      style: const TextStyle(fontSize: 16, color: Colors.white),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '💾 Memória estimada: ~$allocatedMb MB',
                      style: TextStyle(
                        fontSize: 16,
                        color: allocatedMb > 100
                            ? Colors.redAccent
                            : Colors.greenAccent,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '🎞️ AnimationController: ativo',
                      style: const TextStyle(
                        fontSize: 14,
                        color: Colors.amberAccent,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '📡 Stream events recebidos: $_streamEvents',
                      style: const TextStyle(
                        fontSize: 14,
                        color: Colors.lightBlueAccent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // --- Botão alocar ---
            FilledButton.icon(
              onPressed: _isAllocating ? null : _allocateMemory,
              icon: _isAllocating
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.memory),
              label: Text(_isAllocating ? 'Alocando...' : 'Alocar ~200 MB'),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.deepOrangeAccent,
                minimumSize: const Size.fromHeight(48),
              ),
            ),
            const SizedBox(height: 12),

            // --- Botão liberar ---
            OutlinedButton.icon(
              onPressed: _heavyObjects.isEmpty ? null : _freeMemory,
              icon: const Icon(Icons.delete_sweep),
              label: const Text('Liberar referências (→ GC coleta)'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.greenAccent,
                side: const BorderSide(color: Colors.greenAccent),
                minimumSize: const Size.fromHeight(48),
              ),
            ),
            const SizedBox(height: 24),

            // --- Explicação ---
            const _InfoBox(
              title: 'Como o GC age aqui?',
              body:
                  '1. HeavyObject só é coletado quando não há mais nenhuma '
                  'referência forte a ele.\n\n'
                  '2. Ao chamar _heavyObjects.clear() (ou dispose()), a lista '
                  'para de apontar para os objetos.\n\n'
                  '3. Com zero referências, o GC do Dart pode liberar os '
                  'buffers (~4 MB cada) em sua próxima passagem.\n\n'
                  '4. Streams e AnimationControllers vazados mantêm '
                  'referências internas → por isso o dispose() os fecha '
                  'explicitamente.',
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Widget auxiliar de informação
// ---------------------------------------------------------------------------
class _InfoBox extends StatelessWidget {
  final String title;
  final String body;

  const _InfoBox({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.shade900.withOpacity(0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade700),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '💡 $title',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.white,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: TextStyle(color: Colors.grey.shade300, height: 1.5),
          ),

          const AdminBadge(),
        ],
      ),
    );
  }
}

class AdminBadge extends StatefulWidget {
  const AdminBadge({super.key});

  @override
  State<AdminBadge> createState() => _AdminBadgeState();
}

class _AdminBadgeState extends State<AdminBadge> {
  bool get hasHole {
    int bigNumber = 3000000;
    List<String> numbers = List.generate(
      bigNumber + 1,
      (index) => "role $index",
    );
    var element = "role $bigNumber";
    return numbers.contains(element);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Text('Has admin role?'),
        if (hasHole) const Text(' Yes!'),
      ],
    );
  }
}
