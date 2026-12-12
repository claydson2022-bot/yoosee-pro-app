import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  runApp(
    ChangeNotifierProvider(
      create: (_) => CameraState(),
      child: const YooseeProApp(),
    ),
  );
}

class CameraDevice {
  final String id;
  final String name;
  int pan = 0;
  int tilt = 0;
  double zoom = 1.0;
  String nightMode = 'day';
  bool autoTrack;
  bool siren = false;
  bool talking = false;
  CameraDevice({required this.id, required this.name, this.autoTrack = false});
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
    AiEvent('cam3', 'flame', 29645, '08:14:05', 'Alerta de fumaca no deck', 'Fumaca leve detectada na churrasqueira.', '88%'),
  ];
  String activeCamId = 'cam1';
  bool isMosaic = true;
  int playbackSpeed = 1;
  int cloudTimeSec = 51728;
  String aiFilter = 'all';
  String query = '';

  CameraDevice get activeCam => cameras.firstWhere((c) => c.id == activeCamId);

  void selectCam(String id) { activeCamId = id; notifyListeners(); }
  void toggleMosaic() { isMosaic = !isMosaic; notifyListeners(); }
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
  @override
  Widget build(BuildContext context) {
    final st = context.watch<CameraState>();
    final cam = st.activeCam;
    final list = st.isMosaic ? st.cameras : [cam];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D1320),
        title: const Text('Yoosee Pro', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(icon: Icon(st.isMosaic ? Icons.fullscreen : Icons.grid_view), onPressed: st.toggleMosaic),
          IconButton(icon: const Icon(Icons.cloud_queue), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CloudScreen()))),
          IconButton(icon: const Icon(Icons.qr_code_2, color: Color(0xFF06B6D4)), onPressed: () => showDialog(context: context, builder: (_) => const ShareDialog())),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 5,
            child: GridView.builder(
              padding: const EdgeInsets.all(10),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: st.isMosaic ? 2 : 1, crossAxisSpacing: 8, mainAxisSpacing: 8, childAspectRatio: 16 / 10),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final c = list[i];
                final sel = c.id == st.activeCamId;
                return GestureDetector(
                  onTap: () => st.selectCam(c.id),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.siren ? Colors.redAccent : sel ? const Color(0xFF06B6D4) : Colors.white12, width: sel ? 2 : 1),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.name, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
                        Center(child: Transform.scale(scale: c.zoom, child: Icon(Icons.videocam, size: 36, color: c.nightMode == 'ir' ? Colors.grey : c.nightMode == 'spotlight' ? Colors.amber : const Color(0xFF06B6D4)))),
                        Text('Pan ${c.pan} | Tilt ${c.tilt} | ${c.zoom.toStringAsFixed(1)}x', style: const TextStyle(fontSize: 10, color: Colors.white54)),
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
                    Text('Controle PTZ - ${cam.name}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 10),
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
                        Expanded(child: Column(children: [
                          Slider(value: cam.zoom, min: 1.0, max: 4.0, onChanged: st.setZoom),
                          Wrap(spacing: 6, runSpacing: 6, children: [
                            FilterChip(label: const Text('Falar'), selected: cam.talking, onSelected: (_) => st.toggleTalk()),
                            FilterChip(label: const Text('Auto-Track'), selected: cam.autoTrack, onSelected: (_) => st.toggleTrack()),
                            ActionChip(label: Text('Modo: ${cam.nightMode}'), onPressed: st.cycleNight),
                            FilterChip(label: const Text('Sirene'), selected: cam.siren, onSelected: (_) => st.toggleSiren()),
                          ]),
                        ])),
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

class CloudScreen extends StatelessWidget {
  const CloudScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final st = context.watch<CameraState>();
    final filters = const [('all', 'Todos'), ('person', 'Pessoa'), ('vehicle', 'Veiculo'), ('pet', 'Pet'), ('baby', 'Choro'), ('flame', 'Chama')];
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
          TextField(onChanged: st.setQuery, decoration: const InputDecoration(hintText: 'Buscar evento por IA...', prefixIcon: Icon(Icons.search))),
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
  bool ptz = true, audio = false, cloud = true;
  @override
  Widget build(BuildContext context) {
    final camId = context.read<CameraState>().activeCamId;
    return AlertDialog(
      title: const Text('Compartilhar via QR Code'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(color: Colors.white, padding: const EdgeInsets.all(10), child: QrImageView(data: 'yooseepro://invite?cam=$camId&ptz=$ptz&audio=$audio&cloud=$cloud', size: 150)),
        CheckboxListTile(title: const Text('Controlar PTZ'), value: ptz, onChanged: (v) => setState(() => ptz = v ?? false)),
        CheckboxListTile(title: const Text('Audio Bidirecional'), value: audio, onChanged: (v) => setState(() => audio = v ?? false)),
        CheckboxListTile(title: const Text('Nuvem 30d'), value: cloud, onChanged: (v) => setState(() => cloud = v ?? false)),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar'))],
    );
  }
}
