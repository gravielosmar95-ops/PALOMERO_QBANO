
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

const navy = Color(0xFF06142F);
const panel = Color(0xFF102B55);
const red = Color(0xFFE32636);
const blue = Color(0xFF087BDB);
const white = Color(0xFFF7F9FF);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PalomeroApp());
}

class PalomeroApp extends StatelessWidget {
  const PalomeroApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'PALOMERO QBANO',
    theme: ThemeData.dark().copyWith(
      scaffoldBackgroundColor: navy,
      colorScheme: const ColorScheme.dark(primary: red, secondary: blue, surface: panel),
      appBarTheme: const AppBarTheme(backgroundColor: navy, foregroundColor: white),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: panel,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        labelStyle: const TextStyle(color: Colors.white70),
      ),
    ),
    home: const HomePage(),
  );
}

class Store {
  static const key = 'palomero_qbano_data_v1';
  static Future<Map<String, dynamic>> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(key);
    if (raw == null) return {'birds': [], 'captures': [], 'pairs': [], 'care': [], 'notes': [], 'alarms': []};
    return Map<String, dynamic>.from(jsonDecode(raw));
  }
  static Future<void> save(Map<String, dynamic> data) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(key, jsonEncode(data));
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override State<HomePage> createState() => _HomePageState();
}
class _HomePageState extends State<HomePage> {
  Map<String, dynamic> data = {};
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async { data = await Store.load(); if (mounted) setState(() {}); }
  int get birdCount => (data['birds'] as List? ?? []).length;
  int get captureCount => (data['captures'] as List? ?? []).length;
  Future<void> open(String section) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => SectionPage(title: section)));
    await _load();
  }
  @override Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(colors: [Color(0xFF071A3A), Color(0xFF123E79)]),
            border: Border.all(color: blue, width: 1.5),
          ),
          child: Column(children: [
            const Text('🇨🇺', style: TextStyle(fontSize: 34)),
            const Text('PALOMERO', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 2)),
            const Text('QBANO', style: TextStyle(fontSize: 34, color: red, fontWeight: FontWeight.w900, letterSpacing: 3)),
            const Text('CENTRO DE CONTROL', style: TextStyle(letterSpacing: 3, color: white, fontWeight: FontWeight.bold)),
            const SizedBox(height: 14),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              _stat('PALOMAS', '$birdCount'),
              _stat('CAPTURAS', '$captureCount'),
            ])
          ]),
        ),
        const SizedBox(height: 18),
        GridView.count(
          crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.55,
          children: [
            _tile('PALOMAS', Icons.pets, red, () => open('PALOMAS')),
            _tile('CAPTURAS', Icons.photo_camera, blue, () => open('CAPTURAS')),
            _tile('ESTADÍSTICAS', Icons.bar_chart, blue, () => open('ESTADÍSTICAS')),
            _tile('PAREJAS', Icons.favorite, red, () => open('PAREJAS')),
            _tile('CUIDADOS', Icons.health_and_safety, red, () => open('CUIDADOS')),
            _tile('ALMANAQUE', Icons.calendar_month, blue, () => open('ALMANAQUE')),
          ],
        ),
        const SizedBox(height: 18),
        Container(
          decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(18), border: Border.all(color: blue)),
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [Icon(Icons.notifications_active, color: red), SizedBox(width: 8), Text('PRÓXIMAS ALARMAS', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1))]),
            const SizedBox(height: 10),
            const Text('No hay alarmas registradas todavía.', style: TextStyle(color: Colors.white70)),
            Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => open('ALMANAQUE'), child: const Text('ABRIR ALMANAQUE  ›'))),
          ]),
        ),
      ]),
    )),
  );
  Widget _stat(String label, String value) => Column(children: [Text(value, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.bold)), Text(label, style: const TextStyle(fontSize: 11, letterSpacing: 1))]);
  Widget _tile(String label, IconData icon, Color color, VoidCallback tap) => InkWell(
    onTap: tap, borderRadius: BorderRadius.circular(18),
    child: Container(decoration: BoxDecoration(
      color: panel, borderRadius: BorderRadius.circular(18),
      border: Border.all(color: color, width: 2),
      boxShadow: [BoxShadow(color: color.withOpacity(.20), blurRadius: 12)],
    ), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, color: color, size: 30), const SizedBox(height: 7),
      Text(label, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: .7)),
    ])),
  );
}

