import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

const navy = Color(0xFF08172B);
const blue = Color(0xFF2585F5);
const red = Color(0xFFE33449);
const bg = Color(0xFF071426);
const muted = Color(0xFF71839B);
const panel = Color(0xFF122640);
const line = Color(0xFF24466B);
final alarmPlugin = FlutterLocalNotificationsPlugin();
Future<void> _initAlarms() async {
  tzdata.initializeTimeZones();
  await alarmPlugin.initialize(const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
  await alarmPlugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.createNotificationChannel(
    const AndroidNotificationChannel('palomero_health_reminders','Recordatorios de salud',description:'Alarmas del almanaque y cuidados del palomar',importance:Importance.max));
}
Future<bool> _requestAlarmPermissions(BuildContext context) async {
  if (!Platform.isAndroid) return true;
  final android=alarmPlugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  if(android==null)return false;
  final notifications=await android.requestNotificationsPermission();
  final enabled=notifications??await android.areNotificationsEnabled()??true;
  if(!enabled){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Debes permitir las notificaciones para activar las alarmas.')));return false;}
  var exact=await android.canScheduleExactNotifications()??false;
  if(!exact){await android.requestExactAlarmsPermission();exact=await android.canScheduleExactNotifications()??false;}
  if(!exact&&context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('No se autorizó la alarma exacta. El evento se guardará sin alarma.')));
  return exact;
}
Future<void> _scheduleReminder(Map<String,dynamic> r) async {
  final dt=DateTime.tryParse('${r['date']}T${r['time']??'09:00'}:00');
  if(dt==null||!dt.isAfter(DateTime.now()))return;
  final id=(r['notificationId'] as num?)?.toInt()??r['id'].toString().hashCode.abs();
  await alarmPlugin.zonedSchedule(id,r['title']?.toString()??'PALOMERO QBANO',r['note']?.toString().isNotEmpty==true?r['note'].toString():'Tienes una actividad programada para tu palomar.',
    tz.TZDateTime.from(dt.toUtc(),tz.UTC),
    const NotificationDetails(android:AndroidNotificationDetails('palomero_health_reminders','Recordatorios de salud',channelDescription:'Alarmas del almanaque y cuidados del palomar',importance:Importance.max,priority:Priority.high,playSound:true)),
    androidScheduleMode:AndroidScheduleMode.exactAllowWhileIdle,payload:r['id']?.toString());
}

Future<String?> _persistMedia(XFile? file, String folder) async {
  if (file == null) return null;
  final root = await getApplicationDocumentsDirectory();
  final dir = Directory('${root.path}/$folder');
  await dir.create(recursive: true);
  final dot = file.path.lastIndexOf('.');
  final ext = dot >= 0 ? file.path.substring(dot) : '';
  final target = File('${dir.path}/${DateTime.now().microsecondsSinceEpoch}$ext');
  await File(file.path).copy(target.path);
  return target.path;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _initAlarms();
  runApp(const PalomeroApp());
}

class PalomeroApp extends StatelessWidget {
  const PalomeroApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'PALOMERO QBANO',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(seedColor: blue),
      appBarTheme: const AppBarTheme(backgroundColor: navy, foregroundColor: Colors.white, elevation: 0),
      navigationBarTheme: NavigationBarThemeData(backgroundColor: navy, indicatorColor: blue.withOpacity(.22), elevation: 10),
      cardTheme: CardThemeData(color: panel, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: line))),
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none))),
    home: const AppShell(),
  );
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override State<AppShell> createState() => _AppShellState();
}
class _AppShellState extends State<AppShell> {
  int tab = 0;
  Map<String,dynamic> data = {'birds': [], 'pairs': [], 'captures': [], 'reminders': [], 'loft': 'Mi palomar', 'logo': null, 'configured': false};
  bool ready = false;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('palomero_qbano_data_v2');
    if (raw != null) { try { data = Map<String,dynamic>.from(jsonDecode(raw)); } catch (_) {} }
    data.putIfAbsent('birds', () => []); data.putIfAbsent('pairs', () => []); data.putIfAbsent('captures', () => []); data.putIfAbsent('reminders', () => []); data.putIfAbsent('logo',()=>null); data.putIfAbsent('configured',()=>false);
    _promoteChicks();
    if (mounted) { setState(() => ready = true); WidgetsBinding.instance.addPostFrameCallback((_) { if(mounted && data['configured']!=true) _firstSetup(); }); }
  }
  void _promoteChicks(){ final now=DateTime.now(); for(final b in (data['birds'] as List)){ if(b['sex']=='Pichón' && b['birth']!=null){ final d=DateTime.tryParse(b['birth'].toString()); if(d!=null && now.difference(d).inDays>=183){ b['sex']='Por definir'; b['needsSex']=true; } } } }
  Future<void> _firstSetup() async {
    final name=TextEditingController(text:(data['loft']??'').toString());
    String? logo;
    final ok=await showDialog<bool>(context:context,barrierDismissible:false,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(title:const Text('Configura tu palomar'),content:Column(mainAxisSize:MainAxisSize.min,children:[
      const Text('Escribe el nombre y selecciona el logo que aparecerán en la portada.'),
      const SizedBox(height:12),TextField(controller:name,decoration:const InputDecoration(labelText:'Nombre del palomar')),
      const SizedBox(height:12),OutlinedButton.icon(onPressed:()async{final x=await ImagePicker().pickImage(source:ImageSource.gallery,imageQuality:90);if(x!=null){final saved=await _persistMedia(x,'loft_logo');if(saved!=null)setDialog(()=>logo=saved);}},icon:const Icon(Icons.image),label:Text(logo==null?'SUBIR LOGO':'LOGO SELECCIONADO'))
    ]),actions:[FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('GUARDAR Y CONTINUAR'))])));
    if(ok==true){data['loft']=name.text.trim().isEmpty?'Mi palomar':name.text.trim();data['logo']=logo;data['configured']=true;await save();}
  }
  List<Map<String,dynamic>> get birds => (data['birds'] as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  List<Map<String,dynamic>> get pairs => (data['pairs'] as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  List<Map<String,dynamic>> get captures => (data['captures'] as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  Future<void> save() async { final p=await SharedPreferences.getInstance(); await p.setString('palomero_qbano_data_v2',jsonEncode(data)); if(mounted)setState((){}); }
  Future<void> addBird() async { final v=await showDialog<Map<String,dynamic>>(context:context,builder:(_)=>BirdForm(birds:birds)); if(v!=null){data['birds']=[...birds,v];await save();} }
  Future<bool> editBird(Map<String,dynamic> bird) async { final v=await showDialog<Map<String,dynamic>>(context:context,builder:(_)=>BirdForm(initialBird:bird,birds:birds)); if(v==null)return false; data['birds']=birds.map((b)=>b['id']==bird['id']?v:b).toList(); await save(); return true; }
  Future<bool> editCapture(Map<String,dynamic> capture) async { final v=await showDialog<Map<String,dynamic>>(context:context,builder:(_)=>CaptureForm(birds:birds,initialCapture:capture)); if(v==null)return false; data['captures']=captures.map((c)=>c['id']==capture['id']?v:c).toList(); await save(); return true; }
  Future<void> addCapture({String? forBirdId}) async {
    if(birds.isEmpty){setState(()=>tab=1); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Primero registra una paloma.')));return;}
    final v=await showDialog<Map<String,dynamic>>(context:context,builder:(_)=>CaptureForm(birds:birds,initialBirdId:forBirdId));
    if(v!=null){data['captures']=[...captures,v];await save();}
  }
  Future<void> addReminder() async {
    final v=await showDialog<Map<String,dynamic>>(context:context,builder:(_)=>const ReminderForm());
    if(v==null)return;
    if(v['alarm']==true){final ok=await _requestAlarmPermissions(context);v['alarm']=ok;if(ok){v['notificationId']=DateTime.now().microsecondsSinceEpoch.remainder(2147483647);try{await _scheduleReminder(v);}catch(e){v['alarm']=false;if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('El evento se guardó, pero no se pudo programar la alarma: $e')));}}}
    data['reminders']=[...(data['reminders'] as List),v];await save();
  }
  Future<void> editReminder(Map<String,dynamic> r) async {
    final v=await showDialog<Map<String,dynamic>>(context:context,builder:(_)=>ReminderForm(initialReminder:r));if(v==null)return;
    final old=(r['notificationId'] as num?)?.toInt();if(old!=null)await alarmPlugin.cancel(old);
    if(v['alarm']==true){final ok=await _requestAlarmPermissions(context);v['alarm']=ok;if(ok){v['notificationId']=old??DateTime.now().microsecondsSinceEpoch.remainder(2147483647);try{await _scheduleReminder(v);}catch(e){v['alarm']=false;if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('El evento se guardó, pero no se pudo actualizar la alarma: $e')));}}}
    data['reminders']=(data['reminders'] as List).map((x)=>x['id']==r['id']?v:x).toList();await save();
  }
  Future<void> deleteReminder(Map<String,dynamic> r) async {
    final id=(r['notificationId'] as num?)?.toInt();if(id!=null)await alarmPlugin.cancel(id);
    data['reminders']=(data['reminders'] as List).where((x)=>x['id']!=r['id']).toList();await save();
  }
  Future<void> addPair() async {
    final m=birds.where((b)=>b['sex']=='Macho').toList(), f=birds.where((b)=>b['sex']=='Hembra').toList();
    if(m.isEmpty||f.isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Registra al menos un macho y una hembra.')));setState(()=>tab=1);return;}
    final v=await showDialog<Map<String,dynamic>>(context:context,builder:(_)=>PairForm(males:m,females:f));
    if(v!=null){data['pairs']=[...pairs,v];await save();}
  }
  @override Widget build(BuildContext context) {
    if(!ready)return const Scaffold(body:Center(child:CircularProgressIndicator()));
    final pages=[
      HomePage(loftName:data['loft']??'Mi palomar',logoPath:data['logo'],captures:captures,reminders:(data['reminders'] as List).map((e)=>Map<String,dynamic>.from(e)).toList(),onAddReminder:addReminder),
      BirdsPage(birds:birds,captures:captures,onAdd:addBird,onSave:save,onEdit:editBird,onEditCapture:editCapture,onAddCapture:(id)=>addCapture(forBirdId:id)),
      PairsPage(pairs:pairs,birds:birds,onAdd:addPair,onDelete:(id)async{data['pairs']=pairs.where((p)=>p['id']!=id).toList();await save();}),
      CapturesPage(captures:captures,birds:birds,onAdd:addCapture,onEdit:editCapture),
      StatsPage(birds:birds,captures:captures),
      HealthPage(reminders:(data['reminders'] as List).map((e)=>Map<String,dynamic>.from(e)).toList(),onAdd:addReminder,onEdit:editReminder,onDelete:deleteReminder),
      MorePage(data:data,onStats:()=>setState(()=>tab=4),onName:(s)async{data['loft']=s;await save();}),
    ];
    return Scaffold(body:SafeArea(child:IndexedStack(index:tab,children:pages)),
      bottomNavigationBar:NavigationBar(backgroundColor:navy,indicatorColor:blue.withOpacity(.24),selectedIndex:tab,onDestinationSelected:(i)=>setState(()=>tab=i),
        destinations:const[
          NavigationDestination(icon:Icon(Icons.home_outlined),selectedIcon:Icon(Icons.home),label:'Inicio'),
          NavigationDestination(icon:Icon(Icons.flutter_dash_outlined),selectedIcon:Icon(Icons.flutter_dash),label:'Palomas'),
          NavigationDestination(icon:Icon(Icons.favorite_border),selectedIcon:Icon(Icons.favorite),label:'Parejas'),
          NavigationDestination(icon:Icon(Icons.camera_alt_outlined),selectedIcon:Icon(Icons.camera_alt),label:'Capturas'),
          NavigationDestination(icon:Icon(Icons.bar_chart_outlined),selectedIcon:Icon(Icons.bar_chart),label:'Estadísticas'),
          NavigationDestination(icon:Icon(Icons.health_and_safety_outlined),selectedIcon:Icon(Icons.health_and_safety),label:'Salud'),
          NavigationDestination(icon:Icon(Icons.settings_outlined),selectedIcon:Icon(Icons.settings),label:'Configuración')]));
  }
}

