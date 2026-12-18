import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:quran/quran.dart' as q;
import 'package:shared_preferences/shared_preferences.dart';

late SharedPreferences prefs;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  prefs = await SharedPreferences.getInstance();
  runApp(const App());
}

final dark = ValueNotifier(true);
final english = ValueNotifier(false);
final seed = ValueNotifier(0);
const colors = [Color(0xFF556B2F), Color(0xFF1F3A68), Color(0xFF000000)];
String tr(String ar, String en) => english.value ? en : ar;

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([dark, english, seed]),
        builder: (_, __) {
          var scheme = ColorScheme.fromSeed(
              seedColor: colors[seed.value],
              brightness: dark.value ? Brightness.dark : Brightness.light);
          if (dark.value && seed.value == 2) {
            scheme = scheme.copyWith(surface: Colors.black);
          }
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(colorScheme: scheme),
            builder: (_, child) => Directionality(
                textDirection:
                    english.value ? TextDirection.ltr : TextDirection.rtl,
                child: child!),
            home: const Home(),
          );
        },
      );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('نور المسلم', 'Muslim Light')), actions: [
          IconButton(
              onPressed: () => english.value = !english.value,
              icon: const Icon(Icons.translate)),
          IconButton(
              onPressed: () => seed.value = (seed.value + 1) % 3,
              icon: const Icon(Icons.palette)),
          IconButton(
              onPressed: () => dark.value = !dark.value,
              icon: Icon(dark.value ? Icons.light_mode : Icons.dark_mode)),
        ]),
        body: [const QuranIndex(), const Groups(), const Calendar()][tab],
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: [
            NavigationDestination(
                icon: const Icon(Icons.menu_book), label: tr('القرآن', 'Quran')),
            NavigationDestination(
                icon: const Icon(Icons.touch_app),
                label: tr('السبحة', 'Tasbih')),
            NavigationDestination(
                icon: const Icon(Icons.calendar_month),
                label: tr('التقويم', 'Calendar')),
          ],
        ),
      );
}

// ===== القرآن =====
class QuranIndex extends StatelessWidget {
  const QuranIndex({super.key});
  @override
  Widget build(BuildContext context) => ListView.builder(
        itemCount: 114,
        itemBuilder: (_, i) {
          final s = i + 1;
          return ListTile(
            leading: CircleAvatar(child: Text('$s')),
            title: Text(q.getSurahNameArabic(s)),
            subtitle:
                Text('${q.getSurahName(s)} • ${q.getVerseCount(s)}'),
            onTap: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => Surah(s))),
          );
        },
      );
}

class Surah extends StatelessWidget {
  final int s;
  const Surah(this.s, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(tr(q.getSurahNameArabic(s), q.getSurahName(s)))),
        body: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: q.getVerseCount(s),
          separatorBuilder: (_, __) => const Divider(),
          itemBuilder: (_, i) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(q.getVerse(s, i + 1, verseEndSymbol: true),
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(fontSize: 24, height: 2)),
                if (english.value)
                  Text(q.getVerseTranslation(s, i + 1),
                      textDirection: TextDirection.ltr),
              ]),
        ),
      );
}

// ===== السبحة والمجموعات =====
class Groups extends StatefulWidget {
  const Groups({super.key});
  @override
  State<Groups> createState() => _GroupsState();
}

class _GroupsState extends State<Groups> {
  late List<Map<String, dynamic>> list;
  @override
  void initState() {
    super.initState();
    final saved = prefs.getString('groups');
    list = saved != null
        ? List<Map<String, dynamic>>.from(jsonDecode(saved))
        : [
            for (final t in ['سبحان الله', 'الحمد لله', 'الله أكبر'])
              {'title': t, 'target': 33, 'count': 0}
          ];
  }

  void save() {
    prefs.setString('groups', jsonEncode(list));
    setState(() {});
  }

  Future<void> edit([Map<String, dynamic>? g]) async {
    final title = TextEditingController(text: g?['title'] ?? '');
    final target = TextEditingController(text: '${g?['target'] ?? 33}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: title,
              decoration: InputDecoration(labelText: tr('الذكر', 'Dhikr'))),
          TextField(
              controller: target,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                  labelText: tr('عدد الدورة (33 / 100 / أي رقم)', 'Cycle'))),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(tr('حفظ', 'Save')))
        ],
      ),
    );
    if (ok != true || title.text.trim().isEmpty) return;
    final item = g ?? <String, dynamic>{'count': 0};
    item['title'] = title.text.trim();
    final n = int.tryParse(target.text) ?? 33;
    item['target'] = n > 0 ? n : 33;
    if (g == null) list.add(item);
    save();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: FloatingActionButton(
            onPressed: () => edit(), child: const Icon(Icons.add)),
        body: ListView(children: [
          for (final g in list)
            Card(
              child: ListTile(
                title: Text(g['title']),
                subtitle: Text('${g['count']} / ${g['target']}'),
                onTap: () async {
                  await Navigator.push(context,
                      MaterialPageRoute(builder: (_) => Tasbih(g, save)));
                },
                onLongPress: () {
                  list.remove(g);
                  save();
                },
                trailing: IconButton(
                    icon: const Icon(Icons.edit), onPressed: () => edit(g)),
              ),
            ),
          Padding(
              padding: const EdgeInsets.all(12),
              child: Text(tr('اضغط مطولاً للحذف', 'Long press to delete'))),
        ]),
      );
}

