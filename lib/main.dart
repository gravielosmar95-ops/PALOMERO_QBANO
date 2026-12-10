import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';\nimport 'package:video_player/video_player.dart';

const navy = Color(0xFF102D53);
const blue = Color(0xFF2165A8);
const red = Color(0xFFC92136);
const bg = Color(0xFFF0F6FC);
const muted = Color(0xFF78838F);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: bg,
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
  Map<String,dynamic> data = {'birds': [], 'pairs': [], 'captures': [], 'loft': 'Mi palomar', 'logo': null, 'configured': false};
  bool ready = false;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('palomero_qbano_data_v2');
    if (raw != null) { try { data = Map<String,dynamic>.from(jsonDecode(raw)); } catch (_) {} }
    data.putIfAbsent('birds', () => []); data.putIfAbsent('pairs', () => []); data.putIfAbsent('captures', () => []); data.putIfAbsent('logo',()=>null); data.putIfAbsent('configured',()=>false);\n    _promoteChicks();
    if (mounted) { setState(() => ready = true); WidgetsBinding.instance.addPostFrameCallback((_) { if(mounted && data['configured']!=true) _firstSetup(); }); }
  }
  void _promoteChicks(){ final now=DateTime.now(); for(final b in (data['birds'] as List)){ if(b['sex']=='Pichón' && b['birth']!=null){ final d=DateTime.tryParse(b['birth'].toString()); if(d!=null && now.difference(d).inDays>=183){ b['sex']='Por definir'; b['needsSex']=true; } } } }
  Future<void> _firstSetup() async {
    final name=TextEditingController(text:(data['loft']??'').toString());
    String? logo;
    final ok=await showDialog<bool>(context:context,barrierDismissible:false,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(title:const Text('Configura tu palomar'),content:Column(mainAxisSize:MainAxisSize.min,children:[
      const Text('Escribe el nombre y selecciona el logo que aparecerán en la portada.'),
      const SizedBox(height:12),TextField(controller:name,decoration:const InputDecoration(labelText:'Nombre del palomar')),
      const SizedBox(height:12),OutlinedButton.icon(onPressed:()async{final x=await ImagePicker().pickImage(source:ImageSource.gallery,imageQuality:90);if(x!=null)setDialog(()=>logo=x.path);},icon:const Icon(Icons.image),label:Text(logo==null?'SUBIR LOGO':'LOGO SELECCIONADO'))
    ]),actions:[FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('GUARDAR Y CONTINUAR'))])));
    if(ok==true){data['loft']=name.text.trim().isEmpty?'Mi palomar':name.text.trim();data['logo']=logo;data['configured']=true;await save();}
  }
  List<Map<String,dynamic>> get birds => (data['birds'] as List).map((e)=>e as Map<String,dynamic>).toList();
  List<Map<String,dynamic>> get pairs => (data['pairs'] as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  List<Map<String,dynamic>> get captures => (data['captures'] as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  Future<void> save() async { final p=await SharedPreferences.getInstance(); await p.setString('palomero_qbano_data_v2',jsonEncode(data)); if(mounted)setState((){}); }
  Future<void> addBird() async { final v=await showDialog<Map<String,dynamic>>(context:context,builder:(_)=>const BirdForm()); if(v!=null){data['birds']=[...birds,v];await save();} }
  Future<void> addCapture() async {
    if(birds.isEmpty){setState(()=>tab=1); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Primero registra una paloma.')));return;}
    final v=await showDialog<Map<String,dynamic>>(context:context,builder:(_)=>CaptureForm(birds:birds));
    if(v!=null){data['captures']=[...captures,v];await save();}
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
      HomePage(onOpen:(i)=>setState(()=>tab=i),loftName:data['loft']??'Mi palomar',logoPath:data['logo']),
      BirdsPage(birds:birds,captures:captures,onAdd:addBird,onSave:save),
      PairsPage(pairs:pairs,birds:birds,onAdd:addPair,onDelete:(id)async{data['pairs']=pairs.where((p)=>p['id']!=id).toList();await save();}),
      CapturesPage(captures:captures,birds:birds,onAdd:addCapture),
      StatsPage(birds:birds,captures:captures),\n      MorePage(data:data,onStats:()=>setState(()=>tab=4),onName:(s)async{data['loft']=s;await save();}),
    ];
    return Scaffold(body:SafeArea(child:IndexedStack(index:tab,children:pages)),
      bottomNavigationBar:NavigationBar(backgroundColor:Colors.white,selectedIndex:tab==0?0:tab-1,onDestinationSelected:(i)=>setState(()=>tab=i+1),
        destinations:const[
          NavigationDestination(icon:Icon(Icons.home_outlined),selectedIcon:Icon(Icons.home),label:'Inicio'),
          NavigationDestination(icon:Icon(Icons.radio_button_unchecked),selectedIcon:Icon(Icons.circle),label:'Palomas'),
          NavigationDestination(icon:Icon(Icons.favorite_border),selectedIcon:Icon(Icons.favorite),label:'Parejas'),
          NavigationDestination(icon:Icon(Icons.auto_awesome_outlined),selectedIcon:Icon(Icons.auto_awesome),label:'Capturas'),
          NavigationDestination(icon:Icon(Icons.settings_outlined),selectedIcon:Icon(Icons.settings),label:'Config.')]));
  }
}

class TopHeader extends StatelessWidget {
  final String title, subtitle;
  const TopHeader({super.key,required this.title,required this.subtitle});
  @override Widget build(BuildContext context)=>Container(width:double.infinity,padding:const EdgeInsets.fromLTRB(22,18,22,19),color:navy,
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('PALOMERO QBANO',style:TextStyle(color:Colors.white,fontWeight:FontWeight.w800,fontSize:13,letterSpacing:.4)),
      const SizedBox(height:9),Text(title,style:const TextStyle(color:Colors.white,fontSize:25,fontWeight:FontWeight.w800)),
      const SizedBox(height:3),Text(subtitle,style:const TextStyle(color:Color(0xFFD5E2F0),fontSize:12)),
    ]));
}
class HomePage extends StatelessWidget {
  final ValueChanged<int> onOpen;
  final String loftName;
  final String? logoPath;
  const HomePage({super.key,required this.onOpen,required this.loftName,this.logoPath});
  @override Widget build(BuildContext context)=>Container(color:bg,child:Center(child:SingleChildScrollView(padding:const EdgeInsets.all(24),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
    Container(width:190,height:190,decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(30),border:Border.all(color:blue,width:2)),child:logoPath!=null&&File(logoPath!).existsSync()?ClipRRect(borderRadius:BorderRadius.circular(28),child:Image.file(File(logoPath!),fit:BoxFit.contain)):const Icon(Icons.flutter_dash,color:blue,size:105)),
    const SizedBox(height:22),Text(loftName,style:const TextStyle(color:navy,fontSize:27,fontWeight:FontWeight.w900),textAlign:TextAlign.center),
    const SizedBox(height:8),const Text('PALOMERO QBANO',style:TextStyle(color:red,fontSize:13,fontWeight:FontWeight.w900,letterSpacing:2)),
    const SizedBox(height:34),const Text('Selecciona una sección para comenzar',style:TextStyle(color:muted,fontSize:13)),
    const SizedBox(height:18),Wrap(spacing:10,runSpacing:10,alignment:WrapAlignment.center,children:[
      _LandingButton('PALOMAS',Icons.flutter_dash,()=>onOpen(1)),_LandingButton('PAREJAS',Icons.favorite,()=>onOpen(2)),_LandingButton('CAPTURAS',Icons.camera_alt,()=>onOpen(3)),_LandingButton('ESTADÍSTICAS',Icons.bar_chart,()=>onOpen(4)),_LandingButton('CONFIGURACIÓN',Icons.settings,()=>onOpen(5))
    ])
  ]))));
}
class _LandingButton extends StatelessWidget {
 final String label;final IconData icon;final VoidCallback onTap;
 const _LandingButton(this.label,this.icon,this.onTap);
 @override Widget build(BuildContext context)=>SizedBox(width:145,height:95,child:Card(color:Colors.white,elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16),side:const BorderSide(color:Color(0xFFDCE4EB))),child:InkWell(borderRadius:BorderRadius.circular(16),onTap:onTap,child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(icon,color:blue,size:28),const SizedBox(height:8),Text(label,style:const TextStyle(color:navy,fontWeight:FontWeight.w900,fontSize:11))]))));
}
class _HomeCard extends StatelessWidget {
  final IconData icon;final String title,subtitle;final VoidCallback onTap;
  const _HomeCard({required this.icon,required this.title,required this.subtitle,required this.onTap});
  @override Widget build(BuildContext context)=>Card(elevation:0,color:Colors.white,margin:const EdgeInsets.only(bottom:10),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16),side:const BorderSide(color:Color(0xFFDCE4EB))),
    child:ListTile(onTap:onTap,contentPadding:const EdgeInsets.symmetric(horizontal:16,vertical:7),leading:Icon(icon,color:blue,size:25),title:Text(title,style:const TextStyle(color:navy,fontWeight:FontWeight.w900,fontSize:13)),subtitle:Text(subtitle,style:const TextStyle(color:muted,fontSize:11)),trailing:const Icon(Icons.chevron_right,color:muted)));
}