class TopHeader extends StatelessWidget {
  final String title, subtitle;
  const TopHeader({super.key,required this.title,required this.subtitle});
  @override Widget build(BuildContext context)=>Container(width:double.infinity,padding:const EdgeInsets.fromLTRB(22,18,22,19),decoration:const BoxDecoration(gradient:LinearGradient(colors:[Color(0xFF08172B),Color(0xFF12365C)]),border:Border(bottom:BorderSide(color:blue,width:1.2)),boxShadow:[BoxShadow(color:Color(0x332585F5),blurRadius:16,offset:Offset(0,5))]),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('PALOMERO QBANO',style:TextStyle(color:Colors.white,fontWeight:FontWeight.w800,fontSize:13,letterSpacing:.4)),
      const SizedBox(height:9),Text(title,style:const TextStyle(color:Colors.white,fontSize:25,fontWeight:FontWeight.w800)),
      const SizedBox(height:3),Text(subtitle,style:const TextStyle(color:Color(0xFFD5E2F0),fontSize:12)),
    ]));
}
class HomePage extends StatelessWidget {
  final String loftName;
  final String? logoPath;
  final List<Map<String,dynamic>> captures,reminders;
  final VoidCallback onAddReminder;
  const HomePage({super.key,required this.loftName,this.logoPath,required this.captures,required this.reminders,required this.onAddReminder});
  @override Widget build(BuildContext context) {
    final hasLogo=logoPath!=null&&File(logoPath!).existsSync();
    final year=DateTime.now().year.toString();
    final annual=captures.where((c)=>(c['date']??'').toString().startsWith(year)).length;
    final upcoming=reminders.where((r){final d=DateTime.tryParse((r['date']??'').toString());return d!=null&&!d.isBefore(DateTime(DateTime.now().year,DateTime.now().month,DateTime.now().day));}).toList()
      ..sort((a,b)=>(a['date']??'').toString().compareTo((b['date']??'').toString()));
    return Container(
      width:double.infinity,height:double.infinity,color:bg,
      child:ListView(padding:const EdgeInsets.fromLTRB(18,20,18,24),children:[
        Center(child:Container(
          width:270,height:270,padding:const EdgeInsets.all(12),
          decoration:BoxDecoration(gradient:const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xFF16395F),Color(0xFF08172B)]),borderRadius:BorderRadius.circular(32),
            border:Border.all(color:blue,width:1.8),
            boxShadow:[BoxShadow(color:blue.withOpacity(.20),blurRadius:28,spreadRadius:1),BoxShadow(color:red.withOpacity(.10),blurRadius:18,offset:const Offset(0,8))]),
          child:Container(decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(23),border:Border.all(color:Colors.white24)),clipBehavior:Clip.antiAlias,
            child:hasLogo?Image.file(File(logoPath!),fit:BoxFit.contain):const Icon(Icons.flutter_dash,color:blue,size:132)),
        )),
        const SizedBox(height:10),
        const Center(child:Text('PALOMERO QBANO',style:TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:18,letterSpacing:2.2))),
        const SizedBox(height:4),
        const Center(child:Text('CENTRO DE CONTROL DEL PALOMAR',style:TextStyle(color:Color(0xFF8FB9E8),fontSize:9,fontWeight:FontWeight.w700,letterSpacing:1.5))),
        const SizedBox(height:22),
        Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(18),border:Border.all(color:const Color(0xFFDCE4EB))),child:Row(children:[
          const Icon(Icons.camera_alt,color:blue,size:30),const SizedBox(width:14),
          const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('CAPTURAS DEL AÑO',style:TextStyle(color:navy,fontWeight:FontWeight.w900,fontSize:12)),
            SizedBox(height:4),Text('Capturas registradas en tu palomar',style:TextStyle(color:muted,fontSize:11))
          ])),
          Text('$annual',style:const TextStyle(color:blue,fontSize:30,fontWeight:FontWeight.w900))
        ])),
        const SizedBox(height:16),
        Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(18),border:Border.all(color:const Color(0xFFDCE4EB))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[
            const Icon(Icons.event_note,color:red,size:25),const SizedBox(width:10),
            const Expanded(child:Text('RECORDATORIOS · PRÓXIMOS EVENTOS',style:TextStyle(color:navy,fontWeight:FontWeight.w900,fontSize:12))),
            IconButton(onPressed:onAddReminder,icon:const Icon(Icons.add_circle,color:blue),tooltip:'Añadir recordatorio')
          ]),
          if(upcoming.isEmpty) const Padding(padding:EdgeInsets.only(top:8),child:Text('No tienes eventos próximos. Añade un recordatorio.',style:TextStyle(color:muted,fontSize:12))),
          ...upcoming.take(4).map((r)=>ListTile(contentPadding:EdgeInsets.zero,dense:true,leading:const Icon(Icons.notifications_active_outlined,color:blue),title:Text('${r['title']}',style:const TextStyle(color:navy,fontWeight:FontWeight.bold,fontSize:13)),subtitle:Text('${r['date']} · ${r['note']??''}',style:const TextStyle(color:muted,fontSize:11))))
        ]))
      ]),
    );
  }
}

