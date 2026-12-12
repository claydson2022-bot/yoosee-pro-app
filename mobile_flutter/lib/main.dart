import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  runApp(
    ChangeNotifierProvider(
      create: (_) => CameraState(),
      child: const YooseeProApp(),
    ),
  );
}

class CameraDevice {
  final String id;
  String name;
  String rtspUrl;
  int pan = 0;
  int tilt = 0;
  double zoom = 1.0;
  String nightMode = 'day';
  bool autoTrack;
  bool siren = false;
  bool talking = false;
  Player? player;
  VideoController? videoController;

  CameraDevice({
    required this.id,
    required this.name,
    this.rtspUrl = '',
    this.autoTrack = false,
  }) {
    if (rtspUrl.isNotEmpty) {
      initPlayer();
    }
  }

  void initPlayer() {
    disposePlayer();
    if (rtspUrl.isEmpty) return;
    player = Player();
    videoController = VideoController(player!);
    player!.open(Media(rtspUrl));
  }

  void disposePlayer() {
    player?.dispose();
    player = null;
    videoController = null;
  }
}

class AiEvent {
  final String camId;
  final String type;
  final int timeSec;
  final String timeStr;
  final String title;
  final String summary;
  final String confidence;
  AiEvent(this.camId, this.type, this.timeSec, this.timeStr, this.title, this.summary, this.confidence);
}

class CameraState extends ChangeNotifier {
  final List<CameraDevice> cameras = [
    CameraDevice(id: 'cam1', name: 'CAM 01 - Entrada & Garagem'),
    CameraDevice(id: 'cam2', name: 'CAM 02 - Sala de Estar', autoTrack: true),
    CameraDevice(id: 'cam3', name: 'CAM 03 - Quintal & Deck'),
    CameraDevice(id: 'cam4', name: 'CAM 04 - Quarto do Bebe'),
  ];

  final List<AiEvent> events = [
    AiEvent('cam1', 'vehicle', 51728, '14:22:08', 'Veiculo detectado na garagem', 'SUV estacionado proximo ao portao.', '98%'),
    AiEvent('cam1', 'person', 49695, '13:48:15', 'Pessoa detectada na entrada', 'Entregador deixou pacote na porta.', '95%'),
    AiEvent('cam2', 'pet', 44140, '12:15:40', 'Pet detectado na sala', 'Cao descansando no tapete.', '97%'),
    AiEvent('cam4', 'baby', 39912, '11:05:12', 'Choro de bebe detectado', 'Alerta sonoro identificado no quarto.', '93%'),
    AiEvent('cam3', 'bird', 34370, '09:32:50', 'Ave identificada no jardim', 'Passaro pousou na cerca do deck.', '91%'),
    AiEvent('cam3', 'flame', 29645, '08:14:05', 'Alerta de fumaca no deck', 'Fumaca leve detectada na churrasqueira.', '88%'),
    AiEvent('cam2', 'gesture', 27622, '07:40:22', 'Gesto de aceno reconhecido', 'Comando maos-livres acionou gravacao.', '92%'),
  ];

  String activeCamId = 'cam1';
  bool isMosaic = true;
  int playbackSpeed = 1;
  int cloudTimeSec = 51728;
  String aiFilter = 'all';
  String query = '';

  CameraDevice get activeCam => cameras.firstWhere((c) => c.id == activeCamId, orElse: () => cameras.first);

  void selectCam(String id) { activeCamId = id; notifyListeners(); }
  void toggleMosaic() { isMosaic = !isMosaic; notifyListeners(); }

  void addOrUpdateCamera({String? editId, required String name, required String rtspUrl}) {
    if (editId != null) {
      final cam = cameras.firstWhere((c) => c.id == editId);
      cam.name = name;
      cam.rtspUrl = rtspUrl.trim();
      cam.initPlayer();
    } else {
      final newId = 'cam_${DateTime.now().millisecondsSinceEpoch}';
      final newCam = CameraDevice(id: newId, name: name, rtspUrl: rtspUrl.trim());
      cameras.add(newCam);
      activeCamId = newId;
    }
    notifyListeners();
  }

  void removeCamera(String id) {
    if (cameras.length <= 1) return;
    final idx = cameras.indexWhere((c) => c.id == id);
    if (idx != -1) {
      cameras[idx].disposePlayer();
      cameras.removeAt(idx);
      activeCamId = cameras.first.id;
      notifyListeners();
    }
  }