class BirdsPage extends StatefulWidget {
  final List<Map<String,dynamic>> birds,captures;final VoidCallback onAdd,onSave;
  const BirdsPage({super.key,required this.birds,required this.captures,required this.onAdd,required this.onSave});
  @override State<BirdsPage> createState()=>_BirdsPageState();
}
class _BirdsPageState extends State<BirdsPage>{
  String query='';
  @override Widget build(BuildContext context){
    final filtered=widget.birds.where((b)=>('${b['name']} ${b['ring']}').toLowerCase().contains(query.toLowerCase())).toList();
    final females=filtered.where((b)=>b['sex']=='Hembra').toList(),males=filtered.where((b)=>b['sex']=='Macho').toList(),chicks=filtered.where((b)=>b['sex']=='Pichón'||b['sex']=='Por definir').toList();
    return Column(children:[const TopHeader(title:'Mis palomas',subtitle:'Machos, hembras y pichones en fichas individuales'),
      Expanded(child:ListView(padding:const EdgeInsets.fromLTRB(18,18,18,24),children:[
        TextField(onChanged:(v)=>setState(()=>query=v),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Buscar por nombre o anillo')),
        const SizedBox(height:20),_Label('HEMBRAS',females.length,red),
        if(females.isEmpty)const _Empty('No hay hembras registradas.'),
        ...females.map((b)=>_BirdCard(bird:b,captures:widget.captures,onSave:widget.onSave)),
        const SizedBox(height:17),_Label('MACHOS',males.length,blue),
        if(males.isEmpty)const _Empty('No hay machos registrados.'),
        ...males.map((b)=>_BirdCard(bird:b,captures:widget.captures,onSave:widget.onSave)),\n        const SizedBox(height:17),_Label('PICHONES',chicks.length,red),\n        if(chicks.isEmpty)const _Empty('No hay pichones registrados.'),\n        ...chicks.map((b)=>_BirdCard(bird:b,captures:widget.captures,onSave:widget.onSave)),
        const SizedBox(height:12),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:widget.onAdd,icon:const Icon(Icons.add),label:const Text('AGREGAR PALOMA'),style:FilledButton.styleFrom(backgroundColor:red,padding:const EdgeInsets.all(15))))
      ]))]);
  }
}
class _BirdCard extends StatelessWidget {
  final Map<String,dynamic> bird;final List<Map<String,dynamic>> captures;final VoidCallback onSave;
  const _BirdCard({required this.bird,required this.captures,required this.onSave});
  @override Widget build(BuildContext context)=>Card(elevation:0,color:Colors.white,margin:const EdgeInsets.only(top:10),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16),side:const BorderSide(color:Color(0xFFDCE4EB))),
    child:ListTile(onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>BirdDetail(bird:bird,captures:captures,onSave:onSave))),leading:Photo(path:bird['photo'],size:58),title:Text('${bird['name']}',style:const TextStyle(color:navy,fontWeight:FontWeight.w900)),subtitle:Text('Anillo: ${bird['ring']}  •  ${bird['sex']}',style:const TextStyle(color:muted,fontSize:12)),trailing:const Icon(Icons.chevron_right,color:blue)));
}
class BirdDetail extends StatelessWidget {
  final Map<String,dynamic> bird;final List<Map<String,dynamic>> captures;final VoidCallback onSave;
  const BirdDetail({super.key,required this.bird,required this.captures,required this.onSave});
  @override Widget build(BuildContext context){
    final own=captures.where((c)=>c['birdId']==bird['id']).toList();
    return Scaffold(backgroundColor:bg,body:Column(children:[
      const TopHeader(title:'Ficha del ejemplar',subtitle:'Información individual y actividad'),
      Expanded(child:ListView(padding:const EdgeInsets.all(18),children:[
        Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(18),border:Border.all(color:const Color(0xFFDCE4EB))),child:Row(children:[
          Photo(path:bird['photo'],size:112),const SizedBox(width:15),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('${bird['name']}',style:const TextStyle(color:navy,fontWeight:FontWeight.w900,fontSize:21)),Text('Anillo: ${bird['ring']}',style:const TextStyle(color:muted,fontSize:12)),Text('${bird['sex']} · Activo',style:const TextStyle(color:blue,fontWeight:FontWeight.w700,fontSize:12)),
            const SizedBox(height:12),FilledButton(onPressed:()=>ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('La edición de ficha se habilitará en la siguiente actualización.'))),style:FilledButton.styleFrom(backgroundColor:blue),child:const Text('EDITAR FICHA',style:TextStyle(fontSize:11,fontWeight:FontWeight.bold)))
          ]))
        ])),
        const SizedBox(height:22),const _Label('DATOS DEL EJEMPLAR',null,navy),
        _InfoBox(rows:{'Fecha de nacimiento':bird['birth']??'—','Color / raza':bird['color']??'—'}),\n        if(bird['needsSex']==true) Card(color:Colors.white,child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('ESTE PICHÓN CUMPLIÓ 6 MESES',style:TextStyle(color:red,fontWeight:FontWeight.w900)),const SizedBox(height:8),const Text('Selecciona su sexo para pasarlo a la categoría correspondiente.'),const SizedBox(height:8),Wrap(spacing:10,children:[FilledButton(onPressed:() { bird['sex']='Macho'; bird.remove('needsSex'); onSave(); Navigator.pop(context); },child:const Text('MACHO')),FilledButton(style:FilledButton.styleFrom(backgroundColor:red),onPressed:() { bird['sex']='Hembra'; bird.remove('needsSex'); onSave(); Navigator.pop(context); },child:const Text('HEMBRA'))])]))),
        const SizedBox(height:22),_Label('CAPTURAS REALIZADAS',own.length,navy),
        if(own.isEmpty)const _Empty('Este ejemplar todavía no tiene capturas registradas.'),
        ...own.map((c)=>_CaptureCard(capture:c,performer:bird['name'])),
        const SizedBox(height:12),OutlinedButton.icon(onPressed:()=>ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Añade las capturas desde la sección Capturas.'))),icon:const Icon(Icons.add),label:const Text('AÑADIR CAPTURA'))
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
          Expanded(child:Row(children:[Photo(path:m?['photo'],size:54),const SizedBox(width:8),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('MACHO',style:TextStyle(color:blue,fontSize:10,fontWeight:FontWeight.w900)),Text(m?['name']??'—',style:const TextStyle(color:navy,fontWeight:FontWeight.bold)),Text('Anillo: ${m?['ring']??'—'}',style:const TextStyle(color:muted,fontSize:11))]))])),
          const Icon(Icons.favorite,color:blue,size:27),
          Expanded(child:Row(children:[const SizedBox(width:8),Photo(path:f?['photo'],size:54),const SizedBox(width:8),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('HEMBRA',style:TextStyle(color:red,fontSize:10,fontWeight:FontWeight.w900)),Text(f?['name']??'—',style:const TextStyle(color:navy,fontWeight:FontWeight.bold)),Text('Anillo: ${f?['ring']??'—'}',style:const TextStyle(color:muted,fontSize:11))]))]))
        ]),
        Align(alignment:Alignment.centerLeft,child:TextButton(onPressed:()=>ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('La genealogía detallada estará disponible en la siguiente actualización.'))),child:const Text('VER GENEALOGÍA  ›'))),
        Align(alignment:Alignment.centerRight,child:TextButton(onPressed:()=>onDelete(p['id']),child:const Text('ELIMINAR',style:TextStyle(color:red))))
      ])));})
    ]))
  ]);
}