class BirdsPage extends StatefulWidget {
  final List<Map<String,dynamic>> birds,captures;
  final VoidCallback onAdd,onSave;
  final ValueChanged<String> onAddCapture;
  final Future<bool> Function(Map<String,dynamic>) onEdit,onEditCapture;
  const BirdsPage({super.key,required this.birds,required this.captures,required this.onAdd,required this.onSave,required this.onEdit,required this.onEditCapture,required this.onAddCapture});
  @override State<BirdsPage> createState()=>_BirdsPageState();
}
class _BirdsPageState extends State<BirdsPage>{
  String query='';
  @override Widget build(BuildContext context){
    final filtered=widget.birds.where((b)=>('${b['name']} ${b['ring']}').toLowerCase().contains(query.toLowerCase())).toList();
    final females=filtered.where((b)=>b['sex']=='Hembra').toList(),males=filtered.where((b)=>b['sex']=='Macho').toList(),chicks=filtered.where((b)=>b['sex']=='Pichón'||b['sex']=='Por definir').toList();
    Widget card(Map<String,dynamic> b)=>_BirdCard(bird:b,birds:widget.birds,captures:widget.captures,onSave:widget.onSave,onEdit:widget.onEdit,onEditCapture:widget.onEditCapture,onAddCapture:widget.onAddCapture);
    return Column(children:[const TopHeader(title:'Mis palomas',subtitle:'Machos, hembras y pichones en fichas individuales'),
      Expanded(child:ListView(padding:const EdgeInsets.fromLTRB(18,18,18,24),children:[
        TextField(onChanged:(v)=>setState(()=>query=v),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Buscar por nombre o anillo')),
        const SizedBox(height:20),_Label('HEMBRAS',females.length,red),
        if(females.isEmpty)const _Empty('No hay hembras registradas.'),...females.map(card),
        const SizedBox(height:17),_Label('MACHOS',males.length,blue),
        if(males.isEmpty)const _Empty('No hay machos registrados.'),...males.map(card),
        const SizedBox(height:17),_Label('PICHONES',chicks.length,red),
        if(chicks.isEmpty)const _Empty('No hay pichones registrados.'),...chicks.map(card),
        const SizedBox(height:12),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:widget.onAdd,icon:const Icon(Icons.add),label:const Text('AGREGAR PALOMA'),style:FilledButton.styleFrom(backgroundColor:red,padding:const EdgeInsets.all(15))))
      ]))]);
  }
}
class _BirdCard extends StatelessWidget {
  final Map<String,dynamic> bird;
  final List<Map<String,dynamic>> birds,captures;
  final VoidCallback onSave;
  final ValueChanged<String> onAddCapture;
  final Future<bool> Function(Map<String,dynamic>) onEdit,onEditCapture;
  const _BirdCard({required this.bird,required this.birds,required this.captures,required this.onSave,required this.onEdit,required this.onEditCapture,required this.onAddCapture});
  @override Widget build(BuildContext context)=>Card(elevation:0,color:Colors.white,margin:const EdgeInsets.only(top:10),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16),side:const BorderSide(color:Color(0xFFDCE4EB))),
    child:ListTile(onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>BirdDetail(bird:bird,birds:birds,captures:captures,onSave:onSave,onEdit:onEdit,onEditCapture:onEditCapture,onAddCapture:onAddCapture))),leading:Photo(path:bird['photo'],size:58),title:Text('${bird['name']}',style:const TextStyle(color:navy,fontWeight:FontWeight.w900)),subtitle:Text('Anillo: ${bird['ring']}  •  ${bird['sex']}',style:const TextStyle(color:muted,fontSize:12)),trailing:const Icon(Icons.chevron_right,color:blue)));
}
class BirdDetail extends StatelessWidget {
  final Map<String,dynamic> bird;
  final List<Map<String,dynamic>> birds,captures;
  final VoidCallback onSave;
  final ValueChanged<String> onAddCapture;
  final Future<bool> Function(Map<String,dynamic>) onEdit,onEditCapture;
  const BirdDetail({super.key,required this.bird,required this.birds,required this.captures,required this.onSave,required this.onEdit,required this.onEditCapture,required this.onAddCapture});
  @override Widget build(BuildContext context){
    final own=captures.where((c)=>c['birdId']==bird['id']).toList();
    Map<String,dynamic>? byId(dynamic id){for(final b in birds){if(b['id']==id)return b;}return null;}
    final father=byId(bird['sireId']),mother=byId(bird['damId']);
    final children=birds.where((b)=>b['sireId']==bird['id']||b['damId']==bird['id']).toList();
    return Scaffold(backgroundColor:bg,body:Column(children:[
      const TopHeader(title:'Ficha del ejemplar',subtitle:'Información individual y actividad'),
      Expanded(child:ListView(padding:const EdgeInsets.all(18),children:[
        Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(18),border:Border.all(color:const Color(0xFFDCE4EB))),child:Row(children:[
          Photo(path:bird['photo'],size:112),const SizedBox(width:15),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('${bird['name']}',style:const TextStyle(color:navy,fontWeight:FontWeight.w900,fontSize:21)),Text('Anillo: ${bird['ring']}',style:const TextStyle(color:muted,fontSize:12)),Text('${bird['sex']} · Activo',style:const TextStyle(color:blue,fontWeight:FontWeight.w700,fontSize:12)),
            const SizedBox(height:12),FilledButton(onPressed:()async{final changed=await onEdit(bird);if(changed&&context.mounted)Navigator.pop(context);},style:FilledButton.styleFrom(backgroundColor:blue),child:const Text('EDITAR FICHA',style:TextStyle(fontSize:11,fontWeight:FontWeight.bold)))
          ]))
        ])),
        const SizedBox(height:22),const _Label('ÁRBOL GENEALÓGICO',null,navy),
        _GenealogyTree(father:father,mother:mother,children:children),
        const SizedBox(height:22),const _Label('DATOS DEL EJEMPLAR',null,navy),
        _InfoBox(rows:{'Fecha de nacimiento':bird['birth']??'—','Color / raza':bird['color']??'—'}),
        const SizedBox(height:22),_Label('CAPTURAS REALIZADAS',own.length,navy),
        if(own.isEmpty)const _Empty('Este ejemplar todavía no tiene capturas registradas.'),
        ...own.map((c)=>_CaptureCard(capture:c,performer:bird['name'].toString(),onEdit:onEditCapture)),
        const SizedBox(height:12),FilledButton.icon(onPressed:()=>onAddCapture(bird['id'].toString()),style:FilledButton.styleFrom(backgroundColor:red,padding:const EdgeInsets.all(15)),icon:const Icon(Icons.add_a_photo),label:const Text('AÑADIR CAPTURA DE ESTE EJEMPLAR'))
      ]))
    ]));
  }
}