  void movePtz(String dir) {
    final c = activeCam;
    if (dir == 'up') c.tilt = (c.tilt + 10).clamp(-45, 45);
    if (dir == 'down') c.tilt = (c.tilt - 10).clamp(-45, 45);
    if (dir == 'left') c.pan = (c.pan - 15).clamp(-90, 90);
    if (dir == 'right') c.pan = (c.pan + 15).clamp(-90, 90);
    if (dir == 'reset') { c.pan = 0; c.tilt = 0; c.zoom = 1.0; }
    notifyListeners();
  }

  void setZoom(double z) { activeCam.zoom = z; notifyListeners(); }
  void cycleNight() {
    const m = ['day', 'ir', 'spotlight'];
    activeCam.nightMode = m[(m.indexOf(activeCam.nightMode) + 1) % 3];
    notifyListeners();
  }
  void toggleTrack() { activeCam.autoTrack = !activeCam.autoTrack; notifyListeners(); }
  void toggleTalk() { activeCam.talking = !activeCam.talking; notifyListeners(); }
  void toggleSiren() { activeCam.siren = !activeCam.siren; notifyListeners(); }
  void setFilter(String f) { aiFilter = f; notifyListeners(); }
  void setQuery(String q) { query = q; notifyListeners(); }
  void setSpeed(int s) { playbackSpeed = s; notifyListeners(); }
  void setCloudTime(int s) { cloudTimeSec = s; notifyListeners(); }

  List<AiEvent> get filteredEvents {
    final q = query.trim().toLowerCase();
    return events.where((e) =>
      (aiFilter == 'all' || e.type == aiFilter) &&
      (q.isEmpty || e.title.toLowerCase().contains(q) || e.summary.toLowerCase().contains(q))
    ).toList();
  }
}