class CapturesPage extends StatelessWidget {
  final List<Map<String,dynamic>> captures,birds;final VoidCallback onAdd;
  const CapturesPage({super.key,required this.captures,required this.birds,required this.onAdd});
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
        ...ordered.map((c)=>_CaptureCard(capture:c,performer:name(c['birdId']))),
        const SizedBox(height:14),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:onAdd,icon:const Icon(Icons.add),label:const Text('AÑADIR CAPTURA'),style:FilledButton.styleFrom(backgroundColor:red,padding:const EdgeInsets.all(15))))
      ]))
    ]);
  }
}
class _CaptureCard extends StatelessWidget {
  final Map<String,dynamic> capture;final String performer;
  const _CaptureCard({required this.capture,required this.performer});
  @override Widget build(BuildContext context)=>Card(elevation:0,color:Colors.white,margin:const EdgeInsets.only(top:10),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16),side:const BorderSide(color:Color(0xFFDCE4EB))),child:Padding(padding:const EdgeInsets.all(12),child:Row(children:[
    Photo(path:capture['photo'],size:82),const SizedBox(width:13),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Captura registrada',style:TextStyle(color:navy,fontWeight:FontWeight.w900)),const SizedBox(height:5),
      Text('Anillo capturado: ${capture['ring']}',style:const TextStyle(color:muted,fontSize:12)),Text('Fecha: ${capture['date']}',style:const TextStyle(color:muted,fontSize:12)),Text('Realizada por: $performer',style:const TextStyle(color:blue,fontSize:12,fontWeight:FontWeight.bold)),if(capture['video']!=null) const Text('Vídeo adjunto · hasta 30 s',style:TextStyle(color:red,fontSize:11,fontWeight:FontWeight.bold)),if(capture['video']!=null) VideoPreview(path:capture['video'])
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
      _SettingTile(icon:Icons.image_outlined,title:'Cambiar logo del palomar',onTap:()async{final x=await ImagePicker().pickImage(source:ImageSource.gallery,imageQuality:90);if(x!=null){data['logo']=x.path;onName(data['loft']??'Mi palomar');}}),\nimport 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';

const navy = Color(0xFF102D53);
const blue = Color(0xFF2165A8);
const red = Color(0xFFC92136);
const bg = Color(0xFFF0F6FC);
const muted = Color(0xFF78838F);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: bg,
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
  Map<String,dynamic> data = {'birds': [], 'pairs': [], 'captures': [], 'loft': 'Mi palomar', 'logo': null, 'configured': false};
  bool ready = false;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('palomero_qbano_data_v2');
    if (raw != null) { try { data = Map<String,dynamic>.from(jsonDecode(raw)); } catch (_) {} }
    data.putIfAbsent('birds', () => []); data.putIfAbsent('pairs', () => []); data.putIfAbsent('captures', () => []); data.putIfAbsent('logo',()=>null); data.putIfAbsent('configured',()=>false);\n    _promoteChicks();
    if (mounted) { setState(() => ready = true); WidgetsBinding.instance.addPostFrameCallback((_) { if(mounted && data['configured']!=true) _firstSetup(); }); }
  }
  void _promoteChicks(){ final now=DateTime.now(); for(final b in (data['birds'] as List)){ if(b['sex']=='Pichón' && b['birth']!=null){ final d=DateTime.tryParse(b['birth'].toString()); if(d!=null && now.difference(d).inDays>=183){ b['sex']='Por definir'; b['needsSex']=true; } } } }
  Future<void> _firstSetup() async {
    final name=TextEditingController(text:(data['loft']??'').toString());
    String? logo;
    final ok=await showDialog<bool>(context:context,barrierDismissible:false,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(title:const Text('Configura tu palomar'),content:Column(mainAxisSize:MainAxisSize.min,children:[
      const Text('Escribe el nombre y selecciona el logo que aparecerán en la portada.'),
      const SizedBox(height:12),TextField(controller:name,decoration:const InputDecoration(labelText:'Nombre del palomar')),
      const SizedBox(height:12),OutlinedButton.icon(onPressed:()async{final x=await ImagePicker().pickImage(source:ImageSource.gallery,imageQuality:90);if(x!=null)setDialog(()=>logo=x.path);},icon:const Icon(Icons.image),label:Text(logo==null?'SUBIR LOGO':'LOGO SELECCIONADO'))
    ]),actions:[FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('GUARDAR Y CONTINUAR'))])));
    if(ok==true){data['loft']=name.text.trim().isEmpty?'Mi palomar':name.text.trim();data['logo']=logo;data['configured']=true;await save();}
  }
  List<Map<String,dynamic>> get birds => (data['birds'] as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  List<Map<String,dynamic>> get pairs => (data['pairs'] as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  List<Map<String,dynamic>> get captures => (data['captures'] as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  Future<void> save() async { final p=await SharedPreferences.getInstance(); await p.setString('palomero_qbano_data_v2',jsonEncode(data)); if(mounted)setState((){}); }
  Future<void> addBird() async { final v=await showDialog<Map<String,dynamic>>(context:context,builder:(_)=>const BirdForm()); if(v!=null){data['birds']=[...birds,v];await save();} }
  Future<void> addCapture() async {
    if(birds.isEmpty){setState(()=>tab=1); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Primero registra una paloma.')));return;}
    final v=await showDialog<Map<String,dynamic>>(context:context,builder:(_)=>CaptureForm(birds:birds));
    if(v!=null){data['captures']=[...captures,v];await save();}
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
      HomePage(onOpen:(i)=>setState(()=>tab=i),loftName:data['loft']??'Mi palomar',logoPath:data['logo']),
      BirdsPage(birds:birds,captures:captures,onAdd:addBird,onSave:save),
      PairsPage(pairs:pairs,birds:birds,onAdd:addPair,onDelete:(id)async{data['pairs']=pairs.where((p)=>p['id']!=id).toList();await save();}),
      CapturesPage(captures:captures,birds:birds,onAdd:addCapture),
      StatsPage(birds:birds,captures:captures),\n      MorePage(data:data,onStats:()=>setState(()=>tab=4),onName:(s)async{data['loft']=s;await save();}),
    ];
    return Scaffold(body:SafeArea(child:IndexedStack(index:tab,children:pages)),
      bottomNavigationBar:NavigationBar(backgroundColor:Colors.white,selectedIndex:tab==0?0:tab-1,onDestinationSelected:(i)=>setState(()=>tab=i+1),
        destinations:const[
          NavigationDestination(icon:Icon(Icons.home_outlined),selectedIcon:Icon(Icons.home),label:'Inicio'),
          NavigationDestination(icon:Icon(Icons.radio_button_unchecked),selectedIcon:Icon(Icons.circle),label:'Palomas'),
          NavigationDestination(icon:Icon(Icons.favorite_border),selectedIcon:Icon(Icons.favorite),label:'Parejas'),
          NavigationDestination(icon:Icon(Icons.auto_awesome_outlined),selectedIcon:Icon(Icons.auto_awesome),label:'Capturas'),
          NavigationDestination(icon:Icon(Icons.settings_outlined),selectedIcon:Icon(Icons.settings),label:'Config.')]));
  }
}

class TopHeader extends StatelessWidget {
  final String title, subtitle;
  const TopHeader({super.key,required this.title,required this.subtitle});
  @override Widget build(BuildContext context)=>Container(width:double.infinity,padding:const EdgeInsets.fromLTRB(22,18,22,19),color:navy,
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('PALOMERO QBANO',style:TextStyle(color:Colors.white,fontWeight:FontWeight.w800,fontSize:13,letterSpacing:.4)),
      const SizedBox(height:9),Text(title,style:const TextStyle(color:Colors.white,fontSize:25,fontWeight:FontWeight.w800)),
      const SizedBox(height:3),Text(subtitle,style:const TextStyle(color:Color(0xFFD5E2F0),fontSize:12)),
    ]));
}
class HomePage extends StatelessWidget {
  final ValueChanged<int> onOpen;
  final String loftName;
  final String? logoPath;
  const HomePage({super.key,required this.onOpen,required this.loftName,this.logoPath});
  @override Widget build(BuildContext context)=>Container(color:bg,child:Center(child:SingleChildScrollView(padding:const EdgeInsets.all(24),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
    Container(width:190,height:190,decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(30),border:Border.all(color:blue,width:2)),child:logoPath!=null&&File(logoPath!).existsSync()?ClipRRect(borderRadius:BorderRadius.circular(28),child:Image.file(File(logoPath!),fit:BoxFit.contain)):const Icon(Icons.flutter_dash,color:blue,size:105)),
    const SizedBox(height:22),Text(loftName,style:const TextStyle(color:navy,fontSize:27,fontWeight:FontWeight.w900),textAlign:TextAlign.center),
    const SizedBox(height:8),const Text('PALOMERO QBANO',style:TextStyle(color:red,fontSize:13,fontWeight:FontWeight.w900,letterSpacing:2)),
    const SizedBox(height:34),const Text('Selecciona una sección para comenzar',style:TextStyle(color:muted,fontSize:13)),
    const SizedBox(height:18),Wrap(spacing:10,runSpacing:10,alignment:WrapAlignment.center,children:[
      _LandingButton('PALOMAS',Icons.flutter_dash,()=>onOpen(1)),_LandingButton('PAREJAS',Icons.favorite,()=>onOpen(2)),_LandingButton('CAPTURAS',Icons.camera_alt,()=>onOpen(3)),_LandingButton('ESTADÍSTICAS',Icons.bar_chart,()=>onOpen(4)),_LandingButton('CONFIGURACIÓN',Icons.settings,()=>onOpen(5))
    ])
  ]))));
}
class _LandingButton extends StatelessWidget {
 final String label;final IconData icon;final VoidCallback onTap;
 const _LandingButton(this.label,this.icon,this.onTap);
 @override Widget build(BuildContext context)=>SizedBox(width:145,height:95,child:Card(color:Colors.white,elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16),side:const BorderSide(color:Color(0xFFDCE4EB))),child:InkWell(borderRadius:BorderRadius.circular(16),onTap:onTap,child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(icon,color:blue,size:28),const SizedBox(height:8),Text(label,style:const TextStyle(color:navy,fontWeight:FontWeight.w900,fontSize:11))]))));
}
class _HomeCard extends StatelessWidget {
  final IconData icon;final String title,subtitle;final VoidCallback onTap;
  const _HomeCard({required this.icon,required this.title,required this.subtitle,required this.onTap});
  @override Widget build(BuildContext context)=>Card(elevation:0,color:Colors.white,margin:const EdgeInsets.only(bottom:10),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16),side:const BorderSide(color:Color(0xFFDCE4EB))),
    child:ListTile(onTap:onTap,contentPadding:const EdgeInsets.symmetric(horizontal:16,vertical:7),leading:Icon(icon,color:blue,size:25),title:Text(title,style:const TextStyle(color:navy,fontWeight:FontWeight.w900,fontSize:13)),subtitle:Text(subtitle,style:const TextStyle(color:muted,fontSize:11)),trailing:const Icon(Icons.chevron_right,color:muted)));
}