class SectionPage extends StatefulWidget {
  final String title;
  const SectionPage({super.key, required this.title});
  @override State<SectionPage> createState() => _SectionPageState();
}
class _SectionPageState extends State<SectionPage> {
  Map<String, dynamic> data = {};
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async { data = await Store.load(); if (mounted) setState(() {}); }
  Future<void> _save(String key, Map<String, dynamic> item) async {
    final list = List<Map<String, dynamic>>.from((data[key] as List? ?? []).map((e) => Map<String, dynamic>.from(e)));
    list.add(item); data[key] = list; await Store.save(data); await _load();
  }
  @override Widget build(BuildContext context) {
    final title = widget.title;
    return Scaffold(
      appBar: AppBar(title: Text(title), leading: const BackButton()),
      floatingActionButton: ['PALOMAS','CAPTURAS','PAREJAS','CUIDADOS','ALMANAQUE'].contains(title)
        ? FloatingActionButton(
            onPressed: _add, backgroundColor: red, child: const Icon(Icons.add))
        : null,
      body: FutureBuilder<Map<String,dynamic>>(
        future: Store.load(),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final d = snap.data!;
          if (title == 'PALOMAS') return _birds(d);
          if (title == 'CAPTURAS') return _captures(d);
          if (title == 'ESTADÍSTICAS') return _stats(d);
          if (title == 'PAREJAS') return _list(d, 'pairs', Icons.favorite, 'No hay parejas registradas.');
          if (title == 'CUIDADOS') return _list(d, 'care', Icons.health_and_safety, 'No hay cuidados registrados.');
          return _list(d, 'notes', Icons.event_note, 'No hay notas ni recordatorios.');
        },
      ),
    );
  }
  Widget _birds(Map<String,dynamic> d) {
    final birds = List<Map<String,dynamic>>.from((d['birds'] as List? ?? []).map((e)=>Map<String,dynamic>.from(e)));
    final females = birds.where((b)=>b['sex']=='Hembra').toList();
    final males = birds.where((b)=>b['sex']=='Macho').toList();
    return ListView(padding: const EdgeInsets.all(16), children: [
      _heading('HEMBRAS'), ...females.map(_birdCard),
      const SizedBox(height: 14), _heading('MACHOS'), ...males.map(_birdCard),
      if (birds.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('Todavía no hay palomas. Registra el primer ejemplar con el botón +.')),
    ]);
  }
  Widget _birdCard(Map<String,dynamic> b) => Card(color: panel, child: ListTile(
    leading: const CircleAvatar(backgroundColor: red, child: Icon(Icons.pets)),
    title: Text('${b['name'] ?? 'Sin nombre'} · ${b['ring'] ?? 'Sin anillo'}'),
    subtitle: Text('${b['sex']}  |  Pedigree: ${b['pedigree'] ?? 'Pendiente'}'),
  ));
  Widget _captures(Map<String,dynamic> d) {
    final all = List<Map<String,dynamic>>.from((d['captures'] as List? ?? []).map((e)=>Map<String,dynamic>.from(e)));
    final f = all.where((c)=>c['sex']=='Hembra').toList();
    final m = all.where((c)=>c['sex']=='Macho').toList();
    return ListView(padding: const EdgeInsets.all(16), children: [
      _heading('HEMBRAS · ${f.length}'), ...f.map(_captureCard),
      const SizedBox(height: 14), _heading('MACHOS · ${m.length}'), ...m.map(_captureCard),
      if (all.isEmpty) const Text('Todavía no hay capturas. Cada registro puede incluir foto y vídeo de encierre de hasta 30 segundos.'),
    ]);
  }
  Widget _captureCard(Map<String,dynamic> c) => Card(color: panel, child: ListTile(
    leading: const Icon(Icons.camera_alt, color: blue),
    title: Text('Anillo capturado: ${c['ring'] ?? '—'}'),
    subtitle: Text('${c['date'] ?? ''} · ${c['bird'] ?? 'Paloma sin seleccionar'}\nFoto: ${c['photo'] == null ? 'No añadida' : 'Guardada'} · Vídeo: ${c['video'] == null ? 'No añadido' : 'Guardado'}'),
    isThreeLine: true,
  ));
  Widget _stats(Map<String,dynamic> d) {
    final captures = List<Map<String,dynamic>>.from((d['captures'] as List? ?? []).map((e)=>Map<String,dynamic>.from(e)));
    final year = DateTime.now().year.toString();
    final yearly = captures.where((c)=>(c['date']?.toString() ?? '').startsWith(year)).toList();
    final counts = <String,int>{};
    for (final c in yearly) { final n = (c['bird'] ?? 'Sin identificar').toString(); counts[n]=(counts[n]??0)+1; }
    final sorted = counts.entries.toList()..sort((a,b)=>b.value.compareTo(a.value));
    return ListView(padding: const EdgeInsets.all(16), children: [
      _heading('RESUMEN DEL PALOMAR'),
      _metric('Capturas totales', '${captures.length}'),
      _metric('Capturas en $year', '${yearly.length}'),
      _metric('Hembras', '${yearly.where((c)=>c['sex']=='Hembra').length}'),
      _metric('Machos', '${yearly.where((c)=>c['sex']=='Macho').length}'),
      const SizedBox(height: 16), _heading('RANKING ANUAL'),
      if (sorted.isEmpty) const Text('El ranking aparecerá cuando registres capturas.'),
      ...sorted.asMap().entries.map((e)=>ListTile(leading: CircleAvatar(backgroundColor: e.key==0?red:blue, child: Text('${e.key+1}')), title: Text(e.value.key), trailing: Text('${e.value.value}'))),
      if (sorted.isNotEmpty) _metric('Paloma con más capturas', '${sorted.first.key} · ${sorted.first.value}'),
    ]);
  }
  Widget _list(Map<String,dynamic> d, String key, IconData icon, String empty) {
    final items = List<Map<String,dynamic>>.from((d[key] as List? ?? []).map((e)=>Map<String,dynamic>.from(e)));
    if (items.isEmpty) return Center(child: Text(empty));
    return ListView(children: items.map((e)=>Card(color: panel, child: ListTile(leading: Icon(icon,color:blue), title: Text(e['title'] ?? e['name'] ?? 'Registro'), subtitle: Text(e['detail'] ?? e['date'] ?? '')))).toList());
  }
  Widget _heading(String t) => Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w900, color: red, letterSpacing: 1.5)));
  Widget _metric(String a, String b) => Card(color: panel, child: ListTile(title: Text(a), trailing: Text(b, style: const TextStyle(fontWeight: FontWeight.bold, color: white))));
  Future<void> _add() async {
    if (widget.title == 'PALOMAS') return _addBird();
    if (widget.title == 'CAPTURAS') return _addCapture();
    final title = TextEditingController(), detail = TextEditingController();
    final result = await showDialog<bool>(context: context, builder: (ctx)=>AlertDialog(
      backgroundColor: panel, title: Text('Nuevo registro · ${widget.title}'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: title, decoration: const InputDecoration(labelText: 'Título / nombre')),
        TextField(controller: detail, decoration: const InputDecoration(labelText: 'Detalles / fecha')),
      ]),
      actions: [TextButton(onPressed: ()=>Navigator.pop(ctx,false), child: const Text('CANCELAR')), ElevatedButton(onPressed: ()=>Navigator.pop(ctx,true), child: const Text('GUARDAR'))],
    ));
    if (result == true && title.text.trim().isNotEmpty) {
      final key = widget.title=='PAREJAS'?'pairs':widget.title=='CUIDADOS'?'care':'notes';
      await _save(key, {'title':title.text.trim(),'detail':detail.text.trim(),'date':DateTime.now().toIso8601String()});
    }
  }
  Future<void> _addBird() async {
    final name=TextEditingController(), ring=TextEditingController(), pedigree=TextEditingController();
    String sex='Hembra';
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setD)=>AlertDialog(
      backgroundColor:panel,title:const Text('Nueva paloma'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:name,decoration:const InputDecoration(labelText:'Nombre')),
        TextField(controller:ring,decoration:const InputDecoration(labelText:'Anillo')),
        DropdownButtonFormField<String>(value:sex,items:['Hembra','Macho'].map((s)=>DropdownMenuItem(value:s,child:Text(s))).toList(),onChanged:(v)=>setD(()=>sex=v??'Hembra'),decoration:const InputDecoration(labelText:'Sexo')),
        TextField(controller:pedigree,decoration:const InputDecoration(labelText:'Datos de pedigree')),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('CANCELAR')),ElevatedButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('GUARDAR'))],
    )));
    if(ok==true && (name.text.trim().isNotEmpty||ring.text.trim().isNotEmpty)) await _save('birds',{'name':name.text.trim(),'ring':ring.text.trim(),'sex':sex,'pedigree':pedigree.text.trim()});
  }
  Future<void> _addCapture() async {
    final ring=TextEditingController(), bird=TextEditingController();
    String sex='Hembra'; String? photo, video;
    final picker=ImagePicker();
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setD)=>AlertDialog(
      backgroundColor:panel,title:const Text('Nueva captura'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:bird,decoration:const InputDecoration(labelText:'Paloma que hizo el encierre')),
        DropdownButtonFormField<String>(value:sex,items:['Hembra','Macho'].map((s)=>DropdownMenuItem(value:s,child:Text(s))).toList(),onChanged:(v)=>setD(()=>sex=v??'Hembra'),decoration:const InputDecoration(labelText:'Sexo')),
        TextField(controller:ring,decoration:const InputDecoration(labelText:'Anillo de la paloma capturada')),
        const SizedBox(height:8),
        OutlinedButton.icon(onPressed:()async{final x=await picker.pickImage(source:ImageSource.camera);if(x!=null)setD(()=>photo=x.path);},icon:const Icon(Icons.camera_alt),label:Text(photo==null?'Tomar foto de la captura':'Foto añadida')),
        OutlinedButton.icon(onPressed:()async{final x=await picker.pickVideo(source:ImageSource.camera,maxDuration:const Duration(seconds:30));if(x!=null)setD(()=>video=x.path);},icon:const Icon(Icons.videocam),label:Text(video==null?'Grabar encierre (máx. 30 s)':'Vídeo añadido')),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('CANCELAR')),ElevatedButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('GUARDAR'))],
    )));
    if(ok==true) await _save('captures',{'bird':bird.text.trim(),'sex':sex,'ring':ring.text.trim(),'date':DateTime.now().toIso8601String().substring(0,10),'photo':photo,'video':video});
  }
}