class YooseeProApp extends StatelessWidget {
  const YooseeProApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Yoosee Pro',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF090D16),
        colorScheme: const ColorScheme.dark(primary: Color(0xFF06B6D4), surface: Color(0xFF111827)),
      ),
      home: const DashboardScreen(),
    );
  }
}

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  void _openAddCameraDialog(BuildContext context, {CameraDevice? existing}) {
    showDialog(
      context: context,
      builder: (_) => AddCameraDialog(existing: existing),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<CameraState>();
    final cam = st.activeCam;
    final list = st.isMosaic ? st.cameras : [cam];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D1320),
        title: const Text('Yoosee Pro', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_a_photo_outlined, color: Color(0xFF10B981)),
            tooltip: 'Adicionar Camera RTSP',
            onPressed: () => _openAddCameraDialog(context),
          ),
          IconButton(
            icon: Icon(st.isMosaic ? Icons.fullscreen : Icons.grid_view),
            tooltip: 'Mosaico / Foco',
            onPressed: st.toggleMosaic,
          ),
          IconButton(
            icon: const Icon(Icons.cloud_queue),
            tooltip: 'Nuvem 30d & AI Care',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CloudScreen())),
          ),
          IconButton(
            icon: const Icon(Icons.qr_code_2, color: Color(0xFF06B6D4)),
            tooltip: 'Compartilhar QR Code',
            onPressed: () => showDialog(context: context, builder: (_) => const ShareDialog()),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 5,
            child: GridView.builder(
              padding: const EdgeInsets.all(10),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: st.isMosaic ? 2 : 1,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 16 / 10,
              ),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final c = list[i];
                final sel = c.id == st.activeCamId;
                return GestureDetector(
                  onTap: () => st.selectCam(c.id),
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: c.siren ? Colors.redAccent : sel ? const Color(0xFF06B6D4) : Colors.white12,
                        width: sel ? 2 : 1,
                      ),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (c.videoController != null)
                          Transform.scale(
                            scale: c.zoom,
                            child: Video(controller: c.videoController!, controls: NoVideoControls),
                          )
                        else
                          Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.videocam_off_outlined,
                                  size: 32,
                                  color: c.nightMode == 'spotlight' ? Colors.amber : Colors.white38,
                                ),
                                const SizedBox(height: 6),
                                TextButton.icon(
                                  onPressed: () => _openAddCameraDialog(context, existing: c),
                                  icon: const Icon(Icons.link, size: 14, color: Color(0xFF06B6D4)),
                                  label: const Text('Configurar RTSP', style: TextStyle(fontSize: 11, color: Color(0xFF06B6D4))),
                                ),
                              ],
                            ),
                          ),
                        Positioned(
                          top: 6,
                          left: 8,
                          right: 8,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)),
                                  child: Text(c.name, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
                                ),
                              ),
                              InkWell(
                                onTap: () => _openAddCameraDialog(context, existing: c),
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)),
                                  child: const Icon(Icons.settings, size: 12, color: Colors.white70),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          bottom: 6,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)),
                            child: Text('Pan ${c.pan} | Tilt ${c.tilt} | ${c.zoom.toStringAsFixed(1)}x', style: const TextStyle(fontSize: 9, color: Colors.white70)),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Expanded(
            flex: 4,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(color: Color(0xFF111827), borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(child: Text('Controle PTZ - ${cam.name}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13), overflow: TextOverflow.ellipsis)),
                        TextButton.icon(
                          onPressed: () => _openAddCameraDialog(context, existing: cam),
                          icon: const Icon(Icons.edit, size: 14),
                          label: const Text('Editar RTSP', style: TextStyle(fontSize: 11)),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Column(children: [
                          IconButton.filledTonal(onPressed: () => st.movePtz('up'), icon: const Icon(Icons.keyboard_arrow_up)),
                          Row(children: [
                            IconButton.filledTonal(onPressed: () => st.movePtz('left'), icon: const Icon(Icons.keyboard_arrow_left)),
                            IconButton.filled(onPressed: () => st.movePtz('reset'), icon: const Icon(Icons.gps_fixed, size: 18)),
                            IconButton.filledTonal(onPressed: () => st.movePtz('right'), icon: const Icon(Icons.keyboard_arrow_right)),
                          ]),
                          IconButton.filledTonal(onPressed: () => st.movePtz('down'), icon: const Icon(Icons.keyboard_arrow_down)),
                        ]),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(children: [
                            Slider(value: cam.zoom, min: 1.0, max: 4.0, onChanged: st.setZoom),
                            Wrap(spacing: 6, runSpacing: 6, children: [
                              FilterChip(label: const Text('Falar'), selected: cam.talking, onSelected: (_) => st.toggleTalk()),
                              FilterChip(label: const Text('Auto-Track'), selected: cam.autoTrack, onSelected: (_) => st.toggleTrack()),
                              ActionChip(label: Text('Modo: ${cam.nightMode}'), onPressed: st.cycleNight),
                              FilterChip(label: const Text('Sirene'), selected: cam.siren, onSelected: (_) => st.toggleSiren()),
                            ]),
                          ]),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AddCameraDialog extends StatefulWidget {
  final CameraDevice? existing;
  const AddCameraDialog({super.key, this.existing});

  @override
  State<AddCameraDialog> createState() => _AddCameraDialogState();
}

class _AddCameraDialogState extends State<AddCameraDialog> {
  late final TextEditingController nameCtrl;
  late final TextEditingController urlCtrl;
  final ipCtrl = TextEditingController();
  final userCtrl = TextEditingController(text: 'admin');
  final passCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    nameCtrl = TextEditingController(text: widget.existing?.name ?? 'Nova Camera');
    urlCtrl = TextEditingController(text: widget.existing?.rtspUrl ?? '');
  }

  void _buildRtspFromIp() {
    final ip = ipCtrl.text.trim();
    if (ip.isEmpty) return;
    final user = userCtrl.text.trim();
    final pass = passCtrl.text.trim();
    final auth = user.isNotEmpty ? '$user:$pass@' : '';
    urlCtrl.text = 'rtsp://$auth$ip:554/onvif1';
  }

  @override
  Widget build(BuildContext context) {
    final st = context.read<CameraState>();
    return AlertDialog(
      backgroundColor: const Color(0xFF111827),
      title: Text(widget.existing == null ? 'Adicionar Camera RTSP' : 'Configurar Camera'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nome da Camera')),
            const SizedBox(height: 8),
            TextField(
              controller: urlCtrl,
              decoration: const InputDecoration(
                labelText: 'URL RTSP / HLS completa',
                hintText: 'rtsp://admin:123456@192.168.1.50:554/onvif1',
              ),
            ),
            const Divider(height: 22),
            const Text('Ou monte pelo IP na rede Wi-Fi:', style: TextStyle(fontSize: 12, color: Colors.white70)),
            TextField(controller: ipCtrl, decoration: const InputDecoration(labelText: 'IP da Camera (ex: 192.168.1.50)')),
            Row(
              children: [
                Expanded(child: TextField(controller: userCtrl, decoration: const InputDecoration(labelText: 'Usuario'))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: passCtrl, decoration: const InputDecoration(labelText: 'Senha'), obscureText: true)),
              ],
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _buildRtspFromIp,
              icon: const Icon(Icons.auto_fix_high, size: 16),
              label: const Text('Gerar Link RTSP Yoosee/ONVIF'),
            ),
          ],
        ),
      ),
      actions: [
        if (widget.existing != null && st.cameras.length > 1)
          TextButton(
            onPressed: () {
              st.removeCamera(widget.existing!.id);
              Navigator.pop(context);
            },
            child: const Text('Remover', style: TextStyle(color: Colors.redAccent)),
          ),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () {
            st.addOrUpdateCamera(
              editId: widget.existing?.id,
              name: nameCtrl.text.trim().isEmpty ? 'Camera' : nameCtrl.text.trim(),
              rtspUrl: urlCtrl.text.trim(),
            );
            Navigator.pop(context);
          },
          child: const Text('Salvar e Conectar'),
        ),
      ],
    );
  }
}