class BirdsPage extends StatefulWidget {
  final List<Map<String,dynamic>> birds,captures;final VoidCallback onAdd,onSave;
  const BirdsPage({super.key,required this.birds,required this.captures,required this.onAdd,required this.onSave});
  @override State<BirdsPage> createState()=>_BirdsPageState();
}
class _BirdsPageState extends State<BirdsPage>{
  String query='';
  @override Widget build(BuildContext context){
    final filtered=widget.birds.where((b)=>('${b['name']} ${b['ring']}').toLowerCase().contains(query.toLowerCase())).toList();
    final females=filtered.where((b)=>b['sex']=='Hembra').toList(),males=filtered.where((b)=>b['sex']=='Macho').toList(),chicks=filtered.where((b)=>b['sex']=='Pichón'||b['sex']=='Por definir').toList();
    return Column(children:[const TopHeader(title:'Mis palomas',subtitle:'Machos, hembras y pichones en fichas individuales'),
      Expanded(child:ListView(padding:const EdgeInsets.fromLTRB(18,18,18,24),children:[
        TextField(onChanged:(v)=>setState(()=>query=v),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Buscar por nombre o anillo')),
        const SizedBox(height:20),_Label('HEMBRAS',females.length,red),
        if(females.isEmpty)const _Empty('No hay hembras registradas.'),
        ...females.map((b)=>_BirdCard(bird:b,captures:widget.captures,onSave:widget.onSave)),
        const SizedBox(height:17),_Label('MACHOS',males.length,blue),
        if(males.isEmpty)const _Empty('No hay machos registrados.'),
        ...males.map((b)=>_BirdCard(bird:b,captures:widget.captures,onSave:widget.onSave)),\n        const SizedBox(height:17),_Label('PICHONES',chicks.length,red),\n        if(chicks.isEmpty)const _Empty('No hay pichones registrados.'),\n        ...chicks.map((b)=>_BirdCard(bird:b,captures:widget.captures,onSave:widget.onSave)),
        const SizedBox(height:12),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:widget.onAdd,icon:const Icon(Icons.add),label:const Text('AGREGAR PALOMA'),style:FilledButton.styleFrom(backgroundColor:red,padding:const EdgeInsets.all(15))))
      ]))]);
  }
}
class _BirdCard extends StatelessWidget {
  final Map<String,dynamic> bird;final List<Map<String,dynamic>> captures;final VoidCallback onSave;
  const _BirdCard({required this.bird,required this.captures,required this.onSave});
  @override Widget build(BuildContext context)=>Card(elevation:0,color:Colors.white,margin:const EdgeInsets.only(top:10),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16),side:const BorderSide(color:Color(0xFFDCE4EB))),
    child:ListTile(onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>BirdDetail(bird:bird,captures:captures,onSave:onSave))),leading:Photo(path:bird['photo'],size:58),title:Text('${bird['name']}',style:const TextStyle(color:navy,fontWeight:FontWeight.w900)),subtitle:Text('Anillo: ${bird['ring']}  •  ${bird['sex']}',style:const TextStyle(color:muted,fontSize:12)),trailing:const Icon(Icons.chevron_right,color:blue)));
}
class BirdDetail extends StatelessWidget {
  final Map<String,dynamic> bird;final List<Map<String,dynamic>> captures;final VoidCallback onSave;
  const BirdDetail({super.key,required this.bird,required this.captures,required this.onSave});
  @override Widget build(BuildContext context){
    final own=captures.where((c)=>c['birdId']==bird['id']).toList();
    return Scaffold(backgroundColor:bg,body:Column(children:[
      const TopHeader(title:'Ficha del ejemplar',subtitle:'Información individual y actividad'),
      Expanded(child:ListView(padding:const EdgeInsets.all(18),children:[
        Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(18),border:Border.all(color:const Color(0xFFDCE4EB))),child:Row(children:[
          Photo(path:bird['photo'],size:112),const SizedBox(width:15),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('${bird['name']}',style:const TextStyle(color:navy,fontWeight:FontWeight.w900,fontSize:21)),Text('Anillo: ${bird['ring']}',style:const TextStyle(color:muted,fontSize:12)),Text('${bird['sex']} · Activo',style:const TextStyle(color:blue,fontWeight:FontWeight.w700,fontSize:12)),
            const SizedBox(height:12),FilledButton(onPressed:()=>ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('La edición de ficha se habilitará en la siguiente actualización.'))),style:FilledButton.styleFrom(backgroundColor:blue),child:const Text('EDITAR FICHA',style:TextStyle(fontSize:11,fontWeight:FontWeight.bold)))
          ]))
        ])),
        const SizedBox(height:22),const _Label('DATOS DEL EJEMPLAR',null,navy),
        _InfoBox(rows:{'Fecha de nacimiento':bird['birth']??'—','Color / raza':bird['color']??'—'}),
        const SizedBox(height:22),_Label('CAPTURAS REALIZADAS',own.length,navy),
        if(own.isEmpty)const _Empty('Este ejemplar todavía no tiene capturas registradas.'),
        ...own.map((c)=>_CaptureCard(capture:c,performer:bird['name'])),
        const SizedBox(height:12),OutlinedButton.icon(onPressed:()=>ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Añade las capturas desde la sección Capturas.'))),icon:const Icon(Icons.add),label:const Text('AÑADIR CAPTURA'))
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
          Expanded(child:Row(children:[Photo(path:m?['photo'],size:54),const SizedBox(width:8),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('MACHO',style:TextStyle(color:blue,fontSize:10,fontWeight:FontWeight.w900)),Text(m?['name']??'—',style:const TextStyle(color:navy,fontWeight:FontWeight.bold)),Text('Anillo: ${m?['ring']??'—'}',style:const TextStyle(color:muted,fontSize:11))]))])),
          const Icon(Icons.favorite,color:blue,size:27),
          Expanded(child:Row(children:[const SizedBox(width:8),Photo(path:f?['photo'],size:54),const SizedBox(width:8),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('HEMBRA',style:TextStyle(color:red,fontSize:10,fontWeight:FontWeight.w900)),Text(f?['name']??'—',style:const TextStyle(color:navy,fontWeight:FontWeight.bold)),Text('Anillo: ${f?['ring']??'—'}',style:const TextStyle(color:muted,fontSize:11))]))]))
        ]),
        Align(alignment:Alignment.centerLeft,child:TextButton(onPressed:()=>ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('La genealogía detallada estará disponible en la siguiente actualización.'))),child:const Text('VER GENEALOGÍA  ›'))),
        Align(alignment:Alignment.centerRight,child:TextButton(onPressed:()=>onDelete(p['id']),child:const Text('ELIMINAR',style:TextStyle(color:red))))
      ])));})
    ]))
  ]);
}