class Tasbih extends StatefulWidget {
  final Map<String, dynamic> g;
  final VoidCallback save;
  const Tasbih(this.g, this.save, {super.key});
  @override
  State<Tasbih> createState() => _TasbihState();
}

class _TasbihState extends State<Tasbih> {
  void change(int value) {
    setState(() => widget.g['count'] = value);
    widget.save();
  }

  @override
  Widget build(BuildContext context) {
    final int c = widget.g['count'], t = widget.g['target'];
    return Scaffold(
      appBar: AppBar(title: Text(widget.g['title']), actions: [
        IconButton(onPressed: () => change(0), icon: const Icon(Icons.refresh))
      ]),
      body: InkWell(
        onTap: () {
          change(c + 1);
          if ((c + 1) % t == 0) Feedback.forLongPress(context);
        },
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${c % t}', style: const TextStyle(fontSize: 96)),
            Text('${tr('الدورة', 'Cycle')}: $t  •  ${tr('المكتملة', 'Done')}: ${c ~/ t}'),
            Text('${tr('المجموع', 'Total')}: $c'),
            Text('${tr('الأجر ×10', 'Reward x10')}: ${c * 10}'),
          ]),
        ),
      ),
    );
  }
}

// ===== التقويم =====
String coptic(DateTime d) {
  const months = ['توت', 'بابه', 'هاتور', 'كيهك', 'طوبة', 'أمشير', 'برمهات',
    'برمودة', 'بشنس', 'بؤونة', 'أبيب', 'مسرى', 'النسيء'];
  final jdn = DateTime.utc(d.year, d.month, d.day)
          .difference(DateTime.utc(1970))
          .inDays + 2440588;
  final y = (4 * (jdn - 1825030) + 1463) ~/ 1461;
  final start = 1825030 + 365 * (y - 1) + y ~/ 4;
  final m = (jdn - start) ~/ 30;
  return '${jdn - start - 30 * m + 1} ${months[m]} $y';
}

List<String> fasting(DateTime d) {
  final h = HijriCalendar.fromDate(d);
  final m = h.hMonth, day = h.hDay;
  if (m == 9) return ['شهر رمضان'];
  if ((m == 10 && day == 1) || (m == 12 && day >= 10 && day <= 13)) {
    return ['عيد / أيام تشريق: لا صيام'];
  }
  return [
    if (d.weekday == DateTime.monday) 'صيام الإثنين',
    if (d.weekday == DateTime.thursday) 'صيام الخميس',
    if (day >= 13 && day <= 15) 'الأيام البيض',
    if (m == 10) 'تذكير: ست من شوال',
    if (m == 12 && day == 9) 'يوم عرفة',
    if (m == 1 && day == 9) 'يوم تاسوعاء',
    if (m == 1 && day == 10) 'يوم عاشوراء',
    if (m == 1) 'أكثر من الصيام في المحرم',
    if (m == 8) 'أكثر من الصيام في شعبان',
  ];
}

class Calendar extends StatefulWidget {
  const Calendar({super.key});
  @override
  State<Calendar> createState() => _CalendarState();
}

class _CalendarState extends State<Calendar> {
  DateTime d = DateTime.now();
  @override
  Widget build(BuildContext context) {
    HijriCalendar.setLocal(english.value ? 'en' : 'ar');
    final h = HijriCalendar.fromDate(d);
    return ListView(children: [
      CalendarDatePicker(
          initialDate: d,
          firstDate: DateTime(2000),
          lastDate: DateTime(2070),
          onDateChanged: (v) => setState(() => d = v)),
      ListTile(
          title: Text('${h.hDay} ${h.getLongMonthName()} ${h.hYear}'),
          subtitle: Text(tr('هجري', 'Hijri'))),
      ListTile(
          title: Text(coptic(d)), subtitle: Text(tr('قبطي', 'Coptic'))),
      for (final f in fasting(d))
        Card(child: ListTile(leading: const Icon(Icons.star), title: Text(f))),
    ]);
  }
}