class PairsPage extends StatelessWidget {
  final List<Map<String,dynamic>> pairs,birds;final VoidCallback onAdd;final ValueChanged<String> onDelete;
  const PairsPage({super.key,required this.pairs,required this.birds,required this.onAdd,required this.onDelete});
  Map<String,dynamic>? find(String? id){for(final b in birds){if(b['id']==id)return b;}return null;}
  @override Widget build(BuildContext context)=>Column(children:[
    const TopHeader(title:'Parejas',subtitle:'Organiza uniones y consulta genealogía'),
    Expanded(child:ListView(padding:const EdgeInsets.all(18),children:[
      SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:onAdd,icon:const Icon(Icons.add),label:const Text('CREAR NUEVA PAREJA'),style:FilledButton.styleFrom(backgroundColor:red,padding:const EdgeInsets.all(15)))),
      const SizedBox(height:24),const _Label('PAREJAS REGISTRADAS',null,navy),
      if(pairs.isEmpty)const _Empty('Todavía no hay parejas registradas.'),
      ...pairs.map((p){final m=find(p['maleId']),f=find(p['femaleId']);return Card(elevation:0,color:Colors.white,margin:const EdgeInsets.only(top:12),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(17),side:const BorderSide(color:Color(0xFFDCE4EB))),child:Padding(padding:const EdgeInsets.all(14),child:Column(children:[
        Row(children:[
          Expanded(child:Row(children:[Photo(path:m == null ? null : m['photo'],size:54),const SizedBox(width:8),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('MACHO',style:TextStyle(color:blue,fontSize:10,fontWeight:FontWeight.w900)),Text((m == null ? '—' : m['name'] ?? '—').toString(),style:const TextStyle(color:navy,fontWeight:FontWeight.bold)),Text('Anillo: ${m == null ? '—' : m['ring'] ?? '—'}',style:const TextStyle(color:muted,fontSize:11))]))])),
          const Icon(Icons.favorite,color:blue,size:27),
          Expanded(child:Row(children:[const SizedBox(width:8),Photo(path:f == null ? null : f['photo'],size:54),const SizedBox(width:8),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('HEMBRA',style:TextStyle(color:red,fontSize:10,fontWeight:FontWeight.w900)),Text((f == null ? '—' : f['name'] ?? '—').toString(),style:const TextStyle(color:navy,fontWeight:FontWeight.bold)),Text('Anillo: ${f == null ? '—' : f['ring'] ?? '—'}',style:const TextStyle(color:muted,fontSize:11))]))]))
        ]),
        if(m!=null) ExpansionTile(
          tilePadding:EdgeInsets.zero,
          leading:const Icon(Icons.account_tree,color:blue),
          title:const Text('ÁRBOL GENEALÓGICO DEL MACHO',style:TextStyle(color:navy,fontWeight:FontWeight.w900,fontSize:11)),
          children:[_GenealogyTree(father:find(m['sireId']),mother:find(m['damId']),children:birds.where((b)=>b['sireId']==m['id']||b['damId']==m['id']).toList())],
        ),
        if(f!=null) ExpansionTile(
          tilePadding:EdgeInsets.zero,
          leading:const Icon(Icons.account_tree,color:red),
          title:const Text('ÁRBOL GENEALÓGICO DE LA HEMBRA',style:TextStyle(color:navy,fontWeight:FontWeight.w900,fontSize:11)),
          children:[_GenealogyTree(father:find(f['sireId']),mother:find(f['damId']),children:birds.where((b)=>b['sireId']==f['id']||b['damId']==f['id']).toList())],
        ),
        Align(alignment:Alignment.centerRight,child:TextButton(onPressed:()=>onDelete(p['id']),child:const Text('ELIMINAR',style:TextStyle(color:red))))
      ])));})
    ]))
  ]);
}

class CapturesPage extends StatelessWidget {
  final List<Map<String,dynamic>> captures,birds;final VoidCallback onAdd;final Future<bool> Function(Map<String,dynamic>) onEdit;
  const CapturesPage({super.key,required this.captures,required this.birds,required this.onAdd,required this.onEdit});
  String name(String? id){for(final b in birds){if(b['id']==id)return b['name']??'—';}return '—';}
  @override Widget build(BuildContext context){
    final y=DateTime.now().year.toString();final count=captures.where((c)=>(c['date']??'').toString().startsWith(y)).length;
    final ordered=[...captures]..sort((a,b)=>(b['date']??'').toString().compareTo((a['date']??'').toString()));
    return Column(children:[const TopHeader(title:'Capturas',subtitle:'Registro fotográfico vinculado al ejemplar'),
      Expanded(child:ListView(padding:const EdgeInsets.all(18),children:[
        Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(17),border:Border.all(color:const Color(0xFFDCE4EB))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('CAPTURAS DEL AÑO',style:TextStyle(color:navy,fontWeight:FontWeight.w900)),const SizedBox(height:5),const Text('RESUMEN ANUAL',style:TextStyle(color:muted,fontSize:12)),Text('$count',style:const TextStyle(color:blue,fontSize:30,fontWeight:FontWeight.w900))
        ])),
        const SizedBox(height:22),_Label('REGISTROS',captures.length,navy),
        if(ordered.isEmpty)const _Empty('Todavía no hay capturas registradas.'),
        ...ordered.map((c)=>_CaptureCard(capture:c,performer:name(c['birdId']),onEdit:onEdit)),
        const SizedBox(height:14),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:onAdd,icon:const Icon(Icons.add),label:const Text('AÑADIR CAPTURA'),style:FilledButton.styleFrom(backgroundColor:red,padding:const EdgeInsets.all(15))))
      ]))
    ]);
  }
}
class _CaptureCard extends StatelessWidget {
  final Map<String,dynamic> capture;final String performer;final Future<bool> Function(Map<String,dynamic>) onEdit;
  const _CaptureCard({required this.capture,required this.performer,required this.onEdit});
  @override Widget build(BuildContext context)=>Card(elevation:0,color:Colors.white,margin:const EdgeInsets.only(top:10),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16),side:const BorderSide(color:Color(0xFFDCE4EB))),child:Padding(padding:const EdgeInsets.all(12),child:Row(children:[
    Photo(path:capture['photo'],size:82),const SizedBox(width:13),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Captura registrada',style:TextStyle(color:navy,fontWeight:FontWeight.w900)),const SizedBox(height:5),
      Text('Anillo capturado: ${capture['ring']}',style:const TextStyle(color:muted,fontSize:12)),Text('Fecha: ${capture['date']}',style:const TextStyle(color:muted,fontSize:12)),Text('Realizada por: $performer',style:const TextStyle(color:blue,fontSize:12,fontWeight:FontWeight.bold)),
      const SizedBox(height:4),Wrap(spacing:2,children:[if((capture['video']??'').toString().isNotEmpty)TextButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>VideoScreen(path:capture['video']))),icon:const Icon(Icons.play_circle_outline,size:18),label:const Text('VER VÍDEO')),TextButton.icon(onPressed:()async{await onEdit(capture);},icon:const Icon(Icons.edit_outlined,size:18),label:const Text('EDITAR'))])
    ]))
  ])));
}

class StatsPage extends StatelessWidget {
  final List<Map<String,dynamic>> birds,captures;
  const StatsPage({super.key,required this.birds,required this.captures});
  @override Widget build(BuildContext context){
    final y=DateTime.now().year.toString();final annual=captures.where((c)=>(c['date']??'').toString().startsWith(y)).length;
    final males=birds.where((b)=>b['sex']=='Macho').length,females=birds.where((b)=>b['sex']=='Hembra').length;
    return Scaffold(backgroundColor:bg,body:Column(children:[
      const TopHeader(title:'Estadísticas',subtitle:'Consulta la evolución de tu palomar'),
      Expanded(child:ListView(padding:const EdgeInsets.all(18),children:[
        const Text('RESUMEN ANUAL',style:TextStyle(color:navy,fontWeight:FontWeight.w900)),
        const SizedBox(height:14),GridView.count(crossAxisCount:2,shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisSpacing:12,mainAxisSpacing:12,childAspectRatio:1.55,children:[
          _StatBox('Palomas','${birds.length}',blue),_StatBox('Machos','$males',navy),_StatBox('Hembras','$females',red),_StatBox('Capturas','$annual',blue)
        ]),
        const SizedBox(height:30),const Text('ACTIVIDAD DE CAPTURAS',style:TextStyle(color:navy,fontWeight:FontWeight.w900)),
        const SizedBox(height:14),Container(height:210,width:double.infinity,alignment:Alignment.center,padding:const EdgeInsets.all(18),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(17),border:Border.all(color:const Color(0xFFDCE4EB))),child:Text(captures.isEmpty?'Las estadísticas se actualizarán cuando registres tus ejemplares y capturas.':'Tienes $annual capturas registradas este año.',textAlign:TextAlign.center,style:const TextStyle(color:muted,height:1.8)))
      ]))
    ]));
  }
}
class _StatBox extends StatelessWidget {
  final String title,value;final Color color;const _StatBox(this.title,this.value,this.color);
  @override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(17),border:Border.all(color:const Color(0xFFDCE4EB))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(color:muted,fontSize:11)),const Spacer(),Text(value,style:TextStyle(color:color,fontSize:27,fontWeight:FontWeight.w900))]));
}