class CapturesPage extends StatelessWidget {
  final List<Map<String,dynamic>> captures,birds;final VoidCallback onAdd;
  const CapturesPage({super.key,required this.captures,required this.birds,required this.onAdd});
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
        ...ordered.map((c)=>_CaptureCard(capture:c,performer:name(c['birdId']))),
        const SizedBox(height:14),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:onAdd,icon:const Icon(Icons.add),label:const Text('AÑADIR CAPTURA'),style:FilledButton.styleFrom(backgroundColor:red,padding:const EdgeInsets.all(15))))
      ]))
    ]);
  }
}
class _CaptureCard extends StatelessWidget {
  final Map<String,dynamic> capture;final String performer;
  const _CaptureCard({required this.capture,required this.performer});
  @override Widget build(BuildContext context)=>Card(elevation:0,color:Colors.white,margin:const EdgeInsets.only(top:10),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16),side:const BorderSide(color:Color(0xFFDCE4EB))),child:Padding(padding:const EdgeInsets.all(12),child:Row(children:[
    Photo(path:capture['photo'],size:82),const SizedBox(width:13),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Captura registrada',style:TextStyle(color:navy,fontWeight:FontWeight.w900)),const SizedBox(height:5),
      Text('Anillo capturado: ${capture['ring']}',style:const TextStyle(color:muted,fontSize:12)),Text('Fecha: ${capture['date']}',style:const TextStyle(color:muted,fontSize:12)),Text('Realizada por: $performer',style:const TextStyle(color:blue,fontSize:12,fontWeight:FontWeight.bold))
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
      _SettingTile(icon:Icons.image_outlined,title:'Cambiar logo del palomar',onTap:()async{final x=await ImagePicker().pickImage(source:ImageSource.gallery,imageQuality:90);if(x!=null){data['logo']=x.path;onName(data['loft']??'Mi palomar');}}),\n      _SettingTile(icon:Icons.home_outlined,title:'Nombre del palomar',onTap:()async{final c=TextEditingController(text:data['loft']??'Mi palomar');final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Datos del palomar'),content:TextField(controller:c,decoration:const InputDecoration(labelText:'Nombre del palomar')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('CANCELAR')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('GUARDAR'))]));if(ok==true&&c.text.trim().isNotEmpty)onName(c.text.trim());}),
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

class BirdForm extends StatefulWidget { const BirdForm({super.key}); @override State<BirdForm> createState()=>_BirdFormState(); }
class _BirdFormState extends State<BirdForm>{
  final name=TextEditingController(),ring=TextEditingController(),birth=TextEditingController(),color=TextEditingController();String sex='Macho';String? photo;
  Future<void> takePhoto()async{final x=await ImagePicker().pickImage(source:ImageSource.gallery,imageQuality:85);if(x!=null)setState(()=>photo=x.path);}
  @override Widget build(BuildContext context)=>AlertDialog(title:const Text('Agregar paloma'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
    GestureDetector(onTap:takePhoto,child:Photo(path:photo,size:90)),const SizedBox(height:10),
    TextField(controller:name,decoration:const InputDecoration(labelText:'Nombre del ejemplar')),const SizedBox(height:8),
    TextField(controller:ring,decoration:const InputDecoration(labelText:'Anillo')),const SizedBox(height:8),
    DropdownButtonFormField(value:sex,decoration:const InputDecoration(labelText:'Categoría'),items:const[DropdownMenuItem(value:'Macho',child:Text('Macho')),DropdownMenuItem(value:'Hembra',child:Text('Hembra')),DropdownMenuItem(value:'Pichón',child:Text('Pichón'))],onChanged:(v)=>setState(()=>sex=v??'Macho')),
    const SizedBox(height:8),TextField(controller:birth,decoration:const InputDecoration(labelText:'Fecha de nacimiento')),const SizedBox(height:8),TextField(controller:color,decoration:const InputDecoration(labelText:'Color / raza'))
  ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('CANCELAR')),FilledButton(onPressed:(){if(name.text.trim().isEmpty||ring.text.trim().isEmpty)return;Navigator.pop(context,{'id':DateTime.now().microsecondsSinceEpoch.toString(),'name':name.text.trim(),'ring':ring.text.trim(),'sex':sex,'birth':birth.text,'color':color.text,'photo':photo});},child:const Text('GUARDAR'))]);
}
class CaptureForm extends StatefulWidget {final List<Map<String,dynamic>> birds;const CaptureForm({super.key,required this.birds});@override State<CaptureForm> createState()=>_CaptureFormState();}
class _CaptureFormState extends State<CaptureForm>{
  final ring=TextEditingController();String? birdId,photo,video;
  @override void initState(){super.initState();birdId=widget.birds.first['id'];}
  @override Widget build(BuildContext context)=>AlertDialog(title:const Text('Añadir captura'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
    GestureDetector(onTap:()async{final x=await ImagePicker().pickImage(source:ImageSource.gallery,imageQuality:85);if(x!=null)setState(()=>photo=x.path);},child:Container(height:140,width:double.infinity,decoration:BoxDecoration(color:bg,borderRadius:BorderRadius.circular(14)),child:photo==null?const Icon(Icons.add_a_photo,color:blue,size:35):ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.file(File(photo!),fit:BoxFit.cover)))),
    const SizedBox(height:10),TextField(controller:ring,decoration:const InputDecoration(labelText:'Anillo de la paloma capturada')),const SizedBox(height:8),
    DropdownButtonFormField<String>(value:birdId,decoration:const InputDecoration(labelText:'Realizada por'),items:widget.birds.map((b)=>DropdownMenuItem(value:b['id'] as String,child:Text('${b['name']}'))).toList(),onChanged:(v)=>setState(()=>birdId=v)),
    const SizedBox(height:8),OutlinedButton.icon(onPressed:()async{final x=await ImagePicker().pickVideo(source:ImageSource.gallery,maxDuration:const Duration(seconds:30));if(x!=null)setState(()=>video=x.path);},icon:const Icon(Icons.video_library),label:Text(video==null?'SELECCIONAR VÍDEO (MÁX. 30 S)':'VÍDEO SELECCIONADO')),const SizedBox(height:8),const Text('La fecha se guardará automáticamente.')
  ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('CANCELAR')),FilledButton(onPressed:(){if(photo==null||ring.text.trim().isEmpty)return;Navigator.pop(context,{'id':DateTime.now().microsecondsSinceEpoch.toString(),'birdId':birdId,'ring':ring.text.trim(),'date':DateTime.now().toIso8601String().substring(0,10),'photo':photo,'video':video});},child:const Text('GUARDAR'))]);
}
class PairForm extends StatefulWidget {final List<Map<String,dynamic>> males,females;const PairForm({super.key,required this.males,required this.females});@override State<PairForm> createState()=>_PairFormState();}
class _PairFormState extends State<PairForm>{
  String? male,female;@override void initState(){super.initState();male=widget.males.first['id'];female=widget.females.first['id'];}
  @override Widget build(BuildContext context)=>AlertDialog(title:const Text('Crear nueva pareja'),content:Column(mainAxisSize:MainAxisSize.min,children:[
    DropdownButtonFormField<String>(value:male,decoration:const InputDecoration(labelText:'Macho'),items:widget.males.map((b)=>DropdownMenuItem(value:b['id'] as String,child:Text('${b['name']}'))).toList(),onChanged:(v)=>setState(()=>male=v)),
    const SizedBox(height:10),DropdownButtonFormField<String>(value:female,decoration:const InputDecoration(labelText:'Hembra'),items:widget.females.map((b)=>DropdownMenuItem(value:b['id'] as String,child:Text('${b['name']}'))).toList(),onChanged:(v)=>setState(()=>female=v))
  ]),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('CANCELAR')),FilledButton(onPressed:()=>Navigator.pop(context,{'id':DateTime.now().microsecondsSinceEpoch.toString(),'maleId':male,'femaleId':female}),child:const Text('GUARDAR'))]);
}