class CloudScreen extends StatelessWidget {
  const CloudScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final st = context.watch<CameraState>();
    final filters = const [
      ('all', 'Todos'),
      ('person', 'Pessoa'),
      ('vehicle', 'Veiculo'),
      ('pet', 'Pet'),
      ('bird', 'Ave'),
      ('baby', 'Choro Bebe'),
      ('flame', 'Chama/Fumaca'),
      ('gesture', 'Gesto'),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Nuvem 30d & AI Care')),
      body: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Velocidade: ${st.playbackSpeed}x', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF06B6D4))),
            Row(children: [1, 2, 4, 8].map((s) => Padding(padding: const EdgeInsets.only(left: 4), child: ChoiceChip(label: Text('${s}x'), selected: st.playbackSpeed == s, onSelected: (_) => st.setSpeed(s)))).toList()),
          ]),
          Slider(value: st.cloudTimeSec.toDouble(), min: 0, max: 86399, onChanged: (v) => st.setCloudTime(v.round())),
          TextField(onChanged: st.setQuery, decoration: const InputDecoration(hintText: 'Busca Inteligente (ex: SUV, cao, choro)...', prefixIcon: Icon(Icons.search))),
          const SizedBox(height: 8),
          SizedBox(height: 38, child: ListView(scrollDirection: Axis.horizontal, children: filters.map((f) => Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: Text(f.$2), selected: st.aiFilter == f.$1, onSelected: (_) => st.setFilter(f.$1)))).toList())),
          const SizedBox(height: 8),
          Expanded(child: ListView.builder(itemCount: st.filteredEvents.length, itemBuilder: (_, i) {
            final ev = st.filteredEvents[i];
            return Card(child: ListTile(title: Text(ev.title), subtitle: Text('${ev.timeStr} - ${ev.summary}'), trailing: Text(ev.confidence), onTap: () { st.selectCam(ev.camId); st.setCloudTime(ev.timeSec); }));
          })),
        ]),
      ),
    );
  }
}

class ShareDialog extends StatefulWidget {
  const ShareDialog({super.key});
  @override
  State<ShareDialog> createState() => _ShareDialogState();
}

class _ShareDialogState extends State<ShareDialog> {
  bool ptz = true, audio = false, cloud = true, alerts = false;
  @override
  Widget build(BuildContext context) {
    final camId = context.read<CameraState>().activeCamId;
    return AlertDialog(
      title: const Text('Compartilhar via QR Code'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(color: Colors.white, padding: const EdgeInsets.all(10), child: QrImageView(data: 'yooseepro://invite?cam=$camId&ptz=$ptz&audio=$audio&cloud=$cloud&alerts=$alerts', size: 150)),
        CheckboxListTile(title: const Text('Controlar PTZ'), value: ptz, onChanged: (v) => setState(() => ptz = v ?? false)),
        CheckboxListTile(title: const Text('Audio Bidirecional'), value: audio, onChanged: (v) => setState(() => audio = v ?? false)),
        CheckboxListTile(title: const Text('Nuvem 30d'), value: cloud, onChanged: (v) => setState(() => cloud = v ?? false)),
        CheckboxListTile(title: const Text('Receber Alertas IA'), value: alerts, onChanged: (v) => setState(() => alerts = v ?? false)),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar'))],
    );
  }
}