class MorePage extends StatelessWidget {
  final Map<String,dynamic> data;final VoidCallback onStats;final ValueChanged<String> onName;
  const MorePage({super.key,required this.data,required this.onStats,required this.onName});
  @override Widget build(BuildContext context)=>Column(children:[
    const TopHeader(title:'Configuración',subtitle:'Personaliza la información de tu palomar'),
    Expanded(child:ListView(padding:const EdgeInsets.all(18),children:[
      _SettingTile(icon:Icons.image_outlined,title:'Cambiar logo del palomar',onTap:()async{final x=await ImagePicker().pickImage(source:ImageSource.gallery,imageQuality:90);if(x!=null){final saved=await _persistMedia(x,'loft_logo');if(saved!=null){data['logo']=saved;onName(data['loft']??'Mi palomar');}}}),
      _SettingTile(icon:Icons.save_outlined,title:'Copias de seguridad',onTap:()=>_info(context,'Los datos se guardan automáticamente en este dispositivo.')),
      _SettingTile(icon:Icons.upload_outlined,title:'Exportar registros',onTap:()=>_info(context,'La exportación de registros a archivo estará disponible en una próxima actualización.')),
      _SettingTile(icon:Icons.settings,title:'Preferencias de la aplicación',onTap:()=>_info(context,'Preferencias de PALOMERO QBANO.')),
      _SettingTile(icon:Icons.info_outline,title:'Acerca de PALOMERO QBANO',onTap:()=>showAboutDialog(context:context,applicationName:'PALOMERO QBANO',applicationVersion:'1.0.0',children:const[Text('Tu palomar, organizado.')])),
      const SizedBox(height:12),ListTile(leading:const Icon(Icons.bar_chart,color:blue),title:const Text('Estadísticas',style:TextStyle(color:navy,fontWeight:FontWeight.bold)),trailing:const Icon(Icons.chevron_right),onTap:onStats)
    ]))
  ]);
}
void _info(BuildContext context,String s)=>showDialog(context:context,builder:(ctx)=>AlertDialog(content:Text(s),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('ACEPTAR'))]));
class _SettingTile extends StatelessWidget {
  final IconData icon;final String title;final VoidCallback onTap;const _SettingTile({required this.icon,required this.title,required this.onTap});
  @override Widget build(BuildContext context)=>Card(elevation:0,color:Colors.white,margin:const EdgeInsets.only(bottom:17),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(17),side:const BorderSide(color:Color(0xFFDCE4EB))),child:ListTile(onTap:onTap,contentPadding:const EdgeInsets.symmetric(horizontal:16,vertical:12),leading:Icon(icon,color:blue),title:Text(title,style:const TextStyle(color:navy,fontWeight:FontWeight.w800,fontSize:13)),trailing:const Icon(Icons.chevron_right,color:muted)));
}