class VideoPreview extends StatefulWidget { final String path; const VideoPreview({super.key,required this.path}); @override State<VideoPreview> createState()=>_VideoPreviewState(); }\nclass _VideoPreviewState extends State<VideoPreview>{ VideoPlayerController? c; @override void initState(){super.initState();c=VideoPlayerController.file(File(widget.path))..initialize().then((_){if(mounted)setState((){});});} @override void dispose(){c?.dispose();super.dispose();} @override Widget build(BuildContext context){final v=c;if(v==null||!v.value.isInitialized)return const SizedBox.shrink();return Column(children:[AspectRatio(aspectRatio:v.value.aspectRatio,child:VideoPlayer(v)),IconButton(onPressed:()=>setState(()=>v.value.isPlaying?v.pause():v.play()),icon:Icon(v.value.isPlaying?Icons.pause:Icons.play_arrow))]);} }\nclass Photo extends StatelessWidget {
  final String? path;final double size;const Photo({super.key,this.path,required this.size});
  @override Widget build(BuildContext context){final exists=path!=null&&path!.isNotEmpty&&File(path!).existsSync();return ClipRRect(borderRadius:BorderRadius.circular(14),child:Container(width:size,height:size,color:const Color(0xFFE5EFF9),child:exists?Image.file(File(path!),fit:BoxFit.cover):Icon(Icons.flutter_dash,color:blue,size:size*.48)));}
}
class _Label extends StatelessWidget {
  final String title;final int? count;final Color color;const _Label(this.title,this.count,this.color);
  @override Widget build(BuildContext context)=>Row(children:[Expanded(child:Text(title,style:TextStyle(color:color,fontWeight:FontWeight.w900,fontSize:12,letterSpacing:.5))),if(count!=null)Text('$count',style:const TextStyle(color:muted,fontWeight:FontWeight.bold))]);
}
class _Empty extends StatelessWidget {final String text;const _Empty(this.text);@override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.symmetric(vertical:18),child:Text(text,style:const TextStyle(color:muted,fontSize:12)));}
class _InfoBox extends StatelessWidget {final Map<String,dynamic> rows;const _InfoBox({required this.rows});@override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.all(15),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(16),border:Border.all(color:const Color(0xFFDCE4EB))),child:Column(children:rows.entries.map((e)=>Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Row(children:[Expanded(child:Text(e.key,style:const TextStyle(color:muted,fontSize:12))),Text('${e.value}',style:const TextStyle(color:navy,fontWeight:FontWeight.bold))]))).toList()));}