class BirdForm extends StatefulWidget { final Map<String,dynamic>? initialBird; final List<Map<String,dynamic>> birds; const BirdForm({super.key,this.initialBird,this.birds=const []}); @override State<BirdForm> createState()=>_BirdFormState(); }
class _BirdFormState extends State<BirdForm>{
  late final TextEditingController name,ring,birth,color;late String sex;String? photo,sireId,damId;
  @override void dispose(){name.dispose();ring.dispose();birth.dispose();color.dispose();super.dispose();}
  @override void initState(){super.initState();final b=widget.initialBird;name=TextEditingController(text:b == null ? '' : b['name']?.toString() ?? '');ring=TextEditingController(text:b == null ? '' : b['ring']?.toString() ?? '');birth=TextEditingController(text:b == null ? '' : b['birth']?.toString() ?? '');color=TextEditingController(text:b == null ? '' : b['color']?.toString() ?? '');sex=b == null ? 'Macho' : b['sex']?.toString() ?? 'Macho';photo=b == null ? null : b['photo']?.toString();sireId=b == null ? null : b['sireId']?.toString();damId=b == null ? null : b['damId']?.toString();}
  Future<void> takePhoto()async{final x=await ImagePicker().pickImage(source:ImageSource.gallery,imageQuality:85);if(x!=null){final saved=await _persistMedia(x,'bird_photos');if(saved!=null)setState(()=>photo=saved);}}
  @override Widget build(BuildContext context)=>AlertDialog(title:Text(widget.initialBird==null?'Agregar paloma':'Editar ficha de paloma'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
    GestureDetector(onTap:takePhoto,child:Photo(path:photo,size:90)),const SizedBox(height:10),
    TextField(controller:name,decoration:const InputDecoration(labelText:'Nombre del ejemplar')),const SizedBox(height:8),
    TextField(controller:ring,decoration:const InputDecoration(labelText:'Anillo')),const SizedBox(height:8),
    DropdownButtonFormField(value:sex,decoration:const InputDecoration(labelText:'Categoría'),items:const[DropdownMenuItem(value:'Macho',child:Text('Macho')),DropdownMenuItem(value:'Hembra',child:Text('Hembra')),DropdownMenuItem(value:'Pichón',child:Text('Pichón'))],onChanged:(v)=>setState(()=>sex=v??'Macho')),
    const SizedBox(height:8),TextField(controller:birth,decoration:const InputDecoration(labelText:'Fecha de nacimiento')),const SizedBox(height:8),TextField(controller:color,decoration:const InputDecoration(labelText:'Color / raza')),
    const SizedBox(height:12),const Align(alignment:Alignment.centerLeft,child:Text('PADRES · ÁRBOL GENEALÓGICO',style:TextStyle(color:navy,fontWeight:FontWeight.w900,fontSize:11))),
    const SizedBox(height:8),DropdownButtonFormField<String?>(value:sireId,decoration:const InputDecoration(labelText:'Padre (macho)'),items:[const DropdownMenuItem<String?>(value:null,child:Text('Sin asignar')), ...widget.birds.where((x)=>x['sex']=='Macho'&&x['id']!=(widget.initialBird == null ? null : widget.initialBird!['id'])).map((x)=>DropdownMenuItem<String?>(value:x['id'] as String,child:Text('${x['name']} · ${x['ring']}')))],onChanged:(v)=>setState(()=>sireId=v)),
    const SizedBox(height:8),DropdownButtonFormField<String?>(value:damId,decoration:const InputDecoration(labelText:'Madre (hembra)'),items:[const DropdownMenuItem<String?>(value:null,child:Text('Sin asignar')), ...widget.birds.where((x)=>x['sex']=='Hembra'&&x['id']!=(widget.initialBird == null ? null : widget.initialBird!['id'])).map((x)=>DropdownMenuItem<String?>(value:x['id'] as String,child:Text('${x['name']} · ${x['ring']}')))],onChanged:(v)=>setState(()=>damId=v))
  ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('CANCELAR')),FilledButton(onPressed:(){if(name.text.trim().isEmpty||ring.text.trim().isEmpty)return;Navigator.pop(context,{...?widget.initialBird,'id':(widget.initialBird == null ? DateTime.now().microsecondsSinceEpoch.toString() : widget.initialBird!['id']),'name':name.text.trim(),'ring':ring.text.trim(),'sex':sex,'birth':birth.text,'color':color.text,'photo':photo,'sireId':sireId,'damId':damId});},child:Text(widget.initialBird==null?'GUARDAR':'GUARDAR CAMBIOS'))]);
}
class CaptureForm extends StatefulWidget {final List<Map<String,dynamic>> birds;final Map<String,dynamic>? initialCapture;final String? initialBirdId;const CaptureForm({super.key,required this.birds,this.initialCapture,this.initialBirdId});@override State<CaptureForm> createState()=>_CaptureFormState();}
class _CaptureFormState extends State<CaptureForm>{
  late final TextEditingController ring,date;String? birdId,photo,video;
  @override void initState(){super.initState();final c=widget.initialCapture;ring=TextEditingController(text:c == null ? '' : c['ring']?.toString() ?? '');date=TextEditingController(text:c == null ? DateTime.now().toIso8601String().substring(0,10) : c['date']?.toString() ?? DateTime.now().toIso8601String().substring(0,10));birdId=c == null ? (widget.initialBirdId ?? widget.birds.first['id']) : c['birdId']?.toString() ?? widget.birds.first['id'];photo=c == null ? null : c['photo']?.toString();video=c == null ? null : c['video']?.toString();}
  @override void dispose(){ring.dispose();date.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>AlertDialog(title:Text(widget.initialCapture==null?'Añadir captura':'Editar captura'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
    GestureDetector(onTap:()async{final x=await ImagePicker().pickImage(source:ImageSource.gallery,imageQuality:85);if(x!=null){final saved=await _persistMedia(x,'capture_photos');if(saved!=null)setState(()=>photo=saved);}},child:Container(height:140,width:double.infinity,decoration:BoxDecoration(color:bg,borderRadius:BorderRadius.circular(14)),child:photo==null?const Icon(Icons.add_a_photo,color:blue,size:35):ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.file(File(photo!),fit:BoxFit.cover)))),
    const SizedBox(height:10),TextField(controller:ring,decoration:const InputDecoration(labelText:'Anillo de la paloma capturada')),const SizedBox(height:8),
    DropdownButtonFormField<String>(value:birdId,decoration:const InputDecoration(labelText:'Realizada por'),items:widget.birds.map((b)=>DropdownMenuItem(value:b['id'] as String,child:Text('${b['name']}'))).toList(),onChanged:(v)=>setState(()=>birdId=v)),
    const SizedBox(height:8),OutlinedButton.icon(onPressed:()async{final x=await ImagePicker().pickVideo(source:ImageSource.gallery,maxDuration:const Duration(seconds:30));if(x!=null){final saved=await _persistMedia(x,'capture_videos');if(saved!=null)setState(()=>video=saved);}},icon:const Icon(Icons.video_library),label:Text(video==null?'SELECCIONAR VÍDEO (MÁX. 30 S)':'VÍDEO SELECCIONADO')),if(video!=null)TextButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>VideoScreen(path:video!))),icon:const Icon(Icons.play_circle_outline),label:const Text('REPRODUCIR VÍDEO')),const SizedBox(height:8),TextField(controller:date,decoration:const InputDecoration(labelText:'Fecha (AAAA-MM-DD)')),
  ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('CANCELAR')),FilledButton(onPressed:(){if(photo==null||ring.text.trim().isEmpty)return;Navigator.pop(context,{...?widget.initialCapture,'id':(widget.initialCapture == null ? DateTime.now().microsecondsSinceEpoch.toString() : widget.initialCapture!['id']),'birdId':birdId,'ring':ring.text.trim(),'date':date.text.trim(),'photo':photo,'video':video});},child:Text(widget.initialCapture==null?'GUARDAR':'GUARDAR CAMBIOS'))]);
}
class ReminderForm extends StatefulWidget {
  final Map<String,dynamic>? initialReminder;
  const ReminderForm({super.key,this.initialReminder});
  @override State<ReminderForm> createState()=>_ReminderFormState();
}
class _ReminderFormState extends State<ReminderForm>{
  late final TextEditingController title,date,time,note;String kind='Salud';bool alarm=true;
  @override void initState(){super.initState();final r=widget.initialReminder;title=TextEditingController(text:r==null?'':r['title']?.toString()??'');date=TextEditingController(text:r==null?DateTime.now().toIso8601String().substring(0,10):r['date']?.toString()??'');time=TextEditingController(text:r==null?'09:00':r['time']?.toString()??'09:00');note=TextEditingController(text:r==null?'':r['note']?.toString()??'');kind=r==null?'Salud':r['kind']?.toString()??'Salud';alarm=r==null?true:r['alarm']!=false;}
  @override void dispose(){title.dispose();date.dispose();time.dispose();note.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>AlertDialog(title:Text(widget.initialReminder==null?'Nuevo evento del almanaque':'Editar evento'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
    TextField(controller:title,decoration:const InputDecoration(labelText:'Evento (vacuna, limpieza, vitaminas...)')),
    const SizedBox(height:8),DropdownButtonFormField<String>(value:kind,decoration:const InputDecoration(labelText:'Tipo'),items:const ['Salud','Vacunación','Tratamiento','Limpieza','Cría','Otro'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setState(()=>kind=v??'Salud')),
    const SizedBox(height:8),TextField(controller:date,decoration:const InputDecoration(labelText:'Fecha (AAAA-MM-DD)')),
    const SizedBox(height:8),TextField(controller:time,decoration:const InputDecoration(labelText:'Hora (HH:MM)'),keyboardType:TextInputType.datetime),
    const SizedBox(height:8),TextField(controller:note,decoration:const InputDecoration(labelText:'Nota (opcional)')),
    SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Activar alarma'),subtitle:const Text('Se solicitarán permisos del teléfono.'),value:alarm,onChanged:(v)=>setState(()=>alarm=v))
  ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('CANCELAR')),FilledButton(onPressed:(){final d=DateTime.tryParse(date.text.trim());final validTime=RegExp(r'^([01]?[0-9]|2[0-3]):[0-5][0-9]

class _GenealogyTree extends StatelessWidget {
  final Map<String,dynamic>? father,mother;final List<Map<String,dynamic>> children;
  const _GenealogyTree({required this.father,required this.mother,required this.children});
  Widget _parent(String label,Map<String,dynamic>? bird,Color color)=>Expanded(child:Container(padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:bg,borderRadius:BorderRadius.circular(12)),child:Column(children:[Icon(Icons.flutter_dash,color:color,size:25),Text(label,style:TextStyle(color:color,fontSize:10,fontWeight:FontWeight.w900)),const SizedBox(height:4),Text(bird==null?'Sin asignar':'${bird['name']}',textAlign:TextAlign.center,style:const TextStyle(color:navy,fontWeight:FontWeight.bold,fontSize:12)),Text(bird==null?'':'Anillo: ${bird['ring']}',style:const TextStyle(color:muted,fontSize:10))])));
  @override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(16),border:Border.all(color:const Color(0xFFDCE4EB))),child:Column(children:[Row(children:[_parent('PADRE',father,blue),const SizedBox(width:10),_parent('MADRE',mother,red)]),const Padding(padding:EdgeInsets.symmetric(vertical:7),child:Icon(Icons.account_tree,color:muted)),const Text('DESCENDENCIA',style:TextStyle(color:navy,fontSize:10,fontWeight:FontWeight.w900)),if(children.isEmpty)const Padding(padding:EdgeInsets.only(top:6),child:Text('Sin descendencia registrada',style:TextStyle(color:muted,fontSize:11))),...children.map((b)=>ListTile(dense:true,contentPadding:EdgeInsets.zero,leading:const Icon(Icons.flutter_dash,color:blue),title:Text('${b['name']}',style:const TextStyle(color:navy,fontWeight:FontWeight.bold,fontSize:12)),subtitle:Text('Anillo: ${b['ring']} · ${b['sex']}',style:const TextStyle(color:muted,fontSize:10))))]));
}

class PairForm extends StatefulWidget {final List<Map<String,dynamic>> males,females;const PairForm({super.key,required this.males,required this.females});@override State<PairForm> createState()=>_PairFormState();}
class _PairFormState extends State<PairForm>{
  String? male,female;@override void initState(){super.initState();male=widget.males.first['id'];female=widget.females.first['id'];}
  @override Widget build(BuildContext context)=>AlertDialog(title:const Text('Crear nueva pareja'),content:Column(mainAxisSize:MainAxisSize.min,children:[
    DropdownButtonFormField<String>(value:male,decoration:const InputDecoration(labelText:'Macho'),items:widget.males.map((b)=>DropdownMenuItem(value:b['id'] as String,child:Text('${b['name']}'))).toList(),onChanged:(v)=>setState(()=>male=v)),
    const SizedBox(height:10),DropdownButtonFormField<String>(value:female,decoration:const InputDecoration(labelText:'Hembra'),items:widget.females.map((b)=>DropdownMenuItem(value:b['id'] as String,child:Text('${b['name']}'))).toList(),onChanged:(v)=>setState(()=>female=v))
  ]),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('CANCELAR')),FilledButton(onPressed:()=>Navigator.pop(context,{'id':DateTime.now().microsecondsSinceEpoch.toString(),'maleId':male,'femaleId':female}),child:const Text('GUARDAR'))]);
}

class VideoScreen extends StatelessWidget {
  final String path;
  const VideoScreen({super.key, required this.path});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Vídeo de la captura')),
    backgroundColor: Colors.black,
    body: Center(child: VideoPreview(path: path)),
  );
}

class VideoPreview extends StatefulWidget {
  final String path;
  const VideoPreview({super.key, required this.path});
  @override
  State<VideoPreview> createState() => _VideoPreviewState();
}

class _VideoPreviewState extends State<VideoPreview> {
  VideoPlayerController? _controller;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _initializeVideo();
  }

  Future<void> _initializeVideo() async {
    try {
      final file = File(widget.path);
      if (!await file.exists()) {
        throw Exception('El archivo de vídeo no existe en el almacenamiento de la aplicación.');
      }
      if (await file.length() == 0) {
        throw Exception('El archivo de vídeo está vacío.');
      }

      final controller = VideoPlayerController.file(
        file,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: false),
      );
      _controller = controller;
      controller.addListener(_videoListener);

      await controller.initialize();
      await controller.setLooping(false);
      if (!mounted) return;
      setState(() => _loading = false);

      // Al abrir el vídeo, comenzar la reproducción automáticamente.
      await controller.play();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'No se pudo reproducir este vídeo. $e';
      });
    }
  }

  void _videoListener() {
    final controller = _controller;
    if (!mounted || controller == null) return;
    if (controller.value.hasError) {
      setState(() {
        _loading = false;
        _error = controller.value.errorDescription ?? 'Error del reproductor de vídeo.';
      });
    } else {
      setState(() {});
    }
  }

  Future<void> _togglePlayback() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    try {
      if (controller.value.isPlaying) {
        await controller.pause();
      } else {
        if (controller.value.position >= controller.value.duration) {
          await controller.seekTo(Duration.zero);
        }
        await controller.play();
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'No se pudo continuar la reproducción. $e');
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_videoListener);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.white, size: 42),
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () {
                setState(() {
                  _error = null;
                  _loading = true;
                  _controller = null;
                });
                _initializeVideo();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('INTENTAR DE NUEVO'),
            ),
          ],
        ),
      );
    }
    if (_loading || controller == null || !controller.value.isInitialized) {
      return const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: Colors.white),
          SizedBox(height: 12),
          Text('Cargando vídeo...', style: TextStyle(color: Colors.white)),
        ],
      );
    }

    final value = controller.value;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AspectRatio(
            aspectRatio: value.aspectRatio > 0 ? value.aspectRatio : 16 / 9,
            child: VideoPlayer(controller),
          ),
          VideoProgressIndicator(
            controller,
            allowScrubbing: true,
            padding: const EdgeInsets.symmetric(vertical: 14),
            colors: const VideoProgressColors(
              playedColor: red,
              bufferedColor: Colors.white54,
              backgroundColor: Colors.white24,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                color: Colors.white,
                iconSize: 42,
                onPressed: () => controller.seekTo(Duration.zero),
                icon: const Icon(Icons.replay),
              ),
              IconButton(
                color: Colors.white,
                iconSize: 58,
                onPressed: _togglePlayback,
                icon: Icon(value.isPlaying ? Icons.pause_circle : Icons.play_circle),
              ),
              IconButton(
                color: Colors.white,
                iconSize: 42,
                onPressed: () => controller.seekTo(value.position + const Duration(seconds: 10)),
                icon: const Icon(Icons.forward_10),
              ),
            ],
          ),
          Text(
            '${value.position.inMinutes.toString().padLeft(2, '0')}:${(value.position.inSeconds % 60).toString().padLeft(2, '0')} / ${value.duration.inMinutes.toString().padLeft(2, '0')}:${(value.duration.inSeconds % 60).toString().padLeft(2, '0')}',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class Photo extends StatelessWidget {
  final String? path;final double size;const Photo({super.key,this.path,required this.size});
  @override Widget build(BuildContext context){final exists=path!=null&&path!.isNotEmpty&&File(path!).existsSync();return ClipRRect(borderRadius:BorderRadius.circular(14),child:Container(width:size,height:size,color:const Color(0xFFE5EFF9),child:exists?Image.file(File(path!),fit:BoxFit.cover):Icon(Icons.flutter_dash,color:blue,size:size*.48)));}
}
class _Label extends StatelessWidget {
  final String title;final int? count;final Color color;const _Label(this.title,this.count,this.color);
  @override Widget build(BuildContext context)=>Row(children:[Expanded(child:Text(title,style:TextStyle(color:color,fontWeight:FontWeight.w900,fontSize:12,letterSpacing:.5))),if(count!=null)Text('$count',style:const TextStyle(color:muted,fontWeight:FontWeight.bold))]);
}
class _Empty extends StatelessWidget {final String text;const _Empty(this.text);@override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.symmetric(vertical:18),child:Text(text,style:const TextStyle(color:muted,fontSize:12)));}
class _InfoBox extends StatelessWidget {final Map<String,dynamic> rows;const _InfoBox({required this.rows});@override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.all(15),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(16),border:Border.all(color:const Color(0xFFDCE4EB))),child:Column(children:rows.entries.map((e)=>Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Row(children:[Expanded(child:Text(e.key,style:const TextStyle(color:muted,fontSize:12))),Text('${e.value}',style:const TextStyle(color:navy,fontWeight:FontWeight.bold))]))).toList()));}
).hasMatch(time.text.trim());if(title.text.trim().isEmpty||d==null||!validTime)return;final r=widget.initialReminder;Navigator.pop(context,{...?r,'id':r==null?DateTime.now().microsecondsSinceEpoch.toString():r['id'],'title':title.text.trim(),'kind':kind,'date':date.text.trim(),'time':time.text.trim(),'note':note.text.trim(),'alarm':alarm});},child:const Text('GUARDAR'))]);
}
class HealthPage extends StatelessWidget {
  final List<Map<String,dynamic>> reminders;final VoidCallback onAdd;
  final Future<void> Function(Map<String,dynamic>) onEdit,onDelete;
  const HealthPage({super.key,required this.reminders,required this.onAdd,required this.onEdit,required this.onDelete});
  @override Widget build(BuildContext context){
    final ordered=[...reminders]..sort((a,b)=>('${a['date']} ${a['time']??'09:00'}').compareTo('${b['date']} ${b['time']??'09:00'}'));
    return Column(children:[const TopHeader(title:'Salud',subtitle:'Almanaque, tratamientos y cuidados del palomar'),
      Expanded(child:ListView(padding:const EdgeInsets.all(18),children:[
        Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:navy,borderRadius:BorderRadius.circular(18)),child:const Row(children:[Icon(Icons.calendar_month,color:Colors.white,size:32),SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('ALMANAQUE DEL PALOMAR',style:TextStyle(color:Colors.white,fontWeight:FontWeight.w900)),SizedBox(height:4),Text('Vacunas, tratamientos, limpieza y eventos.',style:TextStyle(color:Color(0xFFD5E2F0),fontSize:11))]))])),
        const SizedBox(height:16),FilledButton.icon(onPressed:onAdd,icon:const Icon(Icons.add_alarm),label:const Text('AÑADIR EVENTO Y ALARMA'),style:FilledButton.styleFrom(backgroundColor:red,padding:const EdgeInsets.all(15))),
        const SizedBox(height:20),const _Label('EVENTOS PROGRAMADOS',null,navy),
        if(ordered.isEmpty)const _Empty('Todavía no hay eventos en el almanaque.'),
        ...ordered.map((r)=>Card(elevation:0,color:Colors.white,margin:const EdgeInsets.only(top:10),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(15),side:const BorderSide(color:Color(0xFFDCE4EB))),child:ListTile(
          leading:Icon(r['alarm']==true?Icons.alarm_on:Icons.event_note,color:r['alarm']==true?red:blue),
          title:Text(r['title']?.toString()??'Evento',style:const TextStyle(color:navy,fontWeight:FontWeight.w800)),
          subtitle:Text('${r['kind']??'Salud'} · ${r['date']} · ${r['time']??'09:00'}\n${r['alarm']==true?'Alarma activada':'Sin alarma'} · ${r['note']??''}',style:const TextStyle(color:muted,fontSize:11)),isThreeLine:true,
          trailing:PopupMenuButton<String>(onSelected:(v){if(v=='edit')onEdit(r);if(v=='delete')onDelete(r);},itemBuilder:(_)=>const [PopupMenuItem(value:'edit',child:Text('Editar')),PopupMenuItem(value:'delete',child:Text('Eliminar'))]),
        )))
      ]))
    ]);
  }
}

class _GenealogyTree extends StatelessWidget {
  final Map<String,dynamic>? father,mother;final List<Map<String,dynamic>> children;
  const _GenealogyTree({required this.father,required this.mother,required this.children});
  Widget _parent(String label,Map<String,dynamic>? bird,Color color)=>Expanded(child:Container(padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:bg,borderRadius:BorderRadius.circular(12)),child:Column(children:[Icon(Icons.flutter_dash,color:color,size:25),Text(label,style:TextStyle(color:color,fontSize:10,fontWeight:FontWeight.w900)),const SizedBox(height:4),Text(bird==null?'Sin asignar':'${bird['name']}',textAlign:TextAlign.center,style:const TextStyle(color:navy,fontWeight:FontWeight.bold,fontSize:12)),Text(bird==null?'':'Anillo: ${bird['ring']}',style:const TextStyle(color:muted,fontSize:10))])));
  @override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(16),border:Border.all(color:const Color(0xFFDCE4EB))),child:Column(children:[Row(children:[_parent('PADRE',father,blue),const SizedBox(width:10),_parent('MADRE',mother,red)]),const Padding(padding:EdgeInsets.symmetric(vertical:7),child:Icon(Icons.account_tree,color:muted)),const Text('DESCENDENCIA',style:TextStyle(color:navy,fontSize:10,fontWeight:FontWeight.w900)),if(children.isEmpty)const Padding(padding:EdgeInsets.only(top:6),child:Text('Sin descendencia registrada',style:TextStyle(color:muted,fontSize:11))),...children.map((b)=>ListTile(dense:true,contentPadding:EdgeInsets.zero,leading:const Icon(Icons.flutter_dash,color:blue),title:Text('${b['name']}',style:const TextStyle(color:navy,fontWeight:FontWeight.bold,fontSize:12)),subtitle:Text('Anillo: ${b['ring']} · ${b['sex']}',style:const TextStyle(color:muted,fontSize:10))))]));
}

class PairForm extends StatefulWidget {final List<Map<String,dynamic>> males,females;const PairForm({super.key,required this.males,required this.females});@override State<PairForm> createState()=>_PairFormState();}
class _PairFormState extends State<PairForm>{
  String? male,female;@override void initState(){super.initState();male=widget.males.first['id'];female=widget.females.first['id'];}
  @override Widget build(BuildContext context)=>AlertDialog(title:const Text('Crear nueva pareja'),content:Column(mainAxisSize:MainAxisSize.min,children:[
    DropdownButtonFormField<String>(value:male,decoration:const InputDecoration(labelText:'Macho'),items:widget.males.map((b)=>DropdownMenuItem(value:b['id'] as String,child:Text('${b['name']}'))).toList(),onChanged:(v)=>setState(()=>male=v)),
    const SizedBox(height:10),DropdownButtonFormField<String>(value:female,decoration:const InputDecoration(labelText:'Hembra'),items:widget.females.map((b)=>DropdownMenuItem(value:b['id'] as String,child:Text('${b['name']}'))).toList(),onChanged:(v)=>setState(()=>female=v))
  ]),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('CANCELAR')),FilledButton(onPressed:()=>Navigator.pop(context,{'id':DateTime.now().microsecondsSinceEpoch.toString(),'maleId':male,'femaleId':female}),child:const Text('GUARDAR'))]);
}

class VideoScreen extends StatelessWidget {
  final String path;
  const VideoScreen({super.key, required this.path});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Vídeo de la captura')),
    backgroundColor: Colors.black,
    body: Center(child: VideoPreview(path: path)),
  );
}

class VideoPreview extends StatefulWidget {
  final String path;
  const VideoPreview({super.key, required this.path});
  @override
  State<VideoPreview> createState() => _VideoPreviewState();
}

class _VideoPreviewState extends State<VideoPreview> {
  VideoPlayerController? _controller;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _initializeVideo();
  }

  Future<void> _initializeVideo() async {
    try {
      final file = File(widget.path);
      if (!await file.exists()) {
        throw Exception('El archivo de vídeo no existe en el almacenamiento de la aplicación.');
      }
      if (await file.length() == 0) {
        throw Exception('El archivo de vídeo está vacío.');
      }

      final controller = VideoPlayerController.file(
        file,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: false),
      );
      _controller = controller;
      controller.addListener(_videoListener);

      await controller.initialize();
      await controller.setLooping(false);
      if (!mounted) return;
      setState(() => _loading = false);

      // Al abrir el vídeo, comenzar la reproducción automáticamente.
      await controller.play();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'No se pudo reproducir este vídeo. $e';
      });
    }
  }

  void _videoListener() {
    final controller = _controller;
    if (!mounted || controller == null) return;
    if (controller.value.hasError) {
      setState(() {
        _loading = false;
        _error = controller.value.errorDescription ?? 'Error del reproductor de vídeo.';
      });
    } else {
      setState(() {});
    }
  }

  Future<void> _togglePlayback() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    try {
      if (controller.value.isPlaying) {
        await controller.pause();
      } else {
        if (controller.value.position >= controller.value.duration) {
          await controller.seekTo(Duration.zero);
        }
        await controller.play();
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'No se pudo continuar la reproducción. $e');
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_videoListener);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.white, size: 42),
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () {
                setState(() {
                  _error = null;
                  _loading = true;
                  _controller = null;
                });
                _initializeVideo();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('INTENTAR DE NUEVO'),
            ),
          ],
        ),
      );
    }
    if (_loading || controller == null || !controller.value.isInitialized) {
      return const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: Colors.white),
          SizedBox(height: 12),
          Text('Cargando vídeo...', style: TextStyle(color: Colors.white)),
        ],
      );
    }

    final value = controller.value;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AspectRatio(
            aspectRatio: value.aspectRatio > 0 ? value.aspectRatio : 16 / 9,
            child: VideoPlayer(controller),
          ),
          VideoProgressIndicator(
            controller,
            allowScrubbing: true,
            padding: const EdgeInsets.symmetric(vertical: 14),
            colors: const VideoProgressColors(
              playedColor: red,
              bufferedColor: Colors.white54,
              backgroundColor: Colors.white24,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                color: Colors.white,
                iconSize: 42,
                onPressed: () => controller.seekTo(Duration.zero),
                icon: const Icon(Icons.replay),
              ),
              IconButton(
                color: Colors.white,
                iconSize: 58,
                onPressed: _togglePlayback,
                icon: Icon(value.isPlaying ? Icons.pause_circle : Icons.play_circle),
              ),
              IconButton(
                color: Colors.white,
                iconSize: 42,
                onPressed: () => controller.seekTo(value.position + const Duration(seconds: 10)),
                icon: const Icon(Icons.forward_10),
              ),
            ],
          ),
          Text(
            '${value.position.inMinutes.toString().padLeft(2, '0')}:${(value.position.inSeconds % 60).toString().padLeft(2, '0')} / ${value.duration.inMinutes.toString().padLeft(2, '0')}:${(value.duration.inSeconds % 60).toString().padLeft(2, '0')}',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class Photo extends StatelessWidget {
  final String? path;final double size;const Photo({super.key,this.path,required this.size});
  @override Widget build(BuildContext context){final exists=path!=null&&path!.isNotEmpty&&File(path!).existsSync();return ClipRRect(borderRadius:BorderRadius.circular(14),child:Container(width:size,height:size,color:const Color(0xFFE5EFF9),child:exists?Image.file(File(path!),fit:BoxFit.cover):Icon(Icons.flutter_dash,color:blue,size:size*.48)));}
}
class _Label extends StatelessWidget {
  final String title;final int? count;final Color color;const _Label(this.title,this.count,this.color);
  @override Widget build(BuildContext context)=>Row(children:[Expanded(child:Text(title,style:TextStyle(color:color,fontWeight:FontWeight.w900,fontSize:12,letterSpacing:.5))),if(count!=null)Text('$count',style:const TextStyle(color:muted,fontWeight:FontWeight.bold))]);
}
class _Empty extends StatelessWidget {final String text;const _Empty(this.text);@override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.symmetric(vertical:18),child:Text(text,style:const TextStyle(color:muted,fontSize:12)));}
class _InfoBox extends StatelessWidget {final Map<String,dynamic> rows;const _InfoBox({required this.rows});@override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.all(15),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(16),border:Border.all(color:const Color(0xFFDCE4EB))),child:Column(children:rows.entries.map((e)=>Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Row(children:[Expanded(child:Text(e.key,style:const TextStyle(color:muted,fontSize:12))),Text('${e.value}',style:const TextStyle(color:navy,fontWeight:FontWeight.bold))]))).toList()));}
